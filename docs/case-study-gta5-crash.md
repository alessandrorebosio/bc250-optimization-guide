# Case study: GTA V crashes (and how the cause was found)

**Symptom:** GTA V Enhanced (Heroic) closed after 3-9 minutes, taking the Steam interface (gamescope) with it.

**Kernel log:**

```
amdgpu: [gfxhub] page fault ... Process Xwayland / mangoapp
GCVM_L2_PROTECTION_FAULT_STATUS ... Faulty UTCL2 client ID: SQC (inst)
ring gfx_0.0.0 timeout ... ring reset ... device wedged
```

The first processes to fail were **Xwayland and mangoapp, not the game**: the GPU was misreading shader instructions (SQC = the CUs' instruction cache). That points to a hardware or voltage problem, not a game bug.

## Diagnosis: one change at a time, without rebooting

1. Factory curve with all 40 CUs active: `sudo ~/bc250-tools/undervolt.sh 960` -> **no more crashes**. The cause was too low a voltage (2100 MHz / 930 mV).
2. *(Had it still crashed)* factory 24 CUs until the next reboot: `sudo bc250-cu-live-manager stock-dispatch`.

**Fix:** 2100 MHz at **1000 mV** (`sudo ~/bc250-tools/overclock.sh 2100 1000`), stable in games.

## Lesson

`cutest` passed at 2100/930 mV with zero errors. Synthetic compute tests do not exercise the full graphics pipeline; games needed about 60 mV more. Always validate with 30+ minutes of a real, demanding game and count GPU errors in the kernel log ([troubleshooting](troubleshooting.md)).
