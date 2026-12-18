#!/usr/bin/env bash
# cpu-status.sh - show which CPU cores/threads are on or off, which cores are
# the two unlocked ones (3 and 7), and what you have allowed to stay on.
#
# Usage: cpu-status.sh
#
# Reads /run/bc250-cpumap (written by cpu-guard at boot, so it also lists
# threads that are currently offline) and /etc/bc250-cpu.conf. If a test log
# exists (~/bc250-tools/cpu-test.log) the last result per core is shown.
#
# Test hooks: CPU_SYSFS, CPU_MAP, CPU_CONF, TEST_LOG.
set -u
CPU_SYSFS=${CPU_SYSFS:-/sys/devices/system/cpu}
CPU_MAP=${CPU_MAP:-/run/bc250-cpumap}
CPU_CONF=${CPU_CONF:-/etc/bc250-cpu.conf}
user_home=$HOME
[ -n "${SUDO_USER:-}" ] && user_home=$(getent passwd "$SUDO_USER" | cut -d: -f6)
TEST_LOG=${TEST_LOG:-$user_home/bc250-tools/cpu-test.log}

ALLOWED_CORES=""
# shellcheck disable=SC1090
[ -f "$CPU_CONF" ] && . "$CPU_CONF"

# Build "<cpu> <core_id>" list: prefer the boot-time map, else the live topology.
map=$(mktemp); trap 'rm -f "$map"' EXIT
if [ -s "$CPU_MAP" ]; then
  cp "$CPU_MAP" "$map"
else
  for c in "$CPU_SYSFS"/cpu[0-9]*; do
    [ -r "$c/topology/core_id" ] && echo "${c##*cpu} $(cat "$c/topology/core_id")"
  done > "$map"
  echo "note: $CPU_MAP missing (cpu-guard has not run); offline threads are not listed" >&2
fi

state() { # state <cpu> -> on|off
  local f=$CPU_SYSFS/cpu$1/online
  if [ ! -e "$f" ]; then echo on; elif [ "$(cat "$f")" = 1 ]; then echo on; else echo off; fi
}

printf '%-6s %-8s %-24s %-9s %s\n' CORE THREADS TYPE STATE "LAST TEST"
cores=$(awk '{print $2}' "$map" | sort -n | uniq)
total_on=0; cores_on=0
for core in $cores; do
  threads=""; on=0; n=0
  while read -r cpu cid; do
    [ "$cid" = "$core" ] || continue
    threads="$threads${threads:+,}$cpu"; n=$((n + 1))
    [ "$(state "$cpu")" = on ] && on=$((on + 1))
  done < "$map"
  case "$core" in
    3|7) type="unlocked" ;;
    *)   type="factory" ;;
  esac
  if [ "$on" = "$n" ]; then st=ON
  elif [ "$on" = 0 ]; then st=OFF
  else st=PARTIAL; fi
  extra=""
  if [ "$type" = unlocked ]; then
    if [[ " $ALLOWED_CORES " == *" $core "* ]]; then extra="allowed"; else extra="not allowed"; fi
  fi
  last=$(grep -E "RESULT core=$core " "$TEST_LOG" 2>/dev/null | tail -1 | sed 's/^[0-9:]* RESULT //')
  [ -n "$last" ] || last=$(grep -E "START core=$core " "$TEST_LOG" 2>/dev/null | tail -1 | sed 's/^[0-9:]* /started, no result (crash?): /')
  printf '%-6s %-8s %-24s %-9s %s\n' "$core" "$threads" "$type${extra:+ ($extra)}" "$st" "${last:--}"
  total_on=$((total_on + on)); [ "$st" != OFF ] && cores_on=$((cores_on + 1))
done
echo
echo "$cores_on cores / $total_on threads online (of $(awk '{print $2}' "$map" | sort -u | wc -l | tr -d ' ') cores known)"
echo "allowed unlocked cores in $CPU_CONF: ${ALLOWED_CORES:-none}"
