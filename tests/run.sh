#!/usr/bin/env bash
# Offline test suite: exercises the logic of the scripts against fixtures and
# fake sysfs trees. It needs no BC-250, no root and no systemd.
# It cannot prove hardware stability: see docs/ for how that was tested.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
FIX=$ROOT/tests/fixtures
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
pass=0; fail=0

ok()   { pass=$((pass + 1)); printf '  ok   %s\n' "$1"; }
bad()  { fail=$((fail + 1)); printf '  FAIL %s\n' "$1"; }
check() { # check <description> <command...>
  local d=$1; shift
  if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi
}
check_not() { local d=$1; shift; if "$@" >/dev/null 2>&1; then bad "$d"; else ok "$d"; fi; }
volt_at() { awk -v F="$2" '/^frequency/{f=$3} /^voltage/{if(f==F)print $3}' "$1"; }
export ALLOW_NON_ROOT=1 SKIP_RESTART=1

echo "undervolt.sh"
export GOVERNOR_CONFIG=$WORK/gov.toml
cp "$FIX/governor-stock.toml" "$GOVERNOR_CONFIG"
"$ROOT/scripts/undervolt.sh" 920 >/dev/null
[ "$(volt_at "$GOVERNOR_CONFIG" 2000)" = 920 ] && ok "sets 2000 MHz to 920 mV" || bad "sets 2000 MHz to 920 mV"
[ "$(volt_at "$GOVERNOR_CONFIG" 1850)" = 920 ] && ok "caps lower points at the new voltage" || bad "caps lower points"
[ "$(volt_at "$GOVERNOR_CONFIG" 1000)" = 800 ] && ok "leaves points below the cap untouched" || bad "leaves low points untouched"
"$ROOT/scripts/undervolt.sh" restore >/dev/null
check "restore returns the original config" cmp "$GOVERNOR_CONFIG" "$FIX/governor-stock.toml"
check_not "rejects 800 mV (below range)" "$ROOT/scripts/undervolt.sh" 800
check_not "rejects non-numeric input" "$ROOT/scripts/undervolt.sh" abc
check "config unchanged after rejected input" cmp "$GOVERNOR_CONFIG" "$FIX/governor-stock.toml"

echo "overclock.sh"
cp "$FIX/governor-stock.toml" "$GOVERNOR_CONFIG"
"$ROOT/scripts/overclock.sh" 2100 1000 >/dev/null
[ "$(volt_at "$GOVERNOR_CONFIG" 2100)" = 1000 ] && ok "adds the 2100 MHz / 1000 mV point" || bad "adds the OC point"
grep -q '^max = 2100' "$GOVERNOR_CONFIG" && ok "raises the max frequency" || bad "raises max"
"$ROOT/scripts/overclock.sh" 2150 960 >/dev/null
[ -z "$(volt_at "$GOVERNOR_CONFIG" 2100)" ] && [ "$(volt_at "$GOVERNOR_CONFIG" 2150)" = 960 ] \
  && ok "replaces the previous OC point" || bad "replaces the previous OC point"
"$ROOT/scripts/overclock.sh" restore >/dev/null
grep -q '^max = 2000' "$GOVERNOR_CONFIG" && [ -z "$(volt_at "$GOVERNOR_CONFIG" 2150)" ] \
  && ok "restore drops OC points and resets max" || bad "restore"
[ "$(volt_at "$GOVERNOR_CONFIG" 2000)" = 960 ] && ok "restore keeps the 2000 MHz point" || bad "restore keeps 2000 point"
check_not "rejects 2500 MHz" "$ROOT/scripts/overclock.sh" 2500 1000
check_not "rejects 2100 MHz at 500 mV" "$ROOT/scripts/overclock.sh" 2100 500
echo "  (shipped config)"
cp "$ROOT/config/etc/cyan-skillfish-governor-smu.config.toml" "$GOVERNOR_CONFIG"
"$ROOT/scripts/overclock.sh" restore >/dev/null
grep -q '^max = 2000' "$GOVERNOR_CONFIG" && [ -z "$(volt_at "$GOVERNOR_CONFIG" 2100)" ] \
  && ok "restore works on the shipped 2100/1000 config" || bad "restore on shipped config"
