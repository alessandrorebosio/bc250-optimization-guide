#!/usr/bin/env bash
# cpu-autounlock.sh - at power-on, unlock the extra CPU cores and reboot ONCE.
#
# The unlock is volatile: it is written to the SMU and takes effect on the next
# reboot. Anti-loop: a marker file records the attempt; if the cores are still
# missing after the reboot, the script gives up and the system stays at 6 cores.
#
# Test hooks: CPU_SYSFS, STATE_FILE, UNLOCK_CMD, REBOOT_CMD, MIN_THREADS.
set -u
CPU_SYSFS=${CPU_SYSFS:-/sys/devices/system/cpu}
STATE_FILE=${STATE_FILE:-/var/lib/bc250-cpu-unlock.attempt}
UNLOCK_CMD=${UNLOCK_CMD:-/usr/local/bin/bc250-cu-live-manager --yes cpu-unlock}
REBOOT_CMD=${REBOOT_CMD:-systemctl reboot}
MIN_THREADS=${MIN_THREADS:-16}   # 8 cores x 2 threads when fully unlocked

present=$(find "$CPU_SYSFS" -maxdepth 1 -name 'cpu[0-9]*' | wc -l)
if [ "$present" -ge "$MIN_THREADS" ]; then
  rm -f "$STATE_FILE"
  echo "unlocked cores present ($present threads)"
  exit 0
fi
if [ -e "$STATE_FILE" ]; then
  rm -f "$STATE_FILE"
  echo "unlock did not take effect after reboot: staying at 6 cores"
  exit 0
fi

touch "$STATE_FILE"; sync
# shellcheck disable=SC2086
if $UNLOCK_CMD; then
  echo "unlock written, rebooting"; sync
  $REBOOT_CMD
else
  rm -f "$STATE_FILE"
  echo "unlock failed: staying at 6 cores"
fi
