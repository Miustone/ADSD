# Changelog

All notable changes in **ANI-Debloater (Dynamic Systemless Debloater)** are documented below.

---

## [v1.2] — 2026-12-02

Engine upgrade to **[AROMA-Next-Installer (`ANI`) V26.12-RC4](https://github.com/Miustone/AROMA-Next-Installer)**.

### Upgraded & Changed
- **Full Native Touch GUI + Stereo Speaker Audio Inside Magisk / KernelSU / APatch (`BOOTMODE=1`, Android 10–17+):** Flashing `ANI-Debloater.zip` directly inside your Root Manager app now launches the full 60–120Hz AMOLED Modern Material 3 Touch GUI & 5 Live UI Sound Packs over Android's stereo speakers — browse & toggle hundreds of system apps by touch right inside Android (automatic Volume-Key fallback on Android <10 / headless)!
- Includes Full-Screen Landscape Rotation (`0°/90°/180°/270°` keeping the Appearance menu open), accurate local status-bar clock, refined haptics, and exclusive touch capture (`EVIOCGRAB`).

---

## [v1.1-RC5] — 2026-11-27

Engine upgrade to **[AROMA-Next-Installer (`ANI`) V26.11-RC5](https://github.com/Miustone/AROMA-Next-Installer)** & **[AROMA-Next-Filemanager (`ANF`)](https://github.com/Miustone/AROMA-Next-Installer)**.

### Upgraded & Changed
- **Upgraded Embedded Engine (`aroma_installer-arm64` & `aroma_installer-arm32`) to `ANI` V26.11-RC5:**
  - Switched default theme from `blacknwhite` to **`AMOLED Modern`** (`theme("amoled");`) — pure `#000000` OLED black canvas, unified Material 3 rounded cards across every partition list/form/review screen, **Monochrome White** default highlight, **8 Live Accent Colors**, and **17 redesigned Material 3 You icons** (all 7 classic themes remain preserved).
  - **1-Tap Stay-Open Live Appearance Bottom Sheet (`3-Dot → Appearance`):** Preview Themes, Accent Colors, Fonts, and Transitions live in-place without closing or losing scroll position.
  - **Slim Punch-Hole-Safe Top Status Bar:** Displays live clock + active A/B slot + battery level above the title bar.
  - **Lossless PNG Screenshots (`Vol-Down + Power`):** Encodes ~250 KB lossless PNGs via `libpng 1.6.59` instead of 9 MB BMPs.
  - **Upgraded `ANF` Recovery Toolkit:** Adds 1-tap **Bootloop-Saver** (*Disable ALL / Re-Enable ALL Modules*), **ZIP Inspector & Extractor**, **Quick Reboot Menu** (*System / Recovery / Bootloader / Fastbootd*), `/tmp/recovery.log` backup, and Hardware Diagnostics export.
  - **Upgraded `BOOTMODE=1` Volume Key Selector:** Adds step-back navigation (`<- Go Back` + `VOL-` long-press) and `--preset` unattended replay.
  - **Fixed Linux MT Protocol Type-B Touch Scrolling:** Silky-smooth scrolling on modern high-Hz OLED panels (`synaptics_tcm_touch`), mutex-protected touch FIFO queue, automatic CRLF Edify stripping, and expanded `2048`-byte Alert/Confirm/About dialog buffers.

---

## [v1.0-RC4] — 2026-11-27

Initial release built on **[AROMA-Next-Installer V26.11-RC4](https://github.com/Miustone/AROMA-Next-Installer)** (`arm64-v8a` + `armeabi-v7a`).

### 🚀 Highlights
1. **Dynamic Live Android App Scanner (Zero Hardcoded Lists):** Automatically mounts dynamic partitions read-only in Custom Recovery and scans `/system`, `/system_ext`, `/product`, `/vendor`, `/odm`, plus OEM partitions (`/my_product`, `/my_stock`, `/my_heytap`, `/my_bigball`, `/my_preload`, `/my_region`, `/my_carrier`, `/mi_ext`, `/prism`, `/optics`, `/oem`) with automatic symlink deduplication.
2. **Multi-Page Per-Partition AROMA UI (`eval(readtmpfile(...))`):** Dynamic **Partitions & Filter** selector followed by cleanly paginated per-partition app lists (max 25 apps per page) with full **Back** navigation, live theme/font switching, and state persistence across pages.
3. **3-Tier Launcher vs. Background App Classification & Safety Warnings:**
   - Distinguishes user-visible **`[Launcher]`** apps from non-launcher **`[!]` Background Apps** (amber warning) and **`[!!]` Critical System Apps** (red warning: core system UIDs, Home launchers, keyboards/IME, RRO overlays, WebView, GMS core, and essential Android services).
   - Scrollable **Debloat Review** screen + mandatory confirmation dialogs whenever any non-launcher background or critical app is selected.
4. **100% Systemless & Reversible Backend:**
   - Supports **Magisk** (`.replace`), **KernelSU / APatch** (OverlayFS `0:0` whiteouts with `.replace` fallback — including Recovery flashes), and extra **OEM partitions** (automatic `post-fs-data.sh` bind-mount helper).
   - Persists active selections in `debloat.list` so re-flashing displays previously removed apps as `[ACTIVE]` for easy individual restoration or 1-tap **Reset All Debloats**, and updates `module.prop` dynamically with the live masked app count.
5. **Single-Config Dual-Mode Engine (AROMA-Next RC4):** Full **60–120Hz Touch GUI** in Custom Recovery (`BOOTMODE=0`) and automatic native C **Volume Key Selector** inside **Magisk, KernelSU, and APatch** apps (`BOOTMODE=1` & `EXIT 77`) from one `aroma-config`.

### Added
- `module/META-INF/com/google/android/aroma-config`: Complete English multi-step AROMA-Next RC4 workflow with Google Sans default font, Black & White default theme, Fade transitions, live scan summary, dynamic partition pages, review screen, and safety confirmation dialogs.
- `module/META-INF/com/google/android/debloat-scan.sh`: POSIX `sh` / BusyBox `ash` / `mksh` runtime scanner supporting both live Android `PackageManager` (`BOOTMODE=1`) and direct binary `AndroidManifest.xml` UTF-16LE/UTF-8 analysis (`BOOTMODE=0`).
- `module/META-INF/com/google/android/debloat-gen-pages.sh`: Paginated Edify `form()` generator enforcing all AROMA-Next C engine buffer & VolKey limits (`MAX_FILE_GETPROP_SIZE`, `title[64]`, `desc[128]`, `<= 64` items/group).
- `module/META-INF/com/google/android/debloat-summary.sh`: Selection collector, unvisited-partition preservation, and risk summary generator.
- `module/customize.sh`: Systemless installer with live `aroma_progress` reporting, Recovery KernelSU/APatch auto-detection, OEM bind-mount generation, `debloat.list`, `debloated_apps.txt`, and dynamic `module.prop` description updates.
- `build_zip.py` & `tests/test_debloater.py`: Reproducible LF/0755 ZIP packager and 4-stage automated end-to-end test suite.

### Optimized & Verified on Hardware
- **Verified live on Google Pixel 7 Pro (`cheetah`, Android 17, OrangeFox R12.0, Exynos Atomic KMS `1440×3120`):** Scanned 218 real system apps across 4 partitions (`/system`, `/system_ext`, `/product`, `/vendor`) into 11 clean pages with zero errors in `/tmp/recovery.log`.
- **2.4× Faster Recovery Scanning (`57s` → `24s` on 218 APKs):** Replaced per-app `du` and multi-`grep` loops with batch `du -sk`, zero-fork string checks, and single-pass AXML flag extraction.
- **Zero `<queries>` False Positives:** Prevented apps like Google Messages (`PrebuiltBugle`) and Google App (`Velvet`) from being misflagged as Home Launchers or Keyboards in Recovery while keeping real system launchers and keyboards protected.
