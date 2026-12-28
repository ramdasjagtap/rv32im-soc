#!/usr/bin/env python3
"""elf2hex.py - turn a linked program into the two memory images the testbench loads.

    elf2hex.py prog.elf OUTDIR

  OUTDIR/text.hex  one 32-bit word per line: .text, for instruction memory (ROM at 0)
  OUTDIR/data.hex  one byte per line with @offset lines: .rodata + .data, preloaded
                   into data memory (RAM at 0x0001_0000) by the testbenches
  OUTDIR/data_words.hex  the same contents, one 32-bit word per line (lowest byte first),
                   easy to read, but not loaded by anything
  OUTDIR/data_words.hex.0 .. .3  one byte per line for the four byte lanes of dmem.v:
                   its INIT_FILE is "data_words.hex", and lane k adds ".k" to that name

It stops with an error if .text does not fit in imem.v (IMEM_WORDS) or the data does not
fit in dmem.v: a program that is cut off would fail silently on the FPGA.
"""
import os
import re
import subprocess
import sys

PREFIX = os.environ.get("RV_PREFIX", "riscv64-unknown-elf-")
RAM_BASE = 0x00010000
IMEM_WORDS = int(os.environ.get("IMEM_WORDS", "16384"))   # MEM_SIZE of imem_u in soc.v
DMEM_BYTES = 64 * 1024                                    # MEM_SIZE of dmem_u in soc.v: 16384 words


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
    if len(text) // 4 > IMEM_WORDS:
        sys.exit(f"ERROR: {elf}: .text is {len(text) // 4} words, imem.v holds only {IMEM_WORDS}")
    ram = bytearray()
    with open(os.path.join(outdir, "data.hex"), "w") as f:
        for name in (".rodata", ".data"):
            size, vma = sec.get(name, (0, 0))
            if size:
                f.write("@%x\n" % (vma - RAM_BASE))
                content = raw(elf, name)
                for b in content:
                    f.write("%02x\n" % b)
                off = vma - RAM_BASE
                if len(ram) < off + len(content):
                    ram += b"\0" * (off + len(content) - len(ram))
                ram[off:off + len(content)] = content
    bss = sec.get(".bss", (0, 0))
    end = max(len(ram), (bss[1] - RAM_BASE + bss[0]) if bss[0] else 0)
    if end > DMEM_BYTES:
        sys.exit(f"ERROR: {elf}: data and .bss need {end} bytes, dmem.v has {DMEM_BYTES}")
    ram += b"\0" * (-len(ram) % 4)
    with open(os.path.join(outdir, "data_words.hex"), "w") as f:
        for i in range(0, len(ram), 4):
            f.write("%08x\n" % int.from_bytes(ram[i:i + 4], "little"))
    for lane in range(4):
        with open(os.path.join(outdir, f"data_words.hex.{lane}"), "w") as f:
            f.write("".join("%02x\n" % b for b in (ram[lane::4] or b"\0")))   # never empty
    print(f"{elf}: .text {len(text)} bytes, .rodata {sec.get('.rodata', (0,))[0]} bytes, "
          f".data {sec.get('.data', (0,))[0]} bytes, .bss {sec.get('.bss', (0,))[0]} bytes")


if __name__ == "__main__":
    main()
