#!/usr/bin/env bash
# run_c.sh - run C programs on the pipelined CPU and on the single-cycle reference.
#
#   .test/run_c.sh                 every program in sw/examples (builds them first)
#   .test/run_c.sh sum10 sort      just these
#
# For each program: the console output of the pipelined CPU, a check that the
# output and exit code are identical on both CPUs, and instructions / cycles / CPI.
# Needs riscv64-unknown-elf-gcc (sw/build.sh) and Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
sw/build.sh > "$OUT/build.log" 2>&1 || { cat "$OUT/build.log"; exit 2; }

iverilog -g2012 -Wno-timescale -DREF -s tb_c -o "$OUT/c_ref.vvp" .test/tb_c.v ref/single_cycle/*.v || exit 2
iverilog -g2012 -Wno-timescale -s tb_c -o "$OUT/c_dut.vvp" .test/tb_c.v code/*.v || exit 2

names=("$@")
[ ${#names[@]} -eq 0 ] && names=($(ls sw/examples/*.c | xargs -n1 basename | sed 's/\.c$//'))
status=0
summary=""
for n in "${names[@]}"; do
  d=build/sw/$n
  vvp -n "$OUT/c_ref.vvp" +text=$d/text.hex +data=$d/data.hex > "$OUT/$n.c_ref.log"
  vvp -n "$OUT/c_dut.vvp" +text=$d/text.hex +data=$d/data.hex > "$OUT/$n.c_dut.log"
  # console text = everything before the RESULT line (minus $readmemh notes)
  sed -n '/^RESULT/q;p' "$OUT/$n.c_ref.log" | grep -v -i readmem > "$OUT/$n.c_ref.txt"
  sed -n '/^RESULT/q;p' "$OUT/$n.c_dut.log" | grep -v -i readmem > "$OUT/$n.c_dut.txt"
  r_exit=$(sed -n 's/^RESULT: exit code \(-\?[0-9]*\) after \([0-9]*\).*/\1/p' "$OUT/$n.c_ref.log")
  r_cyc=$(sed -n 's/^RESULT: exit code -\?[0-9]* after \([0-9]*\).*/\1/p' "$OUT/$n.c_ref.log")
  p_exit=$(sed -n 's/^RESULT: exit code \(-\?[0-9]*\) after \([0-9]*\).*/\1/p' "$OUT/$n.c_dut.log")
  p_cyc=$(sed -n 's/^RESULT: exit code -\?[0-9]* after \([0-9]*\).*/\1/p' "$OUT/$n.c_dut.log")
  echo "=== $n  (console of the pipelined CPU)"
  cat "$OUT/$n.c_dut.txt"
  if [ -n "$p_exit" ] && [ "$p_exit" = "$r_exit" ] && diff -q "$OUT/$n.c_ref.txt" "$OUT/$n.c_dut.txt" > /dev/null; then
    # single-cycle: 1 instruction per cycle, so instructions = its cycles + 1 (the exit store);
    # pipeline: the exit store is in MEM at p_cyc and finishes WB 2 cycles later
    instr=$((r_cyc + 1)); cyc=$((p_cyc + 2))
    cpi=$(awk -v c=$cyc -v i=$instr 'BEGIN{printf "%.2f", c/i}')
    summary+=$(printf "%-12s %5s %13s %16s %6s   PASS" "$n" "$p_exit" "$instr" "$cyc" "$cpi")$'\n'
  else
    status=1
    summary+=$(printf "%-12s %5s %13s %16s %6s   FAIL (output or exit code differs from the single-cycle CPU)" \
               "$n" "${p_exit:-none}" "-" "${p_cyc:--}" "-")$'\n'
  fi
done
echo
printf "%-12s %5s %13s %16s %6s   %s\n" program exit instructions "pipelined cycles" CPI result
printf "%s" "$summary"
exit $status
