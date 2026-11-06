#!/usr/bin/env bash
# run_boot.sh - build boot/boot.S (the bootloader) and boot/test_prog.S, then run tb_boot.v
#   .test/run_boot.sh [plusargs]      (or: make test-boot ARGS=+verbose)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}
[ -f boot/boot.S ] || { echo "boot/boot.S does not exist yet"; exit 2; }

# the bootloader: at address 0, at most 64 words (0x000 .. 0x0FF; programs start at 0x100)
${P}as -march=rv32i -mabi=ilp32 -o "$OUT/boot.o" boot/boot.S || exit 2
${P}ld -m elf32lriscv -Ttext=0 -o "$OUT/boot.elf" "$OUT/boot.o" || exit 2
${P}objdump -d -M no-aliases "$OUT/boot.elf" > "$OUT/boot.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/boot.elf" "$OUT/boot.hex" > /dev/null || exit 2
size=$(${P}size -A "$OUT/boot.elf" | awk '$1 == ".text" {print $2}')
if [ "$size" -gt 256 ]; then
  echo "FAIL  the bootloader is $((size / 4)) words; it must fit in 64 (0x000-0x0FF), programs start at 0x100"
  exit 1
fi
if ${P}size -A "$OUT/boot.elf" | awk '$1 ~ /^\.(data|bss|rodata)/ && $2 > 0 {f=1} END {exit !f}'; then
  echo "FAIL  the bootloader must not have .data/.rodata/.bss: registers only (dmem belongs to the program)"
  exit 1
fi
echo "bootloader: $((size / 4)) of 64 words"

# the test program: linked like a loadable program (text at 0x100, data at 0x0001_0000)
${P}as -march=rv32i -mabi=ilp32 -o "$OUT/test_prog.o" boot/test_prog.S || exit 2
${P}ld -m elf32lriscv -Ttext=0x100 -Tdata=0x10000 -o "$OUT/test_prog.elf" "$OUT/test_prog.o" || exit 2
python3 boot/packet.py "$OUT/test_prog.elf" "$OUT/boot_good.hex" 2>/dev/null || exit 2
python3 boot/packet.py "$OUT/test_prog.elf" "$OUT/boot_bad.hex" --bad-checksum 2>/dev/null || exit 2

if ! iverilog -g2012 -Wall -s tb_boot -o "$OUT/boot.vvp" -Ptb_boot.BOOT_HEX=\""$OUT/boot.hex"\" \
     .test/tb_boot.v $CODE/*.v 2> "$OUT/boot_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited" "$OUT/boot_compile.log"; exit 2
fi
vvp -n "$OUT/boot.vvp" +good="$OUT/boot_good.hex" +bad="$OUT/boot_bad.hex" "$@" \
  | grep -v -E '\$finish called|readmemh'
