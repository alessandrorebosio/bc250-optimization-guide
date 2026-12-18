# 5. GPU undervolt and overclock

The `cyan-skillfish-governor-smu` governor uses a frequency -> voltage curve (`[[safe-points]]` in `/etc/cyan-skillfish-governor-smu/config.toml`). The final config is in [`config/etc/cyan-skillfish-governor-smu.config.toml`](../config/etc/cyan-skillfish-governor-smu.config.toml).

## Procedure

```bash
# Undervolt at 2000 MHz: drop 20 mV at a time, with a 10-minute test after each step
sudo ~/bc250-tools/undervolt.sh 940 && ~/bc250-tools/test-gpu.sh 10
# ... 920, 900 ...

# Overclock: add a point above 2000 MHz (keep the undervolt at 2000)
sudo ~/bc250-tools/overclock.sh 2100 960 && ~/bc250-tools/test-gpu.sh 10
sudo ~/bc250-tools/overclock.sh 2100 930 && ~/bc250-tools/test-gpu.sh 10

# Revert
sudo ~/bc250-tools/overclock.sh restore
sudo ~/bc250-tools/undervolt.sh restore
```

> [!WARNING]
> `undervolt.sh` starts again from the original config and **removes the overclock**: run `overclock.sh` again after using it.

> [!WARNING]
> **Passing `cutest` is NOT enough for games.** It only verifies compute: it passed at 2000/900 and 2100/930 mV, but **GTA V crashed after 3-9 minutes** (see the [case study](case-study-gta5-crash.md)). Games use the whole graphics pipeline and need **about 60 mV more**. Use `cutest` as a first filter, then always confirm with **30+ minutes of a demanding game** and check the logs:
>
> ```bash
> journalctl -b -k | grep -cE 'gfxhub\] page fault|ring gfx.*timeout'    # must be 0
> ```

## Automatic tuning

Results are appended to `gpu-tuning.log` next to the script:

```bash
sudo ~/bc250-tools/tuner.sh "2100:920 2100:910 2150:960" 4
```

After a failing test, the remaining pairs at the same frequency are skipped.

## Results on the tested board

| Config | TFLOPS | Errors | T max | Power | Outcome |
|---|---|---|---|---|---|
| 2000 / 960 mV (stock) | 10.11 | 0 | 79 °C | 130 W | ok |
| 2000 / 900 mV | 10.13 | 0 | 74 °C | 116 W | ok |
| 2100 / 930 mV | 10.61 | 0 | 74 °C | 124 W | ok in the test, ❌ **crash in GTA V** |
| 2100 / 920 mV | 10.62 | 0 | 75 °C | 126 W | lowest passing point (4-minute test only) |
| 2100 / 910 mV | — | — | — | — | ❌ immediate GPU hang |
| 2150 / 960 mV | 10.87 | 0 | 79 °C | 137 W | stable, but fans at 98 % |
| 2200 / 970 mV | 11.11 | 1 | 80 °C | 140 W | ❌ unstable |
| 2000 / 960 mV | — | — | — | — | ✅ stable in GTA V |
| **2100 / 1000 mV** | **~10.6** | **0** | — | — | ✅ **final choice**: 9 days and 10 boots without GPU errors, while gaming |

Raw logs from the automated runs: [`results/gpu-tuning.log`](../results/gpu-tuning.log).

## Rule of thumb

For games, start from the reference curve (2000 MHz -> 960 mV, 2100 MHz -> 1000 mV) and only lower it after long game sessions with no errors. Keep **10 mV of margin** above the lowest stable value, and pick the frequency at which the fans do not reach 100 % (the governor cuts the frequency at **85 °C**).

## Recovery

If too low a voltage crashes the system on the next boot (the config stays saved), open a TTY (Ctrl+Alt+F2) and run:

```bash
sudo ~/bc250-tools/undervolt.sh 960      # factory curve, no overclock
```

Next: [6. Fans](06-fans.md)
