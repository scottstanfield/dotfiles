#!/usr/bin/env bash
# gauge.sh — text gauges. Two roles in one file (works on macOS bash 3.2):
#
#   1. a library:  source gauge.sh  ->  gauge_* functions, used by sysinfo.sh
#   2. a CLI for trying styles on your disk, or on a made-up percentage
#
#   gauge.sh                    disk gauge, /System/Volumes/Data (or / on Linux)
#   gauge.sh -p 73              pretend 73% is used (to see colours / styles)
#   gauge.sh -d                 demo: every style at several fill levels
#   gauge.sh -w 20 -s eighths   wider, sub-character precision
#
# Design rules (see the discussion of Wickens / Cleveland-McGill / ISA-101):
#   - the bar always means "how much is used"; fuller = worse, on every gauge
#   - normal values are uncoloured; colour only when something needs attention
#   - always print the number next to the bar (never rely on colour alone)

GAUGE_STYLES="block shade ascii eq dot line pipe eighths"
GAUGE_WARN=${GAUGE_WARN:-75}      # used% at/above which the bar turns yellow
GAUGE_CRIT=${GAUGE_CRIT:-90}      # used% at/above which the bar turns red

# Colours come from the shared palette (colors.sh). Callers choose on/off with
# colors_init; the CLI below does it from -n / the terminal.
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/colors.sh"

# ───────────────────────────── library ─────────────────────────────

gauge_repeat() { local i out=""; for ((i = 0; i < $2; i++)); do out+=$1; done; printf '%s' "$out"; }

# gauge_chars STYLE -> sets gauge_fill / gauge_empty
gauge_chars() {
  case $1 in
    block)   gauge_fill="█"; gauge_empty="░" ;;
    shade)   gauge_fill="▓"; gauge_empty="░" ;;
    ascii)   gauge_fill="#"; gauge_empty="-" ;;
    eq)      gauge_fill="="; gauge_empty=" " ;;
    dot)     gauge_fill="●"; gauge_empty="○" ;;
    line)    gauge_fill="━"; gauge_empty="─" ;;
    pipe)    gauge_fill="|"; gauge_empty="." ;;
    eighths) gauge_fill="█"; gauge_empty=" " ;;
    *) echo "gauge: unknown style '$1' (styles: $GAUGE_STYLES)" >&2; return 1 ;;
  esac
}

# gauge_bar STYLE WIDTH FILL_PCT  -> the bar body, no colour, no brackets
gauge_bar() {
  local st=$1 w=$2 p=$3
  (( p < 0 )) && p=0; (( p > 100 )) && p=100
  gauge_chars "$st" || return 1
  if [[ $st == eighths ]]; then
    local parts=(" " ▏ ▎ ▍ ▌ ▋ ▊ ▉ █)
    local units=$(( w * 8 * p / 100 ))
    local full=$(( units / 8 )) rem=$(( units % 8 )) used
    local body; body=$(gauge_repeat "█" "$full"); used=$full
    if (( rem > 0 && full < w )); then body+=${parts[rem]}; used=$((full + 1)); fi
    printf '%s%s' "$body" "$(gauge_repeat " " $((w - used)))"
  else
    local n=$(( (w * p + 50) / 100 ))         # round to nearest cell
    (( p > 0 && n == 0 )) && n=1              # never show a non-zero value as empty
    printf '%s%s' "$(gauge_repeat "$gauge_fill" "$n")" "$(gauge_repeat "$gauge_empty" $((w - n)))"
  fi
}

# gauge_sgr USED_PCT -> colour start sequence for that level ("" when normal or colour off)
gauge_sgr() {
  local u=$1
  if   (( u >= GAUGE_CRIT )); then printf '%s%s' "$bold" "$red"
  elif (( u >= GAUGE_WARN )); then printf '%s' "$yellow"
  fi
}
gauge_rst() { printf '%s' "$reset"; }

