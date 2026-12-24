#!/usr/bin/env bash
# run_m.sh - run the self-checking M-extension test (.test/m/mtest.S) on your
# pipelined CPU (code/) and report which test failed, if any.
#
#   .test/run_m.sh        (or: make test-m)
#
# The single-cycle reference has no M extension, so mtest.S checks its own
# results: x31 = 1 means every test passed, x31 = 2 means test number x30 failed.
# Needs riscv64-unknown-elf-gcc (binutils) and Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32im -mabi=ilp32 -o "$OUT/mtest.o" .test/m/mtest.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/mtest.elf" "$OUT/mtest.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/mtest.elf" > "$OUT/mtest.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/mtest.elf" "$OUT/mtest.hex" > /dev/null || exit 2
done_pc=$(${P}nm "$OUT/mtest.elf" | awk '$3 == "done" {print $1}')

# block RAM (step 15a-1): riscv.v has the port InstrEn, so the instruction memory is synchronous
SYNC=$(grep -q InstrEn code/riscv.v && echo -DSYNC_IMEM)
if ! iverilog -g2012 $SYNC -Wall -o "$OUT/m_dut.vvp" .test/tb_compare.v code/*.v 2> "$OUT/m_compile.log"; then
  echo "COMPILE ERROR in code/ :"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/m_compile.log"; exit 2
fi
vvp -n "$OUT/m_dut.vvp" +hex="$OUT/mtest.hex" +cycles=5000 +haltpc="$done_pc" > "$OUT/mtest.log"

reg() { awk -v r="$1" '$1 == r {print $3}' "$OUT/mtest.log"; }
x30=$(reg x30); x31=$(reg x31)
cycles=$(awk '/^cycles =/{print $3}' "$OUT/mtest.log")
declare -A NAME=(
  [1]="mul 6 * 7" [2]="mul -1 * 2 (low half)" [3]="mulh -1 * 2" [4]="mulhsu -1 * 2"
  [5]="mulhu 0xFFFFFFFF * 2" [6]="mulh MIN * MIN" [7]="mulhu 0xFFFFFFFF * 0xFFFFFFFF"
  [8]="div 7 / -2" [9]="rem -7 % 2" [10]="divu 147 / 11" [11]="remu 147 % 11"
  [12]="div 5 / 0" [13]="divu 5 / 0" [14]="rem -5 % 0" [15]="remu 5 % 0"
  [16]="div MIN / -1" [17]="rem MIN % -1"
  [18]="mul with operands forwarded from MEM and WB" [19]="mul with an operand forwarded from WB"
  [20]="load-use stall in front of a mul" [21]="mul result used by the next instruction"
  [22]="mul result stored to memory" [23]="div result used by a branch"
  [24]="chain: mul -> div -> remu" [25]="mul/div behind a taken branch must be flushed"
  [26]="mul with rd = x0" [27]="sub and sra still work (funct7 = 0100000)"
  [28]="mulhsu 2 * 0xFFFFFFFF" [29]="back-to-back divides"
)
if [ "${x31:-}" = "00000001" ]; then
  echo "ALL PASS  mtest: 29 M-extension tests in the pipeline ($cycles cycles)"
  exit 0
elif [ "${x31:-}" = "00000002" ]; then
  n=$((16#$x30))
  echo "FAIL  mtest: test $n, ${NAME[$n]:-?}"
  echo "      see .test/m/mtest.S (search for 'TEST $n'), registers in $OUT/mtest.log,"
  echo "      disassembly in $OUT/mtest.dis"
  exit 1
else
  echo "FAIL  mtest did not finish (x31 = ${x31:-?}, last test started: x30 = ${x30:-?})"
  echo "      the program never reached 'done' at 0x$done_pc; see $OUT/mtest.log"
  exit 1
fi
