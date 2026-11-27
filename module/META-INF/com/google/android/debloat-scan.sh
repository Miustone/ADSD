#!/sbin/sh
# AROMA-Next Dynamic Systemless Debloater — Runtime System App Scanner
# POSIX sh / BusyBox ash / Android mksh compatible (zero bashisms)
#
# Scans all Android system partitions (both in Recovery BOOTMODE=0 and
# Booted Android BOOTMODE=1), classifies every app into:
#   risk=0 : Launcher App (has MAIN/LAUNCHER activity, user-visible)
#   risk=1 : Background App (NOT in Launcher — warning!)
#   risk=2 : Critical Core System App / Home / Keyboard / Core UID (strong warning!)
#
# Outputs into $AROMA_TMP:
#   scan.prop         - Summary counters & detected environment
#   apps.db           - Master database of all detected apps
#   part_select.edify - Dynamic AROMA form() for scope & partition selection
#   scan.done         - Idempotency guard for instant Back navigation

TMP="${AROMA_TMP:-/tmp/aroma}"
mkdir -p "$TMP"

# Skip re-scanning when navigating Back or reloading Themes/Fonts
if [ -f "$TMP/scan.done" ] && [ -f "$TMP/apps.db" ] && [ -f "$TMP/part_select.edify" ]; then
  exit 0
fi

# Optional root prefix for local/automated testing (empty on real Android)
ROOT="${DEBLOAT_ROOT_PREFIX:-}"

# ---------------------------------------------------------------------------
# 1. Resolve portable tools (prefer Magisk/KSU/APatch/Recovery BusyBox)
# ---------------------------------------------------------------------------
BB=""
for cand in \
  /data/adb/magisk/busybox \
  /data/adb/ksu/bin/busybox \
  /data/adb/ap/bin/busybox \
  /sbin/busybox \
  /system/bin/busybox; do
  if [ -x "$cand" ]; then
    BB="$cand"
    break
  fi
done

run_unzip_p() {
  if [ -n "$BB" ] && "$BB" unzip -p "$1" "$2" 2>/dev/null; then
    return 0
  fi
  unzip -p "$1" "$2" 2>/dev/null
}

run_tr_nul() {
  if [ -n "$BB" ]; then
    "$BB" tr -d '\000' 2>/dev/null
  else
    tr -d '\000' 2>/dev/null
  fi
}

HAS_TR_NUL=0
if [ "$(printf 'A\000B' | run_tr_nul)" = "AB" ]; then
  HAS_TR_NUL=1
fi

is_volkey=0
if [ "$AROMA_VOLKEY" = "1" ] || [ "$BOOTMODE" = "true" ] || [ "$BOOTMODE" = "1" ]; then
  is_volkey=1
fi

is_booted=0
if [ "$BOOTMODE" = "true" ] || [ "$BOOTMODE" = "1" ]; then
  is_booted=1
elif [ -z "$ROOT" ]; then
  if [ -n "$(pidof zygote zygote64 surfaceflinger 2>/dev/null)" ]; then
    is_booted=1
  fi
fi

# ---------------------------------------------------------------------------
# 2. Mount partitions read-only in Custom Recovery (non-destructive)
# ---------------------------------------------------------------------------
if [ -z "$ROOT" ] && [ "$is_booted" = "0" ]; then
  for mp in \
    /data /system_root /system /system_ext /product /vendor /odm \
    /my_product /my_stock /my_heytap /my_bigball /my_preload \
    /my_region /my_carrier /mi_ext /prism /optics /oem; do
    if [ -d "$mp" ] && ! grep -q " $mp " /proc/mounts 2>/dev/null; then
      if [ "$mp" = "/data" ]; then
        mount "$mp" >/dev/null 2>&1 || true
      else
        mount -o ro "$mp" >/dev/null 2>&1 || mount "$mp" >/dev/null 2>&1 || true
      fi
    fi
  done
fi

