#!/usr/bin/env bash

ip=$(comb g.f '{{ip}} '  network)

IFS=' ' 
uptime=$(comb g.f '{{days}}d {{hours}}h {{minutes}}m' uptime)

hostname=$(comb g hostname)

printf "Uptime:   %s\n" $uptime
printf "IP: $ip"
printf "
