#!/usr/bin/env bash
# check_bram.sh - do imem.v and dmem.v become block RAM in a synthesis tool? (step 15a)
#
#   .test/check_bram.sh          (or: make check-bram)
#
# Runs the open-source Yosys on each memory alone (Vivado decides in the real build: see
# "Block RAM Tile" in build/fpga/boot/utilization.rpt) and counts the block RAMs.
# It checks the KIND of memory only, not whether the right word comes out: make test does that.
set -u
cd "$(dirname "$0")/.."
CODE=${CODE:-code}
command -v yosys > /dev/null || { echo "yosys is not installed: look at utilization.rpt after make fpga-boot"; exit 2; }
OUT=.test/out; mkdir -p "$OUT"
status=0
check() {   # module, extra yosys command, extra file
  local log="$OUT/bram_$1.log" n
  yosys -p "read_verilog -sv $CODE/$1.v ${3:-}; $2 synth_xilinx -family xc7 -top $1; stat" > "$log" 2>&1 \
    || { echo "FAIL  $1: yosys stopped: $(grep ERROR "$log")"; return 1; }
  n=$(awk '/Number of cells/{s=1; n=0} s && $1 ~ /^RAMB/{n+=$2} END{print n+0}' "$log")
  if [ "$n" -gt 0 ]; then echo "PASS  $1: $n block RAM"
  else echo "FAIL  $1 has no block RAM: it is built from LUTs. Is the read inside always @(posedge clk)?"; return 1; fi
}
check imem 'chparam -set INIT_FILE "rv32i_test.hex" imem;' & a=$!
check dmem '' $CODE/dmem_lane.v & b=$!
wait $a || status=1
wait $b || status=1
[ $status = 0 ] && { echo; echo "ALL PASS (2 checks)"; }
exit $status
