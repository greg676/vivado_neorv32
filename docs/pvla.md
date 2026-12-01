# PVLA

[![Au V2](https://img.shields.io/badge/FPGA-Au%20V2%20xc7a35tftg256--1-273274?style=flat&colorB=ffbd00)](#try-the-ip-in-block-design)
[![Ft+](https://img.shields.io/badge/PHY-FT601%200403%3A601f-273274?style=flat&colorB=ffbd00)](#what-it-is)
[![PulseView](https://img.shields.io/badge/GUI-PulseView%200.4.2-273274?style=flat&colorB=ffbd00)](#what-actually-works)
[![SRAM only](https://img.shields.io/badge/load-SRAM%20never%20flash-273274?style=flat&colorB=c0392b)](#what-it-is-not)
[![VLNV](https://img.shields.io/badge/IP-greg676%3Auser%3Apvla%3A1.0-273274?style=flat&colorB=3ee0d0)](#try-the-ip-in-block-design)

**PVLA** is a fabric logic analyzer for Alchitry **Au V2 + Ft+**. It packs 4 / 8 / 16 channels into 32-bit USB words and streams them into **PulseView** — the same GUI as a cheap FX2 or a Sipeed box. It is **not** AMD ILA, and it is **not** a NeoRV32 rewrite.

**One-click full snapshot** (Alchitry-listed; not GitHub `main`):

- **Zip:** https://github.com/greg676/vivado_neorv32/archive/refs/tags/pvla.zip
- **Release:** https://github.com/greg676/vivado_neorv32/releases/tag/pvla
- **Tree:** https://github.com/greg676/vivado_neorv32/tree/pvla

`main` is the NeoRV32 SoC. Do not clone it for this.

![PVLA home LAN — AI hardware loop](../media/pvla-home-lan.png)

*Cloud plans. gj-007 runs Vivado. jetson-edge owns the two USB ports and PulseView. SRAM only — never flash.*

### Key highlights

- [x] **400 / 200 / 100 MS/s** advertised for **4 / 8 / 16** ch (50 Mword/s USB). Not 800 / 400 / 200.
- [x] **BRAM + 4 KiB FT601 PHY.** No DDR. No MIG inside the catalog IP.
- [x] **Vivado catalog IP** `greg676:user:pvla:1.0` — drop it on a Block Design, toggle the wizard.
- [x] **Live samples today** come from a dedicated capture top, SRAM-loaded, into `pulseview-pvla`.
- [ ] Catalog IP on a BD is **not** that live path. Wizard only. Cloud never smoked BD GUI into USB samples.

---

## What it is

A PulseView instrument on cheap Artix-7 hardware: Ft+ on **top** of Au, USB3 to the host, fabric counter (today) or Br probes (later).

| You get | You do not get |
|---|---|
| SRAM-loadable Au capture that PulseView **does** receive | A smoked BD-GUI LA you instantiate like MIG |
| Packed wrapping `00 01 02 …` on D0–D7 (8 ch @ 200 MS/s) | Live Br probes as the default source |
| Catalog IP + Customize GUI (channels, packer, optional AXI-lite) | AXI control of the live dump |
| Three Connect drivers: `fx2lafw`, `sipeed-slogic-analyzer`, `pvla` | Stock `/usr/bin/pulseview` seeing the FT601 |

Maps and Tcl: [pvla-package.md](pvla-package.md) · IP parameters: [pvla-vivado-integration.md](pvla-vivado-integration.md).

## What it is not

- **Not** AMD ILA / Vivado Hardware Manager.
- **Not** NeoRV32. The SoC stays on `main`. The LA tops do not instantiate a CPU.
- **Not** “drop PVLA from the catalog and you have a working analyzer.” That catalog exists. AXI-lite is optional and **off** (`C_HAS_AXI=0`). **None of that is the live bitstream.**
- **Never flash. Never QSPI.** Power-cycle loses the bit. That is the point.

**What actually ships samples:** capture top `platforms/alchitry-au-v2` · rebuild `tcl/rebuild_la_capture.tcl` · live SRAM [#38](https://github.com/greg676/vivado_neorv32/pull/38) `7c6dceb`. That is **not** the BD IP.

---

## Hardware-designing layout

Home LAN, many PCs. Two of them are the **AI studio** (GPUs). A **Jetson** sits on the same LAN. The Alchitry stack hangs off **two USB ports on that Jetson** (Au V2 JTAG + Ft+ SuperSpeed).

Gregory’s PC talks to **AI in the cloud**. A worker agent on a LAN PC — **gj-007**, Vivado 2025.2 — builds the bitstream. That agent SSHs to the Jetson and the design is inserted **SRAM, never flash**.

```
Gregory's PC  →  Cursor cloud (plan)
                      ↓
                 gj-007  Vivado 2025.2  (bitstream / SRAM build)
                      ↓  ssh gregoryjackson@jetson-edge
              jetson-edge  PulseView USB3 host
                      ├── USB  JTAG/UART  →  Au V2  xc7a35tftg256-1
                      └── USB3 samples    →  Ft+ FT601  0403:601f
```

This loop fits FPGA / hardware design extra well: **cloud plan → LAN Vivado worker → Jetson PulseView/USB**. Cloud does **not** replace those two machines. gj-007 does not run PulseView. jetson-edge does not run Vivado.

---

## What actually works

Live PulseView stream is the capture-top SRAM, **not** the catalog IP.

![PulseView wrapping counter on D0–D7](../media/jetson-pulseview/pulseview-counter.png)

*8 ch @ 200 MS/s, wrapping `00 01 02 …` into PulseView PVLA. This image is the live SRAM path (`7c6dceb`), on jetson-edge.*

Proven split: FPGA SRAM build on **gj-007**, USB3 PulseView on **jetson-edge**. Host overlay is [#34](https://github.com/greg676/vivado_neorv32/pull/34). Do not use stock PulseView.

---

## Try the IP in Block Design

Can Gregory try the IP in BD **today**? **Yes — as a wizard.** Open Vivado, add the IP repo, drop **PVLA**, Customize, toggle AXI-lite, run Connection Automation. That does **not** produce a working LA bitstream.

### Launch (Au V2, copy-paste)

```bash
source /home/greg-jack/Xilinx/2025.2/Vivado/settings64.sh
cd ~/Desktop/designs/vivado_neorv32-pvla/platforms/alchitry-au-v2
vivado -mode batch -source tcl/pvla_bd_example.tcl
```

Or GUI: `vivado` → Settings → IP → Repository → `~/Desktop/designs/vivado_neorv32-pvla/ip` → New project, part **`xc7a35tftg256-1`** → Create Block Design → add **PVLA**.

`tcl/pvla_bd_example.tcl` is the **catalog example**, not the live SRAM path. Do not `source tcl/rebuild_la_capture.tcl` for this.

### Catalog

![Flow Navigator IP Catalog and Sources showing pvla_0 (PVLA:1.0)](../media/pvla-bd-tutorial/01-ip-catalog.png)

*Vivado 2025.2 on gj-007. **IP Catalog** is in Flow Navigator. Sources lists `pvla_0 (PVLA:1.0)`. Tcl `get_ipdefs`: VLNV **`greg676:user:pvla:1.0`** from `~/Desktop/designs/vivado_neorv32-pvla/ip`.*

### Customize IP (the cell those parameters produce)

![Default PVLA cell — 8ch, AXI off](../media/pvla-bd-tutorial/02-customize-default.png)

*Default after Add IP: `C_NUM_CH=8` → `probe_i[7:0]`. 4 / 8 / 16 packers all exist in the IP; mux by width. `C_HAS_AXI=0`. **No `s_axi` bus.** `s_axi_aclk` / `s_axi_aresetn` pins are still on the cell. No AXI master.*

![PVLA cell after C_HAS_AXI=1 — s_axi slave appears](../media/pvla-bd-tutorial/03-customize-axi.png)

*Toggle AXI4-Lite slave **on**. `+ s_axi` (AXI4-Lite **slave**) appears. Still **no AXI master**. Nothing is wired.*

### Block Design canvas

![Vivado 2025.2 BD canvas after adding PVLA](../media/pvla-bd-tutorial/04-bd-after-add.png)

*Scratch Au V2 BD, part `xc7a35tftg256-1`. Yellow banner is real (`pvla_0` “should be upgraded”). Every pin is dangling. FT601 pads are meant for IP XDC / wrapper ports, not cell-to-cell nets.*

![Close-up after Connection Automation — still dangling](../media/pvla-bd-tutorial/05-connection-automation.png)

*`apply_bd_automation` board rule did **not** apply. No clock wizard, no reset, no Ft+ route. `clk` / `rst_n` / `ft_*` / `s_axi_aclk` stay unconnected.*

![AXI-lite slave present and unconnected](../media/pvla-bd-tutorial/06-axi-unconnected.png)

*Enabling AXI creates `s_axi`. Auto Connection does **not** invent a master, interconnect, or clock. `validate_bd_design` fails: `clk` and `s_axi_aclk` have no clock source. `generate_target` fails the same way. This is not a bitstream.*

### Honest answers

| Question | Today |
|---|---|
| AXI master? | **No.** Slave only. |
| AXI slave default? | **Off** (`C_HAS_AXI=0`). Clock/reset pins for it still sit on the cell. |
| Does enabling AXI create ports Auto Connection routes? | **`s_axi` appears. Auto Connection routes nothing** on a bare Au BD. |
| FT601 / clock / reset auto-route? | **No.** Example Tcl *promotes* FT601 pads to the wrapper. Connection Automation does not pin them. |
| Bitstream that is a working LA? | **No.** Wizard / catalog only. Live samples are the capture-top SRAM. |

---

## Download

The Alchitry-listed full download is the **tag zip**, not `main`:

**https://github.com/greg676/vivado_neorv32/archive/refs/tags/pvla.zip**

Release page: https://github.com/greg676/vivado_neorv32/releases/tag/pvla  
Tree: https://github.com/greg676/vivado_neorv32/tree/pvla

Unzip **once** (prefix `vivado_neorv32-pvla/`). Open `human/README.md`. That file is the Tcl / SRAM / PulseView TOC. This page is the wiki.
