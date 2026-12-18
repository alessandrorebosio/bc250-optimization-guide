#!/usr/bin/env bash
# test-gpu.sh - run cutest for N minutes while logging GPU temperature, power,
# clock and voltage every 30 s.
#
# Usage: test-gpu.sh [minutes]     (default 10)
# Expects the `cutest` binary next to this script (see `make build`).
set -u
here=$(cd "$(dirname "$0")" && pwd)
hwmon=$(ls -d /sys/class/drm/card*/device/hwmon/hwmon* 2>/dev/null | head -1)
[ -n "$hwmon" ] || { echo "No amdgpu hwmon device found" >&2; exit 1; }
[ -x "$here/cutest" ] || { echo "cutest not found next to this script: run 'make build'" >&2; exit 1; }

(
  while true; do
    printf '%s  %s°C  %sW  %sMHz  %smV\n' "$(date +%T)" \
      $(( $(cat "$hwmon/temp1_input") / 1000 )) \
      $(( $(cat "$hwmon/power1_average") / 1000000 )) \
      $(( $(cat "$hwmon/freq1_input") / 1000000 )) \
      "$(cat "$hwmon/in0_input")"
    sleep 30
  done
) &
logger_pid=$!
trap 'kill $logger_pid 2>/dev/null' EXIT

RUSTICL_ENABLE=radeonsi "$here/cutest" "${1:-10}" 2>/dev/null
