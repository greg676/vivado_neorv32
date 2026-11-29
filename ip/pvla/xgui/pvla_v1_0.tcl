# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set General [ipgui::add_page $IPINST -name "General"]
  ipgui::add_static_text $IPINST -name "About" -parent ${General} -text {PVLA is a fabric logic analyzer that streams to PulseView. User designs keep MIG7/DDR. FT601 pins live in an Ft+ board XDC (SCOPED_TO_REF), not wires on the BD. PHY is Lucid DATA-before-WR with 4 KiB bursts (PR #18/#19).}
  #Adding Group
  set Capture [ipgui::add_group $IPINST -name "Capture" -parent ${General}]
  set C_NUM_CH [ipgui::add_param $IPINST -name "C_NUM_CH" -parent ${Capture}]
  set_property tooltip {Resizes probe_i. Unused channels pad to 0.} ${C_NUM_CH}
  set C_SAMPLE_MHZ [ipgui::add_param $IPINST -name "C_SAMPLE_MHZ" -parent ${Capture}]
  set_property tooltip {200 MS/s first cut (DDR @ 100 MHz). 100 = SDR. 400 later.} ${C_SAMPLE_MHZ}
  set C_PRETRIG_BRAM [ipgui::add_param $IPINST -name "C_PRETRIG_BRAM" -parent ${Capture}]
  set_property tooltip {Circular lock buffer. Slider 4–40 RAMB36, default 16 (64 KiB, ~328 µs at 50 Mword/s). Ping-pong stays 2 blocks / 4 KiB WR. Au has 50. Not DDR3.} ${C_PRETRIG_BRAM}
  ipgui::add_param $IPINST -name "C_DEFAULT_POST" -parent ${Capture}
  set C_DEFAULT_SOURCE [ipgui::add_param $IPINST -name "C_DEFAULT_SOURCE" -parent ${Capture}]
  set_property tooltip {Counter / walking-one / live probes} ${C_DEFAULT_SOURCE}

  #Adding Group
  set PHY [ipgui::add_group $IPINST -name "PHY" -parent ${General} -display_name {PHY and board}]
  set C_PHY [ipgui::add_param $IPINST -name "C_PHY" -parent ${PHY}]
  set_property tooltip {FT601 pads are auto-pinned. STREAM exposes m_axis_* .} ${C_PHY}
  set C_BOARD [ipgui::add_param $IPINST -name "C_BOARD" -parent ${PHY}]
  set_property tooltip {PT_ALPHA first-batch DATA[0:13]; PT_V2 production Pt; AU_V2 Au.} ${C_BOARD}
  set C_INCLUDE_BR_XDC [ipgui::add_param $IPINST -name "C_INCLUDE_BR_XDC" -parent ${PHY}]
  set_property tooltip {Optional. Probe ports stay user-wired unless enabled. Pt only.} ${C_INCLUDE_BR_XDC}

  #Adding Group
  set AXI [ipgui::add_group $IPINST -name "AXI" -parent ${General} -display_name {AXI4-Lite}]
  set C_HAS_AXI [ipgui::add_param $IPINST -name "C_HAS_AXI" -parent ${AXI}]
  set_property tooltip {Arm / trigger / status. Same command word as the FT601 host path.} ${C_HAS_AXI}



}

proc update_PARAM_VALUE.C_BOARD { PARAM_VALUE.C_BOARD } {
	# Procedure called to update C_BOARD when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_BOARD { PARAM_VALUE.C_BOARD } {
	# Procedure called to validate C_BOARD
	return true
}

proc update_PARAM_VALUE.C_DEFAULT_POST { PARAM_VALUE.C_DEFAULT_POST } {
	# Procedure called to update C_DEFAULT_POST when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_DEFAULT_POST { PARAM_VALUE.C_DEFAULT_POST } {
	# Procedure called to validate C_DEFAULT_POST
	return true
}

proc update_PARAM_VALUE.C_DEFAULT_SOURCE { PARAM_VALUE.C_DEFAULT_SOURCE } {
	# Procedure called to update C_DEFAULT_SOURCE when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_DEFAULT_SOURCE { PARAM_VALUE.C_DEFAULT_SOURCE } {
	# Procedure called to validate C_DEFAULT_SOURCE
	return true
}

proc update_PARAM_VALUE.C_HAS_AXI { PARAM_VALUE.C_HAS_AXI } {
	# Procedure called to update C_HAS_AXI when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_HAS_AXI { PARAM_VALUE.C_HAS_AXI } {
	# Procedure called to validate C_HAS_AXI
	return true
}

proc update_PARAM_VALUE.C_INCLUDE_BR_XDC { PARAM_VALUE.C_INCLUDE_BR_XDC } {
	# Procedure called to update C_INCLUDE_BR_XDC when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_INCLUDE_BR_XDC { PARAM_VALUE.C_INCLUDE_BR_XDC } {
	# Procedure called to validate C_INCLUDE_BR_XDC
	return true
}

proc update_PARAM_VALUE.C_NUM_CH { PARAM_VALUE.C_NUM_CH } {
	# Procedure called to update C_NUM_CH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_NUM_CH { PARAM_VALUE.C_NUM_CH } {
	# Procedure called to validate C_NUM_CH
	return true
}

proc update_PARAM_VALUE.C_PHY { PARAM_VALUE.C_PHY } {
	# Procedure called to update C_PHY when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_PHY { PARAM_VALUE.C_PHY } {
	# Procedure called to validate C_PHY
	return true
}

proc update_PARAM_VALUE.C_PRETRIG_BRAM { PARAM_VALUE.C_PRETRIG_BRAM } {
	# Procedure called to update C_PRETRIG_BRAM when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_PRETRIG_BRAM { PARAM_VALUE.C_PRETRIG_BRAM } {
	set v [get_property value ${PARAM_VALUE.C_PRETRIG_BRAM}]
	if {$v < 4 || $v > 40} {
		return false
	}
	return true
}

proc update_PARAM_VALUE.C_PRETRIG_SAMPLES { PARAM_VALUE.C_PRETRIG_SAMPLES PARAM_VALUE.C_PRETRIG_BRAM } {
	set bram [get_property value ${PARAM_VALUE.C_PRETRIG_BRAM}]
	set_property value [expr {$bram * 1024 * 4}] ${PARAM_VALUE.C_PRETRIG_SAMPLES}
}

proc validate_PARAM_VALUE.C_PRETRIG_SAMPLES { PARAM_VALUE.C_PRETRIG_SAMPLES } {
	# Procedure called to validate C_PRETRIG_SAMPLES
	return true
}

proc update_PARAM_VALUE.C_SAMPLE_MHZ { PARAM_VALUE.C_SAMPLE_MHZ } {
	# Procedure called to update C_SAMPLE_MHZ when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_SAMPLE_MHZ { PARAM_VALUE.C_SAMPLE_MHZ } {
	# Procedure called to validate C_SAMPLE_MHZ
	return true
}

proc update_PARAM_VALUE.C_S_AXI_ADDR_WIDTH { PARAM_VALUE.C_S_AXI_ADDR_WIDTH } {
	# Procedure called to update C_S_AXI_ADDR_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_S_AXI_ADDR_WIDTH { PARAM_VALUE.C_S_AXI_ADDR_WIDTH } {
	# Procedure called to validate C_S_AXI_ADDR_WIDTH
	return true
}

proc update_PARAM_VALUE.C_S_AXI_DATA_WIDTH { PARAM_VALUE.C_S_AXI_DATA_WIDTH } {
	# Procedure called to update C_S_AXI_DATA_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.C_S_AXI_DATA_WIDTH { PARAM_VALUE.C_S_AXI_DATA_WIDTH } {
	# Procedure called to validate C_S_AXI_DATA_WIDTH
	return true
}


proc update_MODELPARAM_VALUE.C_NUM_CH { MODELPARAM_VALUE.C_NUM_CH PARAM_VALUE.C_NUM_CH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_NUM_CH}] ${MODELPARAM_VALUE.C_NUM_CH}
}

