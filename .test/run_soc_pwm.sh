#!/usr/bin/env bash
# run_soc_pwm.sh - build .test/pwm/pwm_soc.S and run it on your soc (step 14a-2)
#
#   .test/run_soc_pwm.sh        (or: make test-soc-pwm)
set -u
cd "$(dirname "$0")/.."
OUT=${OUT:-.test/out}
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32i -mabi=ilp32 -o "$OUT/pwm_soc.o" .test/pwm/pwm_soc.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/pwm_soc.elf" "$OUT/pwm_soc.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/pwm_soc.elf" > "$OUT/pwm_soc.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/pwm_soc.elf" "$OUT/pwm_soc.hex" > /dev/null || exit 2

if ! iverilog -g2012 -Wall -o "$OUT/soc_pwm.vvp" .test/tb_soc_pwm.v "$CODE"/*.v 2> "$OUT/soc_pwm_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/soc_pwm_compile.log"; exit 2
fi
warn=$(grep -E "^$CODE/.*warning" "$OUT/soc_pwm_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/soc_pwm.vvp" +hex="$OUT/pwm_soc.hex" | grep -a -v -E '\$finish called|Not enough words in the file'
