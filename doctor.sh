#!/usr/bin/env bash
# Health check for this dotfiles install. Mimics nvim :checkhealth.
# Never mutates state; safe to run any time.

set -Eeuo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${XDG_CONFIG_HOME:=$HOME/.config}"
: "${XDG_DATA_HOME:=$HOME/.local/share}"

source "$(dirname "$0")/lib/colors.sh"
log_init "${BASH_SOURCE[0]}" "$@"
colors_init "$@"

# check_link <link_path> <expected_relative_target>
# Verify that link_path is a symlink into $DOTFILES_DIR/<expected_relative_target>.
check_link() {
    local link="$1" expected_rel="$2" expected target
    expected="$DOTFILES_DIR/$expected_rel"
    if [[ ! -L $link ]]; then
        if [[ -e $link ]]; then
            fail "$link exists but is not a symlink"
        else
            fail "$link missing"
        fi
        return
    fi
    target=$(readlink "$link")
    if [[ $target == "$expected" ]]; then
        ok "$link → $expected_rel"
    else
        warn "$link → $target (expected $expected_rel)"
    fi
}

check_file() {
    if [[ -f $1 ]]; then ok "$1"; else fail "$1 missing"; fi
}

check_bin() {
    if command -v "$1" >/dev/null 2>&1; then
        ok "$1"
    else
        fail "$1 not on PATH"
    fi
}

# ---- checks ----

section "Environment"
ok "DOTFILES_DIR    = $DOTFILES_DIR"
ok "XDG_CONFIG_HOME = $XDG_CONFIG_HOME"
ok "XDG_DATA_HOME   = $XDG_DATA_HOME"

