# quartus.tcl - Quartus Prime (Lite) compile of soc_top: map, fit, timing, power
#
#   quartus_sh -t quartus.tcl      (run from the build directory)
#
# Environment (set by the Makefile):
#   SYN_SRCS        Verilog sources (absolute paths, space separated)
#   SYN_DEFINES     Verilog macros, e.g. IMEM_ROM (may be empty)
#   QUARTUS_FAMILY  e.g. "Cyclone IV E"
#   QUARTUS_DEVICE  e.g. EP4CE115F29C7
#   CLK_PERIOD_NS   clock constraint
#   TOGGLE_RATE     default toggle rate for vectorless power, e.g. 12.5%
#   RPT_DIR         where the reports go
#
# Every port except clk is a virtual pin, so no I/O cells are used and the
# numbers are for the CPU logic itself.

load_package flow

set srcs   $::env(SYN_SRCS)
set defs   $::env(SYN_DEFINES)
set family $::env(QUARTUS_FAMILY)
set device $::env(QUARTUS_DEVICE)
set period $::env(CLK_PERIOD_NS)
set toggle $::env(TOGGLE_RATE)
set rpt    $::env(RPT_DIR)

file mkdir $rpt

set f [open soc_top.sdc w]
puts $f "create_clock -name clk -period $period \[get_ports clk\]"
puts $f "derive_clock_uncertainty"
close $f

project_new soc_top -overwrite
set_global_assignment -name FAMILY $family
set_global_assignment -name DEVICE $device
set_global_assignment -name TOP_LEVEL_ENTITY soc_top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL
set_global_assignment -name SDC_FILE soc_top.sdc
# regfile.v uses i++, so read everything as SystemVerilog
foreach s $srcs { set_global_assignment -name SYSTEMVERILOG_FILE $s }
foreach d $defs { set_global_assignment -name VERILOG_MACRO "$d=1" }
foreach p {reset imem_we imem_waddr[*] imem_wdata[*] PC[*] MemWrite ALUResult[*] WriteData[*]} {
    set_instance_assignment -name VIRTUAL_PIN ON -to $p
}
# Vectorless power estimate
set_global_assignment -name POWER_USE_INPUT_FILES OFF
set_global_assignment -name POWER_DEFAULT_TOGGLE_RATE $toggle
set_global_assignment -name POWER_DEFAULT_INPUT_IO_TOGGLE_RATE $toggle
export_assignments

execute_module -tool map
execute_module -tool fit
execute_module -tool sta -args "--report_script=[file normalize $::env(STA_SCRIPT)]"
execute_module -tool asm   ;# quartus_pow needs an assembled design
execute_module -tool pow

project_close

foreach r {map.summary fit.summary sta.summary pow.summary map.rpt fit.rpt sta.rpt pow.rpt} {
    if {[file exists output_files/soc_top.$r]} {
        file copy -force output_files/soc_top.$r $rpt/quartus_$r
    }
}
