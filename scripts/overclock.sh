#!/usr/bin/env bash
# overclock.sh - add a point above 2000 MHz to the GPU curve and raise the maximum.
#
# Usage:  sudo overclock.sh <MHz> <mV>   e.g. 2100 1000   (2001-2400 MHz, 880-1100 mV)
#         sudo overclock.sh restore      back to a 2000 MHz maximum
#
# Any previous point above 2000 MHz is removed first. The config before the
# change is saved as <config>.pre-oc.
#
# Test hooks: GOVERNOR_CONFIG, SKIP_RESTART=1, ALLOW_NON_ROOT=1 (see undervolt.sh).
set -euo pipefail

CONFIG=${GOVERNOR_CONFIG:-/etc/cyan-skillfish-governor-smu/config.toml}

[ "${ALLOW_NON_ROOT:-0}" = 1 ] || [ "$EUID" -eq 0 ] || { echo "Run with sudo" >&2; exit 1; }
[ $# -ge 1 ] || { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

if [ "$1" = restore ]; then
  freq=2000; volt=""
else
  [ $# -eq 2 ] || { echo "Usage: overclock.sh <MHz> <mV> | restore" >&2; exit 1; }
  freq=$1; volt=$2
  [[ "$freq" =~ ^[0-9]+$ ]] && [ "$freq" -gt 2000 ] && [ "$freq" -le 2400 ] || { echo "Frequency must be 2001-2400 MHz" >&2; exit 1; }
  [[ "$volt" =~ ^[0-9]+$ ]] && [ "$volt" -ge 880 ] && [ "$volt" -le 1100 ] || { echo "Voltage must be 880-1100 mV" >&2; exit 1; }
fi

cp "$CONFIG" "$CONFIG.pre-oc"
# Drop active points above 2000 MHz and set the new maximum.
awk -v F="$freq" '
  /^\[\[safe-points\]\]/ { hold = $0; next }
  hold != "" && /^frequency *=/ { if ($3 > 2000) { skip = 1; hold = ""; next } print hold; hold = "" }
  skip && /^voltage *=/ { skip = 0; next }
  /^\[frequency-range\]/ { fr = 1 }
  fr && /^max *=/ { print "max = " F "   # MHz"; fr = 0; next }
  { print }' "$CONFIG.pre-oc" > "$CONFIG"
[ -z "$volt" ] || printf '\n[[safe-points]]\nfrequency = %s\nvoltage = %s\n' "$freq" "$volt" >> "$CONFIG"

[ "${SKIP_RESTART:-0}" = 1 ] || systemctl restart cyan-skillfish-governor-smu
echo "Max: $(awk '/^\[frequency-range\]/{f=1} f&&/^max/{print $3; exit}' "$CONFIG") MHz"
echo "Active curve:"
awk '/^\[\[safe-points\]\]/{sp=1} sp&&/^frequency/{f=$3} sp&&/^voltage/{print "  " f " MHz -> " $3 " mV"}' "$CONFIG"
