# comb-splash

An SSH-login "splash" status screen for macOS and Linux (Ubuntu, Debian / Raspberry Pi OS, EC2 / Amazon Linux). Goal: the quickest possible read of the machine's state when logging in. Uses the `comb` (beachcomber) daemon for some values.

## Files

| File | Role |
|---|---|
| `tesst.sh` | The splash itself (name is intentional/legacy: "tesst"). Pulls values from `comb` and the scripts below, prints labelled rows. |
| `colors.sh` | Shared palette library: canonical 16 ANSI colours only, named from the Selenized colour column. |
| `gauge.sh` | Text gauge library **and** CLI playground (`-d` demo, `-p PCT` to fake a value). |
| `sysinfo.sh` | CPU, GPU, RAM, Disk, Load rows. `-r cpu\|gpu\|ram\|disk\|load` prints one value for embedding. |
| `osline.sh` | One-line OS name + version + "updates available" flag. |

All scripts are bash 3.2-compatible (macOS stock bash) and source siblings via `BASH_SOURCE`. `gauge.sh` and `colors.sh` only run their CLI when executed, not when sourced. Every script has `-h`; most have `-n` (no colour), `-c` (force colour) and `-D` (debug, on stderr).

## Tested vs untested

- **macOS (Apple M2, Sequoia 15.6.1):** everything run and verified.
- **Linux paths are untested** (no Linux machine was available). Reading code is not enough: run `./sysinfo.sh -D` and `./osline.sh -D` on each target (Ubuntu EC2, Raspberry Pi, Debian) and fix from the output. Likeliest trouble spots: Pi CPU line (board model merged with `lscpu` core name), Pi GPU (a model→VideoCore lookup written from memory), `lspci` GPU parsing, Graviton/EC2 CPU names, whether `/var/lib/apt/periodic/update-success-stamp` exists (staleness note is skipped if not).
- `osline.sh` Linux logic was exercised only with a stub `os-release`, stub `uname` and stub `apt-get` (`-r FILE` overrides `os-release` for testing).

## Design rules (and why)

These came from a discussion of display-design research. Keep new work consistent with them.

1. **Bars measure "used", fill left to right; fuller = worse, on every gauge.** A fuel gauge fills up because the tracked quantity is fuel remaining; disk and RAM are things that *fill up*, so the display should move the way the quantity moves and the user's mental model expects. `--inverted` (gas-tank view, bar = free space) exists but is not the default. Consistent direction across all gauges means no per-line mental flip.
2. **Colour only when abnormal.** Normal values are uncoloured; yellow from 75% used (`GAUGE_WARN`), bold red from 90% (`GAUGE_CRIT`). Derived from the user's original thresholds (25% / 10% free). Colour that is always on carries no information.
3. **Always print the number beside the bar.** Colour alone fails for colour-blind users, and numbers give precision.
4. **Same width and same 0–100% scale on every bar** so lengths can be compared across rows (bar width 10–20, default 15).
5. **Use bars, not dials.** Length against a common baseline is judged more accurately than angle.
6. **Unchanging facts are plain text, not gauges** (CPU model, GPU, RAM total).
7. **Load:** bar = 1-minute load as a % of core count (100% = all cores busy), plus a labelled trend, oldest→newest left to right: `15m ▂ 5m ▂ 1m ▃`. Each glyph is scaled to cores and coloured on the same thresholds.
8. **Colours are the 16 ANSI slots only** so the terminal theme (Solarized Dark/Light, Selenized White/Black) controls the look. `orange`/`violet` are not ANSI; they alias to `br_red`/`br_magenta` in `colors.sh`. Dim text uses the `faint` attribute, not the palette's `dim_0` (ANSI white is bright on Solarized).

## Data sources and gotchas

