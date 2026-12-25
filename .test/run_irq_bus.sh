#!/usr/bin/env bash
# run_irq_bus.sh - build .test/irq/irq_bus.S and run it on your soc (step 13a-3)
#
#   .test/run_irq_bus.sh         (or: make test-irq-bus)
set -u
cd "$(dirname "$0")/.."
OUT=${OUT:-.test/out}
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32im_zicsr -mabi=ilp32 -o "$OUT/irq_bus.o" .test/irq/irq_bus.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/irq_bus.elf" "$OUT/irq_bus.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/irq_bus.elf" > "$OUT/irq_bus.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/irq_bus.elf" "$OUT/irq_bus.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -o "$OUT/soc_irq_bus.vvp" .test/tb_soc_irq_bus.v .test/sim_models/mpu6050.v "$CODE"/*.v 2> "$OUT/soc_irq_bus_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_irq_bus_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_irq_bus_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_irq_bus.vvp" +hex="$OUT/irq_bus.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
