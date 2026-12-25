#!/usr/bin/env bash
# run_soc_uart.sh - build .test/uart/hi.S and run it on your soc (code/soc.v with the uart)
#
#   .test/run_soc_uart.sh [plusargs]      (or: make test-soc-uart ARGS=+verbose)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32i -mabi=ilp32 -o "$OUT/hi.o" .test/uart/hi.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/hi.elf" "$OUT/hi.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/hi.elf" > "$OUT/hi.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/hi.elf" "$OUT/hi.hex" > /dev/null || exit 2
sym() { ${P}nm "$OUT/hi.elf" | awk -v s="$1" '$3 == s {print $1}'; }

if ! iverilog -g2012 -Wall -o "$OUT/soc_uart.vvp" .test/tb_soc_uart.v code/*.v 2> "$OUT/soc_uart_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_uart_compile.log"; exit 2
fi
vvp -n "$OUT/soc_uart.vvp" +hex="$OUT/hi.hex" +putc=$(sym putc) +getc=$(sym getc) +echo=$(sym echo) \
    +waittx=$(sym waittx) +done=$(sym done) "$@" | grep -a -v -E '\$finish called|Not enough words in the file'
