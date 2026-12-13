#!/usr/bin/env bash
# osline.sh — one-line OS summary with a "needs updates" flag.
#
#   macOS    macOS Sequoia 15.6.1 ⚠ 15.8.3 available (27.2.1 also)
#   Ubuntu   Ubuntu 22.04.4 LTS · EC2 ⚠ 12 updates (3 security) ↻ reboot
#   Pi       Debian 12 (bookworm) · Raspberry Pi 4 Model B ⚠ 7 updates
#
# Update info is read from local caches only: no network, no sudo, fast.
# It therefore shows what the OS last found, not a live check.
# Works on macOS's stock bash 3.2 and on Linux bash.

usage() {
  cat <<'EOF'
usage: osline.sh [options]

  -c        force colour (default: colour only when stdout is a terminal)
  -n        never colour
  -u        skip the update check (just name + version)
  -e        omit the environment tag (EC2 / Raspberry Pi model)
  -r FILE   read FILE instead of /etc/os-release (for testing)
  -D        debug: print every fact detected, then the line
  -h        this help
EOF
}

color=auto check_updates=1 env_tag=1 osrel=/etc/os-release debug=0
while getopts "cnuer:Dh" o; do
  case $o in
    c) color=always ;; n) color=never ;; u) check_updates=0 ;; e) env_tag=0 ;;
    r) osrel=$OPTARG ;; D) debug=1 ;; h) usage; exit 0 ;; *) usage >&2; exit 2 ;;
  esac
done
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/colors.sh"
colors_init "$color"
dbg() { (( debug )) && printf 'debug: %s\n' "$*" >&2; return 0; }

line="" ; flags=""

# ───────────────────────────── macOS ─────────────────────────────
mac_line() {
  local v major name=""
  v=$(sw_vers -productVersion)
  major=${v%%.*}
  case $major in
    26) name=Tahoe ;;   15) name=Sequoia ;; 14) name=Sonoma ;;
    13) name=Ventura ;; 12) name=Monterey ;; 11) name="Big Sur" ;;
  esac
  line="macOS${name:+ $name} $v"
  dbg "mac version=$v major=$major name=$name"
  (( check_updates )) || return 0

  # softwareupdate's cache of recommended updates: last time macOS checked.
  local same="" other="" u
  while read -r u; do
    [[ -z $u ]] && continue
    if [[ ${u%%.*} == "$major" ]]; then : "${same:=$u}"; else : "${other:=$u}"; fi
  done < <(defaults read /Library/Preferences/com.apple.SoftwareUpdate RecommendedUpdates 2>/dev/null |
           awk -F'= ' '/"Display Name" = "?macOS/ {gsub(/[";]/,"",$2); n=split($2,a," "); print a[n]}')
  dbg "mac pending same-major=$same other-major=$other"
  [[ -n $same  ]] && flags+=" ${yellow}⚠ ${same} available${reset}"
  [[ -n $other ]] && flags+=" ${yellow}${same:+(}${other} also${same:+)}${reset}"
  return 0
}

# ───────────────────────────── Linux ─────────────────────────────
file_age_days() {   # age of a file in whole days, empty if missing
  local m; m=$(stat -c %Y "$1" 2>/dev/null) || return 0
  echo $(( ( $(date +%s) - m ) / 86400 ))
}

linux_line() {
  local pretty=""
  if [[ -r $osrel ]]; then
    pretty=$( . "$osrel" 2>/dev/null; echo "${PRETTY_NAME:-${NAME:-Linux} ${VERSION_ID:-}}" )
  else
    pretty="Linux $(uname -r)"
  fi
  pretty=${pretty/GNU\/Linux /}          # "Debian GNU/Linux 12" -> "Debian 12"
  line=$pretty
  dbg "linux pretty=$pretty (from $osrel)"

  # Environment tag: Raspberry Pi model, or EC2.
  if (( env_tag )); then
    local tag="" model="" vendor="" hv=""
    if [[ -r /proc/device-tree/model ]]; then
      model=$(tr -d '\0' < /proc/device-tree/model)
      model=${model% Rev *}              # drop " Rev 1.4"
      dbg "device-tree model=$model"
      [[ $model == Raspberry* ]] && tag=$model
    fi
    if [[ -z $tag ]]; then
      vendor=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)
      hv=$(head -c 3 /sys/hypervisor/uuid 2>/dev/null)
      dbg "dmi sys_vendor=$vendor hypervisor-uuid-prefix=$hv"
      [[ $vendor == "Amazon EC2" || $hv == ec2 ]] && tag=EC2
    fi
    [[ -n $tag ]] && line+=" ${faint}· ${tag}${reset}"
  fi

  (( check_updates )) || return 0

  local n="" sec=""
  if [[ -x /usr/lib/update-notifier/apt-check ]]; then
    # Ubuntu: prints "<total>;<security>" on stderr.
    local out; out=$(/usr/lib/update-notifier/apt-check 2>&1 | tail -1)
    dbg "apt-check output=$out"
    if [[ $out == *\;* ]]; then n=${out%%;*}; sec=${out##*;}; fi
  elif command -v apt-get >/dev/null 2>&1; then
    # Debian / Raspberry Pi OS: simulate an upgrade against the current lists.
    local sim; sim=$(apt-get -s -o Debug::NoLocking=1 dist-upgrade 2>/dev/null | grep '^Inst ')
    n=$(printf '%s' "$sim" | grep -c .)
    sec=$(printf '%s' "$sim" | grep -ci 'security')
    dbg "apt-get sim: total=$n security=$sec"
  elif command -v dnf >/dev/null 2>&1 || command -v yum >/dev/null 2>&1; then
    # Amazon Linux / Fedora / RHEL: -C = cache only, so no network.
    local pm=dnf; command -v dnf >/dev/null 2>&1 || pm=yum
    local out; out=$($pm -q -C check-update 2>/dev/null)
    [[ $? -eq 100 ]] && n=$(printf '%s\n' "$out" | awk 'NF==3 && $1 !~ /^(Obsoleting|Security:)/' | wc -l | tr -d ' ')
    dbg "$pm cache-only check: total=$n"
  fi

  if [[ -n $n && $n -gt 0 ]]; then
    local word="updates"; (( n == 1 )) && word="update"
    local secs=""
    [[ -n $sec && $sec -gt 0 ]] && secs=" (${red}${sec} security${yellow})"
    flags+=" ${yellow}⚠ ${n} ${word}${secs}${reset}"
  fi

  # Staleness: if the package lists are old, "0 updates" means little.
  local age
  age=$(file_age_days /var/lib/apt/periodic/update-success-stamp)
  [[ -z $age ]] && age=$(file_age_days /var/cache/dnf/expire_cache)
  dbg "package list age days=${age:-unknown}"
  [[ -n $age && $age -ge 7 ]] && flags+=" ${faint}(lists ${age}d old)${reset}"

  [[ -e /var/run/reboot-required ]] && flags+=" ${yellow}↻ reboot${reset}"
  return 0
}

case $(uname -s) in
  Darwin) mac_line ;;
  Linux)  linux_line ;;
  *)      line="$(uname -sr)" ;;
esac

printf '%s%s\n' "$line" "$flags"
