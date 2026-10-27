# quartus_sta.tcl - report script for quartus_sta (called from quartus.tcl)
#
# Runs in the already-open timing netlist (slow 1200mV 85C model by default)
# and writes the Fmax summary, the worst setup paths and a machine-readable
# summary for report.py.

set rpt $::env(RPT_DIR)

report_clock_fmax_summary -file $rpt/quartus_fmax.rpt
report_timing -setup -npaths 10 -detail full_path -file $rpt/quartus_critical_paths.rpt

set fmax ""
set rfmax ""
foreach info [get_clock_fmax_info] {
    lassign $info clk_name fmax rfmax
}

# get_timing_paths returns a collection: walk it to get the worst path
foreach_in_collection path [get_timing_paths -setup -npaths 1] { set p $path }
set slack [get_path_info $p -slack]
set corner "slow model"
catch { set corner [get_operating_conditions_info [get_operating_conditions] -display_name] }
set f [open $rpt/quartus_summary.txt w]
puts $f "tool=quartus"
puts $f "family=$::env(QUARTUS_FAMILY)"
puts $f "device=$::env(QUARTUS_DEVICE)"
puts $f "clk_period_ns=$::env(CLK_PERIOD_NS)"
puts $f "corner=$corner"
puts $f "wns_ns=$slack"
puts $f "fmax_mhz=$fmax"
puts $f "restricted_fmax_mhz=$rfmax"
puts $f "crit_datapath_ns=[get_path_info $p -data_delay]"
puts $f "crit_start=[get_node_info -name [get_path_info $p -from]]"
puts $f "crit_end=[get_node_info -name [get_path_info $p -to]]"
puts $f "crit_logic_levels=[get_path_info $p -num_logic_levels]"
puts $f "crit_skew_ns=[get_path_info $p -clock_skew]"
close $f
