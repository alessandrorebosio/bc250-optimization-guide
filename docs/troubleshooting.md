# Troubleshooting and diagnostics

## Active services

| Service | Purpose |
|---|---|
| `bc250-cu-live-manager` | enables the 40 CUs at boot |
| `cyan-skillfish-governor-smu` | GPU frequency and voltage (curve in `config.toml`) |
| `coolercontrold` | fan curve (or `bc250-fan`, never both) |
| `bc250-cpu-autounlock` | unlocks the extra cores at power-on (one reboot) |
| `bc250-cpu-guard` | keeps the defective core 3 switched off |
| `scx_loader` | `lavd` scheduler in Gaming mode |
| `paccache.timer` | weekly package-cache cleanup |

## Quick diagnostics

```bash
nproc                                          # 14 = 7 cores active
sudo bc250-cu-live-manager status              # 40/40 CUs
cat /proc/cmdline                              # kernel options
~/bc250-tools/test-gpu.sh 10                   # GPU stability + temperatures
journalctl -b -1 -k | grep -iE 'amdgpu.*(reset|timeout)'   # GPU resets in the previous boot
sensors                                        # temperatures, fans
```

Count GPU errors in every boot:

```bash
for b in $(journalctl --list-boots -q | awk '{print $1}'); do
  echo "$b $(journalctl -b "$b" -k -o cat | grep -cE 'gfxhub\] page fault|ring gfx.*timeout')"; done
```

## Recovery cheat-sheet

| Problem | Fix |
|---|---|
| System crashes right after boot with a low voltage | TTY (Ctrl+Alt+F2): `sudo ~/bc250-tools/undervolt.sh 960` |
| Games crash with `gfxhub page fault` | Raise voltage (see [case study](case-study-gta5-crash.md)); as a last resort `sudo bc250-cu-live-manager stock-dispatch` (24 CUs until reboot) |
| Everything unstable after unlocking cores | Remove power for 10 s (the unlock is volatile), then `sudo systemctl disable bc250-cpu-autounlock` |
| `cutest` reports errors | A CU is defective: `bc250-cu-live-manager disable-wgp SE.SH.WGP` |
| `clinfo` shows 24 CUs | Expected; measure with `test-gpu.sh` |
| Cores missing after the auto-unlock reboot | Check the service ordering in [chapter 7](07-cpu-cores.md) |
| MangoHud overlay appears in every game | Delete `~/.config/MangoHud/MangoHud.conf` |
