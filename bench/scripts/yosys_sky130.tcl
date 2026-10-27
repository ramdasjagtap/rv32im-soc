# yosys_sky130.tcl - ASIC synthesis of soc_top on the sky130 HD standard cells
#
#   yosys -c yosys_sky130.tcl      (run from the build directory)
#
# Environment (set by the Makefile):
#   SYN_SRCS       Verilog sources (absolute paths, space separated)
#   SYN_DEFINES    Verilog macros, e.g. IMEM_ROM (may be empty)
#   SKY130_LIB     liberty file, e.g. sky130_fd_sc_hd__tt_025C_1v80.lib
#   CLK_PERIOD_NS  delay target handed to ABC
#   RPT_DIR        where the reports go
#
# Pass 1 keeps the hierarchy for an area breakdown per module (core, register
# file, ALU, memories).  Pass 2 flattens the design and maps it with a delay
# target, buffering and gate sizing; ABC's "stime -p" prints the longest
# combinational path between flip-flops (the critical path without clock-to-Q
# and setup time).  ltp reports the logic depth on the generic gate netlist.
# Memories become flip-flops here: a real chip would use SRAM macros instead.

yosys -import

set srcs   $::env(SYN_SRCS)
set lib    $::env(SKY130_LIB)
set rpt    $::env(RPT_DIR)
set dps    [expr {int($::env(CLK_PERIOD_NS) * 1000)}]
set dflags {}
foreach d $::env(SYN_DEFINES) { lappend dflags -D$d }

file mkdir $rpt

proc load_design {} {
    global srcs dflags lib
    yosys read_liberty -lib $lib
    yosys read_verilog -sv {*}$dflags {*}$srcs
    yosys hierarchy -check -top soc_top
}

# ---- Pass 1: hierarchical area breakdown ----
log "=== PASS 1: hierarchical ==="
load_design
yosys synth -top soc_top
yosys dfflibmap -liberty $lib
yosys abc -liberty $lib
yosys opt_clean
yosys tee -o $rpt/yosys_area_hier.rpt stat -liberty $lib

# ---- Pass 2: flat, delay-driven mapping ----
yosys design -reset
log "=== PASS 2: flat ==="
load_design
yosys synth -top soc_top -flatten
yosys tee -o $rpt/yosys_ltp.rpt ltp -noff
yosys dfflibmap -liberty $lib
# yosys' default liberty script plus buffering/sizing and a timing report
yosys abc -liberty $lib -D $dps -script "+strash;&get,-n;&fraig,-x;&put;scorr;dc2;dretime;strash;&get,-n;&dch,-f;&nf,{D};&put;buffer;upsize,{D};dnsize,{D};stime,-p"
yosys opt_clean
yosys tee -o $rpt/yosys_area.rpt stat -liberty $lib
yosys write_verilog -noattr soc_top_sky130_netlist.v