# ---------------------------------------------------------------------------
# 3. Probe Root Manager & Device Info
# ---------------------------------------------------------------------------
has_magisk=0
has_ksu=0
has_apatch=0
can_modify=0
data_encrypted=0
env_summary="Preview Only (No Root Manager Found)"

[ -d "${ROOT}/data/adb/magisk" ] || [ -f "${ROOT}/data/adb/magisk.db" ] && has_magisk=1
if [ "$KSU" = "true" ] || [ -d "${ROOT}/data/adb/ksu" ] || [ -f "${ROOT}/data/adb/ksu/modules.img" ] || [ -x "${ROOT}/data/adb/ksud" ]; then
  has_ksu=1
fi
if [ "$APATCH" = "true" ] || [ -d "${ROOT}/data/adb/ap" ] || [ -x "${ROOT}/data/adb/apd" ]; then
  has_apatch=1
fi

if [ "$has_magisk" = "1" ] || [ "$has_ksu" = "1" ] || [ "$has_apatch" = "1" ] || \
   [ -d "${ROOT}/data/adb/modules" ] || { [ -d "${ROOT}/data/adb" ] && [ -w "${ROOT}/data/adb" ]; }; then
  can_modify=1
  if [ "$has_ksu" = "1" ] && [ "$has_magisk" = "0" ]; then
    env_summary="KernelSU (Systemless OverlayFS)"
  elif [ "$has_apatch" = "1" ] && [ "$has_magisk" = "0" ]; then
    env_summary="APatch (Systemless OverlayFS)"
  elif [ "$has_magisk" = "1" ]; then
    env_summary="Magisk (Systemless Magic Mount)"
  else
    env_summary="/data/adb Ready (Systemless)"
  fi
elif [ ! -d "${ROOT}/data/system" ] && [ ! -d "${ROOT}/data/adb" ]; then
  data_encrypted=1
fi

# Resolve System Root
SYS_BASE=""
for cand in \
  "${ROOT}/system_root/system" \
  "${ROOT}/mnt/system/system" \
  "${ROOT}/system/system" \
  "${ROOT}/system"; do
  if [ -d "$cand/app" ] || [ -d "$cand/priv-app" ] || [ -d "$cand/framework" ] || [ -f "$cand/build.prop" ]; then
    SYS_BASE="$cand"
    break
  fi
done

# Detect Device Model & Android Version
DEV_MODEL=""
ANDROID_VER=""
if [ -z "$ROOT" ] && command -v getprop >/dev/null 2>&1; then
  DEV_MODEL="$(getprop ro.product.model 2>/dev/null)"
  [ -z "$DEV_MODEL" ] && DEV_MODEL="$(getprop ro.product.device 2>/dev/null)"
  ANDROID_VER="$(getprop ro.build.version.release 2>/dev/null)"
fi
if [ -z "$DEV_MODEL" ] && [ -n "$SYS_BASE" ] && [ -f "$SYS_BASE/build.prop" ]; then
  DEV_MODEL="$(grep -E '^ro\.product\.(system\.)?model=' "$SYS_BASE/build.prop" 2>/dev/null | head -n1 | cut -d'=' -f2- | tr -d '\r')"
  ANDROID_VER="$(grep -E '^ro\.build\.version\.release=' "$SYS_BASE/build.prop" 2>/dev/null | head -n1 | cut -d'=' -f2- | tr -d '\r')"
fi
[ -z "$DEV_MODEL" ] && DEV_MODEL="Android Device"
[ -n "$ANDROID_VER" ] && DEV_INFO="$DEV_MODEL (Android $ANDROID_VER)" || DEV_INFO="$DEV_MODEL"

# ---------------------------------------------------------------------------
# 4. Load Previously Debloated Apps (for seamless re-flashing / restoring)
# ---------------------------------------------------------------------------
EXISTING_LIST="${ROOT}/data/adb/modules/aroma_dynamic_debloater/debloat.list"
EXISTING_DB="$TMP/existing.db"
: > "$EXISTING_DB"
if [ -f "$EXISTING_LIST" ]; then
  grep -v '^#' "$EXISTING_LIST" | grep '|' > "$EXISTING_DB" 2>/dev/null || true
