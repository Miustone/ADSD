#!/usr/bin/env python3
"""
End-to-end verification suite for AROMA Dynamic Systemless Debloater (ANI V26.11-RC5).
Tests:
  1. ZIP packaging (LF line endings, Unix 0755/0644 perms, ANI binaries & AMOLED Modern assets)
  2. Strict Edify syntax & C buffer-size checks on aroma-config and generated .edify files
  3. POSIX /bin/sh syntax checks (`sh -n`) across every shell script (incl. ANI scripts from ZIP)
  4. Full end-to-end mock Android 16 filesystem test:
       - Real synthetic APKs with UTF-16LE & UTF-8 binary AndroidManifest.xml
       - Symlink deduplication (/system -> /system_root/system)
       - Multi-page pagination (>25 apps on /product -> 2 pages)
       - Launcher vs. Background [!] vs. Critical [!!] classification (incl. SystemUI with <queries>)
       - Pre-existing debloat.list state preservation & re-flash restore
       - OEM extra partition (/my_product) bind-mount post-fs-data.sh generation
       - customize.sh execution generating real Magisk .replace & state files
"""

import argparse
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parent.parent
MODULE_DIR = ROOT / "module"
ZIP_PATH = ROOT / "dist" / "AROMA-Dynamic-Systemless-Debloater.zip"


def find_posix_sh() -> tuple[list[str], str]:
    """Return (runner_prefix, path_style) using Git Bash/MSYS sh or Linux /bin/sh."""
    for cand in (
        r"C:\Program Files\Git\usr\bin\sh.exe",
        r"C:\Program Files\Git\bin\sh.exe",
        "/bin/sh",
    ):
        if Path(cand).exists():
            return ([cand, "-c"], "msys" if cand.endswith(".exe") else "posix")
    raise RuntimeError("No POSIX sh found")


SH_CMD, PATH_STYLE = find_posix_sh()


def to_sh_path(p: Path) -> str:
    s = str(p.resolve())
    if PATH_STYLE == "msys":
        drive = s[0].lower()
        rest = s[2:].replace("\\", "/")
        return f"/{drive}{rest}"
    return s


def run_sh(cmd: str) -> subprocess.CompletedProcess:
    env = None
    if PATH_STYLE == "msys":
        import os
        env = dict(os.environ)
        env["PATH"] = r"C:\Program Files\Git\usr\bin;C:\Program Files\Git\bin;" + env.get("PATH", "")
    return subprocess.run(SH_CMD + [cmd], capture_output=True, text=True, encoding="utf-8", errors="replace", env=env)


