#!/usr/bin/env bash
# run_c.sh - run C programs on the single-cycle reference, on the pipelined CPU and on the
# SoC, built both without and with the M extension.
#
#   .test/run_c.sh                 every program in sw/examples (builds them first)
#   .test/run_c.sh sum10 sort      just these
#
# Every program is built twice (sw/build.sh): -march=rv32i into build/sw/ and
# -march=rv32im into build/sw-rv32im/. Four runs per program:
#   ref     rv32i   .test/tb_c.v   + ref/single_cycle   the golden output (no M here)
#   rv32i   rv32i   .test/tb_c.v   + code/riscv.v       pipelined core, mul/div in libgcc
#   rv32im  rv32im  .test/tb_c.v   + code/riscv.v       pipelined core with mul, div, rem
#   soc     rv32im  .test/tb_soc.v + code/soc.v         your imem, dmem, addr_decoder, uart;
#                                                       the console is decoded from uart_tx
# All four must print the same text and return the same exit code. Console lines that
# contain "[cycles]" are measurements (they read the CYCLES register), so they are
# shown but not compared.
# Needs riscv64-unknown-elf-gcc (sw/build.sh) and Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
sw/build.sh > "$OUT/build.log" 2>&1 || { cat "$OUT/build.log"; exit 2; }
MARCH=rv32im sw/build.sh >> "$OUT/build.log" 2>&1 || { cat "$OUT/build.log"; exit 2; }

iverilog -g2012 -Wno-timescale -DREF -s tb_c -o "$OUT/c_ref.vvp" .test/tb_c.v ref/single_cycle/*.v || exit 2
# block RAM (step 15a-1): riscv.v has the port InstrEn, so the instruction memory is synchronous
SYNC=$(grep -q InstrEn code/riscv.v && echo -DSYNC_IMEM)
# step 15a-2: dmem.v keeps the byte offset of the load in offset_w, so its data comes one clock later
grep -q 'offset_w *<=' code/dmem.v && SYNC="$SYNC -DSYNC_DMEM"
iverilog -g2012 $SYNC -Wno-timescale -s tb_c -o "$OUT/c_dut.vvp" .test/tb_c.v code/*.v || exit 2
iverilog -g2012 -Wno-timescale -s tb_soc -o "$OUT/c_soc.vvp" .test/tb_soc.v code/*.v || exit 2

names=("$@")
if [ ${#names[@]} -eq 0 ]; then
  # programs that read the keyboard (get_char) would wait forever here: run those on the board
  # skipped: programs that read the keyboard, and programs that use traps or interrupts
  # (csr.h), the GPIO (gpio.h) , the SPI (spi.h) or the I2C (i2c.h): the single-cycle reference has none of them. Run those with
  # make fpga-sim / on the board.
  names=($(grep -L -E 'get_char *\(|#include "(csr|gpio|spi|i2c).h"' sw/examples/*.c | xargs -n1 basename | sed 's/\.c$//'))
  skipped=$(grep -l -E 'get_char *\(|#include "(csr|gpio|spi|i2c).h"' sw/examples/*.c | xargs -r -n1 basename | sed 's/\.c$//' | tr '\n' ' ')
  [ -n "$skipped" ] && echo "skipped (keyboard, interrupts, GPIO or SPI: run them with make fpga-sim or on the board): $skipped"
fi

# console text = everything before the RESULT line, minus $readmemh notes
console() { sed -n '/^RESULT/q;p' "$1" | grep -v -i readmem; }
compared() { console "$1" | grep -v '\[cycles\]'; }
exitcode() { sed -n 's/^RESULT: exit code \(-\?[0-9]*\) after \([0-9]*\).*/\1/p' "$1"; }
cycles() { sed -n 's/^RESULT: exit code -\?[0-9]* after \([0-9]*\).*/\1/p' "$1"; }

status=0
summary=""
for n in "${names[@]}"; do
  di=build/sw/$n; dm=build/sw-rv32im/$n
  vvp -n "$OUT/c_ref.vvp" +text=$di/text.hex +data=$di/data.hex > "$OUT/$n.c_ref.log"
  vvp -n "$OUT/c_dut.vvp" +text=$di/text.hex +data=$di/data.hex > "$OUT/$n.c_dut.log"
  vvp -n "$OUT/c_dut.vvp" +text=$dm/text.hex +data=$dm/data.hex > "$OUT/$n.c_dutm.log"
  vvp -n "$OUT/c_soc.vvp" +text=$dm/text.hex +data=$dm/data.hex > "$OUT/$n.c_soc.log"
  echo "=== $n  (console of the SoC, rv32im build)"
  console "$OUT/$n.c_soc.log"
  r_exit=$(exitcode "$OUT/$n.c_ref.log"); r_cyc=$(cycles "$OUT/$n.c_ref.log")
  bad=""
  for k in dut dutm soc; do
    lg="$OUT/$n.c_$k.log"
    if [ -z "$(exitcode "$lg")" ] || [ "$(exitcode "$lg")" != "$r_exit" ] \
       || ! diff -q <(compared "$OUT/$n.c_ref.log") <(compared "$lg") > /dev/null; then
      case $k in dut) bad+=" rv32i";; dutm) bad+=" rv32im";; soc) bad+=" SoC";; esac
    fi
  done
  if [ -z "$bad" ]; then
    # single-cycle: 1 instruction per cycle, so instructions = its cycles + 1 (the exit store);
    # pipeline: the exit store is in MEM at the reported cycle and finishes WB 2 cycles later
    instr=$((r_cyc + 1))
    ci=$(( $(cycles "$OUT/$n.c_dut.log") + 2 )); cm=$(( $(cycles "$OUT/$n.c_dutm.log") + 2 ))
    sp=$(awk -v a=$ci -v b=$cm 'BEGIN{printf "%.1fx", a/b}')
    summary+=$(printf "%-12s %5s %12s %14s %14s %8s   PASS" "$n" "$r_exit" "$instr" "$ci" "$cm" "$sp")$'\n'
  else
    status=1
    summary+=$(printf "%-12s %5s %12s %14s %14s %8s   FAIL (%s: output or exit code differs from the single-cycle CPU, see $OUT/$n.c_*.log)" \
               "$n" "${r_exit:-none}" "-" "-" "-" "-" "${bad# }")$'\n'
  fi
done
echo
printf "%-12s %5s %12s %14s %14s %8s   %s\n" program exit "instructions" "cycles rv32i" "cycles rv32im" speedup result
printf "%-12s %5s %12s %14s %14s %8s\n" "" "" "(rv32i)" "(pipeline)" "(pipeline)" ""
printf "%s" "$summary"
exit $status