fi

# ---------------------------------------------------------------------------
# 5. Booted Android PackageManager Fast-Path (100% Exact Launcher Detection)
# ---------------------------------------------------------------------------
PM_LAUNCHERS="$TMP/pm_launchers.txt"
PM_HOMES="$TMP/pm_homes.txt"
PM_IMES="$TMP/pm_imes.txt"
PM_PATHS="$TMP/pm_paths.txt"
: > "$PM_LAUNCHERS"
: > "$PM_HOMES"
: > "$PM_IMES"
: > "$PM_PATHS"
HAS_PM=0

if [ -z "$ROOT" ] && [ "$is_booted" = "1" ]; then
  if command -v cmd >/dev/null 2>&1; then
    {
      cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER 2>/dev/null
      cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LEANBACK_LAUNCHER 2>/dev/null
    } | awk '
      /packageName=/ { sub(/.*packageName=/, ""); sub(/[ \r\t].*/, ""); if ($0 != "") print $0; next }
      /^[a-zA-Z0-9_.]+\/[a-zA-Z0-9_.$]+/ { sub(/\/.*/, ""); print $0 }
    ' | sort -u > "$PM_LAUNCHERS" 2>/dev/null || true

    cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.HOME 2>/dev/null | awk '
      /packageName=/ { sub(/.*packageName=/, ""); sub(/[ \r\t].*/, ""); if ($0 != "") print $0; next }
      /^[a-zA-Z0-9_.]+\/[a-zA-Z0-9_.$]+/ { sub(/\/.*/, ""); print $0 }
    ' | sort -u > "$PM_HOMES" 2>/dev/null || true

    cmd package query-services --brief -a android.view.InputMethod 2>/dev/null | awk '
      /packageName=/ { sub(/.*packageName=/, ""); sub(/[ \r\t].*/, ""); if ($0 != "") print $0; next }
      /^[a-zA-Z0-9_.]+\/[a-zA-Z0-9_.$]+/ { sub(/\/.*/, ""); print $0 }
    ' | sort -u > "$PM_IMES" 2>/dev/null || true
  fi

  if command -v pm >/dev/null 2>&1; then
    pm list packages -f 2>/dev/null
  elif command -v cmd >/dev/null 2>&1; then
    cmd package list packages -f 2>/dev/null
  fi | while IFS= read -r line; do
    case "$line" in
      package:*=*)
        body="${line#package:}"
        pkg="${body##*=}"
        apk="${body%=*}"
        pkg="$(printf '%s' "$pkg" | tr -d '\r')"
        printf '%s|%s\n' "$apk" "$pkg"
        ;;
    esac
  done > "$PM_PATHS" 2>/dev/null || true

  if [ -s "$PM_LAUNCHERS" ] && [ -s "$PM_PATHS" ]; then
    HAS_PM=1
  fi
fi

# ---------------------------------------------------------------------------
# 6. Helper Functions: Critical App Watchlist, Manifest Analyzer, Escaping
# ---------------------------------------------------------------------------
sanitize_field() {
  case "$1" in
    *[\"\|\<\>\\]*)
      printf '%s' "$1" | tr -d '\r\n|"' | sed 's/[\\<>]//g'
      ;;
    *)
      printf '%s' "$1"
      ;;
  esac
}

edify_escape() {
  case "$1" in
    *[\"\\]*)
      printf '%s' "$1" | tr -d '\r\n' | sed 's/\\/\\\\/g; s/"/\\"/g'
      ;;
    *)
      printf '%s' "$1"
      ;;
  esac
}