def make_synthetic_apk(apk_path: Path, strings: list[str], utf16: bool = True, pad_kb: int = 16) -> None:
    """Create a valid ZIP-structured .apk containing a binary-like AndroidManifest.xml."""
    apk_path.parent.mkdir(parents=True, exist_ok=True)
    header = b"\x03\x00\x08\x00\x00\x00\x00\x00\x01\x00\x1c\x00"
    chunks = [header]
    for s in strings:
        if utf16:
            chunks.append(s.encode("utf-16le") + b"\x00\x00")
        else:
            chunks.append(s.encode("utf-8") + b"\x00")
    manifest = b"".join(chunks)
    with zipfile.ZipFile(apk_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("AndroidManifest.xml", manifest)
        zf.writestr("classes.dex", b"dex\n039\x00" + (b"\x55" * (pad_kb * 1024)))


def verify_edify_syntax_and_limits(edify_text: str, filename: str, check_form_limits: bool = False) -> None:
    """Lightweight recursive/token checker matching AROMA-Next lexer.l + C struct limits."""
    assert "\r" not in edify_text, f"{filename}: contains CR (\\r)!"
    raw_bytes = edify_text.encode("utf-8")
    assert len(raw_bytes) < 65536, f"{filename}: {len(raw_bytes)} bytes exceeds MAX_FILE_GETPROP_SIZE (65536)!"

    # Check balanced quotes and parentheses outside strings/comments
    i = 0
    n = len(edify_text)
    in_str = False
    paren_depth = 0
    tokens = []
    cur_str = []
    while i < n:
        ch = edify_text[i]
        if in_str:
            if ch == "\\" and i + 1 < n:
                cur_str.append(edify_text[i + 1])
                i += 2
                continue
            if ch == '"':
                in_str = False
                tokens.append(("STR", "".join(cur_str)))
                cur_str = []
                i += 1
                continue
            cur_str.append(ch)
            i += 1
            continue
        if ch == "#":
            while i < n and edify_text[i] != "\n":
                i += 1
            continue
        if ch == '"':
            in_str = True
            cur_str = []
            i += 1
            continue
        if ch == "(":
            paren_depth += 1
            tokens.append(("(", "("))
        elif ch == ")":
            paren_depth -= 1
            assert paren_depth >= 0, f"{filename}: unmatched ')'"
            tokens.append((")", ")"))
        elif ch in ",;+":
            tokens.append((ch, ch))
        elif not ch.isspace():
            j = i
            while j < n and (edify_text[j].isalnum() or edify_text[j] in "_:/.=!&|"):
                j += 1
            tokens.append(("ID", edify_text[i:j]))
            i = j
            continue
        i += 1

    assert not in_str, f"{filename}: unterminated string literal!"
    assert paren_depth == 0, f"{filename}: unbalanced parentheses (depth={paren_depth})!"

    # Check balanced if/then/endif
    if_cnt = sum(1 for t, v in tokens if t == "ID" and v == "if")
    endif_cnt = sum(1 for t, v in tokens if t == "ID" and v == "endif")
    assert if_cnt == endif_cnt, f"{filename}: if ({if_cnt}) != endif ({endif_cnt})"

    if check_form_limits:
        # Find form(...) calls and check 4-tuple alignment, buffer sizes, and tag balance
        idx = 0
        while idx < len(tokens):
            if tokens[idx] == ("ID", "form") and idx + 1 < len(tokens) and tokens[idx + 1] == ("(", "("):
                idx += 2
                args = []
                while idx < len(tokens) and tokens[idx] != (")", ")"):
                    if tokens[idx][0] == "STR":
                        args.append(tokens[idx][1])
                    idx += 1
                assert len(args) >= 8, f"{filename}: form() has too few args ({len(args)})"
                assert (len(args) - 4) % 4 == 0, f"{filename}: form() args-4 not multiple of 4 ({len(args)})"
                title, desc, icon, prop = args[0], args[1], args[2], args[3]
                assert len(title.encode("utf-8")) < 64, f"{filename}: form title >= 64B: {title!r}"
                assert len(desc.encode("utf-8")) < 256, f"{filename}: form desc >= 256B: {desc!r}"
                group_chk_cnt = 0
                for k in range(4, len(args), 4):
                    iid, ititle, idesc, itype = args[k : k + 4]
                    assert len(iid.encode("utf-8")) < 32, f"{filename}: iid >= 32B: {iid!r}"
                    assert len(ititle.encode("utf-8")) < 64, f"{filename}: item title >= 64B ({len(ititle.encode())}): {ititle!r}"
                    assert len(idesc.encode("utf-8")) < 128, f"{filename}: item desc >= 128B ({len(idesc.encode())}): {idesc!r}"
                    assert itype in ("group", "select", "select.selected", "check", "check.checked", "hide"), \
                        f"{filename}: invalid form item type {itype!r}"
                    # Ensure color markup tags are balanced
                    assert ititle.count("<#") == ititle.count("</#>"), f"{filename}: unbalanced color tag in {ititle!r}"
                    if itype == "group":
                        group_chk_cnt = 0
                    elif itype.startswith("check"):
                        group_chk_cnt += 1
                        assert group_chk_cnt <= 64, f"{filename}: group exceeds 64 items for VolKey mode!"
            idx += 1


def test_build_and_zip(skip_build: bool = False) -> None:
    if skip_build:
        print("[1/4] Verifying pre-packaged ZIP (built via aroma-next-action)...")
    else:
        print("[1/4] Building flashable ZIP via build_zip.py...")
        res = subprocess.run([sys.executable, str(ROOT / "build_zip.py")], check=True, capture_output=True, text=True)
        print(" ", res.stdout.strip())
    assert ZIP_PATH.exists(), f"Output ZIP missing: {ZIP_PATH}"

    with zipfile.ZipFile(ZIP_PATH, "r") as zf:
        names = set(zf.namelist())
        required = {
            "module.prop",
            "customize.sh",
            "META-INF/com/google/android/update-binary",
            "META-INF/com/google/android/magisk-installer",
            "META-INF/com/google/android/aroma-mod-lib.sh",
            "META-INF/com/google/android/aroma-config",
            "META-INF/com/google/android/debloat-scan.sh",
            "META-INF/com/google/android/debloat-gen-pages.sh",
            "META-INF/com/google/android/debloat-summary.sh",
            "META-INF/com/google/android/bin/aroma_installer-arm64",
            "META-INF/com/google/android/bin/aroma_installer-arm32",
            "META-INF/com/google/android/aroma/ttf/GoogleSans-Regular.ttf",
            "META-INF/com/google/android/aroma/themes/amoled/theme.prop",
            "META-INF/com/google/android/aroma/themes/blacknwhite/theme.prop",
            "META-INF/com/google/android/aroma/langs/en.lang",
        }
        missing = required - names
        assert not missing, f"Missing required ZIP entries: {missing}"
        assert "META-INF/com/google/android/update-binary-installer" not in names, \
            "update-binary-installer MUST be omitted for Magisk modules!"

        for info in zf.infolist():
            mode = (info.external_attr >> 16) & 0o777
            p = Path(info.filename)
            if p.name in ("update-binary", "magisk-installer", "aroma_installer-arm64", "aroma_installer-arm32") or p.suffix == ".sh":
                assert mode == 0o755, f"{info.filename} mode={oct(mode)}, expected 0o755"
            if p.suffix in (".sh", ".prop", ".edify") or p.name in ("aroma-config", "update-binary", "magisk-installer", "customize.sh"):
                data = zf.read(info.filename)
                assert b"\r" not in data, f"{info.filename} contains CR bytes!"

    verify_edify_syntax_and_limits((MODULE_DIR / "META-INF/com/google/android/aroma-config").read_text("utf-8"), "aroma-config")
    print("  [PASS] ZIP structure, ANI assets, Unix permissions, LF endings, and aroma-config syntax verified.")


def test_sh_syntax() -> None:
    print("[2/4] Checking POSIX sh syntax...")
    zip_scripts = [
        "customize.sh",
        "META-INF/com/google/android/update-binary",
        "META-INF/com/google/android/magisk-installer",
        "META-INF/com/google/android/aroma-mod-lib.sh",
        "META-INF/com/google/android/debloat-scan.sh",
        "META-INF/com/google/android/debloat-gen-pages.sh",
        "META-INF/com/google/android/debloat-summary.sh",
    ]
    with tempfile.TemporaryDirectory(prefix="adsd_sh_check_") as td:
        tmp = Path(td)
        extracted: list[Path] = []
        with zipfile.ZipFile(ZIP_PATH, "r") as zf:
            for rel in zip_scripts:
                out = tmp / rel
                out.parent.mkdir(parents=True, exist_ok=True)
                out.write_bytes(zf.read(rel))
                extracted.append(out)
        cmds = " && ".join(f'sh -n "{to_sh_path(s)}"' for s in extracted)
        res = run_sh(cmds)
        assert res.returncode == 0, f"POSIX sh -n failed:\n{res.stdout}\n{res.stderr}"
    print(f"  [PASS] All {len(zip_scripts)} shell scripts passed POSIX `sh -n`.")


def test_end_to_end_simulation() -> None:
    print("[3/4] Running full end-to-end simulation on mock Android 16 filesystem...")
    with tempfile.TemporaryDirectory(prefix="aroma_debloat_test_") as td:
        tmp = Path(td)
        mock_root = tmp / "android_root"
        aroma_tmp = tmp / "aroma_tmp"
        modpath = tmp / "modpath"
        aroma_tmp.mkdir()
        modpath.mkdir()

        # Setup /data/adb/magisk & pre-existing debloat state
        (mock_root / "data/adb/magisk").mkdir(parents=True)
        (mock_root / "data/adb/modules/aroma_dynamic_debloater").mkdir(parents=True)
        (mock_root / "data/adb/modules/aroma_dynamic_debloater/debloat.list").write_text(
            "# previous state\n"
            "product|app|OldMaskedBloat|dir|2048|0|1|Launcher-App|com.example.oldbloat\n",
            encoding="utf-8",
            newline="\n",
        )

        # /system_root/system (build.prop + launcher + background + critical apps)
        sys_dir = mock_root / "system_root/system"
        sys_dir.mkdir(parents=True)
        (sys_dir / "build.prop").write_text(
            "ro.product.model=Pixel 9 Pro Test\nro.build.version.release=16\n",
            encoding="utf-8",
            newline="\n",
        )
        make_synthetic_apk(
            sys_dir / "app/Calculator/Calculator.apk",
            ["com.android.calculator2", "android.intent.action.MAIN", "android.intent.category.LAUNCHER"],
            utf16=True,
        )
        make_synthetic_apk(
            sys_dir / "app/CompanionService/CompanionService.apk",
            ["com.oem.companion.bg", "android.intent.action.BOOT_COMPLETED"],
            utf16=True,
        )
        make_synthetic_apk(
            sys_dir / "priv-app/SystemUI/SystemUI.apk",
            # Deliberately includes LAUNCHER (simulating Android 11+ <queries>) + android.uid.system!
            ["com.android.systemui", "android.uid.system", "android.intent.category.LAUNCHER"],
            utf16=True,
        )
        make_synthetic_apk(
            sys_dir / "priv-app/NexusLauncherRelease/NexusLauncherRelease.apk",
            ["com.google.android.apps.nexuslauncher", "android.intent.category.HOME", "android.intent.category.LAUNCHER"],
            utf16=False,  # UTF-8 AXML test!
        )

        # /system_ext/priv-app
        make_synthetic_apk(
            mock_root / "system_ext/priv-app/QuickShareAgent/QuickShareAgent.apk",
            ["com.oem.quickshare.agent", "android.service.quicksettings"],
            utf16=False,
        )

        # /product/app -> 30 apps (forces 2 pages: 25 + 5 + 1 merged OldMaskedBloat = 31 -> 25 + 6!)
        for i in range(1, 22):
            make_synthetic_apk(
                mock_root / f"product/app/DemoLauncherApp{i:02d}/DemoLauncherApp{i:02d}.apk",
                [f"com.bloat.app{i:02d}", "android.intent.action.MAIN", "android.intent.category.LAUNCHER"],
                utf16=(i % 2 == 0),
                pad_kb=10,
            )
        for i in range(1, 10):
            make_synthetic_apk(
                mock_root / f"product/priv-app/TelemetryDaemon{i:02d}/TelemetryDaemon{i:02d}.apk",
                [f"com.oem.telemetry{i:02d}", "android.intent.action.BOOT_COMPLETED"],
                utf16=True,
                pad_kb=8,
            )

        # /vendor/app -> background vendor app + overlay
        make_synthetic_apk(
            mock_root / "vendor/app/VendorDiagAgent/VendorDiagAgent.apk",
            ["com.vendor.diag", "android.permission.INTERNET"],
            utf16=True,
        )
        make_synthetic_apk(
            mock_root / "vendor/app/VendorThemeOverlay/VendorThemeOverlay.apk",
            ["com.vendor.overlay", "targetPackage"],
            utf16=True,
        )

        # /my_product/app -> OEM extra partition (no /system/my_product symlink -> triggers post-fs-data.sh!)
        make_synthetic_apk(
            mock_root / "my_product/app/OemStoreApp/OemStoreApp.apk",
            ["com.oem.store", "android.intent.category.LAUNCHER"],
            utf16=True,
        )

        # Run scanner on mock Android 16 filesystem
        w_root = to_sh_path(mock_root)
        w_tmp = to_sh_path(aroma_tmp)
        w_scan = to_sh_path(MODULE_DIR / "META-INF/com/google/android/debloat-scan.sh")
        w_gen = to_sh_path(MODULE_DIR / "META-INF/com/google/android/debloat-gen-pages.sh")
        w_sum = to_sh_path(MODULE_DIR / "META-INF/com/google/android/debloat-summary.sh")

        cmd_scan = (
            f'DEBLOAT_ROOT_PREFIX="{w_root}" AROMA_TMP="{w_tmp}" AROMA_VOLKEY=0 BOOTMODE=false '
            f'sh "{w_scan}"'
        )
        res = run_sh(cmd_scan)
        assert res.returncode == 0, f"debloat-scan.sh failed:\n{res.stdout}\n{res.stderr}"

        scan_prop = dict(
            line.split("=", 1)
            for line in (aroma_tmp / "scan.prop").read_text("utf-8").splitlines()
            if "=" in line
        )
        print("  scan.prop:", scan_prop)
        assert scan_prop["can_modify"] == "1"
        assert "Pixel 9 Pro Test" in scan_prop["device_info"]
        # Expected total: 4 (system) + 1 (system_ext) + 31 (product incl. merged OldMaskedBloat) + 2 (vendor) + 1 (my_product) = 39
        assert int(scan_prop["total_apps"]) == 39, f"Expected 39 apps, got {scan_prop['total_apps']}"
        assert int(scan_prop["total_launcher"]) == 24, f"Expected 24 launcher apps, got {scan_prop['total_launcher']}"
        assert int(scan_prop["total_bg"]) == 12, f"Expected 12 background apps, got {scan_prop['total_bg']}"
        assert int(scan_prop["total_crit"]) == 3, f"Expected 3 critical apps, got {scan_prop['total_crit']}"
        assert int(scan_prop["part_count"]) == 5, f"Expected 5 partitions, got {scan_prop['part_count']}"
        assert int(scan_prop["total_existing"]) == 1

        # Verify exact classification in apps.db
        apps = {}
        for line in (aroma_tmp / "apps.db").read_text("utf-8").splitlines():
            cols = line.split("|")
            apps[cols[3]] = cols  # key by app name

        assert apps["Calculator"][6] == "0", "Calculator should be risk=0 (Launcher)"
        assert apps["CompanionService"][6] == "1", "CompanionService should be risk=1 (Background Warning)"
        assert apps["SystemUI"][6] == "2", "SystemUI MUST be risk=2 (Critical) despite LAUNCHER in <queries>!"
        assert apps["NexusLauncherRelease"][6] == "2", "Home Launcher MUST be risk=2 (Critical)!"
        assert apps["VendorDiagAgent"][6] == "1", "VendorDiagAgent should be risk=1 (Background)"
        assert apps["VendorThemeOverlay"][6] == "2", "VendorThemeOverlay should be risk=2 (Critical RRO)"
        assert apps["OldMaskedBloat"][8] == "1", "OldMaskedBloat should be merged with existing=1!"
        assert apps["OemStoreApp"][1] == "my_product" and apps["OemStoreApp"][6] == "0"

        # Verify part_select.edify syntax & buffer limits
        verify_edify_syntax_and_limits(
            (aroma_tmp / "part_select.edify").read_text("utf-8"),
            "part_select.edify",
            check_form_limits=True,
        )

        # Simulate Screen 2 user choice: filter=all, all 5 partitions checked
        (aroma_tmp / "part_select.prop").write_text(
            "filter=all\npart_system=1\npart_system_ext=1\npart_product=1\npart_vendor=1\npart_my_product=1\n",
            encoding="utf-8",
            newline="\n",
        )
        res = run_sh(f'AROMA_TMP="{w_tmp}" sh "{w_gen}"')
        assert res.returncode == 0, f"debloat-gen-pages.sh failed:\n{res.stdout}\n{res.stderr}"

        master = (aroma_tmp / "pages_master.edify").read_text("utf-8")
        verify_edify_syntax_and_limits(master, "pages_master.edify")
        page_files = sorted(aroma_tmp.glob("page_*.edify"))
        # 5 partitions: system(1) + system_ext(1) + product(2 pages for 31 apps!) + vendor(1) + my_product(1) = 6 pages!
        assert len(page_files) == 6, f"Expected 6 generated pages, got {len(page_files)}"
        for pf in page_files:
            verify_edify_syntax_and_limits(pf.read_text("utf-8"), pf.name, check_form_limits=True)
        print(f"  [PASS] Generated & verified {len(page_files)} paginated partition .edify files (incl. 2-page /product split).")

        # Simulate user selecting: Calculator (Launcher), CompanionService (Background), SystemUI (Critical), OemStoreApp (OEM)
        # Note: OldMaskedBloat is NOT checked (simulating user unchecking it to restore it!)
        id_calc = apps["Calculator"][0]
        id_comp = apps["CompanionService"][0]
        id_sysui = apps["SystemUI"][0]
        id_old = apps["OldMaskedBloat"][0]
        id_oem = apps["OemStoreApp"][0]
        (aroma_tmp / "p_system_1.prop").write_text(
            f"{id_calc}=1\n{id_comp}=1\n{id_sysui}=1\n",
            encoding="utf-8",
            newline="\n",
        )
        (aroma_tmp / "p_product_1.prop").write_text(f"{id_old}=0\n", encoding="utf-8", newline="\n")
        (aroma_tmp / "p_my_product_1.prop").write_text(f"{id_oem}=1\n", encoding="utf-8", newline="\n")

        res = run_sh(f'AROMA_TMP="{w_tmp}" sh "{w_sum}"')
        assert res.returncode == 0, f"debloat-summary.sh failed:\n{res.stdout}\n{res.stderr}"

        sum_prop = dict(
            line.split("=", 1)
            for line in (aroma_tmp / "summary.prop").read_text("utf-8").splitlines()
            if "=" in line
        )
        print("  summary.prop:", sum_prop)
        assert sum_prop["total_sel"] == "4"
        assert sum_prop["launcher_sel"] == "2"  # Calculator + OemStoreApp
        assert sum_prop["bg_sel"] == "1"        # CompanionService
        assert sum_prop["crit_sel"] == "1"      # SystemUI

        sum_txt = (aroma_tmp / "summary.txt").read_text("utf-8")
        assert "CRITICAL SYSTEM APPS" in sum_txt and "SystemUI" in sum_txt
        assert "BACKGROUND APPS" in sum_txt and "CompanionService" in sum_txt
        assert "OldMaskedBloat" not in sum_txt  # Unchecked -> restored!

        # Step 4: Simulate customize.sh execution (Magisk Systemless Mode)
        print("[4/4] Simulating customize.sh systemless installation...")
        (modpath / "module.prop").write_text((MODULE_DIR / "module.prop").read_text("utf-8"), encoding="utf-8", newline="\n")
        modlib_extracted = aroma_tmp / "META-INF/com/google/android/aroma-mod-lib.sh"
        modlib_extracted.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(ZIP_PATH, "r") as zf:
            modlib_extracted.write_bytes(zf.read("META-INF/com/google/android/aroma-mod-lib.sh"))

        w_mod = to_sh_path(modpath)
        w_zip = to_sh_path(ZIP_PATH)
        w_cust = to_sh_path(MODULE_DIR / "customize.sh")

        sim_driver = f'''
set -e
ui_print() {{ echo "$1"; }}
abort() {{ echo "ABORT: $1"; exit 1; }}
set_perm() {{ chmod "$4" "$1" 2>/dev/null || true; }}
set_perm_recursive() {{ :; }}
export MODPATH="{w_mod}"
export TMPDIR="{w_tmp}"
export ZIPFILE="{w_zip}"
export AROMA_TMP="{w_tmp}"
export AROMA_DONE=1
export BOOTMODE=false
. "{w_cust}"
'''
        res = run_sh(sim_driver)
        assert res.returncode == 0, f"customize.sh simulation failed:\n{res.stdout}\n{res.stderr}"

        # Verify generated Magisk .replace masks & OEM post-fs-data.sh & state persistence!
        assert (modpath / "system/app/Calculator/.replace").is_file()
        assert (modpath / "system/app/CompanionService/.replace").is_file()
        assert (modpath / "system/priv-app/SystemUI/.replace").is_file()
        assert (modpath / "post-fs-data.sh").is_file(), "OEM bind-mount post-fs-data.sh should be generated!"
        assert "/my_product/app/OemStoreApp|dir" in (modpath / "oem_bind_debloat.list").read_text("utf-8")
        assert (modpath / "debloat.list").is_file()
        assert "Calculator" in (modpath / "debloat.list").read_text("utf-8")
        assert "OldMaskedBloat" not in (modpath / "debloat.list").read_text("utf-8")
        assert "Systemlessly masks 4 app(s)" in (modpath / "module.prop").read_text("utf-8")
        print("  [PASS] customize.sh generated exact .replace masks, OEM post-fs-data.sh, debloat.list & updated module.prop!")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-build", action="store_true", help="Skip build_zip.py and validate existing dist ZIP (e.g. from aroma-next-action)")
    args = ap.parse_args()
    test_build_and_zip(skip_build=args.skip_build)
    test_sh_syntax()
    test_end_to_end_simulation()
    print("\nALL TESTS PASSED SUCCESSFULLY!")
