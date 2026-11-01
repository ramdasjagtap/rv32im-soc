#!/usr/bin/env bash
# compare.sh - run programs on the single-cycle reference (ref/single_cycle)
# and on your CPU (code/), and compare the final registers and data memory.
#
#   .test/compare.sh                          default: every .test/programs/*.hex
#   .test/compare.sh .test/programs/X.hex     any program(s)
#   CYCLES=5000 .test/compare.sh ...          run longer
#
# Run it from the repository root.
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
mkdir -p "$OUT"
CYCLES=${CYCLES:-3000}

if ! iverilog -g2012 -DREF -o "$OUT/ref.vvp" .test/tb_compare.v ref/single_cycle/*.v; then
  echo "could not compile ref/single_cycle"; exit 2
fi
if ! iverilog -g2012 -Wall -o "$OUT/dut.vvp" .test/tb_compare.v code/*.v 2> "$OUT/compile.log"; then
  echo "COMPILE ERROR in code/ :"; grep -v -E "timescale|inherited" "$OUT/compile.log"; exit 2
fi
# show every compiler warning about YOUR code (width mismatches, floating ports, ...)
if grep -v -E "timescale|inherited" "$OUT/compile.log" | grep -q .; then
  echo "COMPILER WARNINGS (read these first, they usually point straight at the bug):"
  grep -v -E "timescale|inherited" "$OUT/compile.log" | sed 's/^/   /'
fi

progs=("$@")
[ ${#progs[@]} -eq 0 ] && progs=(.test/programs/*.hex)
status=0
for h in "${progs[@]}"; do
  name=$(basename "$h" .hex)
  vvp -n "$OUT/ref.vvp" +hex="$h" +cycles="$CYCLES" | grep -E '^(x|mem)' > "$OUT/$name.ref.txt"
  vvp -n "$OUT/dut.vvp" +hex="$h" +cycles="$CYCLES" > "$OUT/$name.dut.log"
  grep -E '^(x|mem)' "$OUT/$name.dut.log" > "$OUT/$name.dut.txt"
  grep '^WARNING: ' "$OUT/$name.dut.log" | grep -v readmem | sed "s/^/      ($name) /"
  if diff -q "$OUT/$name.ref.txt" "$OUT/$name.dut.txt" > /dev/null; then
    echo "PASS  $name  (all 31 registers and data memory match the single-cycle CPU)"
  else
    status=1
    echo "FAIL  $name   expected (single-cycle)        got (your CPU)"
    diff <(cat "$OUT/$name.ref.txt") <(cat "$OUT/$name.dut.txt") \
      | awk '/^</{a[++n]=substr($0,3)} /^>/{b[++m]=substr($0,3)}
             END{k=(n>m?n:m); for(i=1;i<=k;i++) printf "      %-30s %s\n", a[i], b[i]}'
  fi
done
exit $status
