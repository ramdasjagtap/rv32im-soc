#!/usr/bin/env bash
# run_soc_spi.sh - build .test/spi/spi_soc.S and run it on your soc (step 11b-1)
#
#   .test/run_soc_spi.sh        (or: make test-soc-spi)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32i -mabi=ilp32 -o "$OUT/spi_soc.o" .test/spi/spi_soc.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/spi_soc.elf" "$OUT/spi_soc.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/spi_soc.elf" > "$OUT/spi_soc.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/spi_soc.elf" "$OUT/spi_soc.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -o "$OUT/soc_spi.vvp" .test/tb_soc_spi.v "$CODE"/*.v 2> "$OUT/soc_spi_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_spi_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_spi_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_spi.vvp" +hex="$OUT/spi_soc.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