# Check known critical Android / GMS / OEM core components
# Returns 0 if critical (and sets CRIT_REASON), 1 otherwise
check_critical_name() {
  local lname
  lname="$(printf '%s %s' "$1" "$2" | tr 'A-Z' 'a-z')"
  CRIT_REASON=""
  case "$lname" in
    *systemui*|*keyguard*)
      CRIT_REASON="SystemUI / Lockscreen"; return 0 ;;
    *settingsprovider*|*secsettings*|*com.android.settings*|*settings\ *|*\ settings)
      CRIT_REASON="System Settings"; return 0 ;;
    *packageinstaller*|*permissioncontroller*)
      CRIT_REASON="Package / Permission Manager"; return 0 ;;
    *teleservice*|*telecom*|*telephonyprovider*|*imsservice*|*qtiteleservice*|*carrierconfig*|*cellbroadcast*)
      CRIT_REASON="Telephony / Cellular"; return 0 ;;
    *mediaprovider*|*documentsui*|*externalstorageprovider*|*downloadprovider*|*storagemanager*)
      CRIT_REASON="Storage / Media Service"; return 0 ;;
    *networkstack*|*tethering*|*captiveportallogin*|*vpndialogs*|*pacprocessor*|*proxyhandler*)
      CRIT_REASON="Network Service"; return 0 ;;
    *extservices*|*keychain*|*certinstaller*|*inputdevices*|*fusedlocation*|*locationservices*|*biometric*|*credentialmanager*|*companiondevicemanager*|*managedprovisioning*|*defaultcontainerservice*|*sharedstoragebackup*|*localtransport*|*statementservice*|*wallpapercropper*|shell\ *|*\ com.android.shell)
      CRIT_REASON="Core Android Service"; return 0 ;;
    *contactsprovider*|*calendarprovider*|*blockednumberprovider*|*userdictionaryprovider*|*mmsservice*)
      CRIT_REASON="System Content Provider"; return 0 ;;
    *bluetooth*|*nfcnci*|*secureelement*|*com.android.nfc*|nfc\ *|*\ nfc)
      CRIT_REASON="Radio / Hardware Service"; return 0 ;;
    *gmscore*|*googleservicesframework*|*googleloginservice*|*com.google.android.gms*|*com.google.android.gsf*)
      CRIT_REASON="Google Play Services"; return 0 ;;
    *webview*|*trichromelibrary*)
      CRIT_REASON="System WebView"; return 0 ;;
    *framework-res*|*frameworkres*|*systemconfig*)
      CRIT_REASON="Android Framework"; return 0 ;;
    *overlay*|*autogeneratedrro*|*\.rro*|*rro\ *)
      CRIT_REASON="System Overlay (RRO)"; return 0 ;;
    *nexuslauncher*|*pixellauncher*|*launcher3*|*trebuchet*|*quickstep*|*miuihome*|*oneuihome*|*seclauncher*|*opluslauncher*|*systemlauncher*)
      CRIT_REASON="Home Launcher"; return 0 ;;
    *latinime*|*gboard*|*samsungime*|*florisboard*|*openboard*|*inputmethod*)
      CRIT_REASON="System Keyboard (IME)"; return 0 ;;
    *emergencyinfo*|*setupwizard*|*provision*)
      CRIT_REASON="Emergency / Setup Service"; return 0 ;;
  esac
  return 1
}

