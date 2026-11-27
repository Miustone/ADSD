# AROMA-Next Dynamic Systemless Debloater — customize.sh
# Applies dynamically selected app removals 100% systemlessly across:
#   - Magisk (Magic Mount .replace directories / empty files)
#   - KernelSU & APatch (OverlayFS 0:0 whiteouts with .replace fallback)
#   - Non-standard OEM partitions (e.g. /my_product, /prism, /mi_ext) via post-fs-data.sh bind-mount
# Works identically in Custom Recovery (BOOTMODE=0) and Root Manager Apps (BOOTMODE=1).

SKIPUNZIP=0

# 1. Load AROMA-Next helper library
MODLIB_PATH=""
for cand in \
  "$MODPATH/META-INF/com/google/android/aroma-mod-lib.sh" \
  "$TMPDIR/META-INF/com/google/android/aroma-mod-lib.sh"; do
  if [ -f "$cand" ]; then
    MODLIB_PATH="$cand"
    break
  fi
done
if [ -z "$MODLIB_PATH" ] && [ -n "$ZIPFILE" ]; then
  unzip -o "$ZIPFILE" "META-INF/com/google/android/aroma-mod-lib.sh" -d "$TMPDIR" >/dev/null 2>&1
  MODLIB_PATH="$TMPDIR/META-INF/com/google/android/aroma-mod-lib.sh"
fi
[ -f "$MODLIB_PATH" ] && . "$MODLIB_PATH"

# 2. In BOOTMODE=1 (Magisk / KernelSU / APatch App), run the SAME aroma-config
#    via AROMA-Next RC4's native Volume Key Selector!
aroma_run_config_if_needed
AROMA_PROP_DIR="${AROMA_TMP:-/tmp/aroma}"

# 3. Auto-detect KernelSU / APatch when flashed from Custom Recovery (BOOTMODE=0)
#    so aroma_mod_delete uses OverlayFS 0:0 whiteouts where appropriate.
if [ "$KSU" != "true" ] && [ "$APATCH" != "true" ]; then
  if [ ! -d /data/adb/magisk ]; then
    if [ -d /data/adb/ksu ] || [ -f /data/adb/ksu/modules.img ] || [ -x /data/adb/ksud ]; then
      KSU=true
      export KSU
    elif [ -d /data/adb/ap ] || [ -x /data/adb/apd ]; then
      APATCH=true
      export APATCH
    fi
  fi
fi

ui_print "********************************************"
ui_print "  AROMA-Next Dynamic Systemless Debloater   "
ui_print "********************************************"

aroma_progress 0.10 "Initialisiere Systemless-Modus..."
aroma_mod_init "systemless" "$MODPATH" 1 || abort "! Systemless-Initialisierung fehlgeschlagen"

# Clean any leftover overlay payload from previous runs
rm -rf "$MODPATH/system" "$MODPATH/empty" "$MODPATH/post-fs-data.sh" \
       "$MODPATH/oem_bind_debloat.list" "$MODPATH/debloat.list" "$MODPATH/debloated_apps.txt" 2>/dev/null || true

SEL_DB="$AROMA_PROP_DIR/selected_apps.db"
SUM_PROP="$AROMA_PROP_DIR/summary.prop"

read_kv() {
  grep -E "^${2}=" "$1" 2>/dev/null | head -n1 | cut -d'=' -f2- | tr -d '\r'
}

RESTORE_ALL="$(read_kv "$SUM_PROP" "restore_all")"
TOTAL_SEL="$(read_kv "$SUM_PROP" "total_sel")"
[ -z "$TOTAL_SEL" ] && TOTAL_SEL=0

STATE_FILE="$MODPATH/debloat.list"
LOG_FILE="$MODPATH/debloated_apps.txt"
OEM_BIND_LIST="$MODPATH/oem_bind_debloat.list"

{
  printf '# AROMA-Next Dynamic Systemless Debloater — State File\n'
  printf '# Format: part|subdir|name|kind|size_kb|risk|is_launcher|warn_reason|pkg\n'
} > "$STATE_FILE"

{
  printf 'AROMA-Next Dynamic Systemless Debloater — Aktive Debloat-Liste\n'
  printf '==============================================================\n'
} > "$LOG_FILE"

# Helper: check if partition is natively magic-mounted under $MODPATH/system/<part>
is_native_systemless_part() {
  case "$1" in
    system|system_ext|product|vendor|odm) return 0 ;;
    *)
      [ -L "/system/$1" ] || [ -L "/system_root/system/$1" ] && return 0
      return 1
      ;;
  esac
}

applied=0
oem_bound=0
warn_applied=0

if [ "$RESTORE_ALL" = "1" ] || [ ! -s "$SEL_DB" ]; then
  aroma_progress 0.70 "Stelle alle Apps wieder her (leeres Modul)..."
  ui_print "- Keine Apps ausgewaehlt (oder Restore All aktiv)."
  ui_print "- Alle System-Apps bleiben nach Neustart aktiv."
  printf 'Keine Apps maskiert (alle System-Apps aktiv).\n' >> "$LOG_FILE"
