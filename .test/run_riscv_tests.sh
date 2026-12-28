#!/usr/bin/env bash
# run_riscv_tests.sh - the official riscv-tests for RV32I, M and machine mode on code/soc.v
#
#   .test/run_riscv_tests.sh                 all of them            (or: make test-riscv)
#   .test/run_riscv_tests.sh rv32ui/lw ...   only these             (or: make test-riscv ARGS=rv32ui/lw)
#
# The programs are in .test/riscv-tests (see the README there). They check themselves.
# JOBS=N sets how many run at the same time (default 4).
set -u
cd "$(dirname "$0")/.."
export T=.test/riscv-tests OUT=.test/out/riscv-tests P=${RV_PREFIX:-riscv64-unknown-elf-}
CODE=${CODE:-code}
mkdir -p "$OUT"

if ! iverilog -g2012 -Wno-timescale -s tb_riscv_tests -o "$OUT/sim.vvp" .test/tb_riscv_tests.v "$CODE"/*.v \
     2> "$OUT/compile.log"; then
  echo "COMPILE ERROR in $CODE/ :"; grep -i error "$OUT/compile.log"; exit 2
fi

one() {   # group/name -> one line: "PASS group/name N clocks" or "FAIL group/name why"
  local t=$1 src o ld=link.ld res
  case $t in own/*) src=$T/$t.S ;; *) src=$T/isa/$t.S ;; esac
  [ "$t" = rv32ui/fence_i ] && ld=link_code.ld
  o=$OUT/${t//\//-}
  rm -f "$o".*
  if ! ${P}gcc -march=rv32im_zicsr_zifencei -mabi=ilp32 -static -nostdlib -nostartfiles -Wa,--no-warn \
       -I$T/env/p -I$T/isa/macros/scalar -T$T/$ld "$src" -o "$o.elf" 2> "$o.err"; then
    echo "FAIL $t does not build, see $o.err"; return
  fi
  ${P}objcopy -O verilog --verilog-data-width=4 -j .text "$o.elf" "$o.text.hex"
  ${P}objcopy -O verilog --verilog-data-width=4 -j .data --change-section-address .data=0 "$o.elf" "$o.data.hex" 2>> "$o.err"
  [ -s "$o.data.hex" ] || echo 0 > "$o.data.hex"
  res=$(vvp -n "$OUT/sim.vvp" +text="$o.text.hex" +data="$o.data.hex" | grep -a -E '^(PASS|FAIL)' | head -1)
  [ -n "$res" ] || res="FAIL no result"
  echo "${res%% *} $t ${res#* }"
}
export -f one

if [ $# -gt 0 ]; then list=("$@"); else
  list=()
  for f in $T/isa/rv32ui/*.S $T/isa/rv32um/*.S $T/isa/rv32mi/*.S $T/own/*.S; do
    d=$(basename "$(dirname "$f")"); list+=("$d/$(basename "$f" .S)")
  done
fi
printf '%s\n' "${list[@]}" | xargs -P "${JOBS:-4}" -I{} bash -c 'one {}' | sort -k2 > "$OUT/result.txt"

awk '{split($2, a, "/"); n[a[1]]++; if ($1 == "PASS") p[a[1]]++}
     END {t["rv32ui"] = "base instructions"; t["rv32um"] = "multiply and divide"; t["rv32mi"] = "machine mode"
          t["own"] = "our own: code memory as data, fence.i"
          for (g in n) printf "%-7s %2d of %2d passed   %s\n", g, p[g], n[g], t[g]}' "$OUT/result.txt" | sort -r
bad=$(grep -c -v '^PASS' "$OUT/result.txt")
[ $# -gt 0 ] && cat "$OUT/result.txt"
if [ "$(wc -l < "$OUT/result.txt")" -ne ${#list[@]} ]; then echo "FAIL  some tests gave no result"; exit 1; fi
if [ "$bad" -ne 0 ]; then echo; [ $# -gt 0 ] || grep -v '^PASS' "$OUT/result.txt"; echo "$bad FAILED"; exit 1; fi
echo "ALL PASS (${#list[@]} tests)"
