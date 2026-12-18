#!/usr/bin/env bash
# fan-curve.sh - GPU-temperature fan curve for the BC-250 (no GUI needed).
#
# Reads the GPU temperature and drives the "Pump Fan" header (pwm2 of the
# NCT6686/NCT6687 Super I/O). Points are "temp_C:percent", interpolated
# linearly. Speed rises immediately and falls at most 2 % per cycle to avoid
# hunting. On exit, control is handed back to the BIOS.
#
# This is an ALTERNATIVE to CoolerControl: never run both at the same time.
# Override the curve with:  FAN_CURVE="50:40 65:60 72:80 78:100" fan-curve.sh
set -u

CURVE=${FAN_CURVE:-"50:40 65:60 72:80 78:100"}
INTERVAL=${FAN_INTERVAL:-2}

# curve_percent <temp_C> -> prints the fan percentage for that temperature.
curve_percent() {
  local t=$1 p=100 prev_t="" prev_p="" pt ct cp
  for pt in $CURVE; do
    ct=${pt%:*}; cp=${pt#*:}
    if [ "$t" -le "$ct" ]; then
      if [ -z "$prev_t" ]; then
        p=$cp
      else
        p=$(( prev_p + (cp - prev_p) * (t - prev_t) / (ct - prev_t) ))
      fi
      break
    fi
    prev_t=$ct; prev_p=$cp
  done
  echo "$p"
}

find_hwmon() {
  local h
  for h in /sys/class/hwmon/hwmon*; do
    [ "$(cat "$h/name")" = "$1" ] && { echo "$h"; return; }
  done
}

main() {
  local gpu fan pwm t p current=0
  gpu=$(find_hwmon amdgpu)
  fan=$(find_hwmon nct6686); [ -n "$fan" ] || fan=$(find_hwmon nct6687)
  [ -n "$gpu" ] && [ -n "$fan" ] || { echo "hwmon devices not found" >&2; exit 1; }
  pwm=$fan/pwm2
  trap 'echo 2 > "${pwm}_enable"; exit 0' EXIT INT TERM   # give control back to the BIOS
  echo 1 > "${pwm}_enable"
  while true; do
    # If the read fails assume 99 °C so the fans go to 100 %.
    t=$(( $(cat "$gpu/temp1_input" 2>/dev/null || echo 99000) / 1000 ))
    p=$(curve_percent "$t")
    if [ "$p" -lt "$current" ]; then
      p=$(( current - 2 > p ? current - 2 : p ))
    fi
    current=$p
    echo $(( p * 255 / 100 )) > "$pwm"
    sleep "$INTERVAL"
  done
}

# Run only when executed, not when sourced (tests source this file).
if [ "${BASH_SOURCE[0]}" = "$0" ]; then main; fi
