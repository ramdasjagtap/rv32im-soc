#!/usr/bin/env bash
# run_fpga_top.sh - build .test/uart/hi.S and run it on fpga/fpga_top.v (with simulation
# stand-ins for MMCME2_BASE and BUFG from .test/sim_models/).
#
#   .test/run_fpga_top.sh [plusargs]      (or: make test-fpga-top)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}
[ -f fpga/fpga_top.v ] || { echo "fpga/fpga_top.v does not exist yet"; exit 2; }

${P}as -march=rv32i -mabi=ilp32 -o "$OUT/hi.o" .test/uart/hi.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/hi.elf" "$OUT/hi.o" || exit 2
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/hi.elf" "$OUT/hi.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -s tb_fpga_top -o "$OUT/fpga_top.vvp" .test/tb_fpga_top.v \
     .test/sim_models/xilinx_prims.v fpga/fpga_top.v code/*.v 2> "$OUT/fpga_top_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/fpga_top_compile.log"; exit 2
fi
grep -v -E "timescale|inherited|implicitly|^\s*$" "$OUT/fpga_top_compile.log" | grep -i -E "warn|error" | head -5
vvp -n "$OUT/fpga_top.vvp" +hex="$OUT/hi.hex" "$@" | grep -a -v -E '\$finish called|readmemh'
