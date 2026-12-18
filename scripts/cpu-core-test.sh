#!/usr/bin/env bash
# cpu-core-test.sh - stress one CPU core (both threads) with result verification.
#
# Usage: sudo cpu-core-test.sh <core_id|all> [minutes]     (default 10 minutes)
#
# Brings the core's threads online, runs stress-ng with --verify, then appends
# a summary line to ~/bc250-tools/cpu-test.log (of the invoking user).
# Afterwards cpu-guard is re-run so cores that are not allowed go offline again.
#
# NOTE: the "error_lines" and "mce" counters are plain `grep` matches, not
# verdicts. Read them together with the exit code and the raw output
# (/tmp/cputest.out); see docs/cpu-cores.md.
set -u
core=${1:-}; minutes=${2:-10}
[ -n "$core" ] || { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
user=${SUDO_USER:-$USER}
home=$(getent passwd "$user" | cut -d: -f6)
log=$home/bc250-tools/cpu-test.log
mkdir -p "$(dirname "$log")"

cpus=()
while read -r n c; do
  if [ "$core" = all ] || [ "$c" = "$core" ]; then
    [ "$n" != 0 ] && echo 1 > "/sys/devices/system/cpu/cpu$n/online"
    cpus+=("$n")
  fi
done < /run/bc250-cpumap
list=$(IFS=,; echo "${cpus[*]}")

echo "$(date +%T) START core=$core cpu=$list ${minutes}min" >> "$log"; sync
if [ "$core" = all ]; then
  stress-ng --cpu 0 --cpu-method all --verify --timeout "${minutes}m" --metrics-brief > /tmp/cputest.out 2>&1; rc=$?
else
  stress-ng --cpu "${#cpus[@]}" --taskset "$list" --cpu-method all --verify --timeout "${minutes}m" --metrics-brief > /tmp/cputest.out 2>&1; rc=$?
fi
fails=$(grep -ciE 'fail|verif.*error' /tmp/cputest.out)
mce=$(journalctl -k --since "-$((minutes+1))min" -o cat | grep -ciE 'mce|machine check|hardware error')
temp=$(sensors -u k10temp-pci-00c3 2>/dev/null | awk '/temp1_input/{print int($2)}')
echo "$(date +%T) RESULT core=$core rc=$rc error_lines=$fails mce=$mce temp=${temp}C" >> "$log"; sync

[ "$core" != all ] && /usr/local/bin/bc250-cpu-guard > /dev/null
exit "$rc"
