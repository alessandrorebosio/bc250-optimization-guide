# 6. Fans

The BC-250 uses an **NCT6686** Super I/O. The kernel's `nct6683` driver only reads the RPM; with `nct6687` (DKMS) the fans can be controlled.

```bash
sudo cp config/etc/nct6687-modules-load.conf /etc/modules-load.d/nct6687.conf   # contains: nct6687
sudo cp config/etc/nct6687-options.conf /etc/modprobe.d/nct6687.conf            # options nct6687 force=1
sudo cp config/etc/nct6683-blacklist.conf /etc/modprobe.d/                      # blacklist nct6683
sudo modprobe -r nct6683; sudo modprobe nct6687 force=1
sudo systemctl enable --now coolercontrold
```

The fans go on the **"Pump Fan" (fan2)** header. With a splitter you can drive both fans; only one speed is read back.

## Curve (CoolerControl -> Profiles -> Graph, sensor "GPU Temp Edge" of amdgpu)

| GPU | ≤52 °C | 62 °C | 68 °C | 73 °C | ≥76 °C |
|---|---|---|---|---|---|
| Fans | 30 % | 50 % | 70 % | 90 % | 100 % |

The profile is also in [`config/home/coolercontrol-fan-profile.json`](../config/home/coolercontrol-fan-profile.json). Replace the placeholder `device_uid` with your GPU device's UID and assign the profile to channel `fan2` of the `nct6686` device.

> - In the BIOS do not use the **Customize** fan mode: it conflicts with CoolerControl.
> - From v4, CoolerControl requires a login for changes and the password cannot be disabled. If you would rather avoid that, use [`scripts/fan-curve.sh`](../scripts/fan-curve.sh) with [`systemd/bc250-fan.service`](../systemd/bc250-fan.service) **instead of** CoolerControl, never together:
>
>   ```bash
>   sudo install -m755 scripts/fan-curve.sh /usr/local/bin/bc250-fan-curve
>   sudo cp systemd/bc250-fan.service /etc/systemd/system/
>   sudo systemctl daemon-reload && sudo systemctl enable --now bc250-fan
>   ```
>   Edit the curve with `FAN_CURVE="50:40 65:60 72:80 78:100"` (`temp_C:percent`, linear interpolation).

Measured fan speeds: 20 % -> 573 RPM, 60 % -> 1134 RPM, 100 % -> 1694 RPM.

Next: [7. CPU cores](07-cpu-cores.md)
