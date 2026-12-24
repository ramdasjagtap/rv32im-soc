#!/usr/bin/env bash
# run_precise.sh - run the self-checking precise-trap test (.test/trap/precise.S) on your
# pipelined CPU (code/) and report which test failed, if any.   Step 9c.
#
#   .test/run_precise.sh    (or: make test-precise)
#
# The single-cycle reference has no traps, so precise.S checks its own results:
# x31 = 1 means every test passed, x31 = 2 means test number x30 failed.
# Needs riscv64-unknown-elf-gcc (binutils) and Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32im_zicsr -mabi=ilp32 -o "$OUT/precise.o" .test/trap/precise.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/precise.elf" "$OUT/precise.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/precise.elf" > "$OUT/precise.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/precise.elf" "$OUT/precise.hex" > /dev/null || exit 2
done_pc=$(${P}nm "$OUT/precise.elf" | awk '$3 == "done" {print $1}')

# block RAM (step 15a-1): riscv.v has the port InstrEn, so the instruction memory is synchronous
SYNC=$(grep -q InstrEn "$CODE"/riscv.v && echo -DSYNC_IMEM)
if ! iverilog -g2012 $SYNC -Wall -o "$OUT/precise_dut.vvp" .test/tb_compare.v "$CODE"/*.v 2> "$OUT/precise_compile.log"; then
  echo "COMPILE ERROR in $CODE/ :"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/precise_compile.log"; exit 2
fi
# warnings about your code (a port left unconnected, a width mismatch) are easy to miss
warn=$(grep -E "^$CODE/.*warning" "$OUT/precise_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/precise_dut.vvp" +hex="$OUT/precise.hex" +cycles=5000 +haltpc="$done_pc" > "$OUT/precise.log"

reg() { awk -v r="$1" '$1 == r {print $3}' "$OUT/precise.log"; }
x30=$(reg x30); x31=$(reg x31)
cycles=$(awk '/^cycles =/{print $3}' "$OUT/precise.log")
declare -A NAME=(
  [1]="ecall/ebreak behind a taken branch must not trap"
  [2]="illegal words behind a jump must not trap"
  [3]="mret behind a taken branch must not jump"
  [4]="jal into an ecall: mepc must be the jump target"
  [5]="jalr into an illegal word: mepc must be the jump target"
  [6]="the instruction behind an ecall must have no effect (addi, taken branch)"
  [7]="trap right after a load-use stall: older results kept, mepc right"
  [8]="a load in MEM when the trap is in EX must still write its register"
  [9]="a load right behind the trap must not write its register"
  [10]="bad CSR access right after a load-use stall"
  [11]="trap right after a divide: the divide finishes, mepc right"
  [12]="a divide behind the trap must not run; the divider still works afterwards"
  [13]="a csrw mtvec right before the trap must already be in effect"
  [14]="two traps in a row (ecall, ebreak)"
  [15]="the trapping instruction must not count in minstret (mret does)"
)
if [ "${x31:-}" = "00000001" ]; then
  echo "ALL PASS  precise: 15 precise-trap tests in the pipeline ($cycles cycles)"
  exit 0
elif [ "${x31:-}" = "00000002" ]; then
  n=$((16#$x30))
  echo "FAIL  precise: test $n, ${NAME[$n]:-?}"
  echo "      see .test/trap/precise.S (search for 'TEST $n'), registers in $OUT/precise.log,"
  echo "      disassembly in $OUT/precise.dis"
  exit 1
else
  echo "FAIL  precise did not finish (x31 = ${x31:-?}, last test started: x30 = ${x30:-?})"
  echo "      the program never reached 'done' at 0x$done_pc; see $OUT/precise.log"
  exit 1
fi
