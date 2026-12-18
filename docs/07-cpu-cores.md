# 7. CPU cores: unlocking 7 cores

The chip has 8 cores (2 groups of 4), 6 of which are active from the factory (SMU mask `0x77`). The unlock sets the mask to `0xFF`, but **the unlocked cores can be defective**: on the tested board **core 3 crashes the system after ~30 s**, while **core 7 is stable**.

The unlock is **volatile**: it takes effect on the next reboot and is lost when power is removed.

> [!TIP]
> **Want all 8 cores, or no double boot?** A modded BIOS ([RescueMei/BC250-DXEv3-BIOSMOD](https://github.com/RescueMei/BC250-DXEv3-BIOSMOD)) does the unlock before Linux and lets you pick cores from a BIOS menu. It is arguably the cleaner route, but it needs a BIOS flash and was **not tried on the tested board**. Details in [Option B](#option-b-modded-bios). Either way, use the test procedure below first to learn which cores are healthy.

## Testing procedure

```bash
sudo install -m755 scripts/cpu-guard.sh /usr/local/bin/bc250-cpu-guard
sudo install -m755 scripts/cpu-core-test.sh /usr/local/bin/bc250-cpu-test
sudo install -m755 scripts/cpu-status.sh /usr/local/bin/bc250-cpu-status
sudo cp systemd/bc250-cpu-guard.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable bc250-cpu-guard

sudo bc250-cu-live-manager --yes cpu-unlock     # then REBOOT (do not power off)
# at boot the guard switches off cores 3 and 7 (core_id); check:
cat /sys/devices/system/cpu/offline             # 6-7,14-15

sudo bc250-cpu-test 3 10     # core 3 alone, 10 minutes
sudo bc250-cpu-test 7 10     # core 7 alone

sudo bc250-cpu-status        # which cores are ON/OFF, which are the unlocked ones, last test result
```

`bc250-cpu-status` shows, per core, its threads, whether it is ON/OFF, whether it is one of the two unlocked cores (3 and 7) and whether you allowed it, plus the last result from the test log. A core that shows `started, no result (crash?)` crashed the system during its test.

If the system crashes, remove power for 10 s: you are back to 6 cores and the core under test is defective.

`bc250-cpu-test` appends a summary line to `~/bc250-tools/cpu-test.log`. Its `error_lines` and `mce` fields are raw `grep` match counts, **not a verdict**: read them with the exit code and the raw stress-ng output in `/tmp/cputest.out` (see [testing](testing.md)).

## Making the good cores permanent

```bash
echo 'ALLOWED_CORES="7"' | sudo tee /etc/bc250-cpu.conf      # cores to keep on
sudo install -m755 scripts/cpu-autounlock.sh /usr/local/bin/bc250-cpu-autounlock
sudo cp systemd/bc250-cpu-autounlock.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable bc250-cpu-autounlock
```

At power-on the board **reboots once by itself** (+~10 s) to apply the unlock. If the unlock fails, it does not retry and boots with 6 cores: no endless reboots (this is covered by the offline tests).

> [!IMPORTANT]
> The service must run **before the graphical session** (`Before=display-manager.service plasmalogin.service graphical.target`). The first version started while Steam was starting: shutdown waited 60 s for Steam to close and **the cores did not appear after the reboot**. With the right ordering the reboot takes ~2 s and the unlock holds.

To go back to 6 cores: `sudo systemctl disable bc250-cpu-autounlock`, then remove power.

## The double boot

With the cores unlocked you see the BIOS and the boot menu **twice** on every cold start: the first boot writes the unlock, the second starts with the cores active. **This cannot be avoided from Linux**, because the firmware counts cores before the OS runs. Options:

- **Shorten it:** hide the systemd-boot menu (`timeout 0` in `/boot/loader/loader.conf`; hold Space at boot to show it).
- **Modified BIOS** that does the unlock before Linux: see [Using all 8 cores, or a custom set](#using-all-8-cores-or-a-custom-set) below.
- **Stay at 6 cores:** single boot, about -16 % CPU (often unnoticeable in games).

## Using all 8 cores, or a custom set

7 cores is what **this** board allows, not a limit of the method. Which cores you can keep depends on your chip: each unlocked core must pass the test above.

### Option A: software unlock (this guide's method)

The unlock always enables all 8 cores; `cpu-guard` then switches off the ones you have not allowed. List every core that passed testing in `/etc/bc250-cpu.conf`:

```bash
echo 'ALLOWED_CORES="3 7"' | sudo tee /etc/bc250-cpu.conf    # both unlocked cores -> 8 cores / 16 threads
echo 'ALLOWED_CORES="7"'   | sudo tee /etc/bc250-cpu.conf    # only core 7 -> 7 cores (tested board)
echo 'ALLOWED_CORES=""'    | sudo tee /etc/bc250-cpu.conf    # neither -> 6 cores
```

Only cores 3 and 7 are managed by the guard (the two that are locked from the factory, SMU mask `0x77`). Test **each** one with `bc250-cpu-test <core> 10` first, then run `bc250-cpu-test all 30` for a full-load check. `nproc` should then print 16 for 8 cores.

For 8 cores you may also want the ACPI tables from [e-tho/bc250-acpi-fix](https://github.com/e-tho/bc250-acpi-fix) (CPU idle states and frequency scaling for unlocked 8-core boards, loaded from the initrd). Its documentation states that modded BIOSes may already inject their own tables; use one source only, never both.

### Option B: modded BIOS

[RescueMei/BC250-DXEv3-BIOSMOD](https://github.com/RescueMei/BC250-DXEv3-BIOSMOD) patches the P3.00 "chipset menu" BIOS with DXE drivers that write the core mask **before the OS starts**. That removes the double boot and allows an arbitrary core selection from a BIOS menu ("MeiMeiDXEv3 Menu" under Advanced). Per the upstream documentation:

| Mode | Effect |
|---|---|
| Disabled | restores the learned factory mask |
| All cores | writes `0xFF` (8 cores) |
| Custom | per-core selection `Core0`..`Core7`; an invalid mask is never applied |

Rules for a valid custom mask (cores 0-3 are CCX0, cores 4-7 are CCX1):

- CCX0 must keep at least one core enabled.
- CCX1 must have either zero cores enabled or the **same number as CCX0**.

So with the BIOS alone you can have 6 or 8 cores, but not 7 (that is why the software method above, which switches core 3 off from Linux, is what gives 7 here). Upstream also notes that 8-core reporting needs an OS-side fix, which is the ACPI package above.

How to apply it (from upstream; verify there, it may change):

1. Get `BC250_3.00_CHIPSETMENU.ROM` and check its MD5 is `d298267029fbbe9d29b0bfa0db5fbf9e`.
2. Run the repo's `ApplyDeltaPatch.sh` (needs `xdelta3` and `md5sum`) to generate `BC250_3.00_MeiMeiDXEv3.ROM`; its MD5 must be `38b7f947d6d0fd7e296485524ccd8967`.
3. Flash it. **Have an SPI programmer and a backup of the original BIOS ready** before flashing; a bad flash can brick the board.

If you use the BIOS unlock, disable the software unlock so the two do not fight (`sudo systemctl disable bc250-cpu-autounlock`) and keep `bc250-cpu-guard` only if you still want a core switched off from Linux.

> [!NOTE]
> **Not tried on the tested board.** The BIOS and ACPI details above are taken from the upstream READMEs, not from my own testing; the software method (Option A) is the one validated here, and only for core 7.

## Full-load test (CPU 7 cores + GPU)

- **10 minutes:** no failures reported by the stress tests and no shutdowns; GPU 82-84 °C, CPU 94 °C, 140-157 W.
- **30 minutes:** no errors from the CPU (stress-ng) or the GPU (117,222 verified computations), no GPU reset or hardware error in the logs. CPU pinned at **94-95 °C** (at its thermal limit, self-regulating), GPU 79-85 °C, fans at 100 % for the whole test.

This is the worst case (everything at 100 % together): in games the CPU works far less. Watch temperatures with MangoHud; if the CPU stays above 90 °C or the GPU above 83 °C in games, the best fix is stronger fans (2000-2500 RPM).

Next: [8. Gaming setup](08-gaming.md)