# Analyze an APK file -> sets APP_PKG, APP_RISK, APP_LAUNCHER, APP_REASON
analyze_apk() {
  local apk="$1"
  local app_name="$2"
  local canon_apk="$3"

  APP_PKG="-"
  APP_LAUNCHER=0
  APP_RISK=1
  APP_REASON="Background (not in launcher)"

  local is_home=0
  local is_ime=0
  local is_core_uid=0
  local is_overlay=0
  local pm_matched=0

  # Fast-path via PackageManager in Booted Android
  if [ "$HAS_PM" = "1" ]; then
    local found_pkg
    found_pkg="$(awk -F'|' -v p="$canon_apk" '$1 == p { print $2; exit }' "$PM_PATHS")"
    if [ -z "$found_pkg" ]; then
      # Try without leading /system prefix or with /system prefix
      found_pkg="$(awk -F'|' -v p="/system$canon_apk" -v p2="${canon_apk#/system}" '$1 == p || $1 == p2 { print $2; exit }' "$PM_PATHS")"
    fi
    if [ -n "$found_pkg" ]; then
      APP_PKG="$found_pkg"
      pm_matched=1
      grep -qxF "$found_pkg" "$PM_LAUNCHERS" && APP_LAUNCHER=1
      grep -qxF "$found_pkg" "$PM_HOMES" && is_home=1
      grep -qxF "$found_pkg" "$PM_IMES" && is_ime=1
    fi
  fi

  # Manifest AXML analysis (always in Recovery, or if PM didn't know the APK)
  if [ "$pm_matched" = "0" ] && [ -f "$apk" ]; then
    local flags=""
    if [ "$HAS_TR_NUL" = "1" ]; then
      flags="$(run_unzip_p "$apk" AndroidManifest.xml | run_tr_nul | grep -oE 'android\.intent\.category\.(LAUNCHER|LEANBACK_LAUNCHER)|android\.uid\.(system|phone|systemui|bluetooth|nfc|networkstack|shell|se)|targetPackage' 2>/dev/null | sort -u)"
    else
      flags="$(run_unzip_p "$apk" AndroidManifest.xml | grep -oE 'android\.intent\.category\.(LAUNCHER|LEANBACK_LAUNCHER)|android\.uid\.(system|phone|systemui|bluetooth|nfc|networkstack|shell|se)|targetPackage' 2>/dev/null | sort -u)"
    fi

    case "$flags" in
      *android.intent.category.LAUNCHER*|*android.intent.category.LEANBACK_LAUNCHER*)
        APP_LAUNCHER=1 ;;
    esac
    case "$flags" in
      *android.uid.system*|*android.uid.phone*|*android.uid.bluetooth*|*android.uid.nfc*|*android.uid.networkstack*|*android.uid.shell*|*android.uid.se*)
        is_core_uid=1 ;;
    esac
    if [ "$APP_LAUNCHER" = "0" ]; then
      case "$flags" in
        *targetPackage*) is_overlay=1 ;;
      esac
    fi
  fi

  # Classify risk tier (0=Launcher, 1=Background/Not in Launcher, 2=Critical)
  if [ "$is_home" = "1" ]; then
    APP_RISK=2
    APP_REASON="Home Launcher (replacement needed!)"
  elif [ "$is_ime" = "1" ]; then
    APP_RISK=2
    APP_REASON="Keyboard/IME (replacement needed!)"
  elif [ "$is_core_uid" = "1" ]; then
    APP_RISK=2
    APP_REASON="Core System (System UID)"
  elif check_critical_name "$app_name" "$APP_PKG"; then
    APP_RISK=2
    APP_REASON="$CRIT_REASON"
  elif [ "$is_overlay" = "1" ]; then
    APP_RISK=2
    APP_REASON="System Overlay (RRO)"
  elif [ "$APP_LAUNCHER" = "1" ]; then
    APP_RISK=0
    APP_REASON="Launcher App"
  else
    APP_RISK=1
    APP_REASON="Background (not in launcher)"
  fi
}

# ---------------------------------------------------------------------------
# 7. Scan All Partitions & Deduplicate
# ---------------------------------------------------------------------------
RAW_DB="$TMP/apps_raw.db"
SEEN_REALDIRS="$TMP/seen_dirs.txt"
SEEN_APPS="$TMP/seen_apps.txt"
PARTS_ORDER="$TMP/parts_order.txt"
: > "$RAW_DB"
: > "$SEEN_REALDIRS"
: > "$SEEN_APPS"
: > "$PARTS_ORDER"

real_dir() {
  (cd -P "$1" 2>/dev/null && pwd) || echo "$1"
}

