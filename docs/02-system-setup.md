# 2. System setup

## Cleanup and services

```bash
sudo paccache -rk1 && sudo paccache -ruk0                          # package cache
sudo journalctl --vacuum-size=100M
sudo systemctl disable --now NetworkManager-wait-online.service    # faster boot
sudo systemctl disable --now avahi-daemon.service avahi-daemon.socket   # if you do not need local-network discovery
sudo systemctl enable --now paccache.timer                         # weekly automatic cleanup
```

## Scheduler in gaming mode

[`config/etc/scx_loader.toml`](../config/etc/scx_loader.toml) -> `/etc/scx_loader.toml`:

```toml
default_sched = "scx_lavd"
default_mode = "Gaming"
```

```bash
sudo cp config/etc/scx_loader.toml /etc/
sudo systemctl restart scx_loader && scxctl get
```

> `powerprofilesctl set performance` **does not exist** on the BC-250: CPU frequency is managed by the firmware (up to ~3.5 GHz) and there is no cpufreq driver.

## Network and Bluetooth

The USB **Realtek RTL8821CU** dongle shares one antenna between Wi-Fi and Bluetooth. With the Ethernet cable plugged in, turn Wi-Fi off so the Bluetooth controller suffers less interference:

```bash
nmcli radio wifi off
sudo sed -i 's/^#\?WIRELESS_REGDOM=.*/WIRELESS_REGDOM="IT"/' /etc/conf.d/wireless-regdom   # use YOUR country code
```

Measured: Ethernet **90 Mbit/s** (on a 100 Mbit line), Wi-Fi practically zero (2.4 GHz, -74 dBm).

Next: [3. Unlock the 40 CUs](03-unlock-cus.md)
