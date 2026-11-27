#!/sbin/sh
# AROMA-Next Dynamic Systemless Debloater — Multi-Page Partition UI Generator
# Reads $AROMA_TMP/apps.db + $AROMA_TMP/part_select.prop and emits paginated
# AROMA Edify form() scripts split cleanly by partition & risk category.
#
# Safety guarantees for AROMA-Next RC4 C engine:
#   - Each page file <= ~5 KB (well under 64 KB MAX_FILE_GETPROP_SIZE)
#   - Max 25 apps per page (fast Touch canvas & well under 64/group VolKey cap)
#   - Title <= 59 bytes, Desc <= 122 bytes (never truncates <#RRGGBB>...</#>)
#   - Idempotent via pages.sig so Back navigation preserves exact func_pos

TMP="${AROMA_TMP:-/tmp/aroma}"
APPS_DB="$TMP/apps.db"
PARTS_ORDER="$TMP/parts_order.txt"
PART_PROP="$TMP/part_select.prop"
MASTER_EDIFY="$TMP/pages_master.edify"
VISITED_FILE="$TMP/visited_parts.txt"
SIG_FILE="$TMP/pages.sig"

MAX_PER_PAGE=25

# Check if part_select.prop unchanged (preserve pages & func_pos for Back nav)
NEW_SIG="$(cat "$PART_PROP" 2>/dev/null | tr '\n' ';')"
if [ -f "$SIG_FILE" ] && [ -f "$MASTER_EDIFY" ]; then
  OLD_SIG="$(cat "$SIG_FILE" 2>/dev/null)"
  if [ "$NEW_SIG" = "$OLD_SIG" ]; then
    exit 0
  fi
fi

# Clean old generated page scripts (keep p_*.prop so user selections survive!)
rm -f "$TMP"/page_*.edify "$MASTER_EDIFY" "$VISITED_FILE"
: > "$VISITED_FILE"

read_prop() {
  grep -E "^${2}=" "$1" 2>/dev/null | head -n1 | cut -d'=' -f2- | tr -d '\r'
}

edify_escape() {
  printf '%s' "$1" | tr -d '\r\n' | sed 's/\\/\\\\/g; s/"/\\"/g'
}

trunc_str() {
  # Truncate $1 to at most $2 bytes cleanly
  local s="$1"
  local max="$2"
  local len="${#s}"
  if [ "$len" -gt "$max" ]; then
    local cut_len=$((max - 2))
    printf '%s..' "$(printf '%s' "$s" | cut -c1-"$cut_len")"
  else
    printf '%s' "$s"
  fi
}

format_size() {
  local kb="${1:-0}"
  if [ "$kb" -ge 1024 ] 2>/dev/null; then
    local mb_x10=$(( (kb * 10) / 1024 ))
    local whole=$(( mb_x10 / 10 ))
    local frac=$(( mb_x10 % 10 ))
    printf '%d.%dMB' "$whole" "$frac"
  elif [ "$kb" -gt 0 ] 2>/dev/null; then
    printf '%dKB' "$kb"
  else
    printf '0KB'
  fi
}

FILTER="$(read_prop "$PART_PROP" "filter")"
[ -z "$FILTER" ] && FILTER="all"

# Restore-all mode or empty DB -> skip app selection pages
if [ "$FILTER" = "restore" ] || [ ! -s "$APPS_DB" ] || [ ! -s "$PARTS_ORDER" ]; then
  printf 'setvar("pages_count", "0");\n' > "$MASTER_EDIFY"
  printf '%s' "$NEW_SIG" > "$SIG_FILE"
  exit 0
fi

global_page=0
: > "$MASTER_EDIFY"

