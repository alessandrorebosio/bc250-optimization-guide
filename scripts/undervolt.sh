#!/usr/bin/env bash
# undervolt.sh - set the GPU voltage at 2000 MHz for cyan-skillfish-governor-smu.
#
# Usage:  sudo undervolt.sh <mV>      e.g. 940   (allowed range: 850-1000)
#         sudo undervolt.sh restore   go back to the original config
#
# The first run saves the current config as <config>.original. Every later run
# starts from that backup, so it ALSO REMOVES any overclock point: run
# overclock.sh again afterwards.
#
# Test hooks (used by tests/run.sh, not needed in normal use):
#   GOVERNOR_CONFIG   path of the governor config (default: /etc/...)
#   SKIP_RESTART=1    do not restart the governor service
#   ALLOW_NON_ROOT=1  do not require root
set -euo pipefail

CONFIG=${GOVERNOR_CONFIG:-/etc/cyan-skillfish-governor-smu/config.toml}
BACKUP=$CONFIG.original

[ "${ALLOW_NON_ROOT:-0}" = 1 ] || [ "$EUID" -eq 0 ] || { echo "Run with sudo" >&2; exit 1; }
[ $# -eq 1 ] || { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
[ -f "$BACKUP" ] || cp "$CONFIG" "$BACKUP"

if [ "$1" = restore ]; then
  cp "$BACKUP" "$CONFIG"
else
  mv_=$1
  [[ "$mv_" =~ ^[0-9]+$ ]] && [ "$mv_" -ge 850 ] && [ "$mv_" -le 1000 ] || { echo "Voltage must be 850-1000 mV" >&2; exit 1; }
  # Set 2000 MHz to the requested voltage and cap every lower point at it,
  # so the frequency/voltage curve stays monotonic.
  awk -v V="$mv_" '
    /^\[\[safe-points\]\]/ { sp = 1 }
    sp && /^frequency *=/  { f = $3 }
    sp && /^voltage *=/    { v = $3; if (f == 2000) v = V; else if (v > V) v = V; print "voltage = " v; next }
    { print }' "$BACKUP" > "$CONFIG"
fi

[ "${SKIP_RESTART:-0}" = 1 ] || systemctl restart cyan-skillfish-governor-smu
echo "Active curve:"
awk '/^\[\[safe-points\]\]/{sp=1} sp&&/^frequency/{f=$3} sp&&/^voltage/{print "  " f " MHz -> " $3 " mV"}' "$CONFIG"
