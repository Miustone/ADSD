<div align="center">

# ANI-Debloater — Dynamic Systemless Debloater

**Dynamic, 100% Systemless Android Debloater — Powered by [AROMA-Next-Installer (`ANI`) V26.12-RC4](https://github.com/Miustone/AROMA-Next-Installer) (`arm64-v8a` & `armeabi-v7a`) — Full Material 3 Touch GUI + Stereo Audio in BOTH Custom Recovery & Magisk / KernelSU / APatch!**

[![Build & Release](https://github.com/Miustone/ANI-Debloater/actions/workflows/release.yml/badge.svg)](https://github.com/Miustone/ANI-Debloater/actions/workflows/release.yml)
[![GitHub Release](https://img.shields.io/github/v/release/Miustone/ANI-Debloater?include_prereleases&label=Release&color=0099CC)](https://github.com/Miustone/ANI-Debloater/releases)
[![GitHub Downloads](https://img.shields.io/github/downloads/Miustone/ANI-Debloater/total?label=Downloads&color=00AA55)](https://github.com/Miustone/ANI-Debloater/releases)
[![Engine](https://img.shields.io/badge/Engine-ANI%20V26.12--RC4-0099CC)](https://github.com/Miustone/AROMA-Next-Installer)
[![Architectures](https://img.shields.io/badge/Arch-arm64--v8a%20%7C%20armeabi--v7a-222222)](#downloads--usage)
[![License](https://img.shields.io/badge/License-Apache%202.0-blue)](LICENSE)

[Screenshots](#screenshots) • [Highlights](#highlights) • [Risk & Warning System](#3-tier-app-classification--safety-warnings) • [Downloads & Usage](#downloads--usage) • [Dual-Mode Engine](#dual-mode-engine-bootmode0-vs-bootmode1) • [Technical Architecture](#technical-architecture) • [Building & Testing](#building--testing) • [Changelog](CHANGELOG.md)

</div>

---

> [!IMPORTANT]
> **🚀 FULL TOUCH GUI EVERYWHERE — Bye-bye Volume-Key menus! (`ANI V26.12-RC4`)**
> Flash **ANY** ANI ZIP (Modules, AnyKernel3 Kernels, `ANI-Debloater.zip`, Demo, ANF Filemanager, DFE+RO2RW) directly inside **Magisk, KernelSU & APatch Manager** or **Custom Recovery** — opens the **exact same 60–120Hz Material 3 Touch GUI + Stereo Speaker Audio**, with **1-Tap Recovery Handover** (`openrecoveryscript` + preset replay) for live partition writes! *(Automatic Volume-Key fallback on Android <10 / headless)*

**ANI-Debloater** scans your live Android device at flash time, detects **every system app across all Android & OEM partitions**, separates user-visible **Launcher apps** from **non-launcher background & core system apps** with explicit color-coded warnings, and generates a clean, **100% systemless** overlay module for **Magisk**, **KernelSU**, and **APatch** — without hardcoded app lists and without ever writing to read-only `EROFS` / `dm-verity` partitions.

Powered by **[AROMA-Next-Installer (`ANI`) V26.12-RC4](https://github.com/Miustone/AROMA-Next-Installer)**, a single flashable ZIP delivers the **full 60–120Hz AMOLED Modern Material 3 You Touch GUI + Stereo Speaker Audio** in **BOTH** Custom Recovery (**TWRP**, **OrangeFox**, **AERA Recovery**, **PitchBlack**) **AND directly inside the Magisk, KernelSU, and APatch Manager apps (`BOOTMODE=1`, Android 10–17+!)** — bye-bye mandatory Volume-Key menus (with automatic Volume Key fallback on Android <10 / headless), plus the integrated **AROMA-Next-Filemanager (`ANF`)** with 1-tap **Bootloop-Saver**.

---

## Screenshots

<p align="center">
  <em>Captured on Google Pixel 7 Pro (Android 17) • OrangeFox R12.0 • AMOLED Modern (Monochrome White Default) + Google Sans — Lossless PNGs — Click any screenshot for full QHD+ resolution</em>
</p>

<div align="center">
  <table>
    <tr>
      <td align="center">
        <a href="screenshots/01-welcome-scan.png">
          <img src="screenshots/thumbs/01-welcome-scan.png" width="185" alt="Welcome & Live Scan Overview">
        </a><br>
        <sub><b>1. Welcome &amp; Live Scan</b></sub>
      </td>
      <td align="center">
        <a href="screenshots/02-partitions-filter.png">
          <img src="screenshots/thumbs/02-partitions-filter.png" width="185" alt="Partitions & Safety Filter">
        </a><br>
        <sub><b>2. Partitions &amp; Filter</b></sub>
      </td>
      <td align="center">
        <a href="screenshots/03-system-apps.png">
          <img src="screenshots/thumbs/03-system-apps.png" width="185" alt="/system Page 1/3">
        </a><br>
        <sub><b>3. /system (Launcher &amp; [!])</b></sub>
      </td>
      <td align="center">
        <a href="screenshots/04-system-ext-apps.png">
          <img src="screenshots/thumbs/04-system-ext-apps.png" width="185" alt="/system Page 2/3 Warnings">
        </a><br>
        <sub><b>4. /system ([!] &amp; [!!] Risk)</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center">
        <a href="screenshots/05-product-apps-p1.png">
          <img src="screenshots/thumbs/05-product-apps-p1.png" width="185" alt="/product Page 1/5">
        </a><br>
        <sub><b>5. /product (Launcher Apps)</b></sub>
      </td>
      <td align="center">
        <a href="screenshots/06-product-apps-p2.png">
          <img src="screenshots/thumbs/06-product-apps-p2.png" width="185" alt="/product Background Warnings">
        </a><br>
        <sub><b>6. /product ([!] Warnings)</b></sub>
      </td>
      <td align="center">
        <a href="screenshots/07-debloat-review.png">
          <img src="screenshots/thumbs/07-debloat-review.png" width="185" alt="Debloat Review Summary">
        </a><br>
        <sub><b>7. Debloat Review</b></sub>
      </td>
      <td align="center">
        <a href="screenshots/08-ready-to-install.png">
          <img src="screenshots/thumbs/08-ready-to-install.png" width="185" alt="Ready to Install">
        </a><br>
        <sub><b>8. Ready to Install</b></sub>
      </td>
    </tr>
  </table>
</div>

---

## Highlights

- **Zero Hardcoded Lists — 100% Live Device Discovery:** Automatically mounts dynamic Android partitions read-only in Custom Recovery and discovers every installed APK across `/system`, `/system_ext`, `/product`, `/vendor`, `/odm`, plus OEM partitions (`/my_product`, `/my_stock`, `/my_heytap`, `/my_bigball`, `/my_preload`, `/my_region`, `/my_carrier`, `/mi_ext`, `/prism`, `/optics`, `/oem`) with automatic symlink deduplication.
- **Multi-Page App Lists Split by Partition:** Choose your filter mode and which partitions to browse on the dynamic **Partitions & Filter** screen. Every selected partition opens on its own smoothly paginated AROMA screens (up to **25 apps per page** for silky 60–120Hz scrolling and full Volume Key compatibility).
- **Smart Launcher vs. Background App Detection & Warnings:** Analyzes every app via Android's `PackageManager` (`BOOTMODE=1`) or direct binary `AndroidManifest.xml` (UTF-16LE & UTF-8) inspection (`BOOTMODE=0` in Recovery) to clearly warn against removing non-launcher background and core system apps.
- **Safety Review & Confirmation Gates:** Displays a scrollable **Debloat Review** summary before applying and triggers an explicit **confirmation dialog** whenever any non-launcher `[!]` background app or `[!!]` critical system app is checked (with 1-tap jump back to edit your selection).
- **100% Systemless & Effortlessly Reversible:**
  - **Magisk:** Standard `.replace` directory masks under `$MODPATH/system/...`
  - **KernelSU & APatch:** OverlayFS `0:0` whiteouts (`mknod c 0 0`) with automatic `.replace` fallback — even when flashed from Custom Recovery.
  - **Non-Standard OEM Partitions:** Automatically generates a lightweight `post-fs-data.sh` bind-mount helper for partitions without a `/system/<part>` symlink.
- **Persistent State (`debloat.list`) & 1-Tap Restore:** Re-flashing the ZIP automatically loads your active debloat list with `[ACTIVE]` badges pre-checked so you can restore individual apps, add more apps, or pick **Reset All Debloats** to restore everything cleanly.
- **Powered by `ANI` V26.12-RC4 & `ANF`:** Ships with **Native Android `BOOTMODE=1` Touch GUI + Stereo Speaker Audio (`AudioTrack`)**, **AMOLED Modern** Material 3 You default theme (**8 Live Accent Colors**, **7 SIL OFL Fonts**, **5 Live UI Sound Packs**, **Full-Screen Landscape Rotation**), punch-hole-safe **Top Status Bar** (local clock + active A/B slot + battery), ~250 KB **lossless PNG screenshots** (`Vol-Down + Power`), integrated **AROMA-Next-Filemanager (`ANF`)** with 1-tap **Bootloop-Saver (Disable ALL Modules)** & Quick Reboot, and automatic Volume Key fallback on Android <10 / headless.

---

## 3-Tier App Classification & Safety Warnings

Every detected APK on every partition is automatically grouped and labeled into one of three risk tiers:

| Tier | Badge | Detection Logic | Guidance |
| :--- | :--- | :--- | :--- |
| **Launcher Apps** | `[Launcher]` | Declares `android.intent.category.LAUNCHER` or `LEANBACK_LAUNCHER` and is not a core system dependency. | Generally safer to remove (user-visible apps in the app drawer). |
| **Background Apps** | **`[!]`** *(Amber)* | **Not in the launcher** — background services, agents, providers, and companion apps without a launcher icon. | **Caution:** Often relied upon by Android or other apps. Triggers an amber confirmation dialog before applying. |
| **Critical System Apps** | **`[!!]`** *(Red)* | Core system UIDs (`android.uid.system`, `phone`, `systemui`, `bluetooth`, `nfc`, `networkstack`, `shell`, `se`), Home launchers, keyboards (IME), RRO overlays, WebView, GMS core, and essential system services. | **Bootloop / Crash Risk:** Triggers a red critical confirmation dialog before applying. |

> **Zero Permanent Risk:** Even if you remove a background or critical app and experience crashes or a bootloop, no partition is ever modified. Simply disable or remove **`ANI-Debloater (Dynamic Systemless Debloater)`** in Magisk / KernelSU / APatch — or open **3-Dot Menu → `Filemanager` (`ANF`) → `Modules`** (or **`Tools` → `Bootloop-Saver: Disable ALL Modules`**) directly inside Recovery!

---

## Downloads & Usage

**GitHub Releases:** [Releases](https://github.com/Miustone/ANI-Debloater/releases)

1. Download **`ANI-Debloater.zip`** and copy it to your device.
2. Flash it directly inside **Magisk / KernelSU / APatch Manager** OR in **Custom Recovery** (TWRP / OrangeFox / AERA) — the **exact same 60–120Hz Material 3 Touch GUI + Stereo Speaker Audio** opens in both! *(Automatic Volume-Key fallback on Android <10 / headless.)*
3. Wait a few seconds while AROMA scans your device's partitions and classifies all installed apps.
4. Pick your **App Filter** (*All Apps with warnings*, *Launcher Apps Only*, or *Reset All Debloats*) and check which **Partitions** to browse.
5. Select the apps you want to mask on each partition's pages, inspect the **Debloat Review**, confirm any warnings, and tap **Apply Now**.
6. Reboot your device. Flash the same ZIP again anytime to edit or restore apps!

### Verified Devices & Recoveries

| Device | Android | Recovery / Root | Scan Result | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Google Pixel 7 Pro** (`cheetah`) | Android 17 | OrangeFox R12.0 (`exynos-drm` Atomic KMS) + Magisk | 218 apps across 4 partitions (`/system`, `/system_ext`, `/product`, `/vendor`) → 11 pages | Verified |

> Tested on another device, OEM ROM, or recovery? Feedback and `/tmp/recovery.log` reports are always welcome via GitHub Issues!

---

## Dual-Mode Engine (`BOOTMODE=0` vs. `BOOTMODE=1`)

| Environment | UI Mode | App Classification Source | Default Filter |
| :--- | :--- | :--- | :--- |
| **Custom Recovery (`BOOTMODE=0`)** | 60–120Hz Touch GUI (`aroma_installer-arm64/32`) | Direct binary `AndroidManifest.xml` (UTF-16LE / UTF-8) scan + critical system watchlist | All Apps (Launcher + Background with warnings) |
| **Magisk / KernelSU / APatch App (`BOOTMODE=1`, Android 10–17+)** | **Full 60–120Hz Touch GUI + Stereo Audio (`--android-gui --config-only`)** *(automatic `--volkey` fallback on Android <10 / headless)* | Live Android `PackageManager` (`cmd package` / `pm`) + AXML fallback for Play-updated apps | All Apps / Launcher Apps |
| **Locked Recovery Display (`EXIT 77`)** | Automatic fallback to `--volkey` | Direct binary `AndroidManifest.xml` scan | Same single `aroma-config` |

---

## Technical Architecture

<details>
<summary><b>How Dynamic Multi-Page Edify Generation & Systemless Masking Work (Click to expand)</b></summary>

1. **Runtime Partition & APK Scanner (`debloat-scan.sh`):**
   - Mounts unmounted dynamic partitions read-only in Recovery and deduplicates symlinks via `cd -P && pwd` and canonical `partition/subdir/name` keys.
   - Uses batch `du -sk` per app directory and single-pass `busybox unzip -p ... AndroidManifest.xml | tr -d '\000'` extraction to classify 200+ APKs quickly without bashisms (100% POSIX `sh` / BusyBox `ash` / Android `mksh` compatible).
   - Writes `$AROMA_TMP/apps.db` (`a0001..aNNNN`), `$AROMA_TMP/scan.prop`, and dynamically emits `$AROMA_TMP/part_select.edify`.
   - Guarded by `$AROMA_TMP/scan.done` so navigating **Back** or switching **Themes / Fonts** live never triggers a re-scan.

2. **Dynamic Paginated Page Generator (`debloat-gen-pages.sh`):**
   - Splits each selected partition into pages of at most **25 apps** (`page_01.edify`, `page_02.edify`, ...) referenced by `pages_master.edify` via AROMA-Next RC4's `eval(readtmpfile(...))`.
   - Respects every AROMA-Next C engine buffer limit (`MAX_FILE_GETPROP_SIZE = 65536`, `title[64]`, `desc[128]`, `iid[32]`, and `avk_form` 64-item group cap) so color markup tags never truncate and back-navigation preserves exact `func_pos` & per-page `p_<part>_<page>.prop` state.

3. **Risk Aggregator & Systemless Installer (`debloat-summary.sh` & `customize.sh`):**
   - Aggregates all `p_*.prop` files against `apps.db`, preserves previously debloated entries on skipped partitions (unless *Reset All Debloats* is chosen), and generates `$AROMA_TMP/selected_apps.db`, `summary.prop`, and `summary.txt`.
   - Applies standard partition removals through `aroma-mod-lib.sh` (`aroma_mod_delete`) with Recovery KernelSU/APatch auto-detection, generates `post-fs-data.sh` bind-mounts for extra OEM partitions, writes `debloat.list` + `debloated_apps.txt`, and dynamically updates `module.prop` with the active masked app count.

</details>

---

## Zero-Bloat CI Magic (`aroma-next-action`) & Local Building

Notice that `module/` in this repository contains **only 6 pure source files** (`module.prop`, `customize.sh`, `aroma-config`, and the 3 `debloat-*.sh` scripts) — **zero ~6 MB `ANI` binaries, zero fonts, and zero theme PNGs are committed to Git!**

```text
  ANI-Debloater/module/ (6 pure source files!)           Miustone/AROMA-Next-Installer (Release)
  ├─ module.prop & customize.sh                 ├─ arm64-v8a & armeabi-v7a ANI+ANF binaries
  ├─ META-INF/.../aroma-config                  ├─ AMOLED Modern + 7 Classic Themes
  └─ META-INF/.../debloat-{scan,gen,summary}.sh ├─ 17 Material 3 Icons + 7 SIL OFL Fonts
                         │                      └─ Magisk/KSU/APatch dispatcher & mod-lib
                         └──────────┬───────────┘
                                    ▼
                  [ Miustone/aroma-next-action@v1 (template: magisk) ]
                   + 4-Stage Automated Test Suite (tests/test_debloater.py)
                                    │
                                    ▼
         dist/ANI-Debloater.zip  (292 entries, ready to flash!)
```

- **277 Vendored Files Eliminated:** Every push & release runs **[`Miustone/aroma-next-action@v1`](https://github.com/Miustone/aroma-next-action)** in [`.github/workflows/release.yml`](.github/workflows/release.yml), dynamically merging the latest `ANI` + `ANF` release with our 6 ANI-Debloater files, normalizing LF line endings & Unix `0755/0644` permissions, and verifying the resulting ZIP end-to-end.
- **Automatic Engine Upgrades:** Whenever `AROMA-Next-Installer` ships new DRM/KMS display fixes, Material 3 UI improvements, or `ANF` tools, ANI-Debloater picks them up automatically on the next build — zero manual binary copying!

```bash
# Build dist/ANI-Debloater.zip locally
# (auto-fetches & caches ANI Magisk Template into .aroma-cache/, or pass --aroma-zip <path> offline)
python build_zip.py

# Run full automated verification suite (ZIP audit, POSIX sh -n, 39-APK mock Android 16 scan,
# Edify parser & C buffer limit checks, and customize.sh systemless simulation)
python tests/test_debloater.py
```

---

## License & Credits

Licensed under the **Apache License 2.0** (see [LICENSE](LICENSE)). See [CHANGELOG.md](CHANGELOG.md) for the full release history.

- **2026** Miustone — **ANI-Debloater (Dynamic Systemless Debloater)** & **[AROMA-Next-Installer](https://github.com/Miustone/AROMA-Next-Installer)** (XDA & GitHub: [Miustone](https://github.com/Miustone))
- **2013** Ahmad Amarullah (`amarullz`) — Original AROMA Installer ([amarullz/AROMA-Installer](https://github.com/amarullz/AROMA-Installer))