resolve_part_dir() {
  local part="$1"
  local cand
  if [ "$part" = "system" ]; then
    [ -n "$SYS_BASE" ] && echo "$SYS_BASE"
    return
  fi
  for cand in \
    "${ROOT}/${part}" \
    "${SYS_BASE}/${part}" \
    "${ROOT}/system_root/${part}" \
    "${ROOT}/mnt/${part}"; do
    if [ -n "$cand" ] && [ -d "$cand" ]; then
      if [ -d "$cand/app" ] || [ -d "$cand/priv-app" ] || [ -d "$cand/del-app" ] || \
         [ -d "$cand/preload" ] || [ -d "$cand/preinstall" ] || [ -d "$cand/data-app" ]; then
        echo "$cand"
        return
      fi
    fi
  done
  # Special fallback for /vendor/odm
  if [ "$part" = "odm" ] && [ -d "${ROOT}/vendor/odm" ]; then
    echo "${ROOT}/vendor/odm"
  fi
}

scan_subdir() {
  local part="$1"
  local base="$2"
  local subdir="$3"
  local dir="$base/$subdir"
  [ -d "$dir" ] || return

  local rdir
  rdir="$(real_dir "$dir")"
  if grep -qxF "$rdir" "$SEEN_REALDIRS" 2>/dev/null; then
    return
  fi
  printf '%s\n' "$rdir" >> "$SEEN_REALDIRS"

  # Batch-compute sizes once for the whole subdir (massive speedup vs per-app du!)
  local du_map="$TMP/du_map.tmp"
  du -sk "$dir"/* 2>/dev/null > "$du_map" || : > "$du_map"

  local entry name apk kind size_kb canon_apk key is_ex
  for entry in "$dir"/*; do
    [ -e "$entry" ] || continue
    name="${entry##*/}"

    # Skip hidden files/dirs or Magisk .replace markers
    case "$name" in
      .*) continue ;;
    esac

    apk=""
    kind=""
    if [ -d "$entry" ]; then
      # Skip already-empty Magisk .replace directories (handled via existing.db merge)
      [ -f "$entry/.replace" ] && continue
      for f in "$entry"/*.apk; do
        if [ -f "$f" ]; then
          apk="$f"
          break
        fi
      done
      [ -n "$apk" ] || continue
      kind="dir"
      canon_apk="/${part}/${subdir}/${name}/${apk##*/}"
    elif [ -f "$entry" ]; then
      case "$name" in
        *.apk)
          apk="$entry"
          kind="file"
          canon_apk="/${part}/${subdir}/${name}"
          ;;
        *) continue ;;
      esac
    else
      continue
    fi

    size_kb="$(awk -v e="$entry" '$2 == e { print $1; exit }' "$du_map" 2>/dev/null)"
    [ -z "$size_kb" ] && size_kb=0

    key="${part}/${subdir}/${name}"
    if grep -qxF "$key" "$SEEN_APPS" 2>/dev/null; then
      continue
    fi
    printf '%s\n' "$key" >> "$SEEN_APPS"

    analyze_apk "$apk" "$name" "$canon_apk"

    is_ex=0
    if grep -q "^${part}|${subdir}|${name}|" "$EXISTING_DB" 2>/dev/null; then
      is_ex=1
    fi

    # Format: part|subdir|name|kind|size_kb|risk|is_launcher|existing|warn_reason|pkg
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
      "$(sanitize_field "$part")" \
      "$(sanitize_field "$subdir")" \
      "$(sanitize_field "$name")" \
      "$kind" \
      "$size_kb" \
      "$APP_RISK" \
      "$APP_LAUNCHER" \
      "$is_ex" \
      "$(sanitize_field "$APP_REASON")" \
      "$(sanitize_field "$APP_PKG")" >> "$RAW_DB"
  done
}

