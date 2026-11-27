#!/sbin/sh
# AROMA-Next Dynamic Systemless Debloater — Selection Collector & Risk Summary
# Aggregates all user selections from $AROMA_TMP/p_*.prop against apps.db,
# preserves previously masked apps on unvisited partitions (unless Restore All),
# and writes:
#   selected_apps.db - Final list for customize.sh
#   summary.prop     - Risk counters for safety confirmation dialogs
#   summary.txt      - Human-readable review report for AROMA textbox()

TMP="${AROMA_TMP:-/tmp/aroma}"
APPS_DB="$TMP/apps.db"
PART_PROP="$TMP/part_select.prop"
VISITED_FILE="$TMP/visited_parts.txt"
SEL_DB="$TMP/selected_apps.db"
SUM_PROP="$TMP/summary.prop"
SUM_TXT="$TMP/summary.txt"

read_prop() {
  grep -E "^${2}=" "$1" 2>/dev/null | head -n1 | cut -d'=' -f2- | tr -d '\r'
}

format_mb() {
  local kb="${1:-0}"
  if [ "$kb" -ge 1024 ] 2>/dev/null; then
    local mb_x10=$(( (kb * 10) / 1024 ))
    printf '%d.%d MB' "$((mb_x10 / 10))" "$((mb_x10 % 10))"
  else
    printf '%d KB' "$kb"
  fi
}

FILTER="$(read_prop "$PART_PROP" "filter")"
[ -z "$FILTER" ] && FILTER="all"

: > "$SEL_DB"

# Handle Restore All mode
if [ "$FILTER" = "restore" ]; then
  cat > "$SUM_PROP" <<EOF
total_sel=0
launcher_sel=0
bg_sel=0
crit_sel=0
preserved_sel=0
total_kb=0
total_size_str=0 KB
restore_all=1
EOF
  cat > "$SUM_TXT" <<'EOF'
MODUS: ALLE DEBLOATS ZURUECKSETZEN (RESTORE ALL)
================================================

Alle zuvor durch dieses Modul systemless ausgeblendeten
Apps werden beim naechsten Neustart wiederhergestellt.

Es werden 0 Apps entfernt. Das Modul bleibt leer bzw.
entfernt alle bisherigen .replace / Whiteout-Eintraege.
EOF
  exit 0
fi

# Collect all checked/explicitly set IDs from generated page prop files
ALL_PROPS="$TMP/all_page_props.tmp"
: > "$ALL_PROPS"
for pf in "$TMP"/p_*.prop; do
  [ -f "$pf" ] || continue
  cat "$pf" >> "$ALL_PROPS"
done

total_sel=0
launcher_sel=0
bg_sel=0
crit_sel=0
preserved_sel=0
total_kb=0

LIST_CRIT="$TMP/sum_crit.tmp"
LIST_BG="$TMP/sum_bg.tmp"
LIST_LNCH="$TMP/sum_lnch.tmp"
: > "$LIST_CRIT"
: > "$LIST_BG"
: > "$LIST_LNCH"

