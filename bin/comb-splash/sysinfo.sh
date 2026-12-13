#!/usr/bin/env bash
# sysinfo.sh — CPU, GPU, RAM, Disk and Load at a glance, for an SSH login splash.
# macOS (bash 3.2) and Linux (Ubuntu, Debian / Raspberry Pi OS, Amazon Linux).
#
#   CPU   Apple M2 · 4P+4E cores
#   GPU   Apple M2 · 10 cores
#   RAM   [████████░░░░░░░] 52%  8.3G of 16G · 7.7G free
#   Disk  [████████████░░░] 80%  476G of 597G · 121G free
#   Load  [██████░░░░░░░░░] 21%  1.68 of 8 cores · 15m ▅ 5m ▅ 1m ▅
#
# Every bar means "how much is used": fuller = worse. Colour appears only past
# the warn/critical thresholds. CPU/GPU are plain text: they never change.
# GPU is omitted when none is found (most servers).
#
#   sysinfo.sh                 all rows with labels
#   sysinfo.sh -r ram          one row, value only (for embedding in tesst.sh)
#   sysinfo.sh -D              debug: show what was detected, to stderr

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=gauge.sh
. "$here/gauge.sh"

usage() {
  cat <<'EOF'
usage: sysinfo.sh [options]

  -r ROW    print one row, value only: cpu gpu ram disk load
  -w N      bar width 10-20 (default 15)
  -s STYLE  bar style (default block; see gauge.sh -l)
  -v PATH   volume for the disk row (default /System/Volumes/Data, else /)
  -c        force colour (default: only when stdout is a terminal)
  -n        never colour
  -D        debug output on stderr
  -h        this help
EOF
}

width=15 style=block row="" vol="" color=auto debug=0
while getopts "r:w:s:v:cnDh" o; do
  case $o in
    r) row=$OPTARG ;; w) width=$OPTARG ;; s) style=$OPTARG ;; v) vol=$OPTARG ;;
    c) color=always ;; n) color=never ;; D) debug=1 ;; h) usage; exit 0 ;; *) usage >&2; exit 2 ;;
  esac
done
colors_init "$color"
(( width < 10 )) && width=10; (( width > 20 )) && width=20
dbg() { (( debug )) && printf 'debug: %s\n' "$*" >&2; return 0; }

os=$(uname -s)
if [[ -z $vol ]]; then [[ -d /System/Volumes/Data ]] && vol=/System/Volumes/Data || vol=/; fi
sep=" · "

# gb BYTES -> "8.3G" (1 decimal below 100G, none above)
gb() { awk -v b="$1" 'BEGIN { g = b / 1073741824; if (g >= 100) printf "%.0fG", g; else if (g >= 10) printf "%.0fG", g; else printf "%.1fG", g }'; }
# gbd BYTES -> decimal GB, as Finder and `df -H` count disks (RAM above is binary, as macOS reports it)
gbd() { awk -v b="$1" 'BEGIN { g = b / 1e9; if (g >= 10) printf "%.0fG", g; else printf "%.1fG", g }'; }
# pct USED TOTAL -> integer percent
pct() { awk -v u="$1" -v t="$2" 'BEGIN { if (t > 0) printf "%d", (u * 100 / t) + 0.5; else print 0 }'; }

clean_cpu() { sed -e 's/(R)//g; s/(TM)//g; s/ CPU @.*//; s/ @ .*//; s/  */ /g; s/^ //; s/ $//'; }

# ───────────────────────────── CPU / cores ─────────────────────────────
ncores() {
  if [[ $os == Darwin ]]; then sysctl -n hw.ncpu; else nproc 2>/dev/null || getconf _NPROCESSORS_ONLN; fi
}

row_cpu() {
  local name cores detail=""
  cores=$(ncores)
  if [[ $os == Darwin ]]; then
    name=$(sysctl -n machdep.cpu.brand_string)
    local p e
    p=$(sysctl -n hw.perflevel0.logicalcpu 2>/dev/null); e=$(sysctl -n hw.perflevel1.logicalcpu 2>/dev/null)
    dbg "mac cpu=$name cores=$cores P=$p E=$e"
    if [[ -n $p && -n $e ]]; then detail="${p}P+${e}E cores"; else detail="$cores cores"; fi
  else
    name=$(lscpu 2>/dev/null | awk -F: '/^Model name/ {sub(/^[ \t]+/,"",$2); print $2; exit}')
    [[ -z $name ]] && name=$(awk -F: '/^(model name|Model name|Hardware)/ {sub(/^[ \t]+/,"",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null)
    [[ -z $name ]] && name=$(uname -m)
    # Raspberry Pi: lscpu only knows the core ("Cortex-A72"); the board model is more useful.
    if [[ -r /proc/device-tree/model ]]; then
      local board; board=$(tr -d '\0' < /proc/device-tree/model); board=${board% Rev *}
      [[ $board == Raspberry* ]] && name="$board ($name)"
    fi
    dbg "linux cpu=$name cores=$cores"
    detail="$cores cores"
  fi
  printf '%s%s%s' "$(printf '%s' "$name" | clean_cpu)" "$sep" "$detail"
}

# ───────────────────────────── GPU ─────────────────────────────
row_gpu() {
  local out=""
  if [[ $os == Darwin ]]; then
    local model cores
    model=$(ioreg -rc AGXAccelerator 2>/dev/null | awk -F'"' '/"model" =/ {print $4; exit}')
    cores=$(ioreg -rc AGXAccelerator 2>/dev/null | awk '/gpu-core-count/ {print $NF; exit}')
    dbg "mac gpu model=$model cores=$cores"
    if [[ -n $model ]]; then out="$model${cores:+$sep$cores cores}"
    else  # Intel Macs
      out=$(system_profiler SPDisplaysDataType 2>/dev/null | awk -F': ' '/Chipset Model/ {print $2; exit}')
    fi
  else
    if command -v nvidia-smi >/dev/null 2>&1; then
      out=$(nvidia-smi --query-gpu=name,memory.total --format=csv,noheader 2>/dev/null | head -1 | sed 's/, / · /')
      dbg "nvidia-smi: $out"
    fi
    if [[ -z $out ]] && command -v lspci >/dev/null 2>&1; then
      # Last bracketed or trailing name on the VGA / 3D / Display line, dropping the vendor boilerplate.
      out=$(lspci 2>/dev/null | grep -iE 'vga|3d controller|display controller' | grep -viE 'basic|cirrus|qxl|virtio|bochs' | head -1 | sed -e 's/^[^:]*: //; s/ (rev .*//')
      dbg "lspci gpu: $out"
    fi
    if [[ -z $out && -r /proc/device-tree/model ]]; then
      local board; board=$(tr -d '\0' < /proc/device-tree/model)
      case $board in
        *"Raspberry Pi 5"*)  out="VideoCore VII" ;;
        *"Raspberry Pi 4"*|*"Raspberry Pi 400"*|*"Compute Module 4"*) out="VideoCore VI" ;;
        *"Raspberry Pi 3"*|*"Raspberry Pi Zero 2"*) out="VideoCore IV" ;;
      esac
      dbg "pi board=$board gpu=$out"
    fi
  fi
  printf '%s' "$out"
}

