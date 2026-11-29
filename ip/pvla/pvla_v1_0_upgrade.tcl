# PVLA IP upgrade — keep old BDs opening when parameters are added.
# Map legacy C_PRETRIG_SAMPLES (sample count) onto C_PRETRIG_BRAM
# (RAMB36 count, 4–40, default 16). Ping-pong stays 2 blocks.

proc upgrade { ip core } {
  set samples ""
  catch { set samples [get_property CONFIG.C_PRETRIG_SAMPLES $ip] }
  if {$samples eq "" || $samples <= 0} {
    set_property CONFIG.C_PRETRIG_BRAM 16 $ip
    return
  }
  # One RAMB36 = 1024 packed words × 4 samples/word = 4096 samples.
  set bram [expr {int($samples / 4096)}]
  if {$bram < 4} { set bram 4 }
  if {$bram > 40} { set bram 40 }
  set_property CONFIG.C_PRETRIG_BRAM $bram $ip
}
