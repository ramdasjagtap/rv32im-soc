#!/usr/bin/env bash
# run_imem_write.sh - build .test/boot/imem_write.S and run it on code/soc.v (step 8e-1)
#   .test/run_imem_write.sh [plusargs]      (or: make test-imem-write ARGS=+verbose)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}
${P}as -march=rv32i -mabi=ilp32 -o "$OUT/imem_write.o" .test/boot/imem_write.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/imem_write.elf" "$OUT/imem_write.o" || exit 2
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/imem_write.elf" "$OUT/imem_write.hex" > /dev/null || exit 2
if ! iverilog -g2012 -Wall -s tb_imem_write -o "$OUT/imem_write.vvp" .test/tb_imem_write.v code/*.v \
     2> "$OUT/imem_write_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/imem_write_compile.log"; exit 2
fi
vvp -n "$OUT/imem_write.vvp" +hex="$OUT/imem_write.hex" "$@" | grep -a -v -E '\$finish called|readmemh'
