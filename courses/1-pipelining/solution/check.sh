#!/usr/bin/env bash
# Run each program on the single-cycle CPU (ref/single_cycle) and on the pipelined CPU
# (this folder) and check that the final registers and memory are identical.
#   ./check.sh                      the 5 benchmark programs + hazard_test.hex
#   ./check.sh my_test.hex ...      your own programs
set -euo pipefail
cd "$(dirname "$0")"
CODE=../../../ref/single_cycle
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
COMMON="$CODE/extend.v $CODE/adder.v $CODE/mux2.v $CODE/alu.v $CODE/aludec.v $CODE/flopr.v $CODE/imem.v $CODE/dmem.v"
iverilog -g2012 -o "$T/sc.vvp" tb_run.v $CODE/riscv.v $CODE/datapath.v $CODE/controller.v \
         $CODE/maindec.v $CODE/regfile.v $COMMON
iverilog -g2012 -DPIPE -o "$T/pp.vvp" tb_run.v riscv_p.v pipeline_blocks.v maindec.v regfile.v $COMMON
progs=("$@")
[ ${#progs[@]} -eq 0 ] && progs=(../../../build/programs/{sum,fib,fact,sort,bytes}.hex hazard_test.hex)
printf '%-22s %12s %12s %7s  %s\n' program single-cycle pipelined ratio result
for h in "${progs[@]}"; do
  vvp -n "$T/sc.vvp" +hex="$h" | grep -E '^(cycles|x|mem)' > "$T/sc.txt"
  vvp -n "$T/pp.vvp" +hex="$h" | grep -E '^(cycles|x|mem)' > "$T/pp.txt"
  c1=$(awk '/^cycles/{print $2}' "$T/sc.txt"); c2=$(awk '/^cycles/{print $2}' "$T/pp.txt")
  if diff <(grep -v cycles "$T/sc.txt") <(grep -v cycles "$T/pp.txt") > "$T/diff.txt"; then r=PASS
  else r="FAIL: $(grep -c '^<' "$T/diff.txt") differences"; fi
  printf '%-22s %12s %12s %7.2f  %s\n' "$(basename "$h")" "$c1" "$c2" "$(echo "$c2/$c1" | bc -l)" "$r"
done