- **macOS updates:** read from the cache in `/Library/Preferences/com.apple.SoftwareUpdate` (`RecommendedUpdates`): instant, no network, no sudo. Shows what macOS last found, not a live check (`softwareupdate -l` hits the network and is slow). Same-major updates show as `⚠ 15.8.3 available`; a new major as `(27.2.1 also)`.
- **Linux updates:** Ubuntu `/usr/lib/update-notifier/apt-check`; Debian/Pi `apt-get -s dist-upgrade` (counts `Inst` lines); Amazon Linux `dnf -C check-update` (cache only). Also flags `↻ reboot` (`/var/run/reboot-required`) and `(lists Nd old)` when apt lists are ≥7 days old.
- **RAM:** macOS used = active + wired + compressor pages (≈ Activity Monitor); Linux used = `MemTotal - MemAvailable`. RAM uses binary GB; **disk uses decimal GB** to match Finder / `df -H`.
- **Disk volume:** `/System/Volumes/Data` on macOS (where user data lives; `/` is a sealed snapshot), `/` on Linux.
- **GPU row is omitted** when none is found (most servers). macOS GPU from `ioreg -rc AGXAccelerator`.
- **CPU temperature is not shown.** macOS has no plain command for it (`powermetrics` needs sudo and gives no degrees on Apple Silicon); `macmon` (`brew install macmon`) is the likely route if added. `comb` has no temperature provider.
- **`comb`:** has no OS/kernel/disk/temperature providers, so those use `uname`, `sw_vers`, `df` directly. `comb` providers `aws_profiles` and `kerberos` were disabled in `~/.config/beachcomber/config.toml` using `enabled.template = "{{ false }}"` (the literal string `"false"` has no effect). Never edit `~/.config/beachcomber/defaults/*`: they say "Managed by comb" and are overwritten.
- The earlier `comb_into` calls for IP, uptime and hostname remain in `tesst.sh`; minijinja has no printf/padding, so number formatting is done in shell.

## Shell notes

- The user's interactive shell here is zsh; `comb` is a shell function from `eval "$(comb init ...)"` and is **not** initialised in non-interactive Claude Code Bash calls (`_comb_call: command not found` noise is harmless; the binary itself works). When testing scripts, call them with `/bin/bash script.sh` (macOS bash 3.2 is the compatibility target). In zsh, unquoted `$var` does not word-split, which can fake script bugs in test loops.

## Research motivation and references

The design rules above come from human-factors and information-design research. Caveat: these were found via web search; the original papers were not read in full, vendor material is guidance rather than tested standard, and the direction of Roscoe's "moving part" principle is stated from memory (the sources found gave only a loose summary).

- **Cleveland & McGill, graphical perception (1984/1986):** accuracy ranking of perceptual tasks: position on a common scale > length > angle/slope > area. Basis for bars over round gauges, and for same-scale bars. Mackinlay later codified a fuller ranking (position, length, angle, slope, area, volume, colour, density). Newer work (arXiv 2107.11367) argues the ranking varies by task.
  - https://courses.ischool.berkeley.edu/i213/s99/Lectures/Lecture7/tsld048.htm
  - https://vis.arc.vt.edu/%7Enpolys/projects/safas/science.pdf
  - https://www.arxiv.org/pdf/2107.11367
- **Wickens' display-design principles (incl. Roscoe's *pictorial realism* and *moving part*):** a display should resemble the real quantity and change in the direction the user's mental model expects. Basis for "the bar shows used, fuller = worse".
  - https://studylib.net/doc/6912633/13-principles-of-display-designs
- **ISA-101 / "high performance HMI" (process-control displays):** grayscale by default, colour reserved for abnormal conditions, bar graphs for analog values. Basis for "colour only when abnormal". Mostly vendor/consultant sources.
  - https://blog.isa.org/the-high-performance-hmi
  - https://control.com/technical-articles/going-gray/
  - https://new.abb.com/control-systems/symphony-plus/operations/high-performance-hmi
- **Palette:** Selenized colour scheme (bg_0…fg_1, red…violet, br_* variants) is the naming source for `colors.sh`.

## Possible next steps

- Run and fix the Linux paths on real Ubuntu / EC2 / Pi hosts using `-D` output.
- Optional temperature row (macmon on Apple Silicon; `/sys/class/thermal` on Linux/Pi).
- Decide whether the disk/RAM trailing text should show used rather than free; whether to also print the raw 1/5/15 load numbers.
- Pick a final bar style/width after trying `./gauge.sh -d` (styles: block shade ascii eq dot line pipe eighths).
