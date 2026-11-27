#!/usr/bin/env python3
"""
Packager for AROMA-Dynamic-Systemless-Debloater.zip (based on AROMA-Next-Installer V26.11-RC5).
Ensures strict LF line endings for all shell/Edify/prop scripts and exact Unix 0755/0644 permissions.
"""

from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parent
MODULE_DIR = ROOT / "module"
OUT_ZIP = ROOT / "dist" / "AROMA-Dynamic-Systemless-Debloater.zip"

TEXT_EXTENSIONS = {".sh", ".prop", ".lang", ".edify", ".txt", ".conf"}
TEXT_NAMES = {
    "aroma-config",
    "update-binary",
    "magisk-installer",
    "customize.sh",
    "module.prop",
}
EXEC_NAMES = {
    "update-binary",
    "magisk-installer",
    "aroma_installer-arm64",
    "aroma_installer-arm32",
}


def is_text_file(rel: str) -> bool:
    p = Path(rel)
    return p.suffix.lower() in TEXT_EXTENSIONS or p.name in TEXT_NAMES


def file_mode(rel: str) -> int:
    p = Path(rel)
    if p.name in EXEC_NAMES or p.suffix.lower() == ".sh":
        return 0o755
    return 0o644


def build() -> Path:
    OUT_ZIP.parent.mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in MODULE_DIR.rglob("*") if p.is_file())
    if not files:
        raise SystemExit(f"No files found in {MODULE_DIR}")

    with zipfile.ZipFile(OUT_ZIP, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for f in files:
            rel = f.relative_to(MODULE_DIR).as_posix()
            data = f.read_bytes()
            if is_text_file(rel):
                data = data.replace(b"\r\n", b"\n").replace(b"\r", b"\n")
            zi = zipfile.ZipInfo(rel)
            zi.create_system = 3  # Unix
            zi.external_attr = file_mode(rel) << 16
            zf.writestr(zi, data, compress_type=zipfile.ZIP_DEFLATED)

    print(f"[OK] Built {OUT_ZIP} ({OUT_ZIP.stat().st_size:,} bytes, {len(files)} entries)")
    return OUT_ZIP


if __name__ == "__main__":
    build()
