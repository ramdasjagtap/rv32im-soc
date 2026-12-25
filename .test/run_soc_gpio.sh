#!/usr/bin/env bash
# run_soc_gpio.sh - build .test/gpio/gpio_soc.S and run it on your soc (step 10a-3)
#
#   .test/run_soc_gpio.sh        (or: make test-soc-gpio)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32i -mabi=ilp32 -o "$OUT/gpio_soc.o" .test/gpio/gpio_soc.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/gpio_soc.elf" "$OUT/gpio_soc.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/gpio_soc.elf" > "$OUT/gpio_soc.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/gpio_soc.elf" "$OUT/gpio_soc.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -o "$OUT/soc_gpio.vvp" .test/tb_soc_gpio.v "$CODE"/*.v 2> "$OUT/soc_gpio_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_gpio_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_gpio_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_gpio.vvp" +hex="$OUT/gpio_soc.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