# ───────────────────────────── RAM ─────────────────────────────
row_ram() {
  local total used avail
  if [[ $os == Darwin ]]; then
    total=$(sysctl -n hw.memsize)
    local ps
    ps=$(vm_stat | awk '/page size of/ {print $8}')
    # Used = app (active) + wired + compressed, as Activity Monitor counts it.
    used=$(vm_stat | awk -v ps="$ps" '
      /^Pages active/                 {a=$3}
      /^Pages wired down/             {w=$4}
      /^Pages occupied by compressor/ {c=$5}
      END {printf "%.0f", (a + w + c) * ps}')
    dbg "mac ram total=$total used=$used pagesize=$ps"
  else
    local kb_total kb_avail
    kb_total=$(awk '/^MemTotal/ {print $2}' /proc/meminfo)
    kb_avail=$(awk '/^MemAvailable/ {print $2}' /proc/meminfo)
    [[ -z $kb_avail ]] && kb_avail=$(awk '/^(MemFree|Buffers|Cached):/ {s+=$2} END {print s}' /proc/meminfo)
    total=$(( kb_total * 1024 )); used=$(( (kb_total - kb_avail) * 1024 ))
    dbg "linux ram total_kb=$kb_total avail_kb=$kb_avail"
  fi
  avail=$(( total - used ))
  local p; p=$(pct "$used" "$total")
  printf '%s %s%%  %s of %s%s%s free' "$(gauge_line "$style" "$width" "$p")" "$p" "$(gb "$used")" "$(gb "$total")" "$sep" "$(gb "$avail")"
}

# ───────────────────────────── Disk ─────────────────────────────
row_disk() {
  local size avail used p
  read -r size avail < <(df -k "$vol" | awk 'NR==2 {print $2 * 1024, $4 * 1024}')
  used=$(( size - avail ))
  p=$(pct "$used" "$size")
  dbg "disk vol=$vol size=$size avail=$avail"
  printf '%s %s%%  %s of %s%s%s free' "$(gauge_line "$style" "$width" "$p")" "$p" "$(gbd "$used")" "$(gbd "$size")" "$sep" "$(gbd "$avail")"
}

# ───────────────────────────── Load ─────────────────────────────
# Bar = 1-minute load as a share of core count (100% = every core busy).
# Trailing glyphs show the trend, oldest -> newest, left to right:  15m ▅ 5m ▅ 1m ▅
row_load() {
  local l1 l5 l15 cores
  cores=$(ncores)
  if [[ $os == Darwin ]]; then
    read -r l1 l5 l15 < <(sysctl -n vm.loadavg | tr -d '{}')
  else
    read -r l1 l5 l15 _ < /proc/loadavg
  fi
  dbg "load $l1 $l5 $l15 cores=$cores"
  local p1 p5 p15
  p1=$(awk -v l="$l1" -v c="$cores" 'BEGIN{printf "%d", l*100/c + 0.5}')
  p5=$(awk -v l="$l5" -v c="$cores" 'BEGIN{printf "%d", l*100/c + 0.5}')
  p15=$(awk -v l="$l15" -v c="$cores" 'BEGIN{printf "%d", l*100/c + 0.5}')
  printf '%s %s%%  %s of %s cores%s15m %s 5m %s 1m %s' \
    "$(gauge_line "$style" "$width" "$p1")" "$p1" "$l1" "$cores" "$sep" \
    "$(gauge_spark "$p15")" "$(gauge_spark "$p5")" "$(gauge_spark "$p1")"
}

# ───────────────────────────── output ─────────────────────────────
emit() {  # LABEL FUNC
  local v; v=$("$2")
  [[ -z $v ]] && return 0
  if [[ -n $row ]]; then printf '%s\n' "$v"; else printf '%-5s %s\n' "$1" "$v"; fi
}

case $row in
  "")   emit CPU row_cpu; emit GPU row_gpu; emit RAM row_ram; emit Disk row_disk; emit Load row_load ;;
  cpu)  emit CPU row_cpu ;;
  gpu)  emit GPU row_gpu ;;
  ram)  emit RAM row_ram ;;
  disk) emit Disk row_disk ;;
  load) emit Load row_load ;;
  *)    echo "sysinfo: unknown row '$row' (cpu gpu ram disk load)" >&2; exit 2 ;;
esac
