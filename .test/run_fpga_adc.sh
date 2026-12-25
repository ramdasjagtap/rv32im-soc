#!/usr/bin/env bash
# run_fpga_adc.sh - the XADC and the pins A0..A5 in fpga/fpga_top.v (step 16a-3)
#
#   .test/run_fpga_adc.sh        (or: make test-fpga-adc)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out; mkdir -p "$OUT"
grep -q ain_p fpga/fpga_top.v || { echo "FAIL  fpga/fpga_top.v has no port ain_p yet"; exit 1; }
if ! iverilog -g2012 -Wall -DTB_TOP=tb_fpga_adc -s tb_fpga_adc -o "$OUT/fpga_adc.vvp" .test/tb_fpga_adc.v \
     .test/sim_models/xilinx_prims.v fpga/fpga_top.v code/*.v 2> "$OUT/fpga_adc_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/fpga_adc_compile.log"; exit 2
fi
# inputs of your soc or of the XADC that nobody drives
grep -E "^fpga/.*(module soc|module XADC).*dangling input port" "$OUT/fpga_adc_compile.log" \
  | sed -E 's/^([^:]*:[0-9]+): .*module ([A-Za-z]+) .*port [0-9]+ \((.*)\) floating.*/NOT CONNECTED  \1: input \3 of \2/' | sort -u
# width mismatches and names that were never declared, in your file
grep -E "^fpga/.*warning" "$OUT/fpga_adc_compile.log" | grep -v -E "timescale|inherited|dangling input port" | sort -u | head -8
vvp -n "$OUT/fpga_adc.vvp" | grep -a -v -E '\$finish called|readmemh|^MMCM:'
