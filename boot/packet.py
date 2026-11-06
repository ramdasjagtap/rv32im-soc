#!/usr/bin/env python3
"""packet.py - turn a program linked at 0x100 into the byte stream the bootloader expects.

    packet.py prog.elf OUT.hex [--bad-checksum]   one byte per line (for the testbench)

The format (boot/boot.S receives it):
    0x55                         sync
    text_words  u32, LSB first   number of instruction words
    words       u32 each         stored to 0x100, 0x104, ...
    data_bytes  u32              .rodata + .data
    bytes                        stored to 0x0001_0000, 0x0001_0001, ...
    checksum    u8               sum of every byte after 0x55, mod 256
The board answers 'K' (and runs the program) or 'E' (and waits for the next 0x55).
"""
import os
import re
import subprocess
import sys

PREFIX = os.environ.get("RV_PREFIX", "riscv64-unknown-elf-")
TEXT_BASE, RAM_BASE = 0x100, 0x00010000


def sections(elf):
    out = subprocess.run([PREFIX + "objdump", "-h", elf], capture_output=True, text=True,
                         check=True).stdout
    return {m.group(1): (int(m.group(2), 16), int(m.group(3), 16))
            for m in re.finditer(r"^\s*\d+\s+(\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)", out, re.M)}


def raw(elf, name):
    tmp = elf + "." + name.strip(".") + ".pkt.bin"
    subprocess.run([PREFIX + "objcopy", "-O", "binary", "-j", name, elf, tmp], check=True)
    data = open(tmp, "rb").read()
    os.remove(tmp)
    return data


def packet(elf):
    sec = sections(elf)
    if sec.get(".text", (0, TEXT_BASE))[1] != TEXT_BASE:
        sys.exit(f"ERROR: {elf}: .text must start at 0x100 (link it for the bootloader)")
    text = raw(elf, ".text")
    text += b"\0" * (-len(text) % 4)
    data = bytearray()
    for name in (".rodata", ".srodata", ".data", ".sdata"):
        size, vma = sec.get(name, (0, 0))
        if size:
            off = vma - RAM_BASE
            if len(data) < off:
                data += b"\0" * (off - len(data))
            content = raw(elf, name)
            data[off:off + len(content)] = content
    body = (len(text) // 4).to_bytes(4, "little") + text + len(data).to_bytes(4, "little") + bytes(data)
    return bytes([0x55]) + body + bytes([sum(body) & 0xFF])


if __name__ == "__main__":
    elf, out = sys.argv[1], sys.argv[2]
    p = bytearray(packet(elf))
    if "--bad-checksum" in sys.argv:
        p[-1] ^= 0x5A
    with open(out, "w") as f:
        f.writelines("%02x\n" % b for b in p)
    print(f"{out}: {len(p)} bytes ({(len(p) - 10) // 1} payload)", file=sys.stderr)
