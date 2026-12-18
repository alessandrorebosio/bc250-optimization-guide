# AMD BC-250 optimization guide for gaming on CachyOS

[![CI](https://github.com/alessandrorebosio/bc250-optimization-guide/actions/workflows/ci.yml/badge.svg)](https://github.com/alessandrorebosio/bc250-optimization-guide/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A reproducible, from-scratch guide to tuning an **AMD BC-250** (the "Cyan Skillfish" APU: Zen 2 + RDNA) as a console-style gaming PC running **CachyOS deckify** (Steam Game Mode). It documents what was done on one real board, the scripts and configs used, the tests that decided each value, and the mistakes along the way.

> [!WARNING]
> Unlocking CUs and CPU cores, undervolting and overclocking write low-level GPU and SMU registers. They can cause crashes, sudden reboots and extra heat. **Every value here comes from one specific board; every chip is different, so always re-run the stability tests on yours.** Everything is reverted by cutting power or disabling the services. No warranty; you are responsible for your hardware. See [LICENSE](LICENSE).

## Results on the tested board

| Area | Stock | After tuning |
|---|---|---|
| GPU | 24 CU, 2000 MHz, ~6 TFLOPS | **40 CU, 2100 MHz @ 1000 mV, ~10.6 TFLOPS** (+77 %), stable in games |
| CPU | 6 cores / 12 threads | **7 cores / 14 threads** (1 of the 2 unlocked cores is defective), mitigations off |
| VRAM seen by games | 2.64 GB | **4.17 GB** + 8.3 GB shared |
| Cooling | fixed fans at 64 % | **automatic curve** (CoolerControl) + fresh thermal paste |
| Network | slow USB Wi-Fi | 1 Gbps Ethernet (Wi-Fi off, Bluetooth free for the controller) |

## Guide

Follow the chapters in order; each one is self-contained and ends with a verification step.

| # | Chapter | What it covers |
|---|---|---|
| 1 | [Prerequisites](docs/01-prerequisites.md) | BIOS, OS, packages |
| 2 | [System setup](docs/02-system-setup.md) | Cleanup, services, scheduler, network/Bluetooth |
| 3 | [Unlock the 40 CUs](docs/03-unlock-cus.md) | GPU compute units via `umr` |
| 4 | [Kernel options](docs/04-kernel-options.md) | GPU memory, mitigations, quiet boot |
| 5 | [GPU undervolt & overclock](docs/05-gpu-tuning.md) | Voltage/frequency curve, test results, final values |
| 6 | [Fans](docs/06-fans.md) | NCT6687 driver, CoolerControl curve |
| 7 | [CPU cores](docs/07-cpu-cores.md) | Unlock 7 or all 8 cores, core guard, double boot, modded-BIOS option |
| 8 | [Gaming setup](docs/08-gaming.md) | MangoHud, Proton-GE, Decky, Chromium |
| 9 | [Thermal paste & pads](docs/09-thermal.md) | Repaste notes |
| – | [Testing methodology & results](docs/testing.md) | What was tested, how, and what the offline test-suite covers |
| – | [Troubleshooting & diagnostics](docs/troubleshooting.md) | Service overview, quick checks, recovery |
| – | [Case study: GTA V crash](docs/case-study-gta5-crash.md) | Why a passing stress test is not enough |

## Quick start

```bash
git clone https://github.com/alessandrorebosio/bc250-optimization-guide.git
cd bc250-optimization-guide

make build            # compiles the GPU test tool `cutest` (needs gcc + OpenCL)
make install-tools    # copies scripts + cutest to ~/bc250-tools
sudo scripts/install-cu-manager.sh   # fetches the third-party CU unlock script (checksum-verified)
```

Then follow [chapter 1](docs/01-prerequisites.md).

## Repository layout

```
.
├── docs/            the guide (chapters 1-9, testing, troubleshooting, case study)
├── scripts/         tuning, test and boot helper scripts (bash)
├── src/cutest.c     GPU test: FP32 throughput + bit-exact result verification
├── systemd/         unit files for the boot-time helpers
├── config/
│   ├── etc/         files that go in /etc (governor, kernel cmdline, modules, scheduler)
│   └── home/        user-level files (Chromium flags, fan profile, MangoHud)
├── results/         raw logs from the tests run on the tested board
├── tests/           offline test-suite (no hardware needed) + fixtures
├── Makefile         build / test / lint / install-tools
└── .github/         CI workflow and issue templates
```

## Scripts

| Script | Purpose |
|---|---|
| [`cutest`](src/cutest.c) | GPU stress test: FP32 throughput (effective CU count) and bit-exact verification against a CPU reference |
| [`test-gpu.sh`](scripts/test-gpu.sh) | Runs `cutest` while logging temperature, power, clock and voltage |
| [`undervolt.sh`](scripts/undervolt.sh) | Sets the voltage at 2000 MHz (starts again from the original config) |
| [`overclock.sh`](scripts/overclock.sh) | Adds a point above 2000 MHz and raises the maximum |
| [`tuner.sh`](scripts/tuner.sh) | Automatically tries several frequency:voltage pairs and logs the outcome |
| [`cpu-guard.sh`](scripts/cpu-guard.sh) | At boot, switches off the unlocked cores that are not verified |
| [`cpu-autounlock.sh`](scripts/cpu-autounlock.sh) | At power-on, unlocks the cores and reboots once (loop-safe) |
| [`cpu-core-test.sh`](scripts/cpu-core-test.sh) | Stress-tests a single core with result verification |
| [`cpu-status.sh`](scripts/cpu-status.sh) | Shows which cores/threads are on or off, which are the unlocked ones, last test result |
| [`fan-curve.sh`](scripts/fan-curve.sh) | GUI-less fan curve; *alternative* to CoolerControl |
| [`install-cu-manager.sh`](scripts/install-cu-manager.sh) | Downloads the third-party CU manager at a pinned commit, verifies its SHA-256 |

## Development

```bash
make test    # offline test-suite (no hardware needed; needs bash + python3)
make lint    # shellcheck
```

CI runs ShellCheck, builds `cutest`, and runs the test-suite on every push. The suite validates script logic against fixtures and fake sysfs trees. It **cannot** validate hardware stability; see [testing](docs/testing.md).

## Credits

- [WinnieLV/bc250-cu-live-manager](https://github.com/WinnieLV/bc250-cu-live-manager): CU/WGP and CPU-core unlock tool (third party, not redistributed here: it has no published license).
- [RescueMei/BC250-DXEv3-BIOSMOD](https://github.com/RescueMei/BC250-DXEv3-BIOSMOD) and [e-tho/bc250-acpi-fix](https://github.com/e-tho/bc250-acpi-fix): BIOS-level core unlock alternative (not tested here).
- `cyan-skillfish-governor-smu`, `umr`, CoolerControl, `nct6687d`, `scx_lavd`, MangoHud: the packages this setup relies on.

## License

[MIT](LICENSE) for everything in this repository. The third-party script downloaded by `install-cu-manager.sh` is under its author's terms.
