#!/usr/bin/env bash
# run_soc_adc.sh - build .test/adc/adc_soc.S and run it on your soc (step 16a-2)
#
#   .test/run_soc_adc.sh        (or: make test-soc-adc)
set -u
cd "$(dirname "$0")/.."
OUT=${OUT:-.test/out}
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32i_zicsr -mabi=ilp32 -o "$OUT/adc_soc.o" .test/adc/adc_soc.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/adc_soc.elf" "$OUT/adc_soc.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/adc_soc.elf" > "$OUT/adc_soc.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/adc_soc.elf" "$OUT/adc_soc.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -o "$OUT/soc_adc.vvp" .test/tb_soc_adc.v "$CODE"/*.v 2> "$OUT/soc_adc_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_adc_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_adc_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_adc.vvp" +hex="$OUT/adc_soc.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
