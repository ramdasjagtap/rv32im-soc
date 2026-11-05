# build.tcl - Vivado (non-project, batch) build of fpga/fpga_top.v for the PYNQ-Z2.
# Called by `make fpga PROG=<name>`; every input comes from environment variables:
#   PART      FPGA part                         (xc7z020clg400-1 = PYNQ-Z2)
#   XDC       pin constraints                   (fpga/pynq_z2.xdc)
#   TEXT_HEX  instruction memory image          (build/sw-rv32im/<prog>/text.hex)
#   DATA_HEX  data memory image, word per line  (build/sw-rv32im/<prog>/data_words.hex)
#   OUT       output folder: fpga_top.bit and the reports
# The two hex files are read by $readmemh at synthesis and become the memories'
# contents in the bitstream (TEXT_HEX/DATA_HEX are fpga_top's parameters).
set part $env(PART)
set out  $env(OUT)
file mkdir $out

read_verilog -sv [glob code/*.v] fpga/fpga_top.v
read_xdc $env(XDC)

synth_design -top fpga_top -part $part \
    -generic "TEXT_HEX=\"$env(TEXT_HEX)\"" -generic "DATA_HEX=\"$env(DATA_HEX)\""
report_utilization -file $out/utilization_synth.rpt
opt_design
place_design
route_design
report_utilization    -file $out/utilization.rpt
report_timing_summary -file $out/timing.rpt -max_paths 5
report_drc            -file $out/drc.rpt
write_bitstream -force $out/fpga_top.bit

# one line for the Makefile: did timing pass at 50 MHz?
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
puts "FPGA_RESULT wns=$wns"
