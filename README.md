# AROMA Dynamic Systemless Debloater (AROMA-Next RC4)

A **dynamic, 100% systemless Android debloater** powered by **[AROMA-Next-Installer V26.11-RC4](https://github.com/Miustone/AROMA-Next-Installer)** for **Magisk**, **KernelSU**, and **APatch** (Android 10–17+, `arm64-v8a` & `armeabi-v7a`).

## Features

- **Dynamic System App Discovery Across All Android Partitions:**
  - Automatically scans `/system`, `/system_ext`, `/product`, `/vendor`, `/odm`, plus common OEM partitions (`/my_product`, `/my_stock`, `/my_heytap`, `/my_bigball`, `/my_preload`, `/my_region`, `/my_carrier`, `/mi_ext`, `/prism`, `/optics`, `/oem`).
  - Automatically mounts dynamic partitions read-only in Custom Recovery and deduplicates symlinks/bind-mounts (`/system/product` vs. `/product`, `/system_root/system` vs. `/system`).
- **Multi-Page App Lists Split by Partition:**
  - Live **Partitions & Filter** screen showing exact app counts per partition.
  - Each selected partition gets its own paginated AROMA screen(s) (up to 25 apps per page for smooth 60–120Hz touch scrolling and full Volume Key compatibility).
- **Warnings for Non-Launcher Background & Critical System Apps:**
  - Classifies every app live via Android `PackageManager` (`BOOTMODE=1`) or direct binary `AndroidManifest.xml` inspection (`BOOTMODE=0` in Custom Recovery):
    - **`[Launcher]`** — User-visible launcher apps (`android.intent.category.LAUNCHER` / `LEANBACK_LAUNCHER`), safer to remove.
    - **`[!] Background App`** (Amber) — **Not in launcher!** Explicitly flagged in item title, subtitle, review summary, and confirmation dialog.
    - **`[!!] Critical System App`** (Red) — Core system UIDs (`android.uid.system`, `phone`, `systemui`, etc.), Home launchers, keyboards (IME), system overlays (RRO), and essential Android services with an explicit bootloop warning.
  - Scrollable **Debloat Review** screen plus mandatory **safety confirmation dialogs** whenever background or critical apps are selected.
- **100% Systemless & Fully Reversible:**
  - **Magisk:** `.replace` directory masks under `$MODPATH/system/...`
  - **KernelSU / APatch:** OverlayFS whiteouts (`mknod c 0 0`) with automatic `.replace` fallback (including Recovery installs).
  - **OEM Partitions:** Safe `post-fs-data.sh` bind-mount helper for extra OEM partitions without `/system/<part>` symlinks.
  - **Persistent State (`debloat.list`):** Re-flash anytime to see previously masked apps pre-checked (`[ACTIVE]`), toggle individual apps back on, or use **Reset All Debloats** to restore everything.
- **Dual-Mode Engine (AROMA-Next RC4):**
  - **Custom Recovery (`BOOTMODE=0` — TWRP / OrangeFox / AERA):** 60–120Hz Touch GUI with Google Sans & Black & White theme.
  - **Magisk / KernelSU / APatch App (`BOOTMODE=1` & `EXIT 77`):** Native C Volume Key Selector driven by the exact same `aroma-config`.

## Usage

1. Copy **`dist/AROMA-Dynamic-Systemless-Debloater.zip`** to your Android device.
2. Flash it in **Custom Recovery** (Touch GUI) or in the **Magisk / KernelSU / APatch app** (Volume Key mode).
3. Pick your filter and partitions, toggle apps on the per-partition pages, review the summary, and apply.
4. Reboot your device.

## Build & Test

```bash
python build_zip.py
python tests/test_debloater.py
```

Outputs `dist/AROMA-Dynamic-Systemless-Debloater.zip` with strict LF line endings and Unix `0755`/`0644` permissions.
