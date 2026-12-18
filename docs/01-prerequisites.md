# 1. Prerequisites

- **Modified BIOS P3.00** (the community "chipset menu" build) with dynamic VRAM allocation: 512 MB fixed + dynamic GTT.
- **CachyOS** with the `linux-cachyos-deckify` kernel and the **systemd-boot** bootloader (managed by `sdboot-manage`).
- A recent **Mesa** with RADV, which supports `gfx1013` natively (26.2 on the tested system).

## Packages

```bash
sudo pacman -S cyan-skillfish-governor-smu umr mangohud coolercontrol stress-ng clinfo vulkan-tools pacman-contrib
paru -S nct6687d-dkms-git
```

> `gcc` and `linux-cachyos-deckify-headers` must also be installed, and **must not be removed**: DKMS rebuilds the fan-controller driver on every kernel update.

For building the test tool you also need OpenCL headers and an ICD loader (`opencl-headers`, `ocl-icd`) plus Mesa's Rusticl.

## Tools from this repository

```bash
make build
make install-tools                    # scripts + cutest -> ~/bc250-tools
sudo scripts/install-cu-manager.sh    # third-party CU manager -> /usr/local/bin
```

The installer downloads the script from a **pinned upstream commit** and refuses to install it if the SHA-256 does not match.

Next: [2. System setup](02-system-setup.md)
