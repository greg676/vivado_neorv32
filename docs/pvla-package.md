# PVLA — what the package is

Public wiki-style front page (screenshots, what works, launch commands): **[pvla.md](pvla.md)**.

This is the missing “what do I actually get / how do I use it” page. Step-by-step Tcl, SRAM, and D3XX flags already live in the zip at **`human/README.md`** (verified in both `docs/pvla-complete.zip` and `docs/pvla-38-counter-34-host.zip` as `vivado_neorv32-pvla/human/README.md`). Read that after you unzip. This page is the map.

Repo: [greg676/vivado_neorv32](https://github.com/greg676/vivado_neorv32). **`main` is NeoRV32. Do not clone `main` for the LA.**

## What it is

**PVLA** is a fabric logic analyzer on Alchitry **Au V2** (`xc7a35tftg256-1`) + Ft+ **FT601** (`0403:601f`, 32-bit Sync 245) that streams packed samples into **PulseView 0.4.2**.

It is **not** AMD ILA / Vivado Hardware Manager. ILA stays a Vivado debug core. PVLA is an instrument GUI: long capture in PulseView, stock protocol decoders, later a PVLA-only trigger applet.

It is **not** a NeoRV32 rewrite. The SoC stays on `main`. The LA tops do not instantiate a CPU.

It is **not** “drop PVLA from the IP catalog onto a Block Design and you have a working analyzer.” That catalog exists (`ip/pvla/`, VLNV `greg676:user:pvla:1.0`). AXI-lite is optional and **off** (`C_HAS_AXI=0`). Runtime 4/8/16, probe mux, and `C_PRETRIG_BRAM` are wizard parameters. **None of that is the live bitstream.** Cloud never smoked a BD GUI into USB samples.

**What actually ships samples today:** a dedicated capture top, SRAM-loaded:

| Piece | Path / PR |
|---|---|
| Capture top | `platforms/alchitry-au-v2/rtl/la/la_capture_top.v` (+ `la_capture_core.v`, `la_pattern.v`, ping-pong, FIFO36) |
| Rebuild | `platforms/alchitry-au-v2/tcl/rebuild_la_capture.tcl` → `bitstreams/la_capture_top_v2.bit` |
| PHY | Lucid DATA-before-WR, 4 KiB WR, deassert WR when TXE. Same PHY the catalog *wraps*, different top. |
| Live SRAM | [#38](https://github.com/greg676/vivado_neorv32/pull/38) **`7c6dceb`** — occupancy `queued>=1024`, xfer always, gated wrapping counter |
| Host | [#34](https://github.com/greg676/vivado_neorv32/pull/34) `ad9759c` — libsigrok `pvla` + D3XX + `pulseview-pvla` |
| Trigger | [#39](https://github.com/greg676/vivado_neorv32/pull/39) host-side pattern / decoder applet (`0a7373d`). Jetson PulseView rebuilt 5:53 PM PT 30 Nov. |

PR keep vs dead: [pvla-pr-inventory.md](pvla-pr-inventory.md).

## Why it exists

Cheap USB logic analyzers top out around 24 MHz (`fx2lafw`) or a 16-channel Sipeed box. Gregory wants **400 / 200 / 100 MS/s** advertised (4 / 8 / 16 ch) at a constant **50 Mword/s** USB, viewed in the same PulseView he already uses for the other two LAs — not a second ILA window inside Vivado.

Au has **no DDR** the LA is allowed to steal. Buffer is BRAM ping-pong (2 × 4 KiB), not MIG7. [#25](https://github.com/greg676/vivado_neorv32/pull/25) (Pt MIG7 256 MB) conflicts with that preference.

## What you get today

| You get | You do not get |
|---|---|
| SRAM-loadable Au capture that PulseView **does** receive | A smoked BD-GUI LA you instantiate like MIG |
| Packed **pattern generator**: wrapping `00 01 02 …` on D0–D7 (8 ch @ 200 MS/s) | Live probes / Br pins as the default source |
| `pulseview-pvla` Scan: **PVLA Alchitry Au V2 Ft+ (`pvla`)** | Stock `/usr/bin/pulseview` seeing the FT601 |
| Three Connect drivers: `fx2lafw`, `sipeed-slogic-analyzer`, `pvla` | One wrapper that only lists PVLA |
| Stock Add decoder: UART, I2C, SPI, Parallel + overlay `pvla_counter` | Auto-restored Parallel session (`-c` / `--clean`) |
| One-shot Run (`sr_session_start` → dump → `SR_DF_END`) | Run continuous |
| Host trigger **code** on #39 (pattern or PD output) | That applet on Jetson at `0a7373da` until update bot; FPGA pattern lock at 400 MS/s |
| Catalog IP files for a later BD product | AXI control of the live dump |

First Run after SRAM can idle `ff`; the next wraps. Skip-4 (`20…37` then missing `38-3b`) means an old bit — rebuild #38, do not reuse freeze-dump images.

## Two installs (they are not the same machine)

Proven bench: FPGA SRAM on **gj-007** (Vivado), PulseView on **jetson-edge** (USB3 host). gj-007 does **not** run PulseView. A stranger with one Linux PC that has both Vivado and a SuperSpeed port can do both on one box; that is not what was proven.

### A. FPGA — SRAM load on Au V2

Never flash. Never QSPI. Never `--write-flash` / `.mcs` / `write_cfgmem`.

```bash
# from unzip: platforms/alchitry-au-v2
# Vivado Tcl (only if Verilog/XDC/Tcl changed):
source tcl/rebuild_la_capture.tcl

openFPGALoader --fpga-part xc7a35tftg256 --write-sram \
    bitstreams/la_capture_top_v2.bit
# idcode must be 0x362d093 / xc7a35 every reload
```

Part is **`xc7a35tftg256-1`**. Do not load a Pt `xc7a100t` bit. Do not use CSG324. `*.bit` is gitignored; zips usually have **no bitstream** — rebuild locally.

`tcl/pvla_bd_example.tcl` is the **catalog example**, not this SRAM path.

### B. PC / Linux — PulseView PVLA + D3XX + driver overlay

Stock PulseView 0.4.2 cannot list FT601 `0403:601f`. Keep the distro binary; rebuild **libsigrok 0.5.2** with the in-tree `pvla` overlay. Do not apt-upgrade PulseView past 0.4.2.

```bash
# from unzip root (vendor libsigrok-0.5.2.tar.gz is already in the tree)
./host/libsigrok-pvla/install-jetson.sh
sudo cp host/libsigrok-pvla/udev/60-libsigrok-pvla.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
pulseview-pvla          # Desktop icon: PulseView PVLA
sigrok-cli-pvla -d pvla --scan
```

| Need | Proven on Jetson |
|---|---|
| FTDI **D3XX** | `~/ft601-host/d3xx/unpack/linux-arm-v8/libftd3xx.so` on `LD_LIBRARY_PATH` / `FTD3XX_LIB`. Libusb session IN does **not** fill PulseView here. |
| Open flags | `FT_OPEN_BY_INDEX` **`0x00000010`**. Flag `1` SIGSEGVs. |
| URBs | `FT_SetTransferParams` **before** `FT_Create`, 1 MiB URB buffer; `SetStreamPipe` / `ReadPipeAsync` **4 KiB** = FPGA 1024-word TX. |
| Wrapper | `exec "$PV_BIN" -c` so last session is not restored. `SIGROK_DRIVER_LIST=fx2lafw,sipeed-slogic-analyzer,pvla`. |
| Decoders | Overlay prepended; stock `/usr/share/libsigrokdecode/decoders` kept. |

Windows / x86_64 D3XX is not a proven PVLA install. The overlay is Jetson `linux-arm-v8`.

Sync of zip + bit between the two machines is **update bot** ([pvla-update-bot.md](pvla-update-bot.md)): one `vivado_neorv32-pvla.zip` in Downloads, extract on gj-007 under `~/Desktop/designs/`, on Jetson under `~/Desktop/vivado_neorv32-pvla` next to the icon.

## How a stranger uses the whole package

1. **Do not** `git clone` default `main`. Unzip `vivado_neorv32-pvla.zip` **once** (prefix `vivado_neorv32-pvla/`) **or** pull the live PRs: FPGA [#38](https://github.com/greg676/vivado_neorv32/pull/38) `7c6dceb`, host [#34](https://github.com/greg676/vivado_neorv32/pull/34). Tag `pvla` is the **forum GUI snapshot** ([#33](https://github.com/greg676/vivado_neorv32/pull/33)/[#35](https://github.com/greg676/vivado_neorv32/pull/35)), not the live counter dump.
2. Open **`human/README.md`** in the unzip — Tcl table, SRAM command, D3XX gotchas.
3. On a Vivado machine: `cd platforms/alchitry-au-v2` → `source tcl/rebuild_la_capture.tcl`. SRAM-load. Confirm `0x362d093`.
4. On the USB3 Linux host: `install-jetson.sh`, udev, **PulseView PVLA** (not stock PulseView). Connect → **PVLA Alchitry Au V2 Ft+ (`pvla`)** → Scan → 8 channels.
5. **Add decoder → Parallel** on D0–D7, CLK unused. Optional stack **PVLA counter**. Expected: wrapping `00 01 02`. Second acquire without rescan.
6. Other LAs on the same wrapper: cheap 24 MHz = `fx2lafw`; SLogic16U3 = `sipeed-slogic-analyzer`. Same decoder list. [pvla-three-las.md](pvla-three-las.md).

Hardware sandwich: Ft+ on **top** of Au, USB3 to the PulseView host. Br / probes on the bottom are future; today the fabric **counter** is the source.

## Honest limits

| Limit | Fact |
|---|---|
| Pattern gen today | Live image is a gated packed counter, not a probe LA. |
| Trigger | Signed scheme is **one-shot** 8-bit pattern **or** stock decoder output (I2C address **and** data, SPI, UART, Parallel) with a settable trigger line. **Host-side.** [pvla-trigger-control-plane.md](pvla-trigger-control-plane.md). Sequential stages / Run continuous: **rejected**. |
| Update bot | #39 `0a7373da` is not on Jetson until the next update-bot pass. Last rebuild still baked **Sequential trigger (PVLA)** from `dcda9f3`. |
| FPGA pattern | Not in `7c6dceb`. Gregory reviews Verilog before more dump schemes. PD-output trigger stays host even later. |
| No flash | SRAM / JTAG only. Power cycle loses the bit. |
| Safe rates | **400 / 200 / 100 MS/s** for 4 / 8 / 16 ch = 50 Mword/s USB. Not 800 / 400 / 200. Live SRAM is the **8 ch / 200** set. |
| Catalog vs live | Adding `<unzip>/ip` and dropping **PVLA** on a BD is the wizard. It is not how Jetson got samples. AXI unused. |
| GUI freeze | PulseView can freeze ~1 min on FT601 open; a hung Run can wedge the desktop. `--clean` means Scan every launch. |
| No DDR | Do not take [#25](https://github.com/greg676/vivado_neorv32/pull/25). |

## Zip TOC (already written)

Inside every current package zip:

```
vivado_neorv32-pvla/human/README.md
```

That file maps Tcl (`rebuild_la_capture.tcl` first), bitstream path, `pulseview-pvla`, SRAM-only command, and D3XX open flags. This page does not duplicate it. If the unzip has no `human/` directory, it is the wrong archive.

Forum / catalog snapshot (different job): tag [`pvla`](https://github.com/greg676/vivado_neorv32/tree/pvla) — BD GUI looked good in Vivado 2025.2; that is **not** the `7c6dceb` stream PulseView is receiving.
