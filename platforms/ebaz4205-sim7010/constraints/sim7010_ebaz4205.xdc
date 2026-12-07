# SIM7010 — EBAZ4205 T1 harness (auz-axi-mm)
# Part: xc7z010clg400-1
# Not AUZ010. Not SIM7020. Do not copy these balls onto Au-form CAD.
#
# AXI T1 wrap (Vitis / unspoken BD, not this file):
#   clk    <- FCLK_CLK0      (100 MHz paper)
#   rst_n  <- FCLK_RESET0_N
#   S_AXI_* <-> M_AXI_GP0    (0x4000_0000)
#
# Console UART is PS, not these usb_* ports:
#   J7 Tx = MIO 24, Rx = MIO 25, 115200 8N1 (Chinese USB-UART)
# JTAG is J8 + Chinese USB-JTAG (Labs Loader does not claim EBAZ).
#
# LED colors: xjtuecho Development/EBAZ4205.xdc (W13 greenLED, W14 redLED).
# SuperThunder notes swap red/green — check silkscreen; do not restamp AUZ010.

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

## Onboard LEDs (T1 led[1:0])
set_property -dict {PACKAGE_PIN W13 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN W14 IOSTANDARD LVCMOS33} [get_ports {led[1]}]

## T1 led[7:2] — DATA1 header, not Control LEDs (8-bit port must place)
set_property -dict {PACKAGE_PIN A20 IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN H16 IOSTANDARD LVCMOS33} [get_ports {led[3]}]
set_property -dict {PACKAGE_PIN B19 IOSTANDARD LVCMOS33} [get_ports {led[4]}]
set_property -dict {PACKAGE_PIN B20 IOSTANDARD LVCMOS33} [get_ports {led[5]}]
set_property -dict {PACKAGE_PIN C20 IOSTANDARD LVCMOS33} [get_ports {led[6]}]
set_property -dict {PACKAGE_PIN H17 IOSTANDARD LVCMOS33} [get_ports {led[7]}]

## Lucid usb_* loopback — not J7 console
set_property -dict {PACKAGE_PIN D20 IOSTANDARD LVCMOS33} [get_ports usb_rx]
set_property -dict {PACKAGE_PIN D18 IOSTANDARD LVCMOS33} [get_ports usb_tx]

## Optional X5 PL oscillator (DNP on stock EBAZ). Default T1 uses FCLK_CLK0.
# set_property -dict {PACKAGE_PIN N18 IOSTANDARD LVCMOS33} [get_ports clk]
# create_clock -add -name clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

## Optional user button (SuperThunder: A17 active high). Not Alchitry RESET.
# set_property -dict {PACKAGE_PIN A17 IOSTANDARD LVCMOS33} [get_ports btn0]
