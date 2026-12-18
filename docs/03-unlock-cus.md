# 3. Unlock the 40 CUs of the GPU

The BC-250 has 40 physical CUs, 24 of which are active from the factory. The third-party script [`bc250-cu-live-manager`](https://github.com/WinnieLV/bc250-cu-live-manager) rewrites the SPI dispatch registers through `umr`.

```bash
sudo scripts/install-cu-manager.sh                                # -> /usr/local/bin/bc250-cu-live-manager
sudo cp config/etc/bc250-cu-live-manager.conf /etc/               # BC250_WGP_MASKS=0x1f,0x1f,0x1f,0x1f = 40 CU
sudo cp config/etc/bc250-40cu.conf /etc/modprobe.d/
sudo cp systemd/bc250-cu-live-manager.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now bc250-cu-live-manager
sudo bc250-cu-live-manager status     # must show "CUs active & routed: 40/40"
```

> `clinfo` keeps reporting 24 CUs: that is the topology the driver read at start-up. The real number is measured by the test below.

## Verify

```bash
~/bc250-tools/test-gpu.sh 10
```

Expected: `~10.1 TFLOPS`, `Effective CUs ~39.5`, **0 wrong values**. A defective CU shows up as errors; in that case switch the culprit WGP off with `bc250-cu-live-manager disable-wgp SE.SH.WGP`.

Next: [4. Kernel options](04-kernel-options.md)
