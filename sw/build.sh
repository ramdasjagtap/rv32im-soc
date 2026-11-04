#!/usr/bin/env bash
# build.sh - compile C programs for the RV32I CPU.
#
#   sw/build.sh                    every program in sw/examples/
#   sw/build.sh sw/examples/sum10.c
#   MARCH=rv32im sw/build.sh       the same, using the M extension (mul, div, rem)
#
# Output per program in build/sw/<name>/ (build/sw-rv32im/<name>/ with MARCH=rv32im):
# prog.elf, prog.dis (disassembly), text.hex (instruction memory) and data.hex
# (data memory).
set -euo pipefail
cd "$(dirname "$0")/.."
CC=${RV_PREFIX:-riscv64-unknown-elf-}gcc
OBJDUMP=${RV_PREFIX:-riscv64-unknown-elf-}objdump
MARCH=${MARCH:-rv32i}
CFLAGS="-march=$MARCH -mabi=ilp32 -O2 -ffreestanding -fno-builtin -nostdlib -nostartfiles
        -fno-tree-loop-distribute-patterns -mno-relax -Wall -Isw
        -ffunction-sections -fdata-sections -Wl,--gc-sections -fno-optimize-sibling-calls"
progs=("$@")
[ ${#progs[@]} -eq 0 ] && progs=(sw/examples/*.c)
for src in "${progs[@]}"; do
  name=$(basename "$src" .c)
  out=build/sw/$name
  [ "$MARCH" != rv32i ] && out=build/sw-$MARCH/$name
  mkdir -p "$out"
  # crt0.S first, libgcc last (it provides __mulsi3, __divsi3, ... for RV32I;
  # with rv32im the compiler uses mul/div/rem and libgcc is hardly needed)
  $CC $CFLAGS -T sw/link.ld -o "$out/prog.elf" sw/crt0.S sw/runtime.c "$src" -lgcc
  $OBJDUMP -d -M no-aliases "$out/prog.elf" > "$out/prog.dis"
  python3 sw/elf2hex.py "$out/prog.elf" "$out"
done
