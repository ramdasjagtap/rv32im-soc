#!/usr/bin/env python3
"""Draw the figures of docs/DATASHEET.md and docs/roadmap.md as SVG files in docs/img/ds_*.svg.

    python3 docs/figures/datasheet_figures.py

Only the Python standard library is needed. One colour per kind of block, in every figure:
blue = CPU, green = memory, amber = devices, magenta = DMA, grey = outside the chip.
"""
import os
from html import escape

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "img")
INK, DIM, LINE = "#1b2733", "#55616e", "#c9d1d9"
CPU, MEM, DEV, DMA, OUTS = ("#dbe9f8", "#1f5f9e"), ("#dcefe2", "#2b7a46"), ("#fdf0d5", "#a8690a"), ("#f6dfeb", "#a12a67"), ("#eef1f4", "#6b7785")
SANS = "Inter, 'Segoe UI', Helvetica, Arial, sans-serif"
MONO = "'DejaVu Sans Mono', Menlo, Consolas, monospace"


class Fig:
    def __init__(self, name, w, h, title):
        self.name, self.w, self.h, self.title, self.o = name, w, h, title, []

    def add(self, s):
        self.o.append(s)

    def text(self, x, y, s, size=16, color=INK, anchor="middle", bold=False, mono=False):
        self.add(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" text-anchor="{anchor}"'
                 f'{" font-weight=" + chr(34) + "700" + chr(34) if bold else ""}'
                 f' font-family="{MONO if mono else SANS}">{escape(s)}</text>')

    def rect(self, x, y, w, h, c=OUTS, r=7, sw=1.8, dash=False):
        d = ' stroke-dasharray="6 5"' if dash else ""
        self.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c[0]}" stroke="{c[1]}" stroke-width="{sw}"{d}/>')

    def box(self, x, y, w, h, lines, c=OUTS, size=17, sub=13.5, mono=False):
        """A block: the first line is its name, the others are smaller."""
        self.rect(x, y, w, h, c)
        lines = [lines] if isinstance(lines, str) else lines
        step = sub + 5
        y0 = y + h / 2 + size * 0.35 - step * (len(lines) - 1) / 2
        for i, s in enumerate(lines):
            self.text(x + w / 2, round(y0 + i * step, 1), s, size if i == 0 else sub, c[1] if i == 0 else INK, bold=i == 0, mono=mono and i == 0)

    def line(self, pts, color=DIM, sw=2, arrow=True, both=False, dash=False):
        """Lines through the points; the arrow head is at the end (or at both ends)."""
        m = color.strip("#")
        a = (f' marker-end="url(#m{m})"' if arrow or both else "") + (f' marker-start="url(#m{m})"' if both else "")
        self.markers = getattr(self, "markers", set()) | {color}
        d = ' stroke-dasharray="6 5"' if dash else ""
        self.add(f'<polyline points="{" ".join(f"{x},{y}" for x, y in pts)}" fill="none" stroke="{color}" stroke-width="{sw}"{a}{d}/>')

    def wave(self, x, y, u, bits, color=INK, h=26, sw=2.4):
        """A digital signal: one character per time unit u; y is the low level."""
        p, prev = [], None
        for i, b in enumerate(bits):
            yy = y - (h if b == "1" else h / 2 if b == "z" else 0)
            if yy != prev:
                p.append((x + i * u, yy))
            p.append((x + (i + 1) * u, yy))
            prev = yy
        self.line(p, color, sw, arrow=False)

    def save(self):
        mk = "".join(f'<marker id="m{c.strip("#")}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">'
                     f'<path d="M0 0L10 5L0 10z" fill="{c}"/></marker>' for c in sorted(getattr(self, "markers", ())))
        s = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.w} {self.h}" width="{self.w}" height="{self.h}" role="img">'
             f'<title>{escape(self.title)}</title><defs>{mk}</defs>'
             f'<rect x="1" y="1" width="{self.w - 2}" height="{self.h - 2}" rx="12" fill="#ffffff" stroke="{LINE}" stroke-width="1.5"/>\n'
             + "\n".join(self.o) + "\n</svg>\n")
        with open(os.path.join(OUT, f"ds_{self.name}.svg"), "w", encoding="utf-8") as f:
            f.write(s)
        print(f"docs/img/ds_{self.name}.svg")


