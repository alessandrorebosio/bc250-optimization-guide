# 4. GPU memory, mitigations and clean boot

`LINUX_OPTIONS` line in `/etc/sdboot-manage.conf` (full file: [`config/etc/sdboot-manage.conf`](../config/etc/sdboot-manage.conf)):

```
LINUX_OPTIONS="nowatchdog quiet splash loglevel=3 rd.udev.log_level=3 amdgpu.gttsize=12288 ttm.pages_limit=3145728 mitigations=off"
```

| Option | Effect |
|---|---|
| `amdgpu.gttsize=12288 ttm.pages_limit=3145728` | 12 GB usable by the GPU: games see **4.17 GB of VRAM** instead of 2.64 |
| `mitigations=off` | +2-5 % CPU, with less protection against Spectre-class attacks (optional) |
| `loglevel=3 rd.udev.log_level=3` | fewer boot messages |
| `fbcon=vc:2-6` *(optional, not used)* | hides kernel messages from the main screen, including **"RDSEED is not reliable on this platform; disabling."** (tried, then removed: seeing the messages is preferred) |

```bash
sudo sdboot-manage gen && reboot
cat /proc/cmdline       # verify
```

> **RDSEED:** the instruction is faulty in the BC-250 chip and the kernel disables it on its own. The message is printed at *emergency* priority, so no `loglevel` hides it and `clearcpuid=rdseed` is not needed. It is harmless.

Next: [5. GPU undervolt & overclock](05-gpu-tuning.md)