ALL_PARTS="system system_ext product vendor odm my_product my_stock my_heytap my_bigball my_preload my_region my_carrier mi_ext prism optics oem"
for part in $ALL_PARTS; do
  pdir="$(resolve_part_dir "$part")"
  [ -n "$pdir" ] || continue
  case "$part" in
    system|product)
      subdirs="app priv-app preload preinstall" ;;
    system_ext|vendor|odm)
      subdirs="app priv-app" ;;
    *)
      subdirs="app priv-app del-app preload preinstall data-app" ;;
  esac
  for sd in $subdirs; do
    scan_subdir "$part" "$pdir" "$sd"
  done
done

# ---------------------------------------------------------------------------
# 8. Merge Previously Debloated Apps Not Visible on Live Booted FS
# ---------------------------------------------------------------------------
if [ -s "$EXISTING_DB" ]; then
  while IFS='|' read -r e_part e_sub e_name e_kind e_kb e_risk e_lnch e_reason e_pkg; do
    [ -n "$e_part" ] && [ -n "$e_sub" ] && [ -n "$e_name" ] || continue
    key="${e_part}/${e_sub}/${e_name}"
    if ! grep -qxF "$key" "$SEEN_APPS" 2>/dev/null; then
      printf '%s\n' "$key" >> "$SEEN_APPS"
      [ -z "$e_kind" ] && e_kind="dir"
      [ -z "$e_kb" ] && e_kb="0"
      [ -z "$e_risk" ] && e_risk="1"
      [ -z "$e_lnch" ] && e_lnch="0"
      [ -z "$e_reason" ] && e_reason="Previously removed"
      [ -z "$e_pkg" ] && e_pkg="-"
      printf '%s|%s|%s|%s|%s|%s|%s|1|%s|%s\n' \
        "$e_part" "$e_sub" "$e_name" "$e_kind" "$e_kb" "$e_risk" "$e_lnch" "$e_reason" "$e_pkg" >> "$RAW_DB"
    fi
  done < "$EXISTING_DB"
fi

# ---------------------------------------------------------------------------
# 9. Sort Database by Partition -> Risk Tier -> App Name & Assign IDs (a0001..)
# ---------------------------------------------------------------------------
APPS_DB="$TMP/apps.db"
: > "$APPS_DB"

idx=0
total_apps=0
total_launcher=0
total_bg=0
total_crit=0
total_existing=0
part_count=0
part_summary=""

for part in $ALL_PARTS; do
  p_tmp="$TMP/part_sort_${part}.tmp"
  grep "^${part}|" "$RAW_DB" 2>/dev/null | sort -t'|' -k6,6n -k3,3f > "$p_tmp" || true
  if [ ! -s "$p_tmp" ]; then
    rm -f "$p_tmp"
    continue
  fi

  part_count=$((part_count + 1))
  p_tot=0; p_l=0; p_bg=0; p_c=0; p_ex=0

  while IFS='|' read -r r_part r_sub r_name r_kind r_kb r_risk r_lnch r_ex r_reason r_pkg; do
    idx=$((idx + 1))
    aid="$(printf 'a%04d' "$idx")"
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
      "$aid" "$r_part" "$r_sub" "$r_name" "$r_kind" "$r_kb" "$r_risk" "$r_lnch" "$r_ex" "$r_reason" "$r_pkg" >> "$APPS_DB"
    p_tot=$((p_tot + 1))
    [ "$r_risk" = "0" ] && p_l=$((p_l + 1))
    [ "$r_risk" = "1" ] && p_bg=$((p_bg + 1))
    [ "$r_risk" = "2" ] && p_c=$((p_c + 1))
    [ "$r_ex" = "1" ] && p_ex=$((p_ex + 1))
  done < "$p_tmp"
  rm -f "$p_tmp"

  total_apps=$((total_apps + p_tot))
  total_launcher=$((total_launcher + p_l))
  total_bg=$((total_bg + p_bg))
  total_crit=$((total_crit + p_c))
  total_existing=$((total_existing + p_ex))

  printf '%s|%s|%s|%s|%s|%s\n' "$part" "$p_tot" "$p_l" "$p_bg" "$p_c" "$p_ex" >> "$PARTS_ORDER"
  if [ -z "$part_summary" ]; then
    part_summary="/${part} (${p_tot})"
  else
    part_summary="${part_summary}, /${part} (${p_tot})"
  fi