def block_diagram():
    f = Fig("block_diagram", 980, 560, "Block diagram: the CPU, the DMA, the memories, the bus and the nine devices")
    f.rect(130, 24, 720, 512, ("#f8fafb", LINE), r=12)
    f.text(146, 48, "microcontroller (soc.v), 50 MHz", 14, DIM, "start")
    f.box(160, 70, 200, 78, ["program memory", "64 KB block RAM"], MEM)
    f.box(400, 62, 180, 94, ["CPU", "RV32IM, 5 stages", "traps, interrupts"], CPU, 21)
    f.box(620, 70, 200, 78, ["data memory", "64 KB block RAM"], MEM)
    f.line([(362, 100), (398, 100)], MEM[1])
    f.line([(398, 122), (362, 122)], CPU[1])
    f.line([(582, 109), (618, 109)], CPU[1], both=True)
    f.box(640, 208, 160, 62, ["DMA", "copies bytes"], DMA, 19)
    f.line([(720, 206), (720, 150)], DMA[1], both=True)
    f.text(730, 183, "port B", 13, DIM, "start")
    f.text(600, 99, "port A", 13, DIM)
    f.box(390, 208, 200, 62, ["arbiter", "the CPU always goes first"], OUTS, 17)
    f.line([(490, 158), (490, 206)], CPU[1])
    f.line([(638, 239), (592, 239)], DMA[1])
    f.line([(490, 272), (490, 306)], DIM)
    f.rect(160, 308, 660, 30, OUTS, 5)
    f.text(490, 328, "device bus: one 4 KB page for each device, 0x1000_1000 to 0x1000_9FFF", 14)
    dv = [("UART", "0x…1000"), ("DMA", "0x…9000"), ("timer", "0x…2000"), ("ADC", "0x…8000"), ("PWM", "0x…7000"), ("I2C", "0x…5000"), ("SPI", "0x…4000"), ("GPIO", "0x…3000")]
    for i, (n, a) in enumerate(dv):
        x = 160 + i * 83
        f.box(x, 366, 79, 62, [n, a], DMA if "DMA" in n else DEV, 15, 12)
        f.line([(x + 39.5, 340), (x + 39.5, 364)], DIM, 1.6, both=True)
    # interrupt controller: its own row, the requests come up from the devices
    f.box(300, 470, 380, 48, ["INTC, 0x…6000: who is asking? (6 sources)"], DEV, 15)
    for i in (0, 1, 3, 5, 6, 7):          # not the timer and the PWM
        x = 160 + i * 83 + 39.5
        f.line([(x, 430), (x, 450)], "#b3261e", 1.5, arrow=False)
    f.line([(199.5, 450), (780.5, 450)], "#b3261e", 1.5, arrow=False)
    f.line([(490, 450), (490, 468)], "#b3261e", 1.8)
    f.line([(298, 494), (142, 494), (142, 182), (430, 182), (430, 158)], "#b3261e", 1.8)
    f.text(150, 288, "interrupt", 13, "#b3261e", "start")
    f.text(694, 490, "the timer has its own", 12.5, DIM, "start"); f.text(694, 506, "line to the CPU", 12.5, DIM, "start")
    # the outside
    f.box(16, 366, 88, 62, ["PC", "serial port"], OUTS, 15, 12)
    f.line([(106, 397), (158, 397)], OUTS[1], both=True)
    f.box(876, 340, 90, 114, ["pins", "buttons", "LEDs, servo", "sensors", "flash, knob"], OUTS, 15, 12)
    f.line([(822, 397), (874, 397)], OUTS[1], both=True)
    f.save()


