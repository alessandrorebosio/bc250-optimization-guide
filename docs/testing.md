# Testing methodology and results

There are two kinds of testing in this repository. Keep them apart.

## 1. Hardware tests (done by hand on the tested board)

These decided every value in the guide. They cannot run in CI.

| What | Tool | Pass criterion |
|---|---|---|
| GPU compute stability and CU count | `cutest` via `test-gpu.sh` (10 min) | 0 wrong values, ~10.1 TFLOPS, ~39.5 effective CUs at 2000 MHz |
| GPU frequency/voltage candidates | `tuner.sh` (4-10 min each) | 0 errors, temperature/power/fan logged |
| GPU stability **in games** | 30+ minutes of a demanding game | zero `gfxhub page fault` / `ring gfx timeout` lines in the kernel log |
| Single CPU core | `cpu-core-test.sh` (`stress-ng --verify`, 10 min) | no crash, no verification failures |
| Full load, 7 cores + GPU | `stress-ng` + `cutest` together, 10 and 30 min | no errors, no resets, temperatures at/below limits |
| Long-term | 9 days, 10 boots, gaming | zero GPU errors across all boots |

Key outcomes:

- `cutest` is **necessary but not sufficient**: 2100/930 mV passed it and still crashed GTA V. The final 2100/1000 mV was chosen from game sessions, not from the synthetic test. See the [case study](case-study-gta5-crash.md).
- Core 3 crashed the board after ~30 s; core 7 passed.
- Full results table: [chapter 5](05-gpu-tuning.md#results-on-the-tested-board). Raw logs: [`results/`](../results/).

### A note on `results/cpu-test.log`

The core-7 line reads `error_lines=1 mce=1`. These two counters are plain `grep` match counts over the stress-ng output and the kernel log (`fail|verif.*error` and `mce|machine check|hardware error`), so a benign line (for instance a stress-ng summary containing the word "failed", or a boot-time message mentioning "mce") also counts. The original notes record **no failures** for this run, and the exit code was `rc=0`, but the raw stress-ng output (`/tmp/cputest.out`) was not kept, so the match cannot be re-checked. If you test your own cores, **keep that file** and read it before trusting a core.

The core-3 test has a `START` line and no `RESULT`: the system crashed during it, which is how the core was found defective.

`results/gpu-tuning.log` likewise has a `START` for 2100 MHz / 910 mV with no `RESULT`: the GPU hung immediately.

## 2. Offline test-suite (`make test`)

[`tests/run.sh`](../tests/run.sh) checks the **logic** of the scripts against fixtures and a fake sysfs tree. It needs no BC-250, no root and no systemd, and runs in CI.

| Area | Checks |
|---|---|
| `undervolt.sh` | sets 2000 MHz voltage, caps lower points, leaves lower ones alone, `restore` is byte-identical, rejects out-of-range/non-numeric input without touching the config |
| `overclock.sh` | adds the point, raises max, replaces a previous point, `restore` resets max and removes points, range validation, works on the shipped config |
| `fan-curve.sh` | curve interpolation below/on/between/above points |
| `cpu-guard.sh` | switches off both threads of cores 3 and 7, `ALLOWED_CORES` re-enables a core, normal cores untouched |
| `cpu-autounlock.sh` | first boot unlocks and reboots once, second boot gives up (no reboot loop), failed unlock does not reboot, fully unlocked does nothing |
| `install-cu-manager.sh` | a download with the wrong SHA-256 is rejected and nothing is installed |
| static | `cutest.c` compiles with `-Wall -Wextra`, `bash -n` on every script, JSON/TOML validity, systemd units have the required sections, no leftover Italian |

CI additionally runs **ShellCheck** on every script and builds `cutest` against the OpenCL headers.

What the offline suite **cannot** tell you: whether your silicon is stable. That is what part 1 is for.
