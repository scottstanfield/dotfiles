#!/usr/bin/env bash

. "$(dirname "$0")/colors.sh"
colors_init always
h3="$reset$bold$magenta"
h2="$reset$bold$yellow"
h1="$reset$bold$green"
p1="$reset"

eval "$(comb init bash)"
comb_into ip get network.ip
comb_into up g.f '{{days}}d {{hours}}h {{minutes}}m' uptime
comb_into ho get hostname.short
kernel=$(uname -r)
here=$(dirname "$0")
osline=$("$here/osline.sh" -c)
cpu=$("$here/sysinfo.sh" -c -r cpu)
gpu=$("$here/sysinfo.sh" -c -r gpu)
ram=$("$here/sysinfo.sh" -c -r ram)
disk=$("$here/sysinfo.sh" -c -r disk)
load=$("$here/sysinfo.sh" -c -r load)
gpuline=""; [[ -n $gpu ]] && gpuline="${h2} · GPU        ${r}${gpu}"$'\n'

cat <<EOF

${h2} · IP         ${r}${ip}
${h2} · Kernel     ${r}${kernel}
${h2} · OS         ${r}${osline}
${h2} · CPU        ${r}${cpu}
${gpuline}${h2} · RAM        ${r}${ram}
${h2} · Disk       ${r}${disk}
${h2} · Load       ${r}${load}
${h2} · Uptime     ${r}${up}
${h1} ○ Hostname   ${h3}${ho}${r}

EOF
