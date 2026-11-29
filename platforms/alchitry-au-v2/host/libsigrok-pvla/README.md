# PVLA libsigrok 0.5.2 driver

Named PulseView **0.4.2** / libsigrok **0.5.2** hardware driver so Connect → Scan lists the Au Ft+ FT601 like other USB LAs.

| Field | Value |
|---|---|
| Driver id | `pvla` |
| Driver long name | `PVLA Alchitry Au V2 Ft+` |
| Scan device | **`PVLA Alchitry Au V2 Ft+ with 8 channels`** |
| USB | `0403:601f` only (not FT2232 JTAG `0403:6010`) |
| IN | D3XX overlapped 256 KiB–1 MiB (`FT_SetTransferParams` before `FT_Create`; `~/ft601-host/d3xx/unpack/linux-arm-v8`). Libusb fallback stays 4 KiB. |
| Channels | D0–D7 @ 200 MHz advertised |
| Buffer size | Pre-trig **RAMB36** count **4–40**, default **16**. Not the 2-block 4 KiB ping-pong. |

Stock Ubuntu PulseView does **not** know this VID/PID. Rebuild libsigrok 0.5.2 with this overlay; keep the distro PulseView 0.4.2 binary.

```bash
make test
./install-jetson.sh
sudo cp udev/60-libsigrok-pvla.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
./pulseview-pvla
```

Connect → Step 1 **PVLA Alchitry Au V2 Ft+ (pvla)** → USB → Scan.

Does not flash. Does not rewrite NeoRV32. SRAM Au bitstream is unchanged.