def pins():
    f = Fig("pins", 980, 470, "Wiring: Pmod JA to the serial adapter, Pmod JB to SPI, PWM and I2C, and the analog pins")
    def pmod(x, y, name, top, bot):
        f.text(x, y - 14, name, 17, INK, "start", True)
        for r, row in enumerate((top, bot)):
            for i, (n, lab, c) in enumerate(row):
                f.rect(x + i * 92, y + r * 58, 86, 50, c, 5)
                f.text(x + i * 92 + 12, y + r * 58 + 18, str(n), 12, DIM)
                f.text(x + i * 92 + 43, y + r * 58 + 36, lab, 14.5, c[1], bold=True)
    G, P, N = ("#e4e7eb", "#3e4c59"), ("#fbe0dd", "#b3261e"), ("#ffffff", "#9aa5b1")
    U, S, I, W = CPU, DEV, MEM, DMA
    pmod(28, 52, "Pmod JA: serial adapter", [(1, "TX", U), (2, "RX", U), (3, "–", N), (4, "–", N), (5, "GND", G), (6, "3.3 V", P)],
         [(7, "–", N), (8, "–", N), (9, "–", N), (10, "–", N), (11, "GND", G), (12, "3.3 V", P)])
    f.box(690, 60, 262, 92, ["USB serial adapter, 3.3 V", "TX → RXD     RX → TXD     GND → GND", "leave its power pin open"], U, 16, 13)
    f.line([(580, 106), (688, 106)], U[1], both=True)
    pmod(28, 226, "Pmod JB: SPI, PWM, I2C", [(1, "CS", S), (2, "MOSI", S), (3, "MISO", S), (4, "SCLK", S), (5, "GND", G), (6, "3.3 V", P)],
         [(7, "–", N), (8, "PWM 3", W), (9, "SCL", I), (10, "SDA", I), (11, "GND", G), (12, "3.3 V", P)])
    f.box(690, 190, 262, 46, ["SPI: W25Q64 flash"], S, 15); f.box(690, 246, 262, 46, ["I2C: MPU6050 motion sensor"], I, 15)
    f.box(690, 302, 262, 58, ["PWM: servo signal", "its 5 V supply is separate, GND is shared"], W, 15, 12.5)
    f.line([(580, 251), (634, 251), (634, 213), (688, 213)], S[1]); f.line([(580, 300), (650, 300), (650, 269), (688, 269)], I[1]); f.line([(580, 320), (650, 320), (650, 331), (688, 331)], W[1])
    f.text(28, 384, "Arduino header: analog inputs", 17, INK, "start", True)
    for i in range(6):
        f.rect(28 + i * 92, 398, 86, 44, DEV, 5); f.text(71 + i * 92, 426, f"A{i}", 15, DEV[1], bold=True)
    f.text(596, 418, "0 to 3.3 V, never more", 15, "#b3261e", "start", True)
    f.text(596, 438, "a potentiometer: its ends to 3.3 V and GND, the middle to A0", 13, DIM, "start")
    f.save()


def memory_map():
    f = Fig("memory_map", 980, 470, "Memory map: program memory, data memory and the device pages")
    def col(x, y, w, h, t, s, c, a=None, size=16):
        f.box(x, y, w, h, [t] + ([s] if s else []), c, size, 13)
        if a: f.text(x - 10, y + 13, a, 13, DIM, "end", mono=True)
    f.text(255, 32, "the whole address space", 15, DIM); f.text(560, 32, "the two memories", 15, DIM); f.text(850, 32, "the device pages", 15, DIM)
    col(150, 50, 210, 60, "unused", "reads 0", OUTS, None)
    col(150, 116, 210, 74, "devices", "10 pages of 4 KB", DEV, "0x1000_0000")
    col(150, 196, 210, 120, "unused", "reads 0", OUTS, "0x0002_0000")
    col(150, 322, 210, 56, "data memory", "64 KB", MEM, "0x0001_0000")
    col(150, 384, 210, 56, "program memory", "64 KB", CPU, "0x0000_0000")
    f.rect(480, 50, 160, 200, MEM); f.text(560, 78, "stack", 16, MEM[1], bold=True); f.text(560, 95, "from 0x0002_0000 down", 12, DIM); f.line([(560, 102), (560, 128)], MEM[1])
    f.text(560, 160, "free", 14, DIM); f.line([(482, 196), (638, 196)], MEM[1], 1.2, arrow=False)
    f.text(560, 216, "variables, constants", 14, MEM[1], bold=True); f.text(560, 236, ".rodata .data .bss", 12, DIM, mono=True)
    f.rect(480, 290, 160, 150, CPU); f.text(560, 350, "your program", 16, CPU[1], bold=True); f.text(560, 370, "from 0x200, 63.5 KB", 13)
    f.line([(482, 408), (638, 408)], CPU[1], 1.2, arrow=False); f.text(560, 429, "bootloader, 0x000", 14, CPU[1], bold=True)
    for a, b in (((362, 322), (478, 50)), ((362, 378), (478, 250)), ((362, 384), (478, 290)), ((362, 440), (478, 440))):
        f.line([a, b], LINE, 1.5, arrow=False, dash=True)
    for i, (n, a) in enumerate([("DMA", 9), ("ADC", 8), ("PWM", 7), ("INTC", 6), ("I2C", 5), ("SPI", 4), ("GPIO", 3), ("timer", 2), ("UART", 1), ("board registers", 0)]):
        c = DMA if n == "DMA" else DEV if a else OUTS
        f.rect(770, 50 + i * 39, 180, 35, c, 5); f.text(860, 73 + i * 39, n, 15, c[1], bold=True); f.text(762, 72 + i * 39, f"0x1000_{a}000", 12.5, DIM, "end", mono=True)
    f.save()


STG = [("IF", "#d3ebfa", "#1a6fa3"), ("ID", "#dcefe2", "#2b7a46"), ("EX", "#fdecd0", "#a8690a"), ("MEM", "#eadff5", "#6d3fa0"), ("WB", "#fbdfe8", "#b02a5b")]


