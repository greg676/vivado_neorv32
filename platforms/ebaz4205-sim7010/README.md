# SIM7010 — EBAZ4205 constraint pack (T1)

Lab mule for **Alchitry Labs** board **`SIM7010`**. Silicon **XC7Z010-1CLG400** (`xc7z010clg400-1`). The **only** harness is this **EBAZ4205** card.

Not AUZ010. Not SIM7020. Do not copy these balls onto Au-form CAD. Labs Loader does **not** claim this board. Justin owns Labs `Board.XilinxBoard` / PinConverter — this pack does not invent those APIs.

T1 HDL is **not** forked here. Reuse the Project-store stubs:

- `docs/tutorials/auz-axi-mm/axi_mm_regs.v`
- `docs/tutorials/auz-axi-mm/alchitry_top.luc`

(T2: `docs/tutorials/auz-axi-status/`.) Import Existing File the `.v` (Labs 2.0.13). AXI slave on **M_AXI_GP0** at **`0x4000_0000`**. Clock/reset = PS **`FCLK_CLK0`** / **`FCLK_RESET0_N`**.

## Constraints

| File | What |
| --- | --- |
| [`constraints/sim7010_ebaz4205.xdc`](constraints/sim7010_ebaz4205.xdc) | EBAZ **PACKAGE_PIN**s. Labs: Import Existing File as XDC. Vivado: `read_xdc` |
| [`constraints/sim7010.acf`](constraints/sim7010.acf) | Alchitry **names** (`CLOCK`, `LED0`–`LED7`, …) for a family-branch PinConverter. No `SIDE(TOP)` / `PINOUT(V2)` — no DF40 |

Onboard T1 LEDs: **W13** = `led[0]`, **W14** = `led[1]` (xjtuecho `greenLED` / `redLED`). `led[2:7]` land on DATA1 so the 8-bit T1 port places — they are not Control LEDs.

Console UART is **not** in this XDC: EBAZ **J7** PS UART1 **MIO 24/25**, **115200 8N1**, Chinese USB-UART. JTAG is **J8** + Chinese USB-JTAG (`hw_server` / `xsdb`).

## Labs / Vitis pick

Board **`SIM7010`**. Template **`auz-axi-mm`**. Omit Alchitry `board_part`. Vitis peek/poke GP0; do not use Labs Loader.

Pin table paper: Project store `docs/sim7010.md` and `docs/constraints/sim7010-ebaz4205.md`.

## Sources

- [xjtuecho/EBAZ4205 `Development/EBAZ4205.xdc`](https://github.com/xjtuecho/EBAZ4205/blob/master/Development/EBAZ4205.xdc)
- [SuperThunder J7/J8 notes](https://github.com/SuperThunder/EBAZ4205_Resources/blob/master/Notes/ebaz4205-notes.txt)