done
rm -f "$RAW_DB" "$SEEN_REALDIRS" "$SEEN_APPS"

# ---------------------------------------------------------------------------
# 10. Generate Dynamic Partition & Filter Selection Page (part_select.edify)
# ---------------------------------------------------------------------------
PART_EDIFY="$TMP/part_select.edify"

if [ "$total_apps" -eq 0 ]; then
  cat > "$PART_EDIFY" <<'EOF'
alert(
  "No System Apps Found",
  "No APKs were detected on any Android partition.\n\nIn Recovery, please ensure /system, /product, /system_ext, and /vendor can be mounted.",
  "@alert"
);
EOF
else
  # Default filter: all apps in Touch GUI; launcher-only in VolKey mode (faster with Vol keys)
  if [ "$is_volkey" = "1" ]; then
    f_all="select"
    f_lnch="select.selected"
  else
    f_all="select.selected"
    f_lnch="select"
  fi
  if [ "$total_existing" -gt 0 ]; then
    f_rest="select"
  else
    f_rest="hide"
  fi

  {
    printf 'form(\n'
    printf '  "Partitions & Filter",\n'
    printf '  "Choose display filter and which partitions to browse (separate pages per partition):",\n'
    printf '  "@customize",\n'
    printf '  "part_select.prop",\n'
    printf '  "filter", "App Filter & Safety Mode", "", "group",\n'
    printf '    "all",      "All Apps (Launcher + Background)", "Includes background & system apps with [!] / [!!] warnings", "%s",\n' "$f_all"
    printf '    "launcher", "Launcher Apps Only (Safer Mode)", "Hides non-launcher background & system apps", "%s",\n' "$f_lnch"
    printf '    "restore",  "Reset All Debloats (%d active)", "Restores all previously masked apps on next boot", "%s",\n' "$total_existing" "$f_rest"
    printf '  "parts", "Detected Android Partitions (%d Apps)", "", "group"' "$total_apps"

    while IFS='|' read -r p_name p_tot p_l p_bg p_c p_ex; do
      p_lbl="Apps"
      [ "$p_tot" -eq 1 ] && p_lbl="App"
      p_title="/${p_name} (${p_tot} ${p_lbl})"
      p_desc="${p_l} Launcher • ${p_bg} Bg [!] • ${p_c} Crit [!!]"
      if [ "$p_ex" -gt 0 ]; then
        p_desc="${p_desc} • ${p_ex} active"
      fi
      # Pre-check all partitions in Touch GUI; in VolKey mode pre-check partitions with launcher or active debloats
      if [ "$is_volkey" = "1" ]; then
        if [ "$p_l" -gt 0 ] || [ "$p_ex" -gt 0 ]; then
          p_chk="check.checked"
        else
          p_chk="check"
        fi
      else
        p_chk="check.checked"
      fi
      printf ',\n    "part_%s", "%s", "%s", "%s"' \
        "$p_name" "$(edify_escape "$p_title")" "$(edify_escape "$p_desc")" "$p_chk"
    done < "$PARTS_ORDER"

    printf '\n);\n'
  } > "$PART_EDIFY"
fi

# ---------------------------------------------------------------------------
# 11. Write scan.prop & mark scan complete
# ---------------------------------------------------------------------------
cat > "$TMP/scan.prop" <<EOF
can_modify=$can_modify
data_encrypted=$data_encrypted
env_summary=$env_summary
device_info=$DEV_INFO
is_volkey=$is_volkey
has_pm=$HAS_PM
total_apps=$total_apps
total_launcher=$total_launcher
total_bg=$total_bg
total_crit=$total_crit
total_existing=$total_existing
part_count=$part_count
part_summary=$part_summary
EOF

touch "$TMP/scan.done"
exit 0