else
  ui_print "- Maskiere $TOTAL_SEL ausgewaehlte App(s) systemless..."
  aroma_progress 0.20 "Wende Systemless-Debloat an..."

  while IFS='|' read -r r_part r_sub r_name r_kind r_kb r_risk r_lnch r_reason r_pkg r_pres; do
    [ -n "$r_part" ] && [ -n "$r_sub" ] && [ -n "$r_name" ] || continue
    [ -z "$r_kind" ] && r_kind="dir"

    rel_path="${r_part}/${r_sub}/${r_name}"
    if is_native_systemless_part "$r_part"; then
      aroma_mod_delete "$rel_path" "$r_kind"
    else
      # Non-standard OEM partition without /system/<part> symlink: safe post-fs-data bind-mount
      printf '/%s|%s\n' "$rel_path" "$r_kind" >> "$OEM_BIND_LIST"
      oem_bound=$((oem_bound + 1))
      ui_print "  [OEM Bind] Maskiere /$rel_path beim Booten"
    fi

    # Persist metadata so re-flashing remembers & allows easy restore
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
      "$r_part" "$r_sub" "$r_name" "$r_kind" "$r_kb" "$r_risk" "$r_lnch" "$r_reason" "$r_pkg" >> "$STATE_FILE"

    tag="[Launcher]"
    if [ "$r_risk" = "2" ]; then
      tag="[!! KRITISCH]"
      warn_applied=$((warn_applied + 1))
    elif [ "$r_risk" = "1" ]; then
      tag="[! Hintergrund]"
      warn_applied=$((warn_applied + 1))
    fi
    printf '  %s /%s (%s)\n' "$tag" "$rel_path" "$r_reason" >> "$LOG_FILE"

    applied=$((applied + 1))
    if [ "$TOTAL_SEL" -gt 0 ]; then
      pct=$(( 20 + (applied * 65) / TOTAL_SEL ))
      if [ "$pct" -ge 100 ]; then
        frac="0.85"
      else
        frac="$(printf '0.%02d' "$pct")"
      fi
      aroma_progress "$frac" "Debloating ($applied/$TOTAL_SEL): $r_name"
    fi
  done < "$SEL_DB"
fi

# Generate post-fs-data.sh ONLY if non-standard OEM partitions need bind-mounting
if [ "$oem_bound" -gt 0 ] && [ -s "$OEM_BIND_LIST" ]; then
  mkdir -p "$MODPATH/empty"
  : > "$MODPATH/empty_file"
  cat > "$MODPATH/post-fs-data.sh" <<'EOF'
#!/system/bin/sh
# AROMA-Next Dynamic Systemless Debloater — OEM Partition Bind-Mount Helper
MODDIR="${0%/*}"
LIST="$MODDIR/oem_bind_debloat.list"
[ -f "$LIST" ] || exit 0
mkdir -p "$MODDIR/empty"
[ -f "$MODDIR/empty_file" ] || : > "$MODDIR/empty_file"
while IFS='|' read -r target kind; do
  [ -n "$target" ] || continue
  if [ "$kind" = "file" ] && [ -f "$target" ]; then
    mount -o bind "$MODDIR/empty_file" "$target" 2>/dev/null || true
  elif [ -d "$target" ]; then
    mount -o bind "$MODDIR/empty" "$target" 2>/dev/null || true
  fi
done < "$LIST"
exit 0
EOF
  chmod 0755 "$MODPATH/post-fs-data.sh"
fi

# Update module.prop description dynamically so Magisk/KSU/APatch displays active count
if [ -f "$MODPATH/module.prop" ]; then
  if [ "$applied" -eq 0 ]; then
    NEW_DESC="Dynamic Systemless Debloater (0 Apps aktiv - alle System-Apps wiederhergestellt). Erzeugt mit AROMA-Next RC4."
  elif [ "$warn_applied" -gt 0 ]; then
    NEW_DESC="Maskiert $applied App(s) systemless (inkl. $warn_applied Hintergrund/System-App(s)). Erneut flashen zum Aendern/Wiederherstellen."
  else
    NEW_DESC="Maskiert $applied Launcher-App(s) 100% systemless. Erneut flashen zum Aendern oder Wiederherstellen."
  fi
  if grep -q '^description=' "$MODPATH/module.prop"; then
    sed -i "s|^description=.*|description=${NEW_DESC}|" "$MODPATH/module.prop"
  else
    printf 'description=%s\n' "$NEW_DESC" >> "$MODPATH/module.prop"
  fi
fi

aroma_progress 0.92 "Bereinige Hilfsdateien & setze Berechtigungen..."
rm -rf "$MODPATH/META-INF" "$MODPATH/files" 2>/dev/null || true
set_perm_recursive "$MODPATH" 0 0 0755 0644
[ -f "$MODPATH/post-fs-data.sh" ] && set_perm "$MODPATH/post-fs-data.sh" 0 0 0755

ui_print "- Fertig! $applied App(s) systemless maskiert."
ui_print "- Protokoll: $MODPATH/debloated_apps.txt"
aroma_progress 1.00 "Systemless Debloat abgeschlossen!"
