# PVLA libsigrok 0.5.2 driver

Named PulseView **0.4.2** / libsigrok **0.5.2** hardware driver so Connect → Scan lists the Au Ft+ FT601 like other USB LAs.

| Field | Value |
|---|---|
| Driver id | `pvla` |
| Driver long name | `PVLA Alchitry Au V2 Ft+` |
| Scan device | **`PVLA Alchitry Au V2 Ft+ with 8 channels`** |
| USB | `0403:601f` only (not FT2232 JTAG `0403:6010`) |
| IN | D3XX overlapped **4 KiB** (`SetStreamPipe` = FPGA 1024-word TX burst). 256 KiB stream deadlocks: chip FIFO is 4 KiB×2, FPGA holds WR until TXE. |
| Channels | D0–D7 @ 200 MHz advertised |

Stock Ubuntu PulseView does **not** know this VID/PID. Rebuild libsigrok 0.5.2 with this overlay; keep the distro PulseView 0.4.2 binary.

```bash
make test
./install-jetson.sh
sudo cp udev/60-libsigrok-pvla.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
./pulseview-pvla
# Decoder list (stock + overlay): ./sigrok-cli-pvla -L
```

Connect Step 1 lists only three **driver ids**. Vanilla libsigrok **0.5.2** has no Sipeed driver; this overlay vendors Sipeed’s GPL-3 `sipeed-slogic-analyzer` from the [SLogic](https://github.com/sipeed/SLogic) shipping tree (`sources/libsigrok` → [sipeed/libsigrok `slogic-dev`](https://github.com/sipeed/libsigrok/tree/slogic-dev) pin `bf6b346`) plus 0.5.2 shims. A second `libsigrok.so` path cannot merge two driver lists. `SIGROK_DRIVER_LIST` shrinks the dropdown (PulseView `--driver` cannot). Then USB → Scan.

| Connect | `fx2lafw` | `sipeed-slogic-analyzer` | `pvla` |
|---|---|---|---|
| Step 1 | fx2lafw (generic driver for FX2 based LAs) | **Sipeed SLogic Analyzer (`sipeed-slogic-analyzer`)** | **PVLA Alchitry Au V2 Ft+ (`pvla`)** |
| Step 4 Scan | cheap 8-ch later | **`(5G) SLogic16 U3 with 16 channels`** (`359f:3031`, SuperSpeed). USB2 fallback `(480M)` | **PVLA Alchitry Au V2 Ft+ with 8 channels** |
| USB backend | stock fx2lafw | Sipeed **libusb** (`slogic_usb.c`). Not D3XX | D3XX 4 KiB / libusb fallback |
| Trigger applet | none | **none** (stock Sipeed) | PVLA-only on PR #39 |

SLogic channels are **D0–D15**. Do not auto-add Parallel. `pulseview-pvla` keeps **`exec pulseview -c "$@"`**.

## Show the packed counter as numbers (Parallel, not UART)

The FPGA stream is 8-bit packed samples on **D0–D7** (1 byte/sample). Stock PulseView **0.4.2 Parallel** turns that bus into hex annotations. UART is the wrong decoder.

After Connect → Scan (or after a capture), use the stock **Add decoder** popup:

1. **Add decoder** → search **Parallel** (not UART) → add it.
2. Probe names already match: Parallel **D0–D7** auto-assign to channels D0–D7. Leave **CLK** as `-` (sample on any data change).
3. Zoom the **Items** row: `00`, `01`, `02`, … is the packed counter in hex.

Launch is stock PulseView: **Add decoder** lists UART / I2C / SPI / Parallel. `pulseview-pvla` always passes **`-c`** (`--clean`) so PulseView 0.4.2 does **not** restore the last session from `~/.local/share/pulseview`. It does **not** pass `-s` and does **not** auto-apply `pvla-parallel.pvs` or **PVLA counter**. Combined `SIGROKDECODE_DIR` prepends `overlay/decoders` onto the stock dir so those PDs stay listed. Do not set `SIGROKDECODE_DIR` to the overlay alone. Do not wipe the shared session dir (stock PulseView for the other LAs uses it).

Optional (not launch default): stack **PVLA counter** on Parallel for decimal + `0xNN`, or **File → Restore session setup** → `session/pvla-parallel.pvs`.

Offline check (no hardware; this is the only `-s` example):

```bash
./pulseview-pvla -i session/counter.sr -s session/pvla-parallel.pvs
```

`sigrok-cli` (same mapping):

```bash
sigrok-cli -i session/counter.sr \
  -P parallel:d0=D0:d1=D1:d2=D2:d3=D3:d4=D4:d5=D5:d6=D6:d7=D7
```

Does not flash. Does not rewrite NeoRV32. SRAM Au bitstream is unchanged.
