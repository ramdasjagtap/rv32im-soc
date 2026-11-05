# program.tcl - load a bitstream into the PYNQ-Z2 over its USB (JTAG) cable.
#   BIT  the .bit file   (make fpga-program PROG=<name> sets it)
open_hw_manager
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices xc7z020*] 0]
current_hw_device $dev
set_property PROGRAM.FILE $env(BIT) $dev
program_hw_devices $dev
puts "programmed $env(BIT)"
close_hw_target
