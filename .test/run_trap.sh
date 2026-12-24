#!/usr/bin/env bash
# run_trap.sh - run the self-checking trap test (.test/trap/traptest.S) on your
# pipelined CPU (code/) and report which test failed, if any.   Step 9b.
#
#   .test/run_trap.sh       (or: make test-trap)
#
# The single-cycle reference has no traps, so traptest.S checks its own results:
# x31 = 1 means every test passed, x31 = 2 means test number x30 failed.
# Needs riscv64-unknown-elf-gcc (binutils) and Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32im_zicsr -mabi=ilp32 -o "$OUT/traptest.o" .test/trap/traptest.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/traptest.elf" "$OUT/traptest.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/traptest.elf" > "$OUT/traptest.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/traptest.elf" "$OUT/traptest.hex" > /dev/null || exit 2
done_pc=$(${P}nm "$OUT/traptest.elf" | awk '$3 == "done" {print $1}')

# block RAM (step 15a-1): riscv.v has the port InstrEn, so the instruction memory is synchronous
SYNC=$(grep -q InstrEn "$CODE"/riscv.v && echo -DSYNC_IMEM)
if ! iverilog -g2012 $SYNC -Wall -o "$OUT/trap_dut.vvp" .test/tb_compare.v "$CODE"/*.v 2> "$OUT/trap_compile.log"; then
  echo "COMPILE ERROR in $CODE/ :"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/trap_compile.log"; exit 2
fi
# warnings about your code (a port left unconnected, a width mismatch) are easy to miss
warn=$(grep -E "^$CODE/.*warning" "$OUT/trap_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/trap_dut.vvp" +hex="$OUT/traptest.hex" +cycles=5000 +haltpc="$done_pc" > "$OUT/traptest.log"

reg() { awk -v r="$1" '$1 == r {print $3}' "$OUT/traptest.log"; }
x30=$(reg x30); x31=$(reg x31)
cycles=$(awk '/^cycles =/{print $3}' "$OUT/traptest.log")
declare -A NAME=(
  [1]="9b-1: mtvec read/write" [2]="9b-1: mepc read/write" [3]="9b-1: mcause read/write"
  [4]="9b-1: mstatus.MIE (bit 3) set/clear" [5]="9b-1: mstatus.MPIE (bit 7) set/clear"
  [6]="9b-2: ecall must jump to mtvec and flush the 2 instructions behind it"
  [7]="9b-2: mepc must be the address of the ecall itself" [8]="9b-2: mcause must be 11 after ecall"
  [9]="9b-2: older instructions finish (incl. a store in M), younger ones don't"
  [10]="9b-3: mret must jump to mepc" [11]="9b-3: ecall -> handler -> mret round trip"
  [12]="9b-3: the 2 instructions behind mret must be flushed"
  [13]="9b-4: trap entry with MIE=1: MPIE<-1, MIE<-0" [14]="9b-4: mret: MIE<-MPIE, MPIE<-1"
  [15]="9b-4: trap entry and mret with MIE=0"
  [16]="9b-5: ebreak: mcause 3, mepc = its address" [17]="9b-5: the all-zero word is illegal (mcause 2)"
  [18]="9b-5: unknown opcode 1111111 is illegal" [19]="9b-5: unknown CSR 0x7C0 is illegal, rd not written"
  [20]="9b-5: write to read-only cycle is illegal (a read is not)" [21]="9b-5: mtval exists and reads 0"
)
if [ "${x31:-}" = "00000001" ]; then
  echo "ALL PASS  traptest: 21 trap tests in the pipeline ($cycles cycles)"
  exit 0
elif [ "${x31:-}" = "00000002" ]; then
  n=$((16#$x30))
  echo "FAIL  traptest: test $n, ${NAME[$n]:-?}"
  echo "      see .test/trap/traptest.S (search for 'TEST $n'), registers in $OUT/traptest.log,"
  echo "      disassembly in $OUT/traptest.dis"
  exit 1
else
  echo "FAIL  traptest did not finish (x31 = ${x31:-?}, last test started: x30 = ${x30:-?})"
  echo "      the program never reached 'done' at 0x$done_pc; see $OUT/traptest.log"
  exit 1
fi