"$ROOT/scripts/overclock.sh" 2100 1000 >/dev/null
[ "$(volt_at "$GOVERNOR_CONFIG" 2100)" = 1000 ] && ok "re-applying 2100/1000 round-trips" || bad "round-trip"
unset GOVERNOR_CONFIG

echo "fan-curve.sh"
# shellcheck disable=SC1091
. "$ROOT/scripts/fan-curve.sh"
CURVE="50:40 65:60 72:80 78:100"
[ "$(curve_percent 30)" = 40 ]  && ok "below first point -> first percentage" || bad "below first point"
[ "$(curve_percent 50)" = 40 ]  && ok "on the first point" || bad "on first point"
[ "$(curve_percent 57)" = 49 ]  && ok "interpolates between points" || bad "interpolation"
[ "$(curve_percent 72)" = 80 ]  && ok "on an inner point" || bad "inner point"
[ "$(curve_percent 90)" = 100 ] && ok "above the last point -> 100 %" || bad "above last point"

echo "cpu-guard.sh"
SYS=$WORK/cpu; mkdir -p "$SYS"
for n in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  mkdir -p "$SYS/cpu$n/topology"; echo 1 > "$SYS/cpu$n/online"
  echo $(( n % 8 )) > "$SYS/cpu$n/topology/core_id"
done
export CPU_SYSFS=$SYS CPU_MAP=$WORK/cpumap CPU_CONF=$WORK/cpu.conf
: > "$CPU_CONF"
"$ROOT/scripts/cpu-guard.sh" >/dev/null
off=""; for n in 3 7 11 15; do [ "$(cat "$SYS/cpu$n/online")" = 0 ] && off="$off$n,"; done
[ "$off" = "3,7,11,15," ] && ok "no allowed cores: every thread of core 3 and 7 goes offline" || bad "guard default ($off)"
[ "$(cat "$SYS/cpu1/online")" = 1 ] && ok "normal cores stay online" || bad "normal cores"
echo 'ALLOWED_CORES="7"' > "$CPU_CONF"
"$ROOT/scripts/cpu-guard.sh" >/dev/null
[ "$(cat "$SYS/cpu7/online")" = 1 ] && [ "$(cat "$SYS/cpu3/online")" = 0 ] && ok "ALLOWED_CORES=7 brings core 7 back, keeps 3 off" || bad "ALLOWED_CORES"
echo 'ALLOWED_CORES="3 7"' > "$CPU_CONF"
"$ROOT/scripts/cpu-guard.sh" >/dev/null
on=0; for n in 3 7 11 15; do [ "$(cat "$SYS/cpu$n/online")" = 1 ] && on=$((on + 1)); done
[ "$on" = 4 ] && ok "ALLOWED_CORES=\"3 7\" keeps all 8 cores (16 threads) online" || bad "ALLOWED_CORES 3 7"
unset CPU_SYSFS CPU_MAP CPU_CONF

echo "cpu-status.sh"
echo 'ALLOWED_CORES="7"' > "$WORK/st.conf"
cp /dev/null "$WORK/st.map"; for n in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do echo "$n $(( n % 8 ))" >> "$WORK/st.map"; done
for n in 3 11; do echo 0 > "$SYS/cpu$n/online" 2>/dev/null; done
printf '10:00:00 START core=3 cpu=3,11 10min\n10:11:00 START core=7 cpu=7,15 10min\n10:21:00 RESULT core=7 rc=0 error_lines=0 mce=0 temp=60C\n' > "$WORK/st.log"
out=$(CPU_SYSFS="$SYS" CPU_MAP="$WORK/st.map" CPU_CONF="$WORK/st.conf" TEST_LOG="$WORK/st.log" "$ROOT/scripts/cpu-status.sh" 2>&1)
echo "$out" | grep -E '^3 +3,11 +unlocked \(not allowed\) +OFF +started, no result' >/dev/null && ok "core 3 reported OFF, not allowed, test never finished" || bad "status core 3: $out"
echo "$out" | grep -E '^7 +7,15 +unlocked \(allowed\) +ON +core=7 rc=0' >/dev/null && ok "core 7 reported ON, allowed, with its test result" || bad "status core 7"
echo "$out" | grep -qE '^1 +1,9 +factory +ON' && ok "factory core listed as ON" || bad "status factory core"
echo "$out" | grep -q '7 cores / 14 threads online' && ok "summary counts cores and threads" || bad "status summary"

