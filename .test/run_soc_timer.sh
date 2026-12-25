#!/usr/bin/env bash
# run_soc_timer.sh - build .test/timer/timer_soc.S and run it on your soc (step 9d-2)
#
#   .test/run_soc_timer.sh        (or: make test-soc-timer)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32i -mabi=ilp32 -o "$OUT/timer_soc.o" .test/timer/timer_soc.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/timer_soc.elf" "$OUT/timer_soc.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/timer_soc.elf" > "$OUT/timer_soc.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/timer_soc.elf" "$OUT/timer_soc.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -o "$OUT/soc_timer.vvp" .test/tb_soc_timer.v "$CODE"/*.v 2> "$OUT/soc_timer_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_timer_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_timer_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_timer.vvp" +hex="$OUT/timer_soc.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