if [ -s "$APPS_DB" ]; then
  while IFS='|' read -r aid r_part r_sub r_name r_kind r_kb r_risk r_lnch r_ex r_reason r_pkg; do
    [ -n "$aid" ] || continue

    selected=0
    was_preserved=0

    # Check if this app's ID was explicitly rendered on a visited page
    p_val="$(grep -E "^${aid}=" "$ALL_PROPS" 2>/dev/null | tail -n1 | cut -d'=' -f2- | tr -d '\r')"
    if [ -n "$p_val" ]; then
      [ "$p_val" = "1" ] && selected=1
    else
      # Not shown on any page (partition skipped or filtered out): preserve if already debloated
      if [ "$r_ex" = "1" ]; then
        selected=1
        was_preserved=1
      fi
    fi

    if [ "$selected" = "1" ]; then
      printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
        "$r_part" "$r_sub" "$r_name" "$r_kind" "$r_kb" "$r_risk" "$r_lnch" "$r_reason" "$r_pkg" "$was_preserved" >> "$SEL_DB"

      total_sel=$((total_sel + 1))
      total_kb=$((total_kb + r_kb))
      [ "$was_preserved" = "1" ] && preserved_sel=$((preserved_sel + 1))

      note=""
      [ "$was_preserved" = "1" ] && note=" (beibehalten)"
      sz="$(format_mb "$r_kb")"
      line="  - /${r_part}/${r_sub}/${r_name} (${sz})${note}"

      case "$r_risk" in
        0)
          launcher_sel=$((launcher_sel + 1))
          printf '%s\n' "$line" >> "$LIST_LNCH"
          ;;
        1)
          bg_sel=$((bg_sel + 1))
          printf '%s\n    -> WARNUNG: Hintergrund-App (nicht im Launcher!)\n' "$line" >> "$LIST_BG"
          ;;
        *)
          crit_sel=$((crit_sel + 1))
          printf '%s\n    -> KRITISCH: %s (Bootloop-Risiko!)\n' "$line" "$r_reason" >> "$LIST_CRIT"
          ;;
      esac
    fi
  done < "$APPS_DB"
fi

rm -f "$ALL_PROPS"
size_str="$(format_mb "$total_kb")"

cat > "$SUM_PROP" <<EOF
total_sel=$total_sel
launcher_sel=$launcher_sel
bg_sel=$bg_sel
crit_sel=$crit_sel
preserved_sel=$preserved_sel
total_kb=$total_kb
total_size_str=$size_str
restore_all=0
EOF

# Build scrollable summary report (capped cleanly well under 64 KB)
{
  printf 'DEBLOAT ZUSAMMENFASSUNG (SYSTEMLESS)\n'
  printf '====================================\n'
  printf 'Ausgewaehlte Apps gesamt : %d (%s)\n' "$total_sel" "$size_str"
  printf '  Launcher-Apps          : %d\n' "$launcher_sel"
  printf '  Hintergrund-Apps [!]   : %d\n' "$bg_sel"
  printf '  Kritische Apps   [!!]  : %d\n' "$crit_sel"
  if [ "$preserved_sel" -gt 0 ]; then
    printf '  Aus vorherigem Modul   : %d beibehalten\n' "$preserved_sel"
  fi
  printf '\n'

  if [ "$total_sel" -eq 0 ]; then
    printf 'Keine Apps zum Entfernen ausgewaehlt.\n'
    printf 'Bei Fortfahren wird ein leeres Modul installiert\n'
    printf '(alle System-Apps bleiben aktiv bzw. werden wiederhergestellt).\n'
  else
    if [ "$crit_sel" -gt 0 ]; then
      printf '[!!] KRITISCHE SYSTEM-APPS (%d) - BOOTLOOP-RISIKO!\n' "$crit_sel"
      printf '--------------------------------------------------\n'
      cat "$LIST_CRIT"
      printf '\n'
    fi
    if [ "$bg_sel" -gt 0 ]; then
      printf '[!] HINTERGRUND-APPS (%d) - NICHT IM LAUNCHER!\n' "$bg_sel"
      printf '----------------------------------------------\n'
      cat "$LIST_BG"
      printf '\n'
    fi
    if [ "$launcher_sel" -gt 0 ]; then
      printf '[OK] LAUNCHER-APPS (%d)\n' "$launcher_sel"
      printf '-----------------------\n'
      cat "$LIST_LNCH"
      printf '\n'
    fi
    printf 'HINWEIS: Alle Aenderungen erfolgen 100%% SYSTEMLESS\n'
    printf '(Magisk .replace / KernelSU & APatch Whiteout).\n'
    printf 'Keine Partition wird dauerhaft veraendert.\n'
  fi
} | head -c 32000 > "$SUM_TXT"

rm -f "$LIST_CRIT" "$LIST_BG" "$LIST_LNCH"
exit 0
