#!/usr/bin/env bash
# compare.sh - run programs on the single-cycle reference (ref/single_cycle)
# and on your CPU (code/), and compare the final registers and data memory.
#
#   .test/compare.sh                          default: every .test/programs/*.hex
#   .test/compare.sh .test/programs/X.hex     any program(s)
#   CYCLES=N .test/compare.sh ...             max cycles per run (default 200000)
#
# Each PASS line also shows the cycle counts and the pipeline's CPI
# (cycles per instruction; the single-cycle CPU is CPI = 1 by definition).
#
# Run it from the repository root.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
CYCLES=${CYCLES:-200000}

if ! iverilog -g2012 -DREF -o "$OUT/ref.vvp" .test/tb_compare.v ref/single_cycle/*.v; then
  echo "could not compile ref/single_cycle"; exit 2
fi
# block RAM (step 15a-1): riscv.v has the port InstrEn, so the instruction memory is synchronous
SYNC=$(grep -q InstrEn code/riscv.v && echo -DSYNC_IMEM)
if ! iverilog -g2012 $SYNC -Wall -o "$OUT/dut.vvp" .test/tb_compare.v code/*.v 2> "$OUT/compile.log"; then
  echo "COMPILE ERROR in code/ :"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/compile.log"; exit 2
fi
# show every compiler warning about YOUR code (width mismatches, floating ports, ...)
if grep -v -E "timescale|inherited|sensitive to all" "$OUT/compile.log" | grep -q .; then
  echo "COMPILER WARNINGS (read these first, they usually point straight at the bug):"
  grep -v -E "timescale|inherited|sensitive to all" "$OUT/compile.log" | sed 's/^/   /'
fi

progs=("$@")
[ ${#progs[@]} -eq 0 ] && progs=(.test/programs/*.hex)
status=0
tot_i=0; tot_c=0
for h in "${progs[@]}"; do
  name=$(basename "$h" .hex)
  vvp -n "$OUT/ref.vvp" +hex="$h" +cycles="$CYCLES" > "$OUT/$name.ref.log"
  grep -E '^(x|mem)' "$OUT/$name.ref.log" > "$OUT/$name.ref.txt"
  ref_cyc=$(awk '/^cycles =/{print $3}' "$OUT/$name.ref.log")
  halt_pc=$(awk '/^halt_pc =/{print $3}' "$OUT/$name.ref.log")
  budget=$(( ${ref_cyc:-1000} * 3 + 200 ))          # enough for CPI up to 3
  [ "$budget" -gt "$CYCLES" ] && budget=$CYCLES
  vvp -n "$OUT/dut.vvp" +hex="$h" +cycles="$budget" +haltpc="$halt_pc" > "$OUT/$name.dut.log"
  grep -E '^(x|mem)' "$OUT/$name.dut.log" > "$OUT/$name.dut.txt"
  grep '^WARNING: ' "$OUT/$name.dut.log" | grep -v readmem | sed "s/^/      ($name) /"
  if diff -q "$OUT/$name.ref.txt" "$OUT/$name.dut.txt" > /dev/null; then
    dut_cyc=$(awk '/^cycles =/{print $3}' "$OUT/$name.dut.log")
    if [ "${dut_cyc:--1}" -ge 0 ] && [ "${ref_cyc:--1}" -gt 0 ]; then
      # +4: the halt instruction still has to go through ID, EX, MEM, WB
      cpi=$(awk -v d="$dut_cyc" -v r="$ref_cyc" 'BEGIN{printf "%.2f", (d+4)/r}')
      printf "PASS  %-10s  instructions %6d   pipelined cycles %6d   CPI %s\n" "$name" "$ref_cyc" "$((dut_cyc+4))" "$cpi"
      tot_i=$((tot_i + ref_cyc)); tot_c=$((tot_c + dut_cyc + 4))
    else
      echo "PASS  $name  (all 31 registers and data memory match the single-cycle CPU)"
    fi
  else
    status=1
    echo "FAIL  $name   expected (single-cycle)        got (your CPU)"
    diff <(cat "$OUT/$name.ref.txt") <(cat "$OUT/$name.dut.txt") \
      | awk '/^</{a[++n]=substr($0,3)} /^>/{b[++m]=substr($0,3)}
             END{k=(n>m?n:m); for(i=1;i<=k;i++) printf "      %-30s %s\n", a[i], b[i]}'
  fi
done
if [ "$status" -eq 0 ] && [ "$tot_i" -gt 0 ]; then
  echo "ALL PASS. Total: $tot_i instructions in $tot_c cycles, CPI $(awk -v c=$tot_c -v i=$tot_i 'BEGIN{printf "%.2f", c/i}')"
fi
exit $status