# gauge_line STYLE WIDTH USED_PCT [fill-mode: used|free] -> "[bar]" coloured by USED_PCT
gauge_line() {
  local st=$1 w=$2 used=$3 mode=${4:-used} fill b
  fill=$used; [[ $mode == free ]] && fill=$(( 100 - used ))
  b=$(gauge_bar "$st" "$w" "$fill") || return 1
  printf '[%s%s%s]' "$(gauge_sgr "$used")" "$b" "$(gauge_rst)"
}

# gauge_spark FRACTION_PERCENT -> one of ▁▂▃▄▅▆▇█ (0..100), coloured when >= warn/crit
gauge_spark() {
  local p=$1 glyphs=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)
  (( p < 0 )) && p=0; (( p > 100 )) && p=100
  local i=$(( p * 7 / 100 ))
  printf '%s%s%s' "$(gauge_sgr "$p")" "${glyphs[i]}" "$(gauge_rst)"
}

# ───────────────────────────── CLI ─────────────────────────────
# Only runs when executed, not when sourced.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then

usage() {
  cat <<'EOF'
usage: gauge.sh [options]

  -w N             width of the bar, 10-20 (default 15)
  -s STYLE         block shade ascii eq dot line pipe eighths  (default block)
  -p PCT           pretend PCT% of the disk is USED (0-100), for testing
  -v PATH          volume to measure (default /System/Volumes/Data, else /)
  -B               no brackets around the bar
  -T               no trailing text (just the bar)
  -W N / -C N      warn (yellow) / critical (red) thresholds, % used (75 / 90)
  -n               no colour (default: colour only on a terminal)
  -c               force colour
  -d               demo: all styles x several percentages
  -l               list styles
  -h               this help
  -i, --inverted   gas-tank view: bar shows FREE space and shrinks as the disk fills
      --normal     bar shows USED space and grows as the disk fills (default)

Colour: normal below the warn level, yellow from warn, bold red from critical.
EOF
}

width=15 style=block pct="" vol="" mode=used brackets=1 text=1 demo=0 color=auto

args=()
for a in "$@"; do
  case $a in
    --inverted) args+=(-i) ;;
    --normal)   args+=(-N) ;;
    *)          args+=("$a") ;;
  esac
done
set -- ${args[@]+"${args[@]}"}

while getopts "w:s:p:v:W:C:BTncdlhiN" o; do
  case $o in
    w) width=$OPTARG ;;  s) style=$OPTARG ;;  p) pct=$OPTARG ;;  v) vol=$OPTARG ;;
    W) GAUGE_WARN=$OPTARG ;;  C) GAUGE_CRIT=$OPTARG ;;
    B) brackets=0 ;;  T) text=0 ;;  n) color=never ;;  c) color=always ;;  d) demo=1 ;;
    i) mode=free ;;   N) mode=used ;;
    l) echo "$GAUGE_STYLES"; exit 0 ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
colors_init "$color"
(( width < 10 )) && width=10
(( width > 20 )) && width=20

show() {   # STYLE USED_PCT FREE_TEXT
  local line; line=$(gauge_line "$1" "$width" "$2" "$mode") || exit 2
  (( brackets )) || { line=${line#\[}; line=${line%\]}; }
  if (( text )); then printf '%s %s%%%s\n' "$line" "$2" "${3:+ · $3}"; else printf '%s\n' "$line"; fi
}

if (( demo )); then
  for st in $GAUGE_STYLES; do
    printf '%s\n' "$st"
    for p in 0 4 10 25 37 50 60 75 82 90 96 100; do
      printf '  '; show "$st" "$p" ""
    done
  done
  exit 0
fi

free_text=""
if [[ -z $pct ]]; then
  if [[ -z $vol ]]; then [[ -d /System/Volumes/Data ]] && vol=/System/Volumes/Data || vol=/; fi
  read -r pct free_text < <(df -k "$vol" | awk 'NR==2 {printf "%d %.0fG free", ($2 - $4) * 100 / $2 + 0.5, $4 * 1024 / 1e9}')
fi
show "$style" "$pct" "$free_text"

fi
