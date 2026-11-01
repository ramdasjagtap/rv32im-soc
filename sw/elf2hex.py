#!/usr/bin/env python3
"""elf2hex.py - turn a linked program into the two memory images the testbench loads.

    elf2hex.py prog.elf OUTDIR

  OUTDIR/text.hex  one 32-bit word per line: .text, for instruction memory (ROM at 0)
  OUTDIR/data.hex  one byte per line with @offset lines: .rodata + .data, preloaded
                   into data memory (RAM at 0x0001_0000)
"""
import os
import re
import subprocess
import sys

PREFIX = os.environ.get("RV_PREFIX", "riscv64-unknown-elf-")
RAM_BASE = 0x00010000


def sections(elf):
    out = subprocess.run([PREFIX + "objdump", "-h", elf], capture_output=True, text=True,
                         check=True).stdout
    sec = {}
    for m in re.finditer(r"^\s*\d+\s+(\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)", out, re.M):
        sec[m.group(1)] = (int(m.group(2), 16), int(m.group(3), 16))   # size, vma
    return sec


def raw(elf, name):
    tmp = elf + "." + name.strip(".") + ".bin"
    subprocess.run([PREFIX + "objcopy", "-O", "binary", "-j", name, elf, tmp], check=True)
    with open(tmp, "rb") as f:
        data = f.read()
    os.remove(tmp)
    return data


def main():
    elf, outdir = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    sec = sections(elf)
    text = raw(elf, ".text")
    text += b"\0" * (-len(text) % 4)
    with open(os.path.join(outdir, "text.hex"), "w") as f:
        for i in range(0, len(text), 4):
            f.write("%08x\n" % int.from_bytes(text[i:i + 4], "little"))
    with open(os.path.join(outdir, "data.hex"), "w") as f:
        for name in (".rodata", ".data"):
            size, vma = sec.get(name, (0, 0))
            if size:
                f.write("@%x\n" % (vma - RAM_BASE))
                for b in raw(elf, name):
                    f.write("%02x\n" % b)
    print(f"{elf}: .text {len(text)} bytes, .rodata {sec.get('.rodata', (0,))[0]} bytes, "
          f".data {sec.get('.data', (0,))[0]} bytes, .bss {sec.get('.bss', (0,))[0]} bytes")


if __name__ == "__main__":
    main()
