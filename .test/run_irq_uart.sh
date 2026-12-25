#!/usr/bin/env bash
# run_irq_uart.sh - build .test/uart/irq_uart.S and run it on your soc (step 9e)
#
#   .test/run_irq_uart.sh         (or: make test-irq-uart)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32im_zicsr -mabi=ilp32 -o "$OUT/irq_uart.o" .test/uart/irq_uart.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/irq_uart.elf" "$OUT/irq_uart.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/irq_uart.elf" > "$OUT/irq_uart.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/irq_uart.elf" "$OUT/irq_uart.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -o "$OUT/soc_irq_uart.vvp" .test/tb_soc_irq_uart.v "$CODE"/*.v 2> "$OUT/soc_irq_uart_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_irq_uart_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_irq_uart_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_irq_uart.vvp" +hex="$OUT/irq_uart.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