while IFS='|' read -r part p_tot p_l p_bg p_c p_ex; do
  [ -n "$part" ] || continue
  part_sel="$(read_prop "$PART_PROP" "part_${part}")"
  [ "$part_sel" = "1" ] || continue

  # Filter apps for this partition
  p_rows="$TMP/gen_${part}.rows"
  if [ "$FILTER" = "launcher" ]; then
    # Keep launcher apps (risk=0) + any previously debloated app so user can restore it
    awk -F'|' -v p="$part" '$2 == p && ($7 == 0 || $9 == 1)' "$APPS_DB" > "$p_rows"
  else
    awk -F'|' -v p="$part" '$2 == p' "$APPS_DB" > "$p_rows"
  fi

  row_cnt="$(wc -l < "$p_rows" 2>/dev/null | tr -d ' ')"
  if [ -z "$row_cnt" ] || [ "$row_cnt" -eq 0 ]; then
    rm -f "$p_rows"
    continue
  fi

  printf '%s\n' "$part" >> "$VISITED_FILE"

  # Partition stats for header description
  cnt_l="$(awk -F'|' '$7 == 0 {c++} END {print c+0}' "$p_rows")"
  cnt_bg="$(awk -F'|' '$7 == 1 {c++} END {print c+0}' "$p_rows")"
  cnt_c="$(awk -F'|' '$7 == 2 {c++} END {print c+0}' "$p_rows")"

  part_pages=$(( (row_cnt + MAX_PER_PAGE - 1) / MAX_PER_PAGE ))
  p_num=1

  while [ "$p_num" -le "$part_pages" ]; do
    global_page=$((global_page + 1))
    start_line=$(( (p_num - 1) * MAX_PER_PAGE + 1 ))
    end_line=$(( p_num * MAX_PER_PAGE ))

    page_file="$(printf 'page_%02d.edify' "$global_page")"
    page_path="$TMP/$page_file"
    prop_file="p_${part}_${p_num}.prop"

    if [ "$part_pages" -gt 1 ]; then
      win_title="/${part} (Seite ${p_num}/${part_pages})"
    else
      win_title="/${part} (${row_cnt} Apps)"
    fi
    win_title="$(trunc_str "$win_title" 58)"

    if [ "$FILTER" = "launcher" ]; then
      win_desc="Partition /${part}: ${cnt_l} Launcher-Apps (Hintergrund-Apps ausgeblendet). Markiere Apps zum systemless Entfernen:"
    else
      win_desc="Partition /${part}: ${cnt_l} Launcher | ${cnt_bg} Hintergrund [!] | ${cnt_c} Kritisch [!!]. [!] = NICHT im Launcher (Vorsicht)!"
    fi
    win_desc="$(trunc_str "$win_desc" 240)"

    slice="$TMP/gen_slice.tmp"
    sed -n "${start_line},${end_line}p" "$p_rows" > "$slice"

    {
      printf 'form(\n'
      printf '  "%s",\n' "$(edify_escape "$win_title")"
      printf '  "%s",\n' "$(edify_escape "$win_desc")"
      printf '  "@apps",\n'
      printf '  "%s"' "$prop_file"

      cur_group="-1"
      while IFS='|' read -r aid r_part r_sub r_name r_kind r_kb r_risk r_lnch r_ex r_reason r_pkg; do
        [ -n "$aid" ] || continue

        # Emit group header whenever risk tier changes on this page
        if [ "$r_risk" != "$cur_group" ]; then
          cur_group="$r_risk"
          case "$r_risk" in
            0)
              printf ',\n  "grp_l", "Launcher-Apps (Im App-Drawer sichtbar)", "", "group"'
              ;;
            1)
              printf ',\n  "grp_b", "WARNUNG: Hintergrund-Apps (NICHT im Launcher!)", "", "group"'
              ;;
            2)
              printf ',\n  "grp_c", "KRITISCH: System-Apps (Bootloop-Risiko!)", "", "group"'
              ;;
          esac
        fi

        sz_str="$(format_size "$r_kb")"
        if [ "$r_ex" = "1" ]; then
          chk_type="check.checked"
          ex_tag=" [AKTIV]"
        else
          chk_type="check"
          ex_tag=""
        fi

        # Build safe title (<= 59 bytes incl. color tags!) and desc (<= 122 bytes)
        case "$r_risk" in
          0)
            short_name="$(trunc_str "$r_name" 48)"
            item_title="${short_name}${ex_tag}"
            if [ -n "$r_pkg" ] && [ "$r_pkg" != "-" ]; then
              raw_desc="[Launcher] ${r_sub} | ${sz_str} | ${r_pkg}"
            else
              raw_desc="[Launcher] ${r_sub}/${r_name} | ${sz_str}"
            fi
            ;;
          1)
            short_name="$(trunc_str "$r_name" 32)"
            item_title="<#D97706>[!]</#> ${short_name}${ex_tag}"
            if [ -n "$r_pkg" ] && [ "$r_pkg" != "-" ]; then
              raw_desc="WARNUNG: Nicht im Launcher! | ${r_sub} (${sz_str}) ${r_pkg}"
            else
              raw_desc="WARNUNG: Hintergrund-App (nicht im Launcher!) | ${r_sub} (${sz_str})"
            fi
            ;;
          *)
            short_name="$(trunc_str "$r_name" 31)"
            item_title="<#DC2626>[!!]</#> ${short_name}${ex_tag}"
            raw_desc="KRITISCH: ${r_reason} (kein Launcher!) | ${r_sub} (${sz_str})"
            ;;
        esac

        item_desc="$(trunc_str "$raw_desc" 120)"

        printf ',\n    "%s", "%s", "%s", "%s"' \
          "$aid" \
          "$(edify_escape "$item_title")" \
          "$(edify_escape "$item_desc")" \
          "$chk_type"
      done < "$slice"

      printf '\n);\n'
    } > "$page_path"

    rm -f "$slice"
    printf 'eval(readtmpfile("%s"));\n' "$page_file" >> "$MASTER_EDIFY"
    p_num=$((p_num + 1))
  done

  rm -f "$p_rows"
done < "$PARTS_ORDER"

if [ "$global_page" -eq 0 ]; then
  printf 'setvar("pages_count", "0");\n' > "$MASTER_EDIFY"
else
  printf 'setvar("pages_count", "%d");\n' "$global_page" >> "$MASTER_EDIFY"
fi

printf '%s' "$NEW_SIG" > "$SIG_FILE"
exit 0
