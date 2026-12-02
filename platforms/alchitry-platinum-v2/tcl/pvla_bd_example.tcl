# ── pvla_bd_example.tcl ─────────────────────────────────────────
# Example Block Design: one PVLA instance, channels configurable,
# no FT601 nets drawn on the canvas.
#
# From platforms/alchitry-platinum-v2:
#   vivado -mode batch -source tcl/pvla_bd_example.tcl
#
# Optional before sourcing:
#   set pvla_num_ch    8          ;# 4, 8, or 16
#   set pvla_phy       0          ;# 0=FT601  1=STREAM
#   set pvla_board     0          ;# 0=PT_ALPHA  1=PT_V2  2=AU_V2
#   set pvla_has_axi   0          ;# 0=USB-only  1=AXI-lite on canvas
#   set skip_wrapper   0
#
# This does not program flash. It does not instantiate MIG / DDR3 / NeoRV32.
# Optional later: connect NeoRV32 AXI master to s_axi when pvla_has_axi=1.
# PHY is the PR #18/#19 Lucid WR / 4 KiB burst core (not the old echo).
# Clock/reset are wired by ip/pvla/bd/bd.tcl so validate_bd_design can pass.

if {![info exists pvla_num_ch]}  { set pvla_num_ch  8 }
if {![info exists pvla_phy]}     { set pvla_phy     0 }
if {![info exists pvla_board]}   { set pvla_board   0 }
if {![info exists pvla_has_axi]} { set pvla_has_axi 0 }

if {$pvla_num_ch != 4 && $pvla_num_ch != 8 && $pvla_num_ch != 16} {
  error "pvla_num_ch must be 4, 8, or 16 (got $pvla_num_ch)"
}

set script_dir  [file dirname [file normalize [info script]]]
set plat_dir    [file dirname $script_dir]
set repo_root   [file dirname [file dirname $plat_dir]]
set ip_repo     [file join $repo_root ip]
set project_dir [file join $plat_dir vivado_project_pvla_bd]
set part        xc7a100tfgg484-2

puts "PVLA example BD (Pt V2)"
puts "  channels : $pvla_num_ch"
puts "  PHY      : $pvla_phy   (0=FT601 Lucid WR / 4 KiB  1=STREAM)"
puts "  board    : $pvla_board (0=PT_ALPHA 1=PT_V2 2=AU_V2)"
puts "  AXI-lite : $pvla_has_axi"
puts "  ip repo  : $ip_repo"

create_project -force pvla_bd $project_dir -part $part
set_property ip_repo_paths $ip_repo [current_project]
update_ip_catalog -rebuild

create_bd_design pvla_bd

create_bd_cell -type ip -vlnv greg676:user:pvla:1.0 pvla_0
set_property -dict [list \
  CONFIG.C_NUM_CH          $pvla_num_ch \
  CONFIG.C_SAMPLE_MHZ      {200} \
  CONFIG.C_SAMPLE_DIV      {1} \
  CONFIG.C_SAMPLE_CLK_SRC  {0} \
  CONFIG.C_INPUT_PATH      {0} \
  CONFIG.C_PAD_MODE        {0} \
  CONFIG.C_PRETRIG_SAMPLES {4096} \
  CONFIG.C_PHY             $pvla_phy \
  CONFIG.C_BOARD           $pvla_board \
  CONFIG.C_HAS_AXI         $pvla_has_axi \
  CONFIG.C_INCLUDE_BR_XDC  {0} \
  CONFIG.C_DEFAULT_SOURCE  {0} \
] [get_bd_cells pvla_0]

# Probe ports stay on the canvas for the user to wire (or make external).
make_bd_pins_external -name probe_i [get_bd_pins pvla_0/probe_i]
make_bd_pins_external -name status_o [get_bd_pins pvla_0/status_o]

set bd_tcl [file join $ip_repo pvla/bd/bd.tcl]
if {![file exists $bd_tcl]} {
  error "missing $bd_tcl"
}
source $bd_tcl
pvla_bd_autoconnect /pvla_0

if {$pvla_has_axi} {
  puts "AXI-lite is external. Optional: wire NeoRV32 as master (not required)."
}

regenerate_bd_layout
validate_bd_design -force
save_bd_design

if {![info exists skip_wrapper] || !$skip_wrapper} {
  make_wrapper -files [get_files pvla_bd.bd] -top
  set wrap [get_files -quiet *pvla_bd_wrapper.v]
  if {$wrap eq ""} {
    set wrap [get_files -quiet *pvla_bd_wrapper.vhd]
  }
  if {$wrap ne ""} {
    set_property top [file rootname [file tail $wrap]] [current_fileset]
  }
}

puts "Project: $project_dir/pvla_bd.xpr"
puts "RAM program later (do not flash)."
puts "GUI check: probe_i width is $pvla_num_ch; no FT601 cell-to-cell nets."