proc update_MODELPARAM_VALUE.C_SAMPLE_MHZ { MODELPARAM_VALUE.C_SAMPLE_MHZ PARAM_VALUE.C_SAMPLE_MHZ } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_SAMPLE_MHZ}] ${MODELPARAM_VALUE.C_SAMPLE_MHZ}
}

proc update_MODELPARAM_VALUE.C_PRETRIG_BRAM { MODELPARAM_VALUE.C_PRETRIG_BRAM PARAM_VALUE.C_PRETRIG_BRAM } {
	set_property value [get_property value ${PARAM_VALUE.C_PRETRIG_BRAM}] ${MODELPARAM_VALUE.C_PRETRIG_BRAM}
}

proc update_MODELPARAM_VALUE.C_PRETRIG_SAMPLES { MODELPARAM_VALUE.C_PRETRIG_SAMPLES PARAM_VALUE.C_PRETRIG_SAMPLES } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_PRETRIG_SAMPLES}] ${MODELPARAM_VALUE.C_PRETRIG_SAMPLES}
}

proc update_MODELPARAM_VALUE.C_DEFAULT_POST { MODELPARAM_VALUE.C_DEFAULT_POST PARAM_VALUE.C_DEFAULT_POST } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_DEFAULT_POST}] ${MODELPARAM_VALUE.C_DEFAULT_POST}
}

proc update_MODELPARAM_VALUE.C_PHY { MODELPARAM_VALUE.C_PHY PARAM_VALUE.C_PHY } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_PHY}] ${MODELPARAM_VALUE.C_PHY}
}

proc update_MODELPARAM_VALUE.C_BOARD { MODELPARAM_VALUE.C_BOARD PARAM_VALUE.C_BOARD } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_BOARD}] ${MODELPARAM_VALUE.C_BOARD}
}

proc update_MODELPARAM_VALUE.C_HAS_AXI { MODELPARAM_VALUE.C_HAS_AXI PARAM_VALUE.C_HAS_AXI } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_HAS_AXI}] ${MODELPARAM_VALUE.C_HAS_AXI}
}

proc update_MODELPARAM_VALUE.C_INCLUDE_BR_XDC { MODELPARAM_VALUE.C_INCLUDE_BR_XDC PARAM_VALUE.C_INCLUDE_BR_XDC } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_INCLUDE_BR_XDC}] ${MODELPARAM_VALUE.C_INCLUDE_BR_XDC}
}

proc update_MODELPARAM_VALUE.C_DEFAULT_SOURCE { MODELPARAM_VALUE.C_DEFAULT_SOURCE PARAM_VALUE.C_DEFAULT_SOURCE } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_DEFAULT_SOURCE}] ${MODELPARAM_VALUE.C_DEFAULT_SOURCE}
}

proc update_MODELPARAM_VALUE.C_S_AXI_ADDR_WIDTH { MODELPARAM_VALUE.C_S_AXI_ADDR_WIDTH PARAM_VALUE.C_S_AXI_ADDR_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_S_AXI_ADDR_WIDTH}] ${MODELPARAM_VALUE.C_S_AXI_ADDR_WIDTH}
}

proc update_MODELPARAM_VALUE.C_S_AXI_DATA_WIDTH { MODELPARAM_VALUE.C_S_AXI_DATA_WIDTH PARAM_VALUE.C_S_AXI_DATA_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.C_S_AXI_DATA_WIDTH}] ${MODELPARAM_VALUE.C_S_AXI_DATA_WIDTH}
}