def pipeline():
    f = Fig("pipeline", 980, 500, "The five pipeline stages, forwarding, and what a load-use stall and a taken branch cost")
    full = ["fetch the\ninstruction", "decode it, read\nthe registers", "calculate, compare,\nmultiply, divide", "use data memory\nor a device", "write the\nresult back"]
    for i, ((s, a, b), t) in enumerate(zip(STG, full)):
        x = 30 + i * 188
        f.box(x, 58, 168, 84, [s] + t.split("\n"), (a, b), 19, 14)
        if i < 4: f.line([(x + 170, 100), (x + 186, 100)], DIM)
    # forwarding: from MEM and WB back to EX
    f.line([(678, 56), (678, 34), (510, 34), (510, 56)], STG[3][2]); f.line([(866, 144), (866, 166), (470, 166), (470, 144)], STG[4][2])
    f.text(594, 27, "forwarding", 13, STG[3][2]); f.text(668, 183, "forwarding", 13, STG[4][2])
    def chart(x0, y0, title, rows, n, lab=150):
        f.text(x0, y0, title, 16, INK, "start", True)
        for c in range(n): f.text(x0 + lab + c * 38 + 18, y0 + 24, str(c + 1), 12, DIM)
        for r, (ins, cells) in enumerate(rows):
            y = y0 + 34 + r * 36
            f.text(x0, y + 21, ins, 13, INK, "start", mono=True)
            for c, s in cells:
                st = next((z for z in STG if z[0] == s), None)
                X = x0 + lab + c * 38
                if st:
                    f.rect(X, y, 36, 30, (st[1], st[2]), 4, 1.3); f.text(X + 18, y + 20, s, 12, st[2], bold=True)
                else:
                    f.rect(X, y, 36, 30, ("#f3f4f6", "#9aa5b1"), 4, 1.3, dash=True); f.text(X + 18, y + 20, s, 11, DIM)
    n = ["IF", "ID", "EX", "MEM", "WB"]
    z = lambda s, st=n: [(s + i, a) for i, a in enumerate(st)]
    chart(30, 222, "A load, used by the next instruction: 1 clock lost", [("lw  x5, 0(x1)", z(0)), ("add x6, x5, x2", z(1, ["IF", "ID", "ID", "EX", "MEM", "WB"])), ("sub x7, x6, x3", z(2, ["IF", "IF", "ID", "EX", "MEM", "WB"]))], 8)
    chart(514, 222, "A taken branch: 2 clocks lost", [("beq x1, x2, L", z(0)), ("(thrown away)", [(1, "IF"), (2, "ID"), (3, "–")]), ("(thrown away)", [(2, "IF"), (3, "–")]), ("L: add ...", z(3))], 8, 132)
    f.text(30, 430, "In clock 4 the load has not finished, so add waits in ID for one", 13.5, DIM, "start"); f.text(30, 449, "clock. Then x5 is forwarded from WB to EX.", 13.5, DIM, "start")
    f.text(514, 430, "The branch is decided in EX. The two instructions behind it are", 13.5, DIM, "start"); f.text(514, 449, "thrown away, and fetching goes on at L.", 13.5, DIM, "start")
    f.save()


def interrupts():
    R = "#b3261e"
    f = Fig("interrupts", 980, 400, "The path of an interrupt from a device to the handler")
    for i, (n, w) in enumerate([("UART", "a byte arrived"), ("GPIO", "a rising edge"), ("SPI", "transfer done"), ("I2C", "command done"), ("DMA", "block copied"), ("ADC", "new sample of A0")]):
        y = 26 + i * 44
        f.rect(26, y, 214, 36, DMA if n == "DMA" else DEV, 5); f.text(44, y + 23, str(i + 1), 15, DIM, bold=True); f.text(64, y + 23, n, 15, DEV[1] if n != "DMA" else DMA[1], "start", True); f.text(232, y + 23, w, 12.5, INK, "end")
        f.line([(242, y + 18), (300, y + 18)], R, 1.8)
    f.box(302, 26, 170, 256, ["INTC", "PENDING", "and ENABLE", "", "the lowest number", "goes first:", "CLAIM"], DEV, 19, 14)
    f.box(26, 326, 214, 44, ["timer", "MTIME ≥ MTIMECMP"], DEV, 15, 12.5)
    def gate(x, y, t, s): f.box(x, y, 126, 50, [t, s], CPU, 14.5, 12.5, mono=True)
    gate(520, 129, "mie.MEIE", "external on?"); gate(520, 323, "mie.MTIE", "timer on?")
    f.line([(474, 154), (518, 154)], R, 2.2); f.line([(242, 348), (518, 348)], R, 2.2)
    gate(692, 208, "mstatus.MIE", "all on?")
    f.line([(648, 154), (670, 154), (670, 224), (690, 224)], R, 2.2); f.line([(648, 348), (670, 348), (670, 244), (690, 244)], R, 2.2)
    f.box(858, 163, 104, 140, ["trap", "save the PC", "MIE = 0", "jump to", "the handler"], CPU, 18, 13)
    f.line([(820, 233), (856, 233)], R, 2.2)
    f.text(692, 60, "Every switch on the way must be on.", 15, INK, "start", True); f.text(692, 82, "The handler clears the reason in the", 13.5, DIM, "start"); f.text(692, 100, "device, then mret returns to main.", 13.5, DIM, "start")
    f.save()


