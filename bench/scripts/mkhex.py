#!/usr/bin/env python3
"""mkhex.py - turn a linked RV32I ELF into a $readmemh file for imem.

    mkhex.py prog.elf prog.hex [--objdump riscv64-unknown-elf-objdump]

One 32-bit little-endian word per line, each annotated with its disassembly
(imem.v reads it with $readmemh, which ignores // comments).
"""
import argparse
import re
import subprocess
import sys

IMEM_WORDS = 512  # imem.v MEM_SIZE


def disassemble(objdump, elf):
    """Return {address: (word, text)} for every instruction in .text."""
    out = subprocess.run([objdump, "-d", "-M", "no-aliases,numeric", elf],
                         check=True, capture_output=True, text=True).stdout
    insns = {}
    for line in out.splitlines():
        # "   c:	002080b3          	add	x1,x1,x2"
        m = re.match(r"\s*([0-9a-f]+):\s+([0-9a-f]{8})\s+(.*)$", line)
        if m:
            insns[int(m.group(1), 16)] = (int(m.group(2), 16),
                                          " ".join(m.group(3).split()))
    return insns


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("elf")
    ap.add_argument("hex")
    ap.add_argument("--objdump", default="riscv64-unknown-elf-objdump")
    args = ap.parse_args()

    insns = disassemble(args.objdump, args.elf)
    if not insns:
        sys.exit(f"mkhex: no instructions found in {args.elf}")
    last = max(insns)
    if min(insns) != 0:
        sys.exit("mkhex: program must be linked at address 0")
    if last // 4 >= IMEM_WORDS:
        sys.exit(f"mkhex: program is {last // 4 + 1} words, imem holds {IMEM_WORDS}")

    with open(args.hex, "w") as f:
        f.write(f"// {args.hex} - generated from {args.elf} by mkhex.py\n")
        for addr in range(0, last + 4, 4):
            word, text = insns.get(addr, (0x00000013, "(padding) addi x0,x0,0"))
            f.write(f"{word:08x} // {addr:03x}: {text}\n")
        # pad to the full imem size so $readmemh does not warn
        for _ in range(last // 4 + 1, IMEM_WORDS):
            f.write("00000000\n")
    print(f"mkhex: {args.hex}: {last // 4 + 1} instructions")


if __name__ == "__main__":
    main()