echo "cpu-autounlock.sh"
SYS=$WORK/au; mkdir -p "$SYS"; for n in 0 1 2 3 4 5 6 7 8 9 10 11; do mkdir -p "$SYS/cpu$n"; done   # 12 threads = locked
export CPU_SYSFS=$SYS STATE_FILE=$WORK/attempt REBOOT_CMD="touch $WORK/rebooted" UNLOCK_CMD="touch $WORK/unlocked"
"$ROOT/scripts/cpu-autounlock.sh" >/dev/null
[ -e "$WORK/unlocked" ] && [ -e "$WORK/rebooted" ] && [ -e "$STATE_FILE" ] && ok "locked: unlocks, marks the attempt and reboots" || bad "first boot flow"
rm -f "$WORK/unlocked" "$WORK/rebooted"
"$ROOT/scripts/cpu-autounlock.sh" >/dev/null
[ ! -e "$WORK/unlocked" ] && [ ! -e "$WORK/rebooted" ] && [ ! -e "$STATE_FILE" ] && ok "still locked after a reboot: gives up, no reboot loop" || bad "anti-loop"
export UNLOCK_CMD=false
"$ROOT/scripts/cpu-autounlock.sh" >/dev/null
[ ! -e "$WORK/rebooted" ] && [ ! -e "$STATE_FILE" ] && ok "unlock command fails: no reboot, marker cleared" || bad "unlock failure"
for n in 12 13 14 15; do mkdir -p "$SYS/cpu$n"; done
export UNLOCK_CMD="touch $WORK/unlocked"
touch "$STATE_FILE"
"$ROOT/scripts/cpu-autounlock.sh" >/dev/null
[ ! -e "$WORK/unlocked" ] && [ ! -e "$WORK/rebooted" ] && [ ! -e "$STATE_FILE" ] && ok "16 threads present: does nothing and clears marker" || bad "already unlocked"
unset CPU_SYSFS STATE_FILE REBOOT_CMD UNLOCK_CMD

echo "install-cu-manager.sh"
printf 'not the real script\n' > "$WORK/fake.sh"
check_not "refuses a download with a wrong checksum" env SKIP_ROOT_CHECK=1 DEST="$WORK/out" URL="file://$WORK/fake.sh" "$ROOT/scripts/install-cu-manager.sh"
[ ! -e "$WORK/out" ] && ok "nothing installed after checksum failure" || bad "nothing installed"

echo "static checks"
check "cutest.c compiles (syntax, -Wall -Wextra)" gcc -fsyntax-only -Wall -Wextra "$ROOT/src/cutest.c"
for f in "$ROOT"/scripts/*.sh "$ROOT/tests/run.sh"; do check "bash -n $(basename "$f")" bash -n "$f"; done
check "coolercontrol profile is valid JSON" python3 -c "import json,sys; json.load(open('$ROOT/config/home/coolercontrol-fan-profile.json'))"
if python3 -c "import tomllib" 2>/dev/null; then
  for t in cyan-skillfish-governor-smu.config.toml scx_loader.toml; do
    check "$t is valid TOML" python3 -c "import tomllib; tomllib.load(open('$ROOT/config/etc/$t','rb'))"
  done
else
  echo "  skip TOML validation (needs Python >= 3.11)"
fi
for s in "$ROOT"/systemd/*.service; do
  check "$(basename "$s") has [Unit] [Service] [Install]" grep -q '^\[Install\]' "$s"
  check "$(basename "$s") ExecStart exists" grep -q '^ExecStart=' "$s"
done
check "no Italian leftovers in tracked text" bash -c "! grep -rniE 'sbagliat|ventole|ripristina|avvertenza|lancia con' '$ROOT/scripts' '$ROOT/src' '$ROOT/systemd' '$ROOT/config' '$ROOT/results'"

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
