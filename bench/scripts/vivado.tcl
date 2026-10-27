# vivado.tcl - Vivado (non-project, out-of-context) implementation of soc_top
#
#   vivado -mode batch -source vivado.tcl      (run from the build directory)
#
# Environment (set by the Makefile):
#   SYN_SRCS       Verilog sources (absolute paths, space separated)
#   SYN_DEFINES    Verilog macros, e.g. IMEM_ROM (may be empty)
#   VIVADO_PART    target part, e.g. xc7a35tcpg236-1
#   CLK_PERIOD_NS  clock constraint
#   TOGGLE_RATE    default toggle rate for vectorless power, e.g. 12.5%
#   VIVADO_FLATTEN synth_design -flatten_hierarchy: rebuilt (default, best
#                  timing) or none (keeps module boundaries for per-module area)
#   RPT_DIR        where the reports go
#
# Out-of-context mode: no I/O buffers or pins are inserted, so the numbers are
# for the CPU logic itself.  Fmax comes from the worst register-to-register
# setup path: Tmin = period - WNS.

set srcs   $::env(SYN_SRCS)
set defs   $::env(SYN_DEFINES)
set part   $::env(VIVADO_PART)
set period $::env(CLK_PERIOD_NS)
set rpt    $::env(RPT_DIR)
set flat   $::env(VIVADO_FLATTEN)

file mkdir $rpt

set vdefs {}
foreach d $defs { lappend vdefs -verilog_define $d }

# Clock constraint, read before synthesis so synthesis is timing driven
set xdc [file normalize clocks.xdc]
set f [open $xdc w]
puts $f "create_clock -name clk -period $period \[get_ports clk\]"
close $f

read_verilog -sv $srcs
read_xdc -mode out_of_context $xdc
synth_design -top soc_top -part $part -mode out_of_context \
    -flatten_hierarchy $flat {*}$vdefs
report_utilization -file $rpt/vivado_synth_utilization.rpt

# Vectorless power: reset and the program-load port are idle while the CPU runs
set_switching_activity -default_toggle_rate [string trimright $::env(TOGGLE_RATE) %]
set_switching_activity -toggle_rate 0 -static_probability 0 \
    [get_ports {reset imem_we imem_waddr[*] imem_wdata[*]}]

opt_design
place_design
phys_opt_design
route_design

report_utilization                         -file $rpt/vivado_utilization.rpt
report_utilization -hierarchical           -file $rpt/vivado_utilization_hier.rpt
report_timing_summary -max_paths 10        -file $rpt/vivado_timing_summary.rpt
report_timing -setup -max_paths 10 -nworst 1 -path_type full -input_pins \
              -sort_by slack               -file $rpt/vivado_critical_paths.rpt
report_power                               -file $rpt/vivado_power.rpt

# Machine-readable summary for report.py
set p    [lindex [get_timing_paths -setup -max_paths 1 -nworst 1] 0]
set wns  [get_property SLACK $p]
set tmin [expr {$period - $wns}]
set f [open $rpt/vivado_summary.txt w]
puts $f "tool=vivado"
puts $f "part=$part"
puts $f "clk_period_ns=$period"
puts $f "flatten_hierarchy=$flat"
puts $f "wns_ns=$wns"
puts $f "tmin_ns=$tmin"
puts $f "fmax_mhz=[expr {1000.0 / $tmin}]"
puts $f "crit_datapath_ns=[get_property DATAPATH_DELAY $p]"
puts $f "crit_logic_levels=[get_property LOGIC_LEVELS $p]"
puts $f "crit_start=[get_property STARTPOINT_PIN $p]"
puts $f "crit_end=[get_property ENDPOINT_PIN $p]"
puts $f "crit_skew_ns=[get_property SKEW $p]"
close $f
puts "vivado.tcl: WNS = $wns ns, Fmax = [format %.2f [expr {1000.0 / $tmin}]] MHz"
