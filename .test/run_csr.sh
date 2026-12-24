#!/usr/bin/env bash
# run_csr.sh - run the self-checking Zicsr test (.test/csr/csrtest.S) on your
# pipelined CPU (code/) and report which test failed, if any.   Step 9a.
#
#   .test/run_csr.sh        (or: make test-csr)
#
# The single-cycle reference has no CSRs, so csrtest.S checks its own results:
# x31 = 1 means every test passed, x31 = 2 means test number x30 failed.
# Needs riscv64-unknown-elf-gcc (binutils) and Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}

${P}as -march=rv32im_zicsr -mabi=ilp32 -o "$OUT/csrtest.o" .test/csr/csrtest.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/csrtest.elf" "$OUT/csrtest.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/csrtest.elf" > "$OUT/csrtest.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/csrtest.elf" "$OUT/csrtest.hex" > /dev/null || exit 2
done_pc=$(${P}nm "$OUT/csrtest.elf" | awk '$3 == "done" {print $1}')

# block RAM (step 15a-1): riscv.v has the port InstrEn, so the instruction memory is synchronous
SYNC=$(grep -q InstrEn "$CODE"/riscv.v && echo -DSYNC_IMEM)
if ! iverilog -g2012 $SYNC -Wall -o "$OUT/csr_dut.vvp" .test/tb_compare.v "$CODE"/*.v 2> "$OUT/csr_compile.log"; then
  echo "COMPILE ERROR in $CODE/ :"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/csr_compile.log"; exit 2
fi
# warnings about your code (a port left unconnected, a width mismatch) are easy to miss
warn=$(grep -E "^$CODE/.*warning" "$OUT/csr_compile.log" | grep -v -E "timescale|inherited|sensitive to all" | sort -u)
[ -n "$warn" ] && { echo "WARNINGS in $CODE/ :"; echo "$warn" | sed 's/^/  /'; echo; }
vvp -n "$OUT/csr_dut.vvp" +hex="$OUT/csrtest.hex" +cycles=5000 +haltpc="$done_pc" > "$OUT/csrtest.log"

reg() { awk -v r="$1" '$1 == r {print $3}' "$OUT/csrtest.log"; }
x30=$(reg x30); x31=$(reg x31)
cycles=$(awk '/^cycles =/{print $3}' "$OUT/csrtest.log")
declare -A NAME=(
  [1]="csrrw: rd gets the old value" [2]="csrrw: the CSR gets the new value"
  [3]="csrrs: rd gets the old value" [4]="csrrs: sets the bits of rs1"
  [5]="csrrc: rd gets the old value" [6]="csrrc: clears the bits of rs1"
  [7]="csrrwi" [8]="csrrsi" [9]="csrrci"
  [10]="the 5-bit immediate is zero-extended"
  [11]="csrrwi uses the rs1 field as the value, not register x6"
  [12]="rs1 forwarded from MEM into a CSR write" [13]="rs1 forwarded from WB into a CSR write"
  [14]="load-use stall in front of a CSR write" [15]="CSR result used by the next instruction"
  [16]="CSR result forwarded from WB and stored" [17]="write, then read back right away"
  [18]="two CSR instructions back to back" [19]="CSR instructions behind a taken branch must be flushed"
  [20]="divide result forwarded into a CSR write" [21]="CSR result decides a branch"
  [22]="mcycle counts every cycle (two csrr in a row must differ by 1; does your csrr write?)" [23]="csrrs/csrrc with x0 (or imm 0) must not write"
  [24]="mcycle counts stall cycles too" [25]="mcycle is writable"
  [26]="mcycleh is readable and writable" [27]="mcycle carries into mcycleh"
  [28]="cycle/cycleh (0xC00/0xC80) read mcycle/mcycleh"
  [29]="minstret counts instructions" [30]="minstret must not count a load-use bubble"
  [31]="minstret must not count instructions flushed by a jump"
  [32]="minstret counts a divide once"
  [33]="minstret/minstreth writable, with carry" [34]="instret/instreth (0xC02/0xC82) read minstret/minstreth"
  [35]="writing minstret or minstreth must change only that half"
)
if [ "${x31:-}" = "00000001" ]; then
  echo "ALL PASS  csrtest: 35 Zicsr and counter tests in the pipeline ($cycles cycles)"
  exit 0
elif [ "${x31:-}" = "00000002" ]; then
  n=$((16#$x30))
  echo "FAIL  csrtest: test $n, ${NAME[$n]:-?}"
  echo "      see .test/csr/csrtest.S (search for 'TEST $n'), registers in $OUT/csrtest.log,"
  echo "      disassembly in $OUT/csrtest.dis"
  exit 1
else
  echo "FAIL  csrtest did not finish (x31 = ${x31:-?}, last test started: x30 = ${x30:-?})"
  echo "      the program never reached 'done' at 0x$done_pc; see $OUT/csrtest.log"
  exit 1
fi
