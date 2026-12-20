#!/usr/bin/env bash

# 100% confirmed and guided by me with Claude Code 
# as part of a big refactor. Went well.

# Install dotfiles: symlink packages into $HOME / $XDG_CONFIG_HOME,
# drop machine-local templates (no-clobber), install tpm and nvim plugins.

set -Eeuo pipefail

println() { printf '%s\n' "$*"; }
die()     { printf '%s\n' "$*" >&2; exit 1; }
in_path() { command -v "$1" &>/dev/null; }

# Refuse to run as root/sudo: it leaves root-owned dotfiles in $HOME that
# break the user's own shell (seen on a colleague's machine: a root-owned
# .zshrc from an earlier `sudo install.sh`).
if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    die "Don't run install.sh with sudo / as root — it'll leave root-owned files in your home directory."
fi

# Require bash 4+
#if (( BASH_VERSINFO[0] < 4 )); then
#    die "bash 4+ required (you have ${BASH_VERSION}). Install with: brew install bash"
#fi

source "$(dirname "$0")/lib/colors.sh"
log_init "${BASH_SOURCE[0]}" "$@"
colors_init "$@"

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES_DIR"

in_path git || die "git is required"

# PATH as it was before mise_setup prepends ~/.local/bin and the mise shims.
# zsh_cache_rebuild restores this for its login shell: `mise activate zsh`
# omits the __MISE_ACTIVATE_DIR and `export PATH="$HOME/.local/bin:$PATH"`
# lines when it finds itself already on PATH, which would bake a cache that
# never puts ~/.local/bin on PATH in a real login shell.
ORIG_PATH="$PATH"

: "${XDG_DATA_HOME:=$HOME/.local/share}"
: "${XDG_CONFIG_HOME:=$HOME/.config}"

