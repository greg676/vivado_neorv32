# PVLA complete package — human TOC

This unzip **is** the package. **One extract** on Jetson (`~/Downloads/vivado_neorv32-pvla`). Do not unzip another archive first. Do not clone default `main` (that is the NeoRV32 SoC). **SRAM only. No flash. No QSPI. No NeoRV32 rewrite.**

Wiki (screenshots, what works): **[docs/pvla.md](../docs/pvla.md)**. Package map: **[docs/pvla-package.md](../docs/pvla-package.md)**.

| Layer | Source |
|---|---|
| Catalog IP (`ip/pvla`, BD wizard) | [#33](https://github.com/greg676/vivado_neorv32/pull/33)/[#35](https://github.com/greg676/vivado_neorv32/pull/35) GUI snapshot (`src/` copies so the catalog loads after unzip) |
| Capture top (live SRAM path) | [#38](https://github.com/greg676/vivado_neorv32/pull/38) `7c6dceb` occupancy `queued>=1024`, xfer always |
| Host | [#34](https://github.com/greg676/vivado_neorv32/pull/34) `ad9759c` + stacked [#39](https://github.com/greg676/vivado_neorv32/pull/39) `0a7373d` pattern/decoder applet |

Not [#42](https://github.com/greg676/vivado_neorv32/pull/42) hard-trigger. Not [#41](https://github.com/greg676/vivado_neorv32/pull/41). **Do not merge this tree into `main`.**

## Map

| You need | Open / run |
|---|---|
| **Tcl** | `platforms/alchitry-au-v2/tcl/` — table below |
| **Bitstream** | `platforms/alchitry-au-v2/bitstreams/la_capture_top_v2.bit` (rebuild with Tcl; gitignores `*.bit`) |
| **pulseview-pvla** | `host/libsigrok-pvla/pulseview-pvla` after `./host/libsigrok-pvla/install-jetson.sh` |
| **SRAM only** | `openFPGALoader --fpga-part xc7a35tftg256 --write-sram` — never `--write-flash` |

Catalog IP (BD GUI, 1–8 ch): add `<unzip>/ip`, drop **PVLA**, `C_BOARD=AU_V2`.

## Clone (this snapshot, not `main`)

```bash
git clone --branch pvla --single-branch --depth 1 \
    https://github.com/greg676/vivado_neorv32.git pvla
```

- Tree: https://github.com/greg676/vivado_neorv32/tree/pvla
- Repo: https://github.com/greg676/vivado_neorv32.git
- PRs: [#38](https://github.com/greg676/vivado_neorv32/pull/38) `7c6dceb` · [#34](https://github.com/greg676/vivado_neorv32/pull/34) `ad9759c` · [#39](https://github.com/greg676/vivado_neorv32/pull/39) `0a7373d` · catalog [#33](https://github.com/greg676/vivado_neorv32/pull/33)/[#35](https://github.com/greg676/vivado_neorv32/pull/35)
- Zip: https://github.com/greg676/vivado_neorv32/archive/refs/tags/pvla.zip

## 1. Catalog IP (#33 / #35)

Gregory’s tested zip `pvla-snapshot-fixed-2026-11-28-1025` = commit `56434d3` (`fix/pvla-ip-2025-2`). **`ip/pvla` (including `src/` PHY copies) is still that GUI tree** so Block Design catalog loads after unzip. Live capture RTL is **not** that zip — it is [#38](https://github.com/greg676/vivado_neorv32/pull/38) `7c6dceb`. **Do not merge this snapshot into `main`.**

| Item | Value |
|---|---|
| Part | `xc7a35tftg256-1` (not CSG324, not Pt `xc7a100t`) |
| JTAG | `idcode` `0x362d093` / xc7a35 every SRAM reload |
| USB | FT601 `0403:601f` SuperSpeed 5000M |
| PHY | Lucid DATA-before-WR, 4 KiB FPGA TX, Au Ft+ V2 XDC |
| Host bench | overlapped D3XX IN, 256 KiB..1 MiB, several URBs; 335 MiB/s sink / 257 MiB/s verified |

## 2. Tcl files (`platforms/alchitry-au-v2/tcl/`)

Run from `platforms/alchitry-au-v2` so `./rtl` and `./constraints` resolve. Vivado Tcl shell or `vivado -mode batch -source …`.

| Script | What it does |
|---|---|
| **`rebuild_la_capture.tcl`** | **Use this.** Creates `la_capture_au` on `xc7a35tftg256-1`, adds Lucid PHY + FIFO36 FWFT ping-pong + capture top, impl, copies `bitstreams/la_capture_top_v2.bit`. |
| `run_impl.tcl` | Synth → `write_bitstream`. Sourced by the rebuild scripts. Names the `.bit` from `ft601_mode`. |
| `program_ram.tcl` | Vivado Hardware Manager **RAM** program. Never SPI / QSPI / `.mcs`. |
| `pvla_bd_example.tcl` | Example BD: one `greg676:user:pvla:1.0`, `C_BOARD=AU_V2`. FT601 pads promoted to wrapper ports, not canvas nets. |
| `rebuild_ft601_loopback.tcl` | PHY loopback bench (`LOOPBACK` / `TX_ONLY` / `RX_ONLY`). Not the LA GUI path. |
| `build_tx_only.tcl` | One-liner: `set ft601_mode TX_ONLY` then the loopback rebuild. |
| `build_rx_only.tcl` | Same for `RX_ONLY`. |

**Exact capture rebuild:**

```tcl
cd platforms/alchitry-au-v2
source tcl/rebuild_la_capture.tcl
```

Platinum copies under `platforms/alchitry-platinum-v2/tcl/` are Pt `xc7a100t` — do not SRAM-load those bits onto Au.

## 3. Bitstream

| Path | Role |
|---|---|
| `platforms/alchitry-au-v2/bitstreams/la_capture_top_v2.bit` | Capture top this package programs |
| Proven on jetson-edge | `~/au-d3xx-in/bitstreams/la_capture_top_v2.bit` (header `7a35tftg256`, Vivado 2025.2) |

`*.bit` is gitignored, so a git clone / GitHub auto-zip may not contain the file until Tcl rebuilds it (or the Jetson worker copies the proven bit into that path). **This complete zip is still one extract** — install and Tcl run from the unzip; they do not require a second archive.

## 4. pulseview-pvla

Stock `/usr/bin/pulseview` 0.4.2 does **not** load `pvla`. Keep that binary; only replace libsigrok.

```bash
# from unzip root (one extract — vendor tarball is already in the tree)
./host/libsigrok-pvla/install-jetson.sh
sudo cp host/libsigrok-pvla/udev/60-libsigrok-pvla.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
pulseview-pvla          # ~/.local/bin after install
sigrok-cli-pvla -d pvla --scan
```

`install-jetson.sh` uses `host/libsigrok-pvla/vendor/libsigrok-0.5.2.tar.gz` (no sigrok.org download). Rebuilds into `~/.local/pvla-sigrok`. Installs wrappers to `~/.local/bin`.

Connect → Step 1 **PVLA Alchitry Au V2 Ft+ (`pvla`)** → USB → Scan → **PVLA Alchitry Au V2 Ft+ with 8 channels**.

Do not apt-upgrade PulseView past 0.4.2. Do not click stock PulseView.

## 5. SRAM only

```bash
openFPGALoader --fpga-part xc7a35tftg256 --write-sram \
    platforms/alchitry-au-v2/bitstreams/la_capture_top_v2.bit
# Load SRAM 100%. idcode 0x362d093  xc7a35
```

Never `--write-flash`, `-f`, `.mcs`, `write_cfgmem`, or QSPI. Reload SRAM each test. Confirm `0x362d093` every time.

Vivado equivalent: `vivado -mode batch -source tcl/program_ram.tcl -tclargs bitstreams/la_capture_top_v2.bit` from `platforms/alchitry-au-v2`.

## 6. PR #34 D3XX wrapper notes (`ad9759c`) + #39 applet

`pulseview-pvla` / `sigrok-cli-pvla` put `~/ft601-host/d3xx/unpack/linux-arm-v8` on `LD_LIBRARY_PATH` and set `FTD3XX_LIB`. Overlay `d3xx_bind` also `dlopen`s that path. `exec /usr/bin/pulseview` (Desktop-safe).

| Item | Proven / required |
|---|---|
| `libftd3xx.so` | Loads: `D3XX loaded from …/linux-arm-v8/libftd3xx.so` |
| `PVLA_FT_OPEN_BY_INDEX` | **`0x00000010`**. Value `1` is `FT_OPEN_BY_SERIAL_NUMBER`; `(void*)0` as a serial is NULL → SIGSEGV in `FT_Create` |
| `FT_SetTransferParams` | **Before** `FT_Create`. `dwURBBufferSize` = **1 MiB** (`PVLA_D3XX_CHUNK_MAX`) |
| `FT_SetStreamPipe` | After Create, **256 KiB–1 MiB** (4 KiB is too small for `FT_ReadPipeAsync`) |
| Libusb fallback | Still 4 KiB FPGA burst. Session IN does **not** fill PulseView on this Jetson; D3XX is the acquire path |
| Drain URBs | Wait for `LIBUSB_TRANSFER_CANCELLED` before `free_usb_urbs` (second Run SIGSEGV) |
| Stop | Never `pvla_acquisition_stop` from `usb_transfer_cb` (SIGABRT `usbi_mutex_lock`) |

Vanilla `d7b6806` opened with flag `1` and streamed 4 KiB → SIGSEGV, then `FT_ReadPipeAsync start failed`. This zip ships [#34](https://github.com/greg676/vivado_neorv32/pull/34) `ad9759c` (OPEN_BY_INDEX `0x10`, 4 KiB FPGA burst) plus [#39](https://github.com/greg676/vivado_neorv32/pull/39) `0a7373d` one-shot pattern/decoder applet.

## 7. Jetson worker (later)

Copy **this** zip to `gregoryjackson@jetson-edge:~/Downloads/pvla-complete.zip`. One unzip. Work from `~/Downloads/vivado_neorv32-pvla`. Do not extract a nested zip. Do not `git clone` `main`. Then `install-jetson.sh`, SRAM-load the Au bit, launch `pulseview-pvla`. No flash.
