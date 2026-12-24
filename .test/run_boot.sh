#!/usr/bin/env bash
# run_boot.sh - build boot/boot.c (the bootloader) and boot/test_prog.S, then run tb_boot.v
#   .test/run_boot.sh [plusargs]      (or: make test-boot ARGS=+verbose)
set -u
cd "$(dirname "$0")/.."
OUT=.test/out
CODE=${CODE:-code}
mkdir -p "$OUT"
P=${RV_PREFIX:-riscv64-unknown-elf-}
[ -f boot/boot.c ] || { echo "boot/boot.c does not exist yet"; exit 2; }

# the bootloader: boot_start.S + boot.c, at address 0, at most 128 words (0x000 .. 0x1FF;
# programs start at 0x200). -Os: optimise for size. rv32i: no mul/div needed.
${P}gcc -march=rv32i -mabi=ilp32 -Os -Wall -ffreestanding -fno-builtin -nostdlib -nostartfiles \
    -ffunction-sections -Wl,--gc-sections -Wl,--no-warn-rwx-segments -T boot/boot.ld \
    -o "$OUT/boot.elf" boot/boot_start.S boot/boot.c || exit 2
${P}objdump -d -M no-aliases "$OUT/boot.elf" > "$OUT/boot.dis"
python3 bench/scripts/mkhex.py --objdump ${P}objdump "$OUT/boot.elf" "$OUT/boot.hex" > /dev/null || exit 2
size=$(${P}size -A "$OUT/boot.elf" | awk '$1 == ".text" {print $2}')
if [ "$size" -gt 512 ]; then
  echo "FAIL  the bootloader is $((size / 4)) words; it must fit in 128 (0x000-0x1FF), programs start at 0x200"
  exit 1
fi
if ${P}size -A "$OUT/boot.elf" | awk '$1 ~ /^\.(s?data|s?bss|s?rodata)/ && $2 > 0 {f=1} END {exit !f}'; then
  echo "FAIL  the bootloader must not have global/static variables or constant tables"
  echo "      (.data/.bss/.rodata): dmem belongs to the program being loaded. Use local variables."
  ${P}size -A "$OUT/boot.elf" | awk '$1 ~ /^\.(s?data|s?bss|s?rodata)/ && $2 > 0'
  exit 1
fi
echo "bootloader: $((size / 4)) of 128 words (disassembly: $OUT/boot.dis)"

# the test program: linked like a loadable program (text at 0x200, data at 0x0001_0000)
${P}as -march=rv32i -mabi=ilp32 -o "$OUT/test_prog.o" boot/test_prog.S || exit 2
${P}ld -m elf32lriscv -Ttext=0x200 -Tdata=0x10000 -o "$OUT/test_prog.elf" "$OUT/test_prog.o" || exit 2
python3 boot/packet.py "$OUT/test_prog.elf" "$OUT/boot_good.hex" 2>/dev/null || exit 2
python3 boot/packet.py "$OUT/test_prog.elf" "$OUT/boot_bad.hex" --bad-checksum 2>/dev/null || exit 2

if ! iverilog -g2012 -Wall -s tb_boot -o "$OUT/boot.vvp" -Ptb_boot.BOOT_HEX=\""$OUT/boot.hex"\" \
     .test/tb_boot.v $CODE/*.v 2> "$OUT/boot_compile.log"; then
  echo "COMPILE ERROR:"; grep -v -E "timescale|inherited|sensitive to all" "$OUT/boot_compile.log"; exit 2
fi
vvp -n "$OUT/boot.vvp" +good="$OUT/boot_good.hex" +bad="$OUT/boot_bad.hex" "$@" \
  | grep -a -v -E '\$finish called|readmemh'