def uart():
    f = Fig("uart_frame", 980, 230, "One byte on the UART wire: start bit, eight data bits, stop bit")
    x, u = 60, 72
    names = ["idle", "start", "bit 0", "bit 1", "bit 2", "bit 3", "bit 4", "bit 5", "bit 6", "bit 7", "stop", "idle"]
    f.rect(x + 2 * u, 58, 8 * u, 96, ("#fdf6e6", "#fdf6e6"), 0, 0)
    for i, n in enumerate(names):
        f.text(x + (i + .5) * u, 50, n, 14, DEV[1] if 2 <= i <= 9 else DIM, bold=2 <= i <= 9)
        if i: f.line([(x + i * u, 58), (x + i * u, 154)], LINE, 1, arrow=False, dash=True)
    bits = "1" + "0" + "10000010" + "1" + "1"
    f.wave(x, 128, u, bits, CPU[1], 48, 3.2)
    for i, b in enumerate("10000010"): f.text(x + (i + 2.5) * u, 148, b, 14, INK, mono=True)
    f.line([(x + u, 176), (x + 2 * u, 176)], DIM, 1.6, both=True); f.text(x + u, 198, "1 bit = 434 clocks = 8.68 µs", 14, DIM, "start")
    f.text(x + 11 * u, 198, "the letter A = 0x41 = 0100_0001, the lowest bit goes first", 14, DIM, "end")
    f.save()


def gpio():
    f = Fig("gpio_pin", 980, 280, "One GPIO pin: output path, input path with synchroniser and debouncer, and the interrupt")
    f.box(28, 40, 130, 48, ["OUT", "SET  CLR  TGL"], DEV, 16, 12); f.box(28, 104, 130, 40, ["DIR"], DEV, 16)
    f.box(250, 52, 150, 76, ["output driver", "on when DIR = 1"], OUTS, 15, 13)
    f.line([(160, 64), (248, 64)], DEV[1]); f.line([(160, 118), (248, 118)], DEV[1])
    f.box(28, 190, 90, 52, ["pin"], OUTS, 17)
    f.line([(402, 90), (440, 90), (440, 160), (73, 160), (73, 188)], OUTS[1])
    f.box(160, 186, 130, 60, ["synchroniser", "2 flip-flops"], OUTS, 15, 13); f.line([(120, 216), (158, 216)], OUTS[1])
    f.box(332, 186, 150, 60, ["debouncer", "if DEBOUNCE = 1"], DEV, 15, 13); f.line([(292, 216), (330, 216)], OUTS[1])
    f.line([(484, 216), (556, 216)], OUTS[1]); f.line([(520, 216), (520, 122), (556, 122)], OUTS[1])
    f.box(558, 98, 130, 48, ["IN"], DEV, 17); f.box(558, 186, 130, 60, ["rising edge", "0 → 1"], OUTS, 15, 13)
    f.line([(690, 216), (738, 216)], OUTS[1]); f.box(740, 186, 130, 60, ["IRQ_PEND", "if IRQ_EN = 1"], DEV, 15, 13)
    f.line([(872, 216), (906, 216)], "#b3261e", 2.2); f.text(938, 211, "INTC", 15, "#b3261e", bold=True); f.text(938, 229, "source 2", 12, DIM)
    f.text(706, 118, "the program reads the pin here", 13.5, DIM, "start"); f.text(706, 136, "(2 clocks late; debounced: 2 to 3 ms)", 13.5, DIM, "start")
    f.save()


