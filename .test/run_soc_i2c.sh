#!/usr/bin/env bash
# run_soc_i2c.sh - build .test/i2c/i2c_soc.S and run it on your soc (step 12c-1)
#
#   .test/run_soc_i2c.sh        (or: make test-soc-i2c)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32i -mabi=ilp32 -o "$OUT/i2c_soc.o" .test/i2c/i2c_soc.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/i2c_soc.elf" "$OUT/i2c_soc.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/i2c_soc.elf" > "$OUT/i2c_soc.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/i2c_soc.elf" "$OUT/i2c_soc.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -s tb_soc_i2c -o "$OUT/soc_i2c.vvp" .test/tb_soc_i2c.v .test/sim_models/mpu6050.v "$CODE"/*.v 2> "$OUT/soc_i2c_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_i2c_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_i2c_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_i2c.vvp" +hex="$OUT/i2c_soc.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
