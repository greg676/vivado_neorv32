# PVLA Block Design hooks.
# Lives in the xilinx_blockdiagram file group so Vivado actually calls
# init / post_config_ip / post_propagate when the IP is dropped on a BD.
#
# What this does:
#   - Promote FT601 pads to wrapper ports named like the SCOPED_TO_REF XDC.
#   - Wire clk / rst_n from the Alchitry Au V2 board (sys_clock / reset) when
#     a board part is selected, otherwise to typed external ports with FREQ_HZ.
#   - If C_HAS_AXI=1, clock s_axi_aclk from the same sys clock. Never invent
#     an AXI master or an AXI interconnect.
#
# Probe ports stay on the canvas (example Tcl may export them).

proc init { cellpath otherInfo } {}

proc post_config_ip { cellpath otherInfo } {
  pvla_bd_autoconnect $cellpath
}

proc propagate { cellpath otherInfo } {}

proc post_propagate { cellpath otherInfo } {
  pvla_bd_autoconnect $cellpath
}

proc pvla_bd_dangling { obj } {
  if {$obj eq ""} {
    return 1
  }
  if {[string match "*intf*" [get_property CLASS $obj]]} {
    return [expr {[get_bd_intf_nets -quiet -of_objects $obj] eq ""}]
  }
  return [expr {[get_bd_nets -quiet -of_objects $obj] eq ""}]
}

proc pvla_bd_try_board { rule config obj } {
  if {$obj eq ""} {
    return 0
  }
  if {![pvla_bd_dangling $obj]} {
    return 1
  }
  if {[current_board_part -quiet] eq ""} {
    return 0
  }
  if {[catch { apply_bd_automation -rule $rule -config $config $obj }]} {
    return 0
  }
  return [expr {![pvla_bd_dangling $obj]}]
}

proc pvla_bd_ensure_clk_port { name freq associated_reset } {
  set port [get_bd_ports -quiet /$name]
  if {$port eq ""} {
    set port [create_bd_port -dir I -type clk -freq_hz $freq $name]
  }
  catch { set_property CONFIG.FREQ_HZ $freq $port }
  if {$associated_reset ne "" && [get_bd_ports -quiet /$associated_reset] ne ""} {
    catch { set_property CONFIG.ASSOCIATED_RESET $associated_reset $port }
  }
  return $port
}

proc pvla_bd_ensure_rst_port { name } {
  set port [get_bd_ports -quiet /$name]
  if {$port eq ""} {
    set port [create_bd_port -dir I -type rst $name]
  }
  catch { set_property CONFIG.POLARITY ACTIVE_LOW $port }
  return $port
}

proc pvla_bd_connect { pin port } {
  if {$pin eq "" || $port eq ""} {
    return
  }
  if {![pvla_bd_dangling $pin]} {
    return
  }
  catch { connect_bd_net $pin $port }
}

# Wire one PVLA cell so validate_bd_design can succeed.
# Safe to call more than once (skips pins that already have a net).
proc pvla_bd_autoconnect { cellpath } {
  set cell [get_bd_cells -quiet $cellpath]
  if {$cell eq ""} {
    return
  }

  set phy 0
  set has_axi 0
  catch { set phy [get_property CONFIG.C_PHY $cell] }
  catch { set has_axi [get_property CONFIG.C_HAS_AXI $cell] }

  if {$phy == 0} {
    set clk_pin [get_bd_pins -quiet $cellpath/clk]
    set clk_if  [get_bd_intf_pins -quiet $cellpath/clk]
    set rst_pin [get_bd_pins -quiet $cellpath/rst_n]
    set rst_if  [get_bd_intf_pins -quiet $cellpath/rst_n]

    # Board Connection Automation first (needs board_part + sys_clock / reset).
    pvla_bd_try_board xilinx.com:bd_rule:board {Board_Interface sys_clock} $clk_if
    pvla_bd_try_board xilinx.com:bd_rule:board {Board_Interface sys_clock} $clk_pin
    pvla_bd_try_board xilinx.com:bd_rule:board {Board_Interface reset} $rst_if
    pvla_bd_try_board xilinx.com:bd_rule:board {Board_Interface reset} $rst_pin

    # Part-only fallback: typed external ports. 100 MHz Au/Pt oscillator.
    if {[pvla_bd_dangling $clk_pin]} {
      set clk_port [pvla_bd_ensure_clk_port clk 100000000 rst_n]
      pvla_bd_connect $clk_pin $clk_port
    }
    if {[pvla_bd_dangling $rst_pin]} {
      set rst_port [pvla_bd_ensure_rst_port rst_n]
      pvla_bd_connect $rst_pin $rst_port
      catch { set_property CONFIG.ASSOCIATED_RESET rst_n [get_bd_ports -quiet /clk] }
    }

    foreach p {ft_clk ft_wakeup ft_reset ft_rxf ft_txe ft_oe ft_rd ft_wr ft_be ft_data} {
      set pin [get_bd_pins -quiet $cellpath/$p]
      if {![pvla_bd_dangling $pin]} {
        continue
      }
      catch { make_bd_pins_external -name $p $pin }
    }
    set ftclk [get_bd_ports -quiet /ft_clk]
    if {$ftclk ne ""} {
      catch { set_property CONFIG.FREQ_HZ 100000000 $ftclk }
    }
  } else {
    set sclk [get_bd_pins -quiet $cellpath/sample_clk]
    set srst [get_bd_pins -quiet $cellpath/sample_rst_n]
    if {[pvla_bd_dangling $sclk]} {
      set p [pvla_bd_ensure_clk_port sample_clk 100000000 sample_rst_n]
      pvla_bd_connect $sclk $p
    }
    if {[pvla_bd_dangling $srst]} {
      pvla_bd_connect $srst [pvla_bd_ensure_rst_port sample_rst_n]
    }
    set axis [get_bd_intf_pins -quiet $cellpath/m_axis]
    if {$axis ne "" && [get_bd_intf_nets -quiet -of_objects $axis] eq ""} {
      catch { make_bd_intf_pins_external -name m_axis $axis }
    }
  }

  # AXI-lite is optional and off by default. If the pin still exists (GUI
  # enablement missed it, or C_HAS_AXI=1), clock it from sys clk. Do not
  # create a SmartConnect / AXI interconnect / dummy master.
  set aclk [get_bd_pins -quiet $cellpath/s_axi_aclk]
  set arst [get_bd_pins -quiet $cellpath/s_axi_aresetn]
  if {$aclk ne ""} {
    set clk_port [get_bd_ports -quiet /clk]
    if {$clk_port eq ""} {
      set clk_port [get_bd_ports -quiet /sys_clock]
    }
    if {[pvla_bd_dangling $aclk] && $clk_port ne ""} {
      pvla_bd_connect $aclk $clk_port
    }
  }
  if {$arst ne ""} {
    set rst_port [get_bd_ports -quiet /rst_n]
    if {$rst_port eq ""} {
      set rst_port [get_bd_ports -quiet /reset]
    }
    if {[pvla_bd_dangling $arst] && $rst_port ne ""} {
      pvla_bd_connect $arst $rst_port
    }
  }
  if {$has_axi} {
    set saxi [get_bd_intf_pins -quiet $cellpath/s_axi]
    if {$saxi ne "" && [get_bd_intf_nets -quiet -of_objects $saxi] eq ""} {
      catch { make_bd_intf_pins_external -name s_axi $saxi }
    }
  }
}
