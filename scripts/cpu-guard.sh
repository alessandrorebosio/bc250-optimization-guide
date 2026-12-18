#!/usr/bin/env bash
# cpu-guard.sh - at boot, switch off the unlocked (unverified) CPU cores.
#
# Cores 3 and 7 are the two extra cores unlocked on the BC-250. They are put
# offline unless listed in ALLOWED_CORES in /etc/bc250-cpu.conf, e.g.:
#     ALLOWED_CORES="7"        (empty or missing = both stay off)
#
# Also writes /run/bc250-cpumap ("<cpu number> <core_id>" per line), which
# cpu-core-test.sh reads.
#
# Test hooks: CPU_SYSFS (default /sys/devices/system/cpu), CPU_CONF
# (default /etc/bc250-cpu.conf), CPU_MAP (default /run/bc250-cpumap).
set -u
CPU_SYSFS=${CPU_SYSFS:-/sys/devices/system/cpu}
CPU_CONF=${CPU_CONF:-/etc/bc250-cpu.conf}
MAP=${CPU_MAP:-/run/bc250-cpumap}

ALLOWED_CORES=""
# shellcheck disable=SC1090
[ -f "$CPU_CONF" ] && . "$CPU_CONF"

if [ ! -s "$MAP" ]; then
  for c in "$CPU_SYSFS"/cpu[0-9]*; do
    echo "${c##*cpu} $(cat "$c/topology/core_id")"
  done > "$MAP"
fi

while read -r n core; do
  [ "$n" = 0 ] && continue
  cpu=$CPU_SYSFS/cpu$n
  case "$core" in
    3|7)
      if [[ " $ALLOWED_CORES " == *" $core "* ]]; then
        echo 1 > "$cpu/online"
      else
        echo 0 > "$cpu/online"
        echo "cpu$n (core $core) switched off"
      fi ;;
  esac
done < "$MAP"