# check_writable_dir <path> <label>
# The XDG spec requires an absolute path. Accept an existing writable dir,
# or a missing one whose closest existing ancestor is writable (so mkdir -p
# will succeed) and isn't secretly a file.
check_writable_dir() {
    local path="$1" label="$2"
    [[ "$path" == /* ]] || die "$label is '$path' — it must be an absolute path"
    local dir="$path"
    while [[ ! -e "$dir" ]]; do
        dir=$(dirname "$dir")
    done
    [[ -d "$dir" ]] || die "$label's ancestor '$dir' exists but is not a directory"
    [[ -w "$dir" ]] || die "$label ('$path') is not writable — fix its permissions/ownership before running install.sh"
}
check_writable_dir "$XDG_DATA_HOME"   "\$XDG_DATA_HOME"
check_writable_dir "$XDG_CONFIG_HOME" "\$XDG_CONFIG_HOME"

# check_safe_target <path>
# Guard the core zsh startup files install.sh links/writes to: if one
# already exists it must be owned by us and writable, not a root-owned
# leftover (e.g. from a previous `sudo install.sh`) or otherwise locked down.
check_safe_target() {
    local path="$1"
    [[ -e "$path" || -L "$path" ]] || return 0
    local owner
    # GNU stat's -c and BSD/macOS stat's -f both take a format string, but
    # each treats the other's flag as something else (GNU -f means "report
    # on the filesystem", not "format") without erroring, so try GNU first:
    # it fails cleanly on BSD stat, where the fallback then applies.
    owner=$(stat -c '%u' "$path" 2>/dev/null) || owner=$(stat -f '%u' "$path" 2>/dev/null)
    [[ "$owner" == "$(id -u)" ]] || die "$path is owned by uid ${owner:-?}, not you — fix ownership before running install.sh, e.g.: sudo chown $(id -un) \"$path\""
    [[ -w "$path" ]] || die "$path exists but is not writable"
}
for f in .zshrc .zlogin .zshenv .zprofile; do
    check_safe_target "$HOME/$f"
done

section "Creating ${XDG_DATA_HOME} and ${XDG_CONFIG_HOME}"
mkdir -p "$XDG_CONFIG_HOME"
mkdir -p "$XDG_DATA_HOME"

##
## Linking and copy helpers (replaces GNU stow for this repo)
##

# mylink <pkg_dir> <target_dir> [--dot]
# Symlink each top-level entry of pkg_dir into target_dir. --dot prepends '.'
# to the target name (zshrc -> .zshrc). Works for files and directories.
# Refreshes existing symlinks; warns and skips on existing real files/dirs.
mylink() {
    local pkg="$1" target="$2" dot=""
    [[ "${3:-}" == "--dot" ]] && dot="."
    local abs_pkg
    abs_pkg=$(cd "$pkg" && pwd)
    mkdir -p "$target"
    for src in "$abs_pkg"/*; do
        [[ -e $src ]] || continue
        local dst
        dst="$target/${dot}$(basename "$src")"
        if [[ -L $dst ]]; then
            rm "$dst"
        elif [[ -e $dst ]]; then
            warn "$dst exists but is not a symlink, skipping (rm it and re-run to restore the link)"
            continue
        fi
        ln -s "$src" "$dst"
        ok "linked $dst -> $src"
    done
}

# mycopy <src> <dst>
# Copy src to dst only if dst doesn't exist. Works for files and directories.
mycopy() {
    local src="$1" dst="$2"
    if [[ -e $dst ]]; then
        note "skip $dst (already exists)"
        return
    fi
    mkdir -p "$(dirname "$dst")"
    cp -R "$src" "$dst"
    ok "copied $src -> $dst"
}

# precondition for testing in virtual machine "lima"
# lima creates a temporary ~/.zshrc and ~/.bashrc

if [[ -n "${LIMA_VM:-}" ]]; then
    rm -f ~/.zshrc ~/.bash_logout ~/.bashrc ~/.profile
fi

##
## Link packages
##
section "Linking ~/.config ~/bin ~/.zsh* and ~/.bash*"
mylink config "$XDG_CONFIG_HOME"
mylink home   "$HOME"        --dot
mylink zsh    "$HOME"        --dot
mylink bin    "$HOME/bin"

##
## Machine-local templates (no-clobber)
##
section "Setting up template files..."
if [[ -f ~/.machine && ! -f ~/.zshrc.local ]]; then
    mv ~/.machine ~/.zshrc.local
    ok "renamed ~/.machine to ~/.zshrc.local"
fi
mycopy templates/zshrc.local     "$HOME/.zshrc.local"
mycopy templates/gitconfig.local "$HOME/.gitconfig.local"

##
## Required directories
##
section "Ensuring ~/.ssh directory permission"
mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"

##
## Bootstrap mise (if missing) and install essential tools.
## Running this first so the downstream tpm and nvim-plugin steps can find
## mise-managed tmux/nvim on PATH.
##
## Essential tools are tracked in templates/essential.toml and symlinked
## into ~/.config/mise/conf.d/ so mise's own ~/.config/mise/config.toml
## stays a real, untracked file that `mise use -g <tool>` can mutate freely
## without dirtying this repo.
##

mise_setup() {
    section "Installing mise"
    if ! command -v mise >/dev/null 2>&1; then
        note "Installing from https://mise.run"
        bash <(curl --fail --silent --show-error --location https://mise.run)
    else
        note "Checking for mise updates"
        mise self-update --yes
    fi
    export PATH="$HOME/.local/bin:$XDG_DATA_HOME/mise/shims:$PATH"

    mkdir -p "$XDG_CONFIG_HOME/mise/conf.d"

    # Clean up symlinks from the pre-rename layout (baseline.toml/extras.toml
    # -> templates/mise-baseline.toml / templates/extras.toml). Only remove
    # them if they're still symlinks, never a real file someone added.
    for old in baseline.toml extras.toml; do
        old_dst="$XDG_CONFIG_HOME/mise/conf.d/$old"
        if [[ -L $old_dst ]]; then
            rm "$old_dst"
            ok "removed stale link $old_dst"
        fi
    done

    essential_src="$DOTFILES_DIR/templates/essential.toml"
    essential_dst="$XDG_CONFIG_HOME/mise/conf.d/essential.toml"
    if [[ -L $essential_dst ]]; then
        rm "$essential_dst"
    fi
    if [[ -e $essential_dst ]]; then
        warn "$essential_dst exists and is not a symlink, skipping essential link"
    else
        ln -s "$essential_src" "$essential_dst"
        ok "linked essential -> $essential_src"
    fi

    # MISE_TERMINAL_PROGRESS=0 disables mise's progress-bar TUI, which redraws
    # in place and repaints the screen from the top while installing ~17 tools.
    # Scoped to this command rather than exported: the summary lines still print,
    # and nothing leaks into the rest of the script or the user's shell.
    section "Running mise up..."
    MISE_TERMINAL_PROGRESS=0 mise up
}


tmux_setup() {
    section "tmux"
    if in_path tmux; then
        local plugdir="$XDG_DATA_HOME/tmux/plugins"
        mkdir -p "$(dirname "$plugdir")"
        println "Installing tmux dracula colors scheme..."
        rm -rf "$plugdir/dracula"
        git clone -q https://github.com/dracula/tmux "$plugdir/dracula"
    else
        warn "tmux not found. Re-run ./install.sh after installing tmux."
    fi
}

brew_check_install() {
    local bin="$1" pkg="$2"
    if in_path "$bin"; then
        note "$pkg already installed"
    else
        brew install "$pkg"
	ok "installed $pkg ($bin)"
    fi
}

brew_setup() {
    section "Brew packages"

    if in_path brew; then
        brew_check_install gls coreutils
        brew_check_install gsed gnu-sed
        brew_check_install gawk gawk
        brew_check_install gtar gnu-tar
        brew_check_install ggrep grep
        brew_check_install gmake make
        brew_check_install gfind findutils
    fi
}


neovim_setup() {
    section "neovim"
    if in_path nvim; then
        note "Installing vim plugins..."

        # Refresh vim-plug itself, but do NOT `rm -rf .../nvim/site`: that
        # directory also holds site/parser, the compiled treesitter parsers.
        # Wiping it threw away every parser on each run and forced a full
        # recompile. Only the autoload script needs replacing.
        curl -SsfLo "$XDG_DATA_HOME/nvim/site/autoload/plug.vim" --create-dirs \
            https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim

        nvim --headless +PlugInstall +qa

        # No +TSUpdate here. It was a no-op: parser installation is async, so
        # `+qa` quit before any compile started (measurably: it returned in
        # ~0.1s and installed nothing). Parsers are now installed by init.vim
        # on VimEnter, in the background, and only when missing.
    else
        warn "nvim not found; skipping neovim plugin install. Re-run ./install.sh after installing nvim."
    fi
}

zsh_setup() {
    section "zsh plugins"
    if in_path zsh; then
        zsh "$DOTFILES_DIR/zsh.plugins.zsh"
    else
        warn "zsh not found"
    fi
}

# Clear our own generated zsh init caches and rebuild them immediately.
# Only our caches: the rest of ~/.cache belongs to other tools.
#
# ~/.zprofile is what generates these, and it runs only in a *login* shell,
# so `zsh -lc true` is enough -- that sources .zshenv/.zprofile/.zlogin but
# not .zshrc (non-interactive), which is exactly the half we need. PATH here
# already carries ~/.local/bin and the mise shims (exported by mise_setup),
# so .zprofile can find mise/fzf/zoxide/comb.
#
# We rebuild rather than leave it to the user's next terminal because a
# clobbered (non-symlink) ~/.zprofile regenerates nothing, and the symptom --
# a PATH holding only mise shims, no brew or GNU gnubin dirs -- is a long way
# from the cause. Doing it here turns that into an error at install time.
zsh_cache_rebuild() {
    section "Rebuilding cached zsh init scripts"
    local dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh" name

    # Bail out before deleting anything: if we cannot regenerate, stale caches
    # still beat no caches at all.
    if [[ $OSTYPE != darwin* ]]; then
        note "\$HOME/.zprofile generates these on macOS only; nothing to do here"
        return
    fi
    if ! in_path zsh; then
        warn "zsh not found; caches will regenerate on your next login shell"
        return
    fi
    if [[ ! -L $HOME/.zprofile ]]; then
        warn "\$HOME/.zprofile is not our symlink; nothing will generate the zsh caches"
        note "fix: rm ~/.zprofile && ./install.sh"
        return
    fi

    for name in brew-shellenv mise-activate fzf-init zoxide-init comb-init; do
        rm -f "$dir/$name.zsh"
    done

    # A login shell that does nothing but run ~/.zprofile for its side effects.
    #
    # MISE_SHELL et al. must be cleared first. install.sh is normally run from
    # a shell that already has mise activated, and `mise activate zsh` checks
    # those vars: when they are set it emits a *re-activation* script -- one
    # that tears down the existing hooks and omits __MISE_ACTIVATE_DIR and the
    # ~/.local/bin PATH prepend. Caching that leaves mise half-wired in every
    # future shell. Clearing them makes mise emit the first-activation form.
    # PATH is reset to ORIG_PATH for the same reason (see its definition up top):
    # with ~/.local/bin already on PATH, mise drops the two lines that put it
    # there, and the cache would never establish it in a real login shell.
    env -u MISE_SHELL -u __MISE_DIFF -u __MISE_SESSION -u __MISE_ORIG_PATH \
        -u __MISE_ACTIVATE_DIR -u __MISE_ZSH_PRECMD_RUN -u __MISE_ZSH_CHPWD_RAN \
        PATH="$ORIG_PATH" \
        zsh -lc true || warn "login shell exited non-zero while regenerating caches"

    # Expect a cache only where its generator is actually installed.
    local arch brew_prefix gen f
    arch=$(uname -m)
    [[ $arch == arm64 ]] && brew_prefix=/opt/homebrew || brew_prefix=/usr/local
    for name in \
        "brew-shellenv:$brew_prefix/bin/brew" \
        "mise-activate:$HOME/.local/bin/mise" \
        "fzf-init:$XDG_DATA_HOME/mise/shims/fzf" \
        "zoxide-init:$XDG_DATA_HOME/mise/shims/zoxide" \
        "comb-init:$(command -v comb || true)"
    do
        gen="${name#*:}"
        name="${name%%:*}"
        f="$dir/$name.zsh"
        if [[ -s $f ]]; then
            ok "$name.zsh"
        elif [[ -z $gen || ! -x $gen ]]; then
            note "$name.zsh skipped (generator not installed)"
        else
            warn "$name.zsh was not generated"
        fi
    done
}

mise_audit() {
    section "Auditing mise tools for known vulnerabilities"
    if in_path mise; then
        mise audit || warn "mise audit: vulnerabilities found"
    else
        warn "mise not found; skipping audit"
    fi
}


mise_setup   || warn "mise: install issues"
tmux_setup   || warn "test_fail: failed"
brew_setup   || warn "brew: install issues"
zsh_setup    || warn "zsh: plugin setup issues"
neovim_setup || warn "neovim: install issues"
zsh_cache_rebuild
mise_audit


section "Summary"
if (( ERRORS == 0 && WARNINGS == 0 )); then
    printf '  %sSuccess!%s\n\n' "$GREEN" "$RESET"
elif (( ERRORS == 0 )); then
    printf '  %s%d warning(s)%s\n\n' "$YELLOW" "$WARNINGS" "$RESET"
else
    printf '  %s%d error(s)%s, %s%d warning(s)%s\n\n' "$RED" "$ERRORS" "$RESET" "$YELLOW" "$WARNINGS" "$RESET"
fi

exit $(( ERRORS > 0 ))
