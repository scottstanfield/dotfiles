#!/usr/bin/env bash
# colors.sh — a portable colour palette, limited to the canonical 16 ANSI colours.
#
# Because only the 16 ANSI slots are used (never 256-colour or truecolour), the
# terminal theme decides what each name looks like: switch between Solarized
# Dark/Light or Selenized White/Black and every script follows.
#
#   . colors.sh                   # source it; colour is on when stdout is a terminal
#   colors_init always            # or: never | auto  (auto honours NO_COLOR)
#   echo "${red}error${reset}  ${br_green}ok${reset}  ${on_yellow}${bg_1} warn ${reset}"
#   ./colors.sh                   # run it: prints a swatch of every name
#
# Names follow the Selenized colour column. Foreground names are bare (red,
# br_blue); backgrounds are prefixed on_ (on_red, on_br_blue).
#
#   name        ANSI  slot meaning
#   ---------   ----  ------------------------------------------------------
#   bg_0         49   the theme's default background  (bg_0 = "back to default bg")
#   fg_0         39   the theme's default foreground  (fg_0 = "back to default fg")
#   bg_1         30   black         = Selenized bg_1
#   bg_2         90   bright black  = Selenized bg_2
#   dim_0        37   white         = Selenized dim_0
#   fg_1         97   bright white  = Selenized fg_1
#   red green yellow blue magenta cyan              31-36
#   br_red br_green br_yellow br_blue br_magenta br_cyan   91-96
#
# The ANSI-style aliases black, br_black, white, br_white are also defined.
#
# orange and violet are NOT in the 16 ANSI slots. They are aliased to the
# nearest slot so scripts using the full Selenized names still work:
#   orange, br_orange -> br_red        violet, br_violet -> br_magenta
# Change the two alias lines below if you'd rather map them differently.
#
# Attributes: bold boldoff faint italics italicsoff ul uloff inv invoff reset r
#
# When colour is off every variable is the empty string, so scripts need no
# special casing.

# colors_init [auto|always|never]
colors_init() {
  local mode=${1:-auto} on=0
  case $mode in
    always) on=1 ;;
    never)  on=0 ;;
    auto)   [[ -t 1 && -z ${NO_COLOR:-} ]] && on=1 ;;
    *)      echo "colors_init: unknown mode '$mode' (auto|always|never)" >&2; return 2 ;;
  esac
  COLORS_ON=$on

  local esc=$'\033[' pair name code
  # name:foreground-code:background-code
  for pair in \
      bg_0:-:49      fg_0:39:-      \
      bg_1:30:40     bg_2:90:100    dim_0:37:47    fg_1:97:107 \
      red:31:41      green:32:42    yellow:33:43   blue:34:44   magenta:35:45   cyan:36:46 \
      br_red:91:101  br_green:92:102  br_yellow:93:103  br_blue:94:104  br_magenta:95:105  br_cyan:96:106 \
      black:30:40    br_black:90:100  white:37:47   br_white:97:107 \
      orange:91:101  br_orange:91:101  violet:95:105  br_violet:95:105 ; do
    name=${pair%%:*}; pair=${pair#*:}
    local fg=${pair%%:*} bg=${pair#*:}
    if (( on )); then
      if [[ $name == bg_0 ]]; then
        printf -v "$name" '%s' "${esc}49m"          # bg_0 is itself a background reset
      else
        [[ $fg != - ]] && printf -v "$name" '%s' "${esc}${fg}m"
        [[ $bg != - ]] && printf -v "on_$name" '%s' "${esc}${bg}m"
      fi
    else
      [[ $name == bg_0 ]] && printf -v "$name" '%s' ""
      [[ $fg != - ]] && printf -v "$name" '%s' ""
      [[ $bg != - && $name != bg_0 ]] && printf -v "on_$name" '%s' ""
    fi
  done

  # Attributes
  for pair in bold:1 boldoff:22 faint:2 italics:3 italicsoff:23 ul:4 uloff:24 inv:7 invoff:27 reset:0 r:0; do
    name=${pair%%:*}; code=${pair#*:}
    if (( on )); then printf -v "$name" '%s' "${esc}${code}m"; else printf -v "$name" '%s' ""; fi
  done
}

colors_init auto

# ───────────────────────── swatch (when executed) ─────────────────────────
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  case ${1:-} in
    -n) colors_init never ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)  colors_init always ;;
  esac
  printf 'foreground                        background\n'
  for name in bg_1 bg_2 dim_0 fg_1 red green yellow blue magenta cyan \
              br_red br_green br_yellow br_blue br_magenta br_cyan; do
    fgv=${!name}; bgn="on_$name"; bgv=${!bgn}
    printf '%s%-12s%s ████████  %s %-12s %s  %s%s%s\n' \
      "$fgv" "$name" "$reset" "$fgv" "$name" "$reset" "$bgv" "  sample text  " "$reset"
  done
  printf '\n%sfg_0 (default fg)%s  %s%sbg_0 default bg after on_red%s  %sbold%s %sfaint%s %sitalics%s %sul%s %sinv%s\n' \
    "$fg_0" "$reset" "$on_red" "$bg_0" "$reset" "$bold" "$reset" "$faint" "$reset" "$italics" "$reset" "$ul" "$reset" "$inv" "$reset"
fi
