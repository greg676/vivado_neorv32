# Vivado IP repository

Add this directory once (not the zip root, not `ip/pvla`):

**Settings → IP → Repository →** `<unzip>/ip`

GitHub zip unpacks as `vivado_neorv32-<branch>`. Vivado scans **one level**: it looks for `ip/pvla/component.xml`. Pointing at the unzip root or at `ip/pvla` shows **no IP**. Then **Refresh** the catalog. VLNV `greg676:user:pvla:1.0`.

If it still misses: `python3 ip/pvla/scripts/check_pvla_ip.py` prints a component.xml vs packager dump. Do not run `pvla_vivado_ip.tcl` unless you have Vivado and want to regenerate checksums. Do not rewrite NeoRV32.

| VLNV | GUI | Notes |
|---|---|---|
| `greg676:user:pvla:1.0` | Channels 1–8, PHY, Ft+ board | PulseView logic analyzer. FT601 Lucid WR / 4 KiB bursts; pins in IP-scoped XDCs. |
| `NEORV32:user:neorv32:*` | CPU / memory / peripherals | Packaged from the NEORV32 tree (`neorv32_vivado_ip.tcl`), not from this folder. Do not rewrite it. |

PVLA packaging (same flow as NEORV32): `ip/pvla/pvla_vivado_ip.tcl`.
