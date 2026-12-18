#!/usr/bin/env bash
# tuner.sh - automatic GPU frequency/voltage tuning.
#
# Usage: sudo tuner.sh "<MHz>:<mV> <MHz>:<mV> ..." [minutes]    (default 4 min each)
#   e.g. sudo tuner.sh "2100:920 2100:910 2150:960" 4
#
# For each pair: applies it with overclock.sh, runs cutest, logs errors,
# temperature, power and fan speed to gpu-tuning.log (next to this script, or
# in $TUNER_LOG). After a failing test, the remaining pairs at that same
# frequency are skipped.
#
# Remember: passing cutest is NOT enough for games. See docs/gpu-tuning.md.
set -u
here=$(cd "$(dirname "$0")" && pwd)
LOG=${TUNER_LOG:-$here/gpu-tuning.log}
pairs=${1:-}; minutes=${2:-4}
[ -n "$pairs" ] || { sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
[ "$EUID" -eq 0 ] || { echo "Run with sudo" >&2; exit 1; }

gpu=$(dirname "$(grep -l amdgpu /sys/class/hwmon/hwmon*/name | head -1)")
fan=$(dirname "$(grep -lE 'nct668' /sys/class/hwmon/hwmon*/name | head -1)")
sens=$(mktemp)
trap 'rm -f "$sens"; kill "${mon:-0}" 2>/dev/null' EXIT

fail_freq=""
for pair in $pairs; do
  f=${pair%:*}; v=${pair#*:}
  [ "$f" = "$fail_freq" ] && continue
  "$here/overclock.sh" "$f" "$v" > /dev/null || { echo "apply failed: $f $v" >> "$LOG"; exit 1; }
  echo "$(date +%T) START $f MHz $v mV ($minutes min)" >> "$LOG"; sync

  # Background sampler: running max of temperature/power, mean fan speed.
  (
    tmax=0; pmax=0; fsum=0; n=0
    while true; do
      t=$(( $(cat "$gpu/temp1_input") / 1000 )); p=$(( $(cat "$gpu/power1_average") / 1000000 ))
      fp=$(( $(cat "$fan/pwm2") * 100 / 255 ))
      [ "$t" -gt "$tmax" ] && tmax=$t; [ "$p" -gt "$pmax" ] && pmax=$p
      fsum=$((fsum + fp)); n=$((n + 1))
      echo "$tmax $pmax $((fsum / n))" > "$sens"; sleep 5
    done
  ) & mon=$!

  out=$(RUSTICL_ENABLE=radeonsi "$here/cutest" "$minutes" 2>/dev/null); rc=$?
  kill "$mon" 2>/dev/null; wait "$mon" 2>/dev/null
  read -r tmax pmax favg < "$sens"
  tflops=$(echo "$out" | grep -oE '^Throughput FP32 : [0-9.]+' | grep -oE '[0-9.]+$')
  errs=$(echo "$out" | grep -oE '[0-9]+ wrong values' | tail -1 | grep -oE '^[0-9]+')
  echo "$(date +%T) RESULT $f MHz $v mV : errors=${errs:-?} rc=$rc  Tmax=${tmax}C  Pmax=${pmax}W  fan_avg=${favg}%  ${tflops}TFLOPS" >> "$LOG"; sync
  [ "$rc" != 0 ] && fail_freq=$f
  sleep 20   # cool-down between tests
done
echo "$(date +%T) DONE" >> "$LOG"
