#!/usr/bin/env bash
# Undo what install.sh creates, for testing a fresh install.
# Leaves ~/.zshrc.local and ~/.gitconfig.local alone (machine-local).

set -Eeuo pipefail
println() { printf '%s\n' "$*"; }

cd "$(dirname "${BASH_SOURCE[0]}")"

source "$(dirname "$0")/lib/colors.sh"
colors_init "$@"

: "${XDG_CONFIG_HOME:=$HOME/.config}"
: "${XDG_DATA_HOME:=$HOME/.local/share}"

# myunlink <pkg_dir> <target_dir> [--dot]
# Remove symlinks that mylink would have created for pkg_dir in target_dir.
# Only removes symlinks that resolve back into $pkg_dir; leaves everything else.
myunlink() {
    local pkg="$1" target="$2" dot=""
    [[ "${3:-}" == "--dot" ]] && dot="."
    local abs_pkg
    abs_pkg=$(cd "$pkg" && pwd)
    for src in "$abs_pkg"/*; do
        [[ -e $src ]] || continue
        local dst="$target/${dot}$(basename "$src")"
        if [[ -L $dst ]]; then
            rm "$dst"
            ok "  removed $dst"
        fi
    done
}

## Remove one stale link
[[ -L ~/.config/mise ]] && rm ~/.config/mise

section "Unlinking $XDG_CONFIG_HOME and zsh config"
myunlink config "$XDG_CONFIG_HOME"
myunlink home   "$HOME"        --dot
myunlink zsh    "$HOME"        --dot

section "Removing cached Powerlevel10k promp files:"
rm -rf "${XDG_CACHE_HOME}"/gitstatus
rm -rf "${XDG_CACHE_HOME}"/p10k-*


section "Removing tmux plugins"
rm -rf "$XDG_DATA_HOME/tmuxplugins"

section "Removing neovim plugins"
rm -rf "$XDG_DATA_HOME/nvim/site"

section "Removing zsh plugins"
rm -rf ~/.local/share/zinit
rm -rf "$XDG_DATA_HOME/zsh"

section "Removing mise optional pack"
dst="$XDG_CONFIG_HOME/mise/conf.d/optional.toml"
rm -f $dst

section "Removing stale pre-rename mise links"
for old in baseline.toml extras.toml; do
    old_dst="$XDG_CONFIG_HOME/mise/conf.d/$old"
    [[ -L $old_dst ]] && rm "$old_dst" && ok "  removed $old_dst"
done

# Print the subset of the given casks that brew currently has installed.
installed_casks() {
    local cask
    for cask in "$@"; do
        brew list --cask --versions "$cask" >/dev/null 2>&1 && printf '%s\n' "$cask"
    done
}

if [[ "$(uname)" == "Darwin" ]]; then
    section "Removing fonts"
    fonts=(
        font-meslo-lg-nerd-font
        font-jetbrains-mono-nerd-font
        font-monaspace-nerd-font
        font-sf-mono-nerd-font-ligaturized
    )

    mapfile -t fonts_present < <(installed_casks "${fonts[@]}")
    if (( ${#fonts_present[@]} > 0 )); then
        brew uninstall --quiet --cask "${fonts_present[@]}"
    else
        println "  no fonts to remove"
    fi
fi

section "Note"
note "Keeping ~/.zshrc.local and ~/.gitconfig.local (machine-local files)."

section "Summary"
if (( ERRORS == 0 && WARNINGS == 0 )); then
    printf '  %sDone. ./install.sh to reinstall.%s\n\n' "$GREEN" "$RESET"
elif (( ERRORS == 0 )); then
    printf '  %s%d warning(s)%s\n\n' "$YELLOW" "$WARNINGS" "$RESET"
else
    printf '  %s%d error(s)%s, %s%d warning(s)%s\n\n' "$RED" "$ERRORS" "$RESET" "$YELLOW" "$WARNINGS" "$RESET"
fi