def spi():
    f = Fig("spi", 980, 420, "An SPI transfer in mode 0, and the clock in the four modes")
    x, u = 120, 40
    f.text(24, 30, "One byte in mode 0", 16, INK, "start", True)
    for k in range(8):
        X = x + (2 + 2 * k + 1) * u
        f.line([(X, 44), (X, 228)], "#e3b9b5", 1.2, arrow=False, dash=True)
    rows = [("CS", "1" + "0" * 18 + "1", DIM), ("SCLK", "00" + "01" * 8 + "00", CPU[1])]
    for i, (n, b, c) in enumerate(rows):
        f.text(100, 78 + i * 46, n, 14, c, "end", True); f.wave(x, 84 + i * 46, u, b, c)
    for i, (n, t, c) in enumerate((("MOSI", "chip → device", DEV), ("MISO", "device → chip", MEM))):
        y = 150 + i * 46
        f.text(100, y + 19, n, 14, c[1], "end", True)
        for k in range(8):
            f.rect(x + (2 + 2 * k) * u + 2, y, 2 * u - 4, 28, c, 5, 1.4); f.text(x + (3 + 2 * k) * u, y + 19, f"bit {7 - k}", 13, c[1])
    f.text(x + 2 * u, 252, "Both sides read the bit at the red lines (rising edge) and change it at the falling edge. The highest bit goes first.", 13.5, DIM, "start")
    f.text(24, 292, "The clock in the four modes", 16, INK, "start", True)
    for i, (n, cpol, edge) in enumerate((("mode 0", 0, 0), ("mode 1", 0, 1), ("mode 2", 1, 0), ("mode 3", 1, 1))):
        X, Y = 24 + (i % 2) * 480, 312 + (i // 2) * 52
        f.text(X, Y + 21, n, 14, INK, "start", True); f.text(X, Y + 37, f"CPOL {cpol}, CPHA {edge}", 11.5, DIM, "start")
        f.wave(X + 118, Y + 28, 22, ("0" if not cpol else "1") * 2 + ("10" if not cpol else "01") * 5 + ("0" if not cpol else "1") * 2, CPU[1], 22, 2.2)
        for k in range(5):
            e = X + 118 + (2 + 2 * k + edge) * 22
            f.add(f'<circle cx="{e}" cy="{Y + 17}" r="4" fill="#b3261e"/>')
    f.text(945, 292, "● = the bit is read", 13, "#b3261e", "end")
    f.save()


def i2c():
    f = Fig("i2c", 980, 300, "Reading one register of an I2C sensor, step by step")
    f.text(24, 32, "Read one register of the MPU6050", 16, INK, "start", True)
    M, S = CPU, MEM
    seq = [("START", 62, M, "I2C_START"), ("0x68 + write", 122, M, "I2C_WRITE 0xD0"), ("ACK", 44, S, ""), ("register 0x75", 122, M, "I2C_WRITE 0x75"), ("ACK", 44, S, ""),
           ("START", 62, M, "I2C_START"), ("0x68 + read", 122, M, "I2C_WRITE 0xD1"), ("ACK", 44, S, ""), ("data 0x68", 122, S, "I2C_READ"), ("NACK", 52, M, ""), ("STOP", 58, M, "I2C_STOP")]
    x = 28
    for i, (t, w, c, cmd) in enumerate(seq):
        f.rect(x, 56, w, 50, c, 4, 1.5); f.text(x + w / 2, 86, t, 13.5, c[1], bold=True)
        if cmd:
            a, _, b = cmd.partition(" ")
            w2 = w + (seq[i + 1][1] + 4 if i + 1 < len(seq) and not seq[i + 1][3] else 0)
            f.line([(x + 2, 116), (x + w2 - 2, 116)], DIM, 1.5, arrow=False); f.text(x + w2 / 2, 133, a[4:], 11.5, DIM, mono=True)
            if b: f.text(x + w2 / 2, 149, b, 11.5, DIM, mono=True)
        x += w + 4
    f.rect(28, 172, 16, 16, M, 3); f.text(52, 185, "your chip drives SDA", 13.5, INK, "start"); f.rect(228, 172, 16, 16, S, 3); f.text(252, 185, "the sensor drives SDA", 13.5, INK, "start"); f.text(440, 185, "below: the commands your program gives", 13.5, DIM, "start")
    u = 34; X = 118
    f.text(100, 232, "SCL", 14, CPU[1], "end", True); f.text(100, 274, "SDA", 14, DEV[1], "end", True)
    f.wave(X, 238, u, "110" + "010" * 3 + "011", CPU[1], 22); f.wave(X, 280, u, "100" + "111" + "000" + "111" + "001", DEV[1], 22)
    for a, b, t in ((0, 2, "START"), (3, 12, "data bits"), (13, 15, "STOP")): f.text(X + (a + b) / 2 * u, 208, t, 12, DIM)
    f.text(660, 232, "SDA changes only while SCL is 0.", 13.5, INK, "start"); f.text(660, 252, "START: SDA falls while SCL is 1.", 13.5, INK, "start"); f.text(660, 272, "STOP: SDA rises while SCL is 1.", 13.5, INK, "start")
    f.save()


def pwm():
    f = Fig("pwm", 980, 330, "PWM: the pin is 1 while the counter is below DUTY")
    x, w, top, bot = 150, 250, 50, 170
    duty = [.25, .25, .7]
    for i, d in enumerate(duty):
        X = x + i * w; y = bot - (bot - top) * d
        f.rect(X, 206, w * d, 50, ("#fdf0d5", "#fdf0d5"), 0, 0)
        f.line([(X, bot), (X + w, top), (X + w, bot)], CPU[1], 2.4, arrow=False); f.line([(X, y), (X + w, y)], DEV[1], 2, arrow=False)
        f.line([(X + w * d, y), (X + w * d, 256)], LINE, 1.3, arrow=False, dash=True)
        f.line([(X, 256), (X, 206), (X + w * d, 206), (X + w * d, 256), (X + w, 256)], DMA[1], 3, arrow=False)
        f.text(X + w * d / 2, 238, f"{int(d * 100)} %", 14, DMA[1], bold=True)
    f.text(136, 90, "counter", 14, CPU[1], "end", True); f.text(136, 146, "DUTY", 14, DEV[1], "end", True); f.text(136, 238, "pin", 14, DMA[1], "end", True)
    f.line([(x, 280), (x + w, 280)], DIM, 1.6, both=True); f.text(x + w / 2, 302, "PERIOD clocks", 14, DIM)
    wr = x + w * 1.55
    f.line([(wr, 292), (wr, 262)], "#b3261e", 1.8); f.text(wr + 8, 302, "the program writes a new DUTY here;", 13, "#b3261e", "start"); f.text(wr + 8, 318, "it is used from the next period on", 13, "#b3261e", "start")
    f.save()


def adc():
    f = Fig("adc", 980, 220, "The ADC: from the analog pins to the registers")
    f.box(26, 40, 150, 60, ["pins A0 to A5", "0 to 3.3 V"], OUTS, 16, 13); f.box(26, 122, 150, 60, ["temperature", "of the FPGA chip"], OUTS, 16, 13)
    f.box(222, 40, 150, 60, ["resistors", "3.3 V → 1 V"], OUTS, 16, 13); f.box(418, 40, 186, 142, ["XADC", "one converter", "of the FPGA chip", "measures the inputs", "one after the other"], OUTS, 19, 13.5)
    f.line([(178, 70), (220, 70)], OUTS[1]); f.line([(374, 70), (416, 70)], OUTS[1]); f.line([(178, 152), (416, 152)], OUTS[1])
    f.box(660, 40, 170, 142, ["adc.v", "newest value of", "each input,", "0 to 4095", "NEW: a sample of A0"], DEV, 19, 13.5); f.line([(606, 111), (658, 111)], OUTS[1])
    f.text(632, 101, "12 bits", 12.5, DIM)
    f.line([(832, 86), (886, 86)], CPU[1]); f.text(894, 91, "CPU reads", 14, CPU[1], "start", True); f.line([(832, 146), (886, 146)], "#b3261e"); f.text(894, 143, "INTC", 14, "#b3261e", "start", True); f.text(894, 160, "source 6", 12, DIM, "start")
    f.save()


def dma():
    f = Fig("dma", 980, 330, "What DMA does: the CPU starts it, DMA copies the block, one interrupt at the end")
    f.text(26, 34, "Memory to device", 16, INK, "start", True)
    f.box(26, 50, 150, 76, ["data memory", "DMA_RAM + 1"], MEM, 16, 13); f.box(250, 50, 130, 76, ["DMA", "COUNT − 1"], DMA, 19, 13); f.box(454, 50, 130, 76, ["UART", "ready?"], DEV, 17, 13)
    f.line([(178, 88), (248, 88)], DMA[1], 3); f.line([(382, 78), (452, 78)], DMA[1], 3); f.line([(452, 104), (382, 104)], DIM, 1.6)
    f.text(213, 78, "byte", 12.5, DIM); f.text(417, 70, "byte", 12.5, DIM); f.text(417, 121, "ready", 12.5, DIM)
    f.text(630, 34, "Device to memory, with KICK", 16, INK, "start", True)
    f.box(630, 50, 96, 76, ["SPI"], DEV, 17); f.box(758, 50, 90, 76, ["DMA"], DMA, 18); f.box(880, 50, 80, 76, ["data", "memory"], MEM, 15, 14)
    f.line([(756, 74), (728, 74)], DMA[1], 2.2); f.line([(728, 104), (756, 104)], DMA[1], 2.2); f.line([(850, 88), (878, 88)], DMA[1], 2.2)
    f.text(742, 64, "FF", 11.5, DIM); f.text(742, 121, "byte", 11.5, DIM)
    f.text(26, 176, "Who works when", 16, INK, "start", True)
    X = 130; W = 820
    f.text(114, 212, "CPU", 14, CPU[1], "end", True); f.text(114, 258, "DMA", 14, DMA[1], "end", True)
    f.rect(X, 194, W, 28, ("#f8fafb", LINE), 3, 1); f.rect(X, 194, 90, 28, CPU, 3); f.text(X + 45, 213, "start it", 13, CPU[1], bold=True)
    f.text(X + 420, 213, "free for your program", 13.5, DIM); f.rect(X + 730, 194, 90, 28, CPU, 3); f.text(X + 775, 213, "handler", 13, CPU[1], bold=True)
    for i in range(10): f.rect(X + 100 + i * 62, 240, 14, 28, DMA, 2, 1.3)
    f.text(X + 410, 296, "one mark for each byte; between them DMA waits for the device", 13.5, DIM)
    f.line([(X + 710, 254), (X + 775, 254), (X + 775, 226)], "#b3261e", 2); f.text(X + 716, 275, "one interrupt", 13, "#b3261e", "start")
    f.text(26, 318, "The marks are a sketch. Measured in simulation: 43 bytes to the UART took 182,370 clocks, and the CPU was free for more than 99.9 % of them.", 12.5, DIM, "start")
    f.save()


def boot():
    f = Fig("boot", 980, 230, "The bootloader: reset, receive, check, run")
    st = [("reset", "BTN0, PC = 0", OUTS), ("wait", "for 0x55 on the UART", CPU), ("code", "to 0x0000_0200", CPU), ("data", "to 0x0001_0000", MEM), ("checksum", "are all bytes right?", CPU), ("your program", "jump to 0x200", DEV)]
    for i, (a, b, c) in enumerate(st):
        x = 22 + i * 160
        f.box(x, 62, 136, 66, [a, b], c, 16.5, 11.5)
        if i < 5: f.line([(x + 138, 95), (x + 158, 95)], DIM)
    f.text(820, 52, "sends K", 13.5, MEM[1], bold=True)
    f.line([(730, 130), (730, 168), (250, 168), (250, 130)], "#b3261e"); f.text(490, 188, "wrong: sends E and waits for a new try", 13.5, "#b3261e")
    f.text(22, 34, "What happens after reset", 16, INK, "start", True)
    f.save()


def roadmap():
    f = Fig("roadmap", 980, 400, "Where the project stands: what is built, what is tested next, and what is planned")
    done = [("v1", "pipeline"), ("v2", "SoC, C"), ("v3", "mul, div"), ("v4", "UART"), ("v5", "FPGA board"), ("v6", "bootloader"), ("v7", "interrupts"), ("v8", "GPIO"),
            ("v9", "SPI"), ("v10", "I2C"), ("v11", "INTC"), ("v12", "PWM"), ("v13", "block RAM"), ("v14", "ADC"), ("v15", "DMA"), ("v17", "riscv-tests")]
    sim = {"v9"}
    f.text(24, 36, "Built", 18, INK, "start", True)
    f.rect(100, 22, 16, 16, MEM, 3); f.text(122, 35, "works on the board", 13.5, INK, "start"); f.rect(272, 22, 16, 16, DEV, 3); f.text(294, 35, "passes in simulation, board test open", 13.5, INK, "start")
    for i, (v, n) in enumerate(done):
        x, y = 24 + (i % 8) * 118, 54 + (i // 8) * 78
        f.box(x, y, 108, 60, [v, n], DEV if v in sim else MEM, 16, 13.5)
        if i % 8 < 7 and i < len(done) - 1: f.line([(x + 109, y + 30), (x + 117, y + 30)], DIM, 1.5, arrow=False)
    f.text(24, 246, "Next", 18, INK, "start", True)
    nx = [("1  SPI on the board", ["with a real", "flash chip"], DEV), ("2  final program", ["all blocks at the", "same time"], CPU), ("3  boot from flash", ["the program survives", "without power"], CPU),
          ("4  official tests", ["the bigger set:", "architecture tests"], CPU), ("5  branch prediction", ["fewer lost clocks", "after branches"], CPU)]
    for i, (a, b, c) in enumerate(nx):
        x = 24 + i * 190
        f.box(x, 264, 172, 100, [a] + b, c, 16, 13.5)
        if i < 4: f.line([(x + 173, 314), (x + 189, 314)], DIM, 1.8)
    f.save()


if __name__ == "__main__":
    for fig in (block_diagram, pins, memory_map, pipeline, interrupts, uart, gpio, spi, i2c, pwm, adc, dma, boot, roadmap):
        fig()
