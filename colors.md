# Colors

## Why Selenized (and why tritium)

Switched off Dracula/one-off hex themes toward
[Selenized](https://github.com/jan-warchol/selenized), used via the ANSI
16-color palette everywhere possible, for one reason: **Ghostty auto-switches
between light and dark to match macOS appearance**, and I want every tool in
the terminal to follow along live instead of being stuck on whichever theme
it was configured with.

The trick is to stop hardcoding hex colors in app configs and instead point
everything at the 16 standard ANSI slots (0-15). Ghostty's `theme` setting
swaps which hex values those 16 slots map to when the system flips
light/dark; any tool that only ever asks for "ANSI color 4" rather than
"#0064e4" gets the right color for the current background for free, with no
config reload or app restart needed.

Selenized was picked as the palette behind those 16 slots because it has
first-class light *and* dark variants that are tuned to read as the same
color across both (e.g. "blue" looks like the same blue whether on a light or
dark background), which is not true of every scheme (Dracula is dark-only;
Solarized's light/dark accent colors shift more than Selenized's).

Selenized ships four variants (dark/black/light/white), but no single
upstream project implements all four consistently across the apps this setup
cares about:

| | dark | black | light | white |
|---|---|---|---|---|
| Ghostty bundled themes | ✅ | ✅ | ✅ | ❌ |
| lightline.vim | ✅ | ✅ | ✅ | ✅ |
| `calind/selenized.nvim` | ✅ | ❌ | ✅ | ❌ |

Rather than hand-patch each gap per app, I forked a generator instead of a
palette: **[tritium](https://github.com/scottstanfield/tritium)**, forked
from [koppor/okselenized](https://github.com/koppor/okselenized) (itself a
re-derivation of Selenized in the OKLCH color space, for more perceptually
uniform brightness across accents). tritium adds the missing white variant,
asserts WCAG contrast floors on every generated color, and emits first-class
themes for Ghostty, Neovim, and lightline from one source of truth instead
of three incomplete, independently-drifting implementations.

Lineage: Solarized → Selenized → OkSolar → OkSelenized → **tritium**.

## How the pieces fit together

```
macOS appearance
      │
      ▼
Ghostty theme (dark:tritium-black / light:tritium-white)
      │  sets ANSI palette 0-15 + OSC 11 background color report
      ▼
┌─────────────┬──────────────┬───────────────┐
│    tmux     │   Neovim     │  zsh / prompt │
│ (passthrough│ (reads OSC 11,│ (p10k uses    │
│  of ANSI,   │  sets         │  %1F..%8F     │
│  status bar │  'background',│  ANSI codes)  │
│  uses       │  picks        │               │
│  bg=default)│  tritium +    │               │
│             │  lightline    │               │
│             │  tritium_*)   │               │
└─────────────┴──────────────┴───────────────┘
      │
      ▼
CLI tools invoked inside the shell: fzf, bat, eza, git, lazygit, ripgrep
(each pointed at an ANSI/"ansi"-style theme instead of a fixed hex theme)
```

Because tmux sits between Ghostty and Neovim, its handling of OSC 11
passthrough is the one weak link in the chain — see the tmux check below.

tritium itself is pulled in two different ways, matching how each consumer
already does dependency management:

- **Ghostty**: `install.sh`'s `tritium_setup()` clones
  `github.com/scottstanfield/tritium` into `$XDG_DATA_HOME/tritium` and
  symlinks its generated `ghostty/tritium-*` theme files into
  `config/ghostty/themes/` (gitignored — they're symlinks to an absolute
  path, not portable to commit).
- **Neovim + lightline**: pulled in via vim-plug
  (`Plug 'scottstanfield/tritium', {'rtp': 'nvim'}` in `config/nvim/init.vim`)
  since vim-plug already does the clone-and-add-to-runtimepath job for every
  other plugin. Supplies both `colors/tritium.lua` and the
  `autoload/lightline/colorscheme/tritium_*.vim` files.

## Checklist: verifying each app follows the theme

Run through this after any theme change, or any time something looks off
after an appearance switch.

### Ghostty
1. Reload config: `Cmd+Shift+,` (or quit/relaunch).
2. Toggle macOS appearance (System Settings → Appearance, or
   `osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to not dark mode'`).
3. Ghostty's background/foreground should flip between `tritium-black` and
   `tritium-white` immediately, no restart needed.
4. If the themes don't resolve, re-run `install.sh` (or just its
   `tritium_setup` step) to re-clone/re-symlink
   `config/ghostty/themes/tritium-*`.

### tmux
1. `tmux kill-server` then start a fresh session (or `tmux source-file config/tmux/tmux.conf` in an existing one).
2. Confirm the status bar renders (`status-style "bg=default,fg=default"`)
   with no leftover Dracula hex and no "plugin not found" errors (tmuxline
   and the dracula plugin run-shell line were both removed).
3. Flip macOS appearance while attached — status bar colors (magenta/cyan/
   green/yellow, all ANSI) should stay legible on both backgrounds.

### Neovim
1. `nvim`, then `:PlugStatus` — confirm `scottstanfield/tritium` is installed
   (`:PlugInstall` if not).
2. `:colorscheme tritium` should load without error. If it silently falls
   back to `slate`, the plugin isn't installed or isn't on `runtimepath`.
3. Flip macOS appearance with Neovim open. Requires Neovim ≥ 0.10
   (`:version`) for live OSC 11 background sync — `&background` should flip
   automatically, which fires the `FollowTerminalBackground` autocmd and
   re-applies the colorscheme + lightline theme.
4. If live sync doesn't fire, use the manual fallback: `<leader>tb` toggles
   `&background` by hand.
5. Confirmed surviving a real flip: transparent background, magenta cursor,
   italic comments, and lightline swapping between `tritium_black` /
   `tritium_white`.
6. Known minor gap, not yet fixed: the yellow `Whitespace`/`NonText`
   listchars markers and the `RainbowDelimiter*` highlight groups don't
   repaint after a flip — they're correct on initial load but revert to
   scheme defaults once `:colorscheme tritium` re-runs. Cosmetic only;
   doesn't affect background, cursor, or comment styling.

### zsh / Powerlevel10k
1. Open a new terminal tab/window (or `exec zsh`).
2. Check prompt char (success = green, error = red after a failing command),
   directory color, git status colors (clean/modified/untracked/conflicted)
   — all now driven by `%1F`-`%8F` ANSI codes in `config/zsh/p10k.zsh`.
3. Flip macOS appearance and confirm the prompt stays legible on both
   backgrounds without a `p10k configure` / shell restart.

### fzf
1. Trigger fzf (e.g. `**<Tab>` completion, or `rgf`/history search alias).
2. Check `FZF_DEFAULT_OPTS="--color=16,..."` renders sanely in both light and
   dark — pay attention to `fg+:-1:bold` and `gutter:-1` (both "use terminal
   default"), since a light background has less margin for low-contrast
   accents than dark does.

### bat
1. `bat <any file>`.
2. Confirm `BAT_THEME="ansi"` gives readable (if minimal) syntax
   highlighting in both light and dark terminals. `ansi` intentionally
   avoids hardcoded hex, but it's dimmer than a full theme — that's the
   tradeoff for following the terminal palette.

### eza
1. Run `ll` (aliased to `eza ... --long --git`).
2. Confirm file-type colors, git status markers, and size color-scale read
   fine against the current background. eza falls back to `LS_COLORS`/
   terminal defaults when no explicit `EZA_COLORS`/theme file is set, so it
   should already track ANSI — the old `config/eza/*.yml` theme files
   (catppuccin, dracula, gruvbox, etc.) were removed since they pinned fixed
   hex colors.

### git / lazygit
1. `git log` / `git diff` in a repo with color output — check
   `config/git/config`'s `syntax-theme = ansi` (delta) looks right on both
   backgrounds.
2. Open `lazygit` — confirm its UI (which also rides on terminal ANSI colors
   via `colorArg: always`) is legible in both light and dark.

### ripgrep
`config/ripgrep/config` has no color directives of its own — it inherits
whatever the terminal/`rg`'s default ANSI color output is. Just confirm `rg`
match highlighting looks fine in both modes; nothing to configure here.

## Known gaps / follow-ups

- `Whitespace`/`NonText` (listchars markers) and `RainbowDelimiter*`
  highlights don't survive a live background flip in Neovim — see the
  Neovim checklist above. Deferred as cosmetic-only.
- `allow-passthrough on` is set in `config/tmux/tmux.conf` so OSC sequences
  (incl. background-color reports) reach Neovim — verified working.
- tritium's generator and emitters live in their own repo
  (`github.com/scottstanfield/tritium`); if a color looks wrong across *all*
  consumers at once (not just one app), the fix belongs there, not in
  per-app overrides here.

## Fixed

- Markdown code spans/fenced blocks rendered in red (looked like an error).
  `@markup.raw`/`@markup.raw.block` had no explicit highlight in
  `tritium.lua`, so they fell through Neovim's builtin default link chain to
  `@markup` → `Special` → `colors.red`. Fixed upstream in
  `scottstanfield/tritium` (`emitters/nvim.py`, regenerated
  `nvim/colors/tritium.lua`) rather than patched here, per the note above.
