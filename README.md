# AROMA Dynamic Systemless Debloater (AROMA-Next RC4)

Ein **dynamischer Systemless-Debloater** auf Basis von **[AROMA-Next-Installer V26.11-RC4](https://github.com/Miustone/AROMA-Next-Installer)** fuer **Magisk**, **KernelSU** und **APatch** (Android 10–16+, `arm64-v8a` & `armeabi-v7a`).

## Features

- **Dynamische App-Erkennung ueber alle Android-Partitionen:**
  - Erkennt automatisch alle installierten System-Apps auf `/system`, `/system_ext`, `/product`, `/vendor`, `/odm` sowie gaengigen OEM-Partitionen (`/my_product`, `/my_stock`, `/my_heytap`, `/my_bigball`, `/my_preload`, `/my_region`, `/my_carrier`, `/mi_ext`, `/prism`, `/optics`, `/oem`).
  - Dedupliziert automatisch Symlinks/Bind-Mounts (`/system/product` vs. `/product`, `/system_root/system` vs. `/system`).
- **Mehrseitige App-Listen nach Partitionen:**
  - Eigener Auswahl-Bildschirm fuer **Filter & Partitionen** mit Live-App-Zaehlern.
  - Jede gewaehlte Partition erhaelt eigene, fluessig scrollbare Seiten (max. 25 Apps pro Seite fuer 60–120Hz Touch-Performance & volle Volume-Key-Kompatibilitaet).
- **Warnungen fuer Hintergrund- & System-Apps (nicht im Launcher):**
  - Klassifiziert jede App live ueber Android `PackageManager` (`BOOTMODE=1`) bzw. direkte Binary-`AndroidManifest.xml`-Analyse (`BOOTMODE=0` in Custom Recovery):
    - **`[Launcher]`** — Sichtbare Launcher-Apps (`android.intent.category.LAUNCHER` / `LEANBACK_LAUNCHER`), sicherer entfernbar.
    - **`[!] Hintergrund-App`** (Amber) — **Nicht im Launcher!** Ausdrueckliche Warnung in Titel, Beschreibung und vor der Installation.
    - **`[!!] Kritische System-App`** (Rot) — Core-System-UIDs (`android.uid.system`, `phone`, `systemui`, ...), Home-Launcher, Tastaturen (IME), Overlays (RRO) und zentrale Android-Dienste mit ausdruecklicher Bootloop-Warnung.
  - Scrollbare **Debloat-Uebersicht** + zusaetzliche **Sicherheits-Bestaetigung**, sobald Hintergrund- oder kritische Apps markiert wurden.
- **100% Systemless & Reversibel:**
  - **Magisk:** `.replace`-Maskierung unter `$MODPATH/system/...`
  - **KernelSU / APatch:** OverlayFS-Whiteouts (`mknod c 0 0`) mit automatischem `.replace`-Fallback (auch beim Flashen ueber Custom Recovery).
  - **OEM-Zusatzpartitionen:** Sicheres `post-fs-data.sh`-Bind-Mount fuer Partitionen ohne `/system/<part>`-Symlink.
  - **Status-Speicherung (`debloat.list`):** Erneutes Flashen laedt bestehende Debloats vorausgewaehlt — Apps koennen jederzeit bequem wiederhergestellt oder per **Restore All** komplett zurueckgesetzt werden.
- **Dual-Mode (AROMA-Next RC4):**
  - **Custom Recovery (`BOOTMODE=0` — TWRP / OrangeFox / AERA):** 60–120Hz Touch-GUI mit Google Sans & Black & White Theme.
  - **Magisk / KernelSU / APatch App (`BOOTMODE=1` & `EXIT 77`):** Automatischer nativer C Volume-Key-Selector ueber dieselbe `aroma-config`.

## Verwendung

1. Die fertige ZIP **`dist/AROMA-Dynamic-Systemless-Debloater.zip`** auf das Android-Geraet kopieren.
2. In **Custom Recovery** (Touch-GUI) oder in der **Magisk / KernelSU / APatch App** (Volume-Key-Modus) flashen.
3. Filter & Partitionen waehlen, Apps auf den jeweiligen Partitionsseiten an-/abwaehlen, Uebersicht pruefen und anwenden.
4. Geraet neu starten.

## Neu bauen

```bash
python build_zip.py
```

Erzeugt `dist/AROMA-Dynamic-Systemless-Debloater.zip` mit Unix-LF-Zeilenenden und `0755`/`0644`-Berechtigungen.
