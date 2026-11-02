#!/usr/bin/env bash
# run_c.sh - run C programs on the pipelined CPU, on the SoC and on the single-cycle reference.
#
#   .test/run_c.sh                 every program in sw/examples (builds them first)
#   .test/run_c.sh sum10 sort      just these
#
# Three runs per program:
#   ref  .test/tb_c.v   + ref/single_cycle   (memories and decoder in the testbench)
#   dut  .test/tb_c.v   + code/riscv.v       (the same, with the pipelined core)
#   soc  .test/tb_soc.v + code/soc.v         (the pipelined core with YOUR imem, dmem and
#                                             addr_decoder; the testbench only plays the I/O)
# For each program: the console output of the SoC, a check that output and exit code
# are identical in all three runs, and instructions / cycles / CPI.
# Needs riscv64-unknown-elf-gcc (sw/build.sh) and Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
sw/build.sh > "$OUT/build.log" 2>&1 || { cat "$OUT/build.log"; exit 2; }

iverilog -g2012 -Wno-timescale -DREF -s tb_c -o "$OUT/c_ref.vvp" .test/tb_c.v ref/single_cycle/*.v || exit 2
iverilog -g2012 -Wno-timescale -s tb_c -o "$OUT/c_dut.vvp" .test/tb_c.v code/*.v || exit 2
iverilog -g2012 -Wno-timescale -s tb_soc -o "$OUT/c_soc.vvp" .test/tb_soc.v code/*.v || exit 2

names=("$@")
[ ${#names[@]} -eq 0 ] && names=($(ls sw/examples/*.c | xargs -n1 basename | sed 's/\.c$//'))
status=0
summary=""
for n in "${names[@]}"; do
  d=build/sw/$n
  vvp -n "$OUT/c_ref.vvp" +text=$d/text.hex +data=$d/data.hex > "$OUT/$n.c_ref.log"
  vvp -n "$OUT/c_dut.vvp" +text=$d/text.hex +data=$d/data.hex > "$OUT/$n.c_dut.log"
  vvp -n "$OUT/c_soc.vvp" +text=$d/text.hex +data=$d/data.hex > "$OUT/$n.c_soc.log"
  # console text = everything before the RESULT line (minus $readmemh notes)
  sed -n '/^RESULT/q;p' "$OUT/$n.c_ref.log" | grep -v -i readmem > "$OUT/$n.c_ref.txt"
  sed -n '/^RESULT/q;p' "$OUT/$n.c_dut.log" | grep -v -i readmem > "$OUT/$n.c_dut.txt"
  sed -n '/^RESULT/q;p' "$OUT/$n.c_soc.log" | grep -v -i readmem > "$OUT/$n.c_soc.txt"
  r_exit=$(sed -n 's/^RESULT: exit code \(-\?[0-9]*\) after \([0-9]*\).*/\1/p' "$OUT/$n.c_ref.log")
  r_cyc=$(sed -n 's/^RESULT: exit code -\?[0-9]* after \([0-9]*\).*/\1/p' "$OUT/$n.c_ref.log")
  p_exit=$(sed -n 's/^RESULT: exit code \(-\?[0-9]*\) after \([0-9]*\).*/\1/p' "$OUT/$n.c_dut.log")
  p_cyc=$(sed -n 's/^RESULT: exit code -\?[0-9]* after \([0-9]*\).*/\1/p' "$OUT/$n.c_dut.log")
  s_exit=$(sed -n 's/^RESULT: exit code \(-\?[0-9]*\) after \([0-9]*\).*/\1/p' "$OUT/$n.c_soc.log")
  s_cyc=$(sed -n 's/^RESULT: exit code -\?[0-9]* after \([0-9]*\).*/\1/p' "$OUT/$n.c_soc.log")
  echo "=== $n  (console of the SoC)"
  cat "$OUT/$n.c_soc.txt"
  dut_ok=0; soc_ok=0
  [ -n "$p_exit" ] && [ "$p_exit" = "$r_exit" ] && diff -q "$OUT/$n.c_ref.txt" "$OUT/$n.c_dut.txt" > /dev/null && dut_ok=1
  [ -n "$s_exit" ] && [ "$s_exit" = "$r_exit" ] && diff -q "$OUT/$n.c_ref.txt" "$OUT/$n.c_soc.txt" > /dev/null && soc_ok=1
  if [ $dut_ok = 1 ] && [ $soc_ok = 1 ]; then
    # single-cycle: 1 instruction per cycle, so instructions = its cycles + 1 (the exit store);
    # pipeline: the exit store is in MEM at p_cyc and finishes WB 2 cycles later
    instr=$((r_cyc + 1)); cyc=$((p_cyc + 2))
    cpi=$(awk -v c=$cyc -v i=$instr 'BEGIN{printf "%.2f", c/i}')
    summary+=$(printf "%-12s %5s %13s %16s %11s %6s   PASS" "$n" "$s_exit" "$instr" "$cyc" "$((s_cyc + 2))" "$cpi")$'\n'
  else
    status=1
    why=""
    [ $dut_ok = 0 ] && why="pipelined CPU"
    [ $soc_ok = 0 ] && why="${why:+$why and }SoC"
    summary+=$(printf "%-12s %5s %13s %16s %11s %6s   FAIL (%s: output or exit code differs from the single-cycle CPU, see $OUT/$n.c_soc.log)" \
               "$n" "${s_exit:-none}" "-" "${p_cyc:--}" "${s_cyc:--}" "-" "$why")$'\n'
  fi
done
echo
printf "%-12s %5s %13s %16s %11s %6s   %s\n" program exit instructions "pipelined cycles" "SoC cycles" CPI result
printf "%s" "$summary"
exit $status