section "Symlinks — config/ → \$XDG_CONFIG_HOME"
for pkg in "$DOTFILES_DIR"/config/*/; do
    [[ -d $pkg ]] || continue
    name=$(basename "$pkg")
    check_link "$XDG_CONFIG_HOME/$name" "config/$name"
done

section "Symlinks — home/ → ~/.*"
for pkg in "$DOTFILES_DIR"/home/*; do
    [[ -e $pkg ]] || continue
    name=$(basename "$pkg")
    check_link "$HOME/.$name" "home/$name"
done

section "Symlinks — zsh/ → ~/.*"
for pkg in "$DOTFILES_DIR"/zsh/*; do
    [[ -e $pkg ]] || continue
    name=$(basename "$pkg")
    check_link "$HOME/.$name" "zsh/$name"
done


section "Generated zsh init caches"
# ./install.sh deletes these; ~/.zprofile regenerates them on the next *login*
# shell. Missing ones usually mean ~/.zprofile is not our symlink (something
# overwrote it), so no login shell ever rebuilt them -- the tell is a $PATH
# with only mise shims and no brew/gnubin dirs.
zsh_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
cache_missing=0

# check_cache <basename> <generator_binary>
# Only expect a cache when the binary that generates it is actually installed.
check_cache() {
    local name="$1" gen="$2"
    local f="$zsh_cache_dir/$name.zsh"
    if [[ -s $f ]]; then
        ok "$name.zsh"
    elif [[ -z $gen || ! -x $gen ]]; then
        note "$name.zsh absent ($(basename "${gen:-generator}") not installed, nothing to cache)"
    elif [[ -e $f ]]; then
        fail "$name.zsh is empty"
        cache_missing=1
    else
        fail "$name.zsh missing"
        cache_missing=1
    fi
}

if [[ $OSTYPE != darwin* ]]; then
    note "\$HOME/.zprofile returns early off macOS; no caches generated here"
elif [[ ! -d $zsh_cache_dir ]]; then
    fail "$zsh_cache_dir missing entirely — \$HOME/.zprofile has never run"
    cache_missing=1
else
    ok "$zsh_cache_dir"
    [[ $(uname -m) == arm64 ]] \
        && brew_prefix=/opt/homebrew || brew_prefix=/usr/local
    check_cache brew-shellenv  "$brew_prefix/bin/brew"
    check_cache mise-activate  "$HOME/.local/bin/mise"
    check_cache fzf-init       "$XDG_DATA_HOME/mise/shims/fzf"
    check_cache zoxide-init    "$XDG_DATA_HOME/mise/shims/zoxide"
    check_cache comb-init      "$(command -v comb || true)"
fi

if (( cache_missing )); then
    if [[ ! -L "$HOME/.zprofile" ]]; then
        note "fix: rm ~/.zprofile && ./install.sh  (it is not our symlink, so nothing regenerates the caches)"
    else
        note "fix: start a new login shell (zsh -l) to regenerate"
    fi
fi
section "Machine-local templates (real files, not symlinks)"
check_file "$HOME/.zshrc.local"
check_file "$HOME/.gitconfig.local"

section "mise"
if command -v mise >/dev/null 2>&1; then
    ok "mise on PATH ($(mise --version 2>/dev/null))"
else
    fail "mise not on PATH"
fi
check_link "$XDG_CONFIG_HOME/mise/conf.d/essential.toml" "templates/essential.toml"
if [[ -L "$XDG_CONFIG_HOME/mise/conf.d/optional.toml" ]]; then
    check_link "$XDG_CONFIG_HOME/mise/conf.d/optional.toml" "templates/optional.toml"
else
    note "optional.toml not linked (run ./optional.sh to enable the dev pack)"
fi
if [[ -L "$XDG_CONFIG_HOME/mise/config.toml" ]]; then
    fail "\$XDG_CONFIG_HOME/mise/config.toml is a symlink — should be a real file (mise use -g writes here)"
elif [[ -e "$XDG_CONFIG_HOME/mise/config.toml" ]]; then
    ok "config.toml is a real file (experiment scratchpad)"
else
    note "config.toml absent — no experiments yet, fine"
fi

# tool_to_bin <tool> - map an essential.toml tool name to its binary name,
# for the handful of tools whose binary doesn't match (e.g. difftastic -> difft).
tool_to_bin() {
    case "$1" in
        difftastic)            printf 'difft\n' ;;
        neovim)                printf 'nvim\n' ;;
        github:zyedidia/micro) printf 'micro\n' ;;
        github:NavistAu/beachcomber) printf 'comb\n' ;;
        *)                      printf '%s\n' "$1" ;;
    esac
}

section "Essential tools on PATH"
check_bin nvim
if command -v mise >/dev/null 2>&1 && command -v yq >/dev/null 2>&1; then
    while IFS= read -r tool; do
        check_bin "$(tool_to_bin "$tool")"
    done < <(yq -p toml -o tsv '.tools | keys | .[]' "$DOTFILES_DIR/templates/essential.toml")
else
    warn "mise/yq not on PATH; skipping essential tool check"
fi

if [[ "$(uname)" == "Darwin" ]]; then
    section "GNU core utils installed on Mac OS"
    for bin in gsed gawk; do
        check_bin "$bin"
    done
fi

section "Plugins"
nvim_plugged="$XDG_DATA_HOME/nvim/plugged"
if [[ -d $nvim_plugged ]]; then
    count=$(find "$nvim_plugged" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
    ok "nvim plugins ($count installed at $nvim_plugged)"
else
    warn "nvim plugins not installed (re-run ./install.sh once nvim is on PATH)"
fi

section "Summary"
if (( ERRORS == 0 && WARNINGS == 0 )); then
    printf '  %sAll checks passed.%s\n\n' "$GREEN" "$RESET"
elif (( ERRORS == 0 )); then
    printf '  %s%d warning(s)%s\n\n' "$YELLOW" "$WARNINGS" "$RESET"
else
    printf '  %s%d error(s)%s, %s%d warning(s)%s\n\n' "$RED" "$ERRORS" "$RESET" "$YELLOW" "$WARNINGS" "$RESET"
fi

exit $(( ERRORS > 0 ))
