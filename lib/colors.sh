#!/usr/bin/env bash
# colors.sh — source this file to get terminal color helpers.
#
# Usage:
#   source /path/to/colors.sh
#   colors_init "$@"          # pass your script's args to respect --color flag
#
# Color control (checked in order):
#   --color=always|never|auto   CLI flag (auto is default)
#   -C                          force colors on (short flag)
#   FORCE_COLOR=1               force colors on
#   NO_COLOR=1                  disable colors (https://no-color.org)
#   TERM=dumb                   disable colors

# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

_colors_parse_flag() {
    for arg in "$@"; do
        case "$arg" in
            --color=always) echo "on";   return ;;
            --color=never)  echo "off";  return ;;
            --color=auto)   echo "auto"; return ;;
            --color)        echo "on";   return ;;
            -C)             echo "on";   return ;;
        esac
    done
    echo "auto"
}

_colors_init() {
    local mode="${1:-auto}"
    local use_color=0

    case "$mode" in
        on)  use_color=1 ;;
        off) use_color=0 ;;
        auto)
            if   [[ "${FORCE_COLOR:-}" == "1" ]]; then use_color=1
            elif [[ -n "${NO_COLOR:-}" ]];         then use_color=0
            elif [[ "${TERM:-}" == "dumb" ]];      then use_color=0
            elif [[ ! -t 1 ]];                     then use_color=0
            else use_color=1
            fi
            ;;
    esac
    
    # 8 basic color codes from the original 1978 DEC VT100 & 1979 ANSI X3.64 spec
    if [[ $use_color -eq 1 ]]; then
        BOLD=$'\e[1m';   RESET=$'\e[0m'
        RED=$'\e[31m';   GREEN=$'\e[32m' BLUE=$'\e[34m'
        YELLOW=$'\e[33m'; DIM=$'\e[2m'
    else
        BOLD=''; RESET=''; RED=''; GREEN=''; YELLOW=''; DIM=''; BLUE=''
    fi

    export BOLD RESET RED GREEN YELLOW DIM
}

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------

# log_init <script_path> [args...]
# Tee this script's whole run to /tmp/dotfiles.<script name>, overwriting the
# previous log. Call it right after sourcing this file, before colors_init:
#
#     source "$(dirname "$0")/lib/colors.sh"
#     log_init "${BASH_SOURCE[0]}" "$@"
#     colors_init "$@"
#
# It works by re-running the script once with its output piped through tee,
# then exiting with the original script's status. A pipeline waits for tee, so
# the log is complete before we exit -- unlike `exec > >(tee ...)`, which can
# race the writer. The DOTFILES_LOG_ACTIVE guard stops the child from looping.
log_init() {
    [[ -n ${DOTFILES_LOG_ACTIVE:-} ]] && return 0

    local script="$1"; shift
    # Resolve to an absolute path: callers cd around, and the child must be
    # launchable regardless of where it ends up.
    script="$(cd "$(dirname "$script")" && pwd)/$(basename "$script")"

    local name log rc
    name=$(basename "$script"); name=${name%.sh}
    log="/tmp/dotfiles.$name"

    export DOTFILES_LOG_ACTIVE=1
    # Piping makes stdout a non-tty, which would turn colors off for the
    # terminal too. Force them back on when we ourselves are on a terminal --
    # but never over NO_COLOR, and --color=never still wins (the flag parse
    # takes precedence over FORCE_COLOR inside _colors_init).
    if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
        export FORCE_COLOR=1
    fi

    # Don't let a failing run abort before the log is written.
    set +e
    "$script" "$@" 2>&1 | tee "$log.raw"
    rc=${PIPESTATUS[0]}
    set -e

    # Strip ANSI so the log reads cleanly in an editor or pager. $(printf) for
    # the ESC byte: BSD sed has no \x1b escape.
    if sed -E "s/$(printf '\033')\[[0-9;]*[a-zA-Z]//g" "$log.raw" > "$log" 2>/dev/null; then
        rm -f "$log.raw"
    else
        mv "$log.raw" "$log"
    fi

    exit "$rc"
}

# ---------------------------------------------------------------------------
# Public init — call with your script's args
# ---------------------------------------------------------------------------

colors_init() { _colors_init "$(_colors_parse_flag "$@")"; }

# Default: auto-init on source
_colors_init auto

# ---------------------------------------------------------------------------
# Counters
# ---------------------------------------------------------------------------

WARNINGS=0
ERRORS=0

colors_reset_counts() { WARNINGS=0; ERRORS=0; }

# ---------------------------------------------------------------------------
# Logging helpers
# ---------------------------------------------------------------------------

# Debug aid: with DOTFILES_PAUSE=1 in the environment, every section() waits
# for Enter. Lets you step through a run to find which step clears the screen
# or otherwise misbehaves. Reads from /dev/tty, not stdin, so it still works
# when the script's stdin is redirected or consumed by a child process.
_section_pause() {
    [[ ${DOTFILES_PAUSE:-} == 1 ]] || return 0
    # No usable controlling terminal (piped, cron, CI): skip silently rather
    # than erroring or blocking.
    { : > /dev/tty; } 2>/dev/null || return 0
    printf '    %s-- press Enter to continue (step: %s) --%s' "$DIM" "$*" "$RESET" > /dev/tty
    read -r _ < /dev/tty || true
}

# Note the four %s for four arguments: printf reruns its format string for
# any leftover args, so a missing one makes $RESET start a second pass and
# emit the trailing newline again -- a blank line after every heading.
section() {
    printf '%s%s%s%s\n' "$BOLD" "$BLUE" "$*" "$RESET"
    _section_pause "$*"
}
ok()      { printf '  %s✓%s %s\n' "$GREEN"  "$RESET" "$*"; }
warn()    { printf '  %s!%s %s\n' "$YELLOW" "$RESET" "$*"; WARNINGS=$((WARNINGS+1)); }
fail()    { printf '  %s✗%s %s\n' "$RED"    "$RESET" "$*"; ERRORS=$((ERRORS+1)); }
note()    { printf '    %s%s%s\n' "$DIM"    "$*"     "$RESET"; }
