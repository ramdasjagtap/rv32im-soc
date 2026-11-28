"""Helpers for course 5: traps and interrupts on your RISC-V CPU (Zicsr, machine mode).

Everything shown comes from the real project or from a measured run (see data/measurements.md):
  * data/*.dis   real gcc 13.2 output (-O2), data/*.c the sources
  * data/trap_trace.txt   a reference run of data/trap_test.S
  * the RTL in code/ as it is today (soc.v, riscv.v, datapath.v, hazard.v, maindec.v)

Colour rule, used in every lesson:
  HARDWARE   blue,   square corners  (Verilog modules, wires, flip-flops)
  SOFTWARE   orange, round corners   (C, assembly, handlers)
  PC TOOLS   grey,   dashed outline  (gcc, the testbench)
  EXCEPTION  red     (synchronous: caused by an instruction)
  INTERRUPT  cyan    (asynchronous: caused by a device)
  CSR        purple  (control and status registers)
"""
import os

from m_common import *

HW = "#4fc3f7"
SW = "#ffb74d"
TOOL = "#9aa4b2"
PLAN = "#ef5350"
EXC = "#ef5350"
IRQ = "#26c6da"
CSR = "#b39ddb"
NEW = "#aed581"      # parts this course adds to the design

BADGE_COL = {"HARDWARE": HW, "SOFTWARE": SW, "PC TOOLS": TOOL, "PLANNED": PLAN, "NEXT STEP": PLAN,
             "HARDWARE + SOFTWARE": "#ce93d8", "EXCEPTION": EXC, "INTERRUPT": IRQ, "CSR": CSR,
             "YOUR DESIGN": NEW, "MEASURED": GOOD}

DATA = os.path.join(HERE, "data")


def data(name):
    with open(os.path.join(DATA, name)) as f:
        return f.read()


def dis_file(name, func=None, words=False):
    """Instructions from data/<name> (objdump output). Returns 'addr: instr' strings, or
    (addr, word, instr) tuples with words=True. func limits it to one function."""
    out, on = [], func is None
    for l in data(name).splitlines():
        if l.rstrip().endswith(">:"):
            on = func is None or l.rstrip().endswith(f"<{func}>:")
            continue
        if not on:
            continue
        parts = l.split("\t")
        if len(parts) < 3:
            continue
        a = parts[0].strip().rstrip(":")
        w = parts[1].strip()
        ins = " ".join(" ".join(parts[2:]).split("#")[0].split())
        ins = re.sub(r"\s*<[^>]*>", "", ins)
        out.append((a, w, ins))
    if words:
        return out
    return [f"{a:>3}: {i}" for a, w, i in out]


# --------------------------------------------------------------------------
# boxes for the three worlds
# --------------------------------------------------------------------------
def hw_box(label, w, h, size=18, color=HW):
    r = Rectangle(width=w, height=h, stroke_color=color, stroke_width=2.5,
                  fill_color=BOX, fill_opacity=1)
    t = T(label, size=size, color=FG)
    if t.width > w * 0.9:
        t.scale_to_fit_width(w * 0.9)
    if t.height > h * 0.85:
        t.scale_to_fit_height(h * 0.85)
    t.move_to(r)
    g = VGroup(r, t)
    g.box, g.label = r, t
    return g


def sw_box(label, w, h, size=18, color=SW):
    r = RoundedRectangle(corner_radius=0.2, width=w, height=h, stroke_color=color,
                         stroke_width=2.5, fill_color=BOX, fill_opacity=1)
    t = T(label, size=size, color=FG)
    if t.width > w * 0.9:
        t.scale_to_fit_width(w * 0.9)
    if t.height > h * 0.85:
        t.scale_to_fit_height(h * 0.85)
    t.move_to(r)
    g = VGroup(r, t)
    g.box, g.label = r, t
    return g


def tool_box(label, w, h, size=18, color=TOOL):
    r = DashedVMobject(Rectangle(width=w, height=h, stroke_color=color, stroke_width=2.5),
                       num_dashes=int(2 * (w + h) * 3))
    bg = Rectangle(width=w, height=h, stroke_width=0, fill_color=BOX, fill_opacity=1)
    t = T(label, size=size, color=FG)
    if t.width > w * 0.9:
        t.scale_to_fit_width(w * 0.9)
    if t.height > h * 0.85:
        t.scale_to_fit_height(h * 0.85)
    t.move_to(bg)
    g = VGroup(bg, r, t)
    g.box, g.label = bg, t
    return g


def stamp(text, color=PLAN, size=40):
    """A big rotated stamp ('PLANNED - NOT BUILT YET')."""
    t = T(text, size=size, color=color, weight=BOLD)
    r = SurroundingRectangle(t, color=color, buff=0.2, stroke_width=5)
    return VGroup(r, t).rotate(8 * DEGREES)


def legend():
    """The three-world legend, bottom right."""
    items = VGroup(
        VGroup(Square(0.26, stroke_color=HW, stroke_width=2.5, fill_color=BOX, fill_opacity=1),
               T("hardware", size=16, color=HW)).arrange(RIGHT, buff=0.12),
        VGroup(RoundedRectangle(corner_radius=0.08, width=0.26, height=0.26, stroke_color=SW,
                                stroke_width=2.5, fill_color=BOX, fill_opacity=1),
               T("software", size=16, color=SW)).arrange(RIGHT, buff=0.12),
        VGroup(DashedVMobject(Square(0.26, stroke_color=TOOL, stroke_width=2.5), num_dashes=8),
               T("PC tools", size=16, color=TOOL)).arrange(RIGHT, buff=0.12),
    ).arrange(RIGHT, buff=0.35)
    return items.to_corner(DR, buff=0.25)



# --------------------------------------------------------------------------
# the SoC block diagram (code/soc.v), with the parts this course adds
# --------------------------------------------------------------------------
class Soc:
    """Blocks of soc.v at fixed places, so every lesson draws the same picture.

    timer=True adds the planned timer (0x1000_2000) and irq=True the two interrupt wires
    (timer -> core, uart -> core), drawn in the NEW colour."""

    def __init__(self, scale=0.9, shift=ORIGIN, timer=False, irq=False):
        self.core = hw_box("", 4.0, 2.0)
        title = T("riscv core (RV32IM)", size=19, color=FG)
        strip = VGroup(*[VGroup(Rectangle(width=0.66, height=0.5, stroke_width=0,
                                          fill_color=SC[st], fill_opacity=0.9),
                                M(st, size=14, color=BG))
                         for st in STAGES]).arrange(RIGHT, buff=0.06)
        for c in strip:
            c[1].move_to(c[0])
        VGroup(title, strip).arrange(DOWN, buff=0.22).move_to(self.core)
        self.core.add(title, strip)
        self.core.strip = strip
        self.core.move_to([-1.5, 0.3, 0])

        self.imem = hw_box("imem\n512 words\n(instructions)", 2.2, 1.6, size=17)
        self.imem.move_to([-5.4, 0.3, 0])

        bx = 3.35
        ys = {"dmem": 1.75, "uart": 0.55, "timer": -0.75, "io": -1.85} if timer else \
             {"dmem": 1.15, "uart": -0.45, "io": -1.95}
        self.dmem = hw_box("dmem  16 KB\n0x0001_0000", 2.6, 0.9, size=16).move_to([5.0, ys["dmem"], 0])
        self.uart = hw_box("", 2.6, 1.3)
        ut = T("uart  0x1000_1000", size=16)
        txb = hw_box("uart_tx", 1.05, 0.42, size=13)
        rxb = hw_box("uart_rx", 1.05, 0.42, size=13)
        inner = VGroup(txb, rxb).arrange(RIGHT, buff=0.15)
        VGroup(ut, inner).arrange(DOWN, buff=0.13).move_to(self.uart)
        self.uart.add(ut, inner)
        self.uart.tx, self.uart.rx = txb, rxb
        self.uart.move_to([5.0, ys["uart"], 0])
        self.io = hw_box("io_* port\n0x1000_0xxx", 2.6, 0.85, size=16).move_to([5.0, ys["io"], 0])
        self.timer = None
        periph = [self.dmem, self.uart, self.io]
        if timer:
            self.timer = hw_box("timer  0x1000_2000\nmtime, mtimecmp", 2.6, 0.85, size=15, color=NEW)
            self.timer.move_to([5.0, ys["timer"], 0])
            periph = [self.dmem, self.uart, self.timer, self.io]
        self.dec = hw_box("addr_decoder", 2.3, 0.7, size=17).move_to([bx - 0.9, 2.75 if timer else 2.55, 0])

        ci = self.core.get_left()
        self.pc_wire = Arrow(ci + UP * 0.35, self.imem.get_right() + UP * 0.35, buff=0.05,
                             stroke_width=3, color=SC["IF"], max_tip_length_to_length_ratio=0.12)
        self.instr_wire = Arrow(self.imem.get_right() + DOWN * 0.35, ci + DOWN * 0.35,
                                buff=0.05, stroke_width=3, color=SC["IF"],
                                max_tip_length_to_length_ratio=0.12)
        self.pc_lbl = M("PC", size=15, color=SC["IF"]).next_to(self.pc_wire, UP, buff=0.06)
        self.instr_lbl = M("Instr", size=15, color=SC["IF"]).next_to(self.instr_wire, DOWN, buff=0.06)

        y = self.core.get_right()[1]
        self.bus_out = Line(self.core.get_right(), [bx, y, 0], color=SC["MEM"], stroke_width=4)
        self.bus = Line([bx, periph[0].get_left()[1], 0], [bx, periph[-1].get_left()[1], 0],
                        color=SC["MEM"], stroke_width=4)
        self.taps = VGroup(*[Arrow([bx, p.get_left()[1], 0], p.get_left(), buff=0.02, stroke_width=3,
                                   color=SC["MEM"], max_tip_length_to_length_ratio=0.25)
                             for p in periph])
        self.bus_lbl = M("ALUResult, WriteData ->\n<- ReadData", size=13, color=SC["MEM"]) \
            .next_to(self.bus_out, DOWN, buff=0.12)
        self.dec_wire = Arrow([self.dec.get_x(), y, 0], self.dec.get_bottom(), buff=0.02,
                              stroke_width=2.5, color=WIRE, max_tip_length_to_length_ratio=0.15)
        self.addr_lbl = M("address", size=13, color=WIRE).next_to(self.dec_wire, LEFT, buff=0.08)
        sel = "is_ram / is_uart / is_timer / is_io" if timer else "is_ram / is_uart / is_io"
        self.sel_lbl = M(sel, size=13, color=WIRE).next_to(self.dec, RIGHT, buff=0.15)
        self.sel_wire = Arrow(self.sel_lbl.get_bottom(), [self.sel_lbl.get_x(), self.dmem.get_top()[1], 0],
                              buff=0.05, stroke_width=2.5, color=WIRE, max_tip_length_to_length_ratio=0.3)

        ue = self.uart.get_right()
        self.tx_pin = Arrow(ue + UP * 0.2, ue + UP * 0.2 + RIGHT * 1.15, buff=0,
                            stroke_width=3, color=ACCENT, max_tip_length_to_length_ratio=0.3)
        self.rx_pin = Arrow(ue + DOWN * 0.2 + RIGHT * 1.15, ue + DOWN * 0.2, buff=0,
                            stroke_width=3, color=ACCENT, max_tip_length_to_length_ratio=0.3)
        self.tx_lbl = M("uart_tx", size=13, color=ACCENT).next_to(self.tx_pin, UP, buff=0.04)
        self.rx_lbl = M("uart_rx", size=13, color=ACCENT).next_to(self.rx_pin, DOWN, buff=0.04)

        # interrupt wires: from the bottom of each device, under the core, up into it
        self.irq_wires = VGroup()
        if irq:
            core_b = self.core.get_bottom()
            yb = -2.25
            srcs = [(self.uart, "irq_ext  (rx_valid)", 0.6)]
            if self.timer is not None:
                srcs.append((self.timer, "irq_timer", 1.2))
            for k, (dev, name, dx) in enumerate(srcs):
                p0 = dev.get_left() + DOWN * 0.25
                ylev = yb - 0.42 * k
                pts = [p0, [bx + 0.35 - 0.0, p0[1], 0]]
                pts = [p0, [2.4 - 0.25 * k, p0[1], 0], [2.4 - 0.25 * k, ylev, 0],
                       [core_b[0] + dx, ylev, 0], [core_b[0] + dx, core_b[1], 0]]
                line = VMobject(stroke_color=NEW, stroke_width=3).set_points_as_corners(pts)
                tip = Triangle(fill_color=NEW, fill_opacity=1, stroke_width=0).scale(0.08) \
                    .move_to(pts[-1] + DOWN * 0.07)
                lbl = M(name, size=13, color=NEW).next_to(Line(pts[2], pts[3]), DOWN, buff=0.03)
                self.irq_wires.add(VGroup(line, tip, lbl))

        self.chip = DashedVMobject(Rectangle(width=13.7, height=6.3 if irq else 5.9,
                                             stroke_color=DIM, stroke_width=2), num_dashes=100)
        self.chip.move_to([-0.05, 0.15 if irq else 0.3, 0])
        self.chip_lbl = M("soc.v", size=16, color=DIM).next_to(self.chip, UP, buff=0.05) \
            .align_to(self.chip, LEFT)

        self.instr_path = VGroup(self.pc_wire, self.instr_wire, self.pc_lbl, self.instr_lbl)
        self.data_path = VGroup(self.bus_out, self.bus, self.taps, self.bus_lbl)
        self.dec_path = VGroup(self.dec_wire, self.addr_lbl, self.sel_lbl, self.sel_wire)
        self.pins = VGroup(self.tx_pin, self.rx_pin, self.tx_lbl, self.rx_lbl)
        parts = [self.chip, self.chip_lbl, self.core, self.imem, self.dec, self.dmem,
                 self.uart, self.io, self.instr_path, self.data_path, self.dec_path, self.pins]
        if self.timer is not None:
            parts.append(self.timer)
        parts.append(self.irq_wires)
        self.all = VGroup(*parts)
        self.all.scale(scale, about_point=ORIGIN).shift(DOWN * 0.3 + shift)


# --------------------------------------------------------------------------
# a 32-bit register drawn as fields
# --------------------------------------------------------------------------
def reg_fields(name, fields, width=10.6, h=0.62, size=16, name_size=20, show_bits=True):
    """fields: list of (hi, lo, label, color). Bits not listed are drawn as grey '0' fields.
    Returns a VGroup with .cells[(hi, lo)] for each listed field."""
    full = []
    covered = set()
    for hi, lo, lbl, col in fields:
        covered.update(range(lo, hi + 1))
    # fill gaps
    bit = 31
    spans = sorted(fields, key=lambda f: -f[0])
    out = []
    i = 0
    while bit >= 0:
        f = next((f for f in spans if f[0] == bit), None)
        if f:
            out.append(f)
            bit = f[1] - 1
        else:
            lo = bit
            while lo - 1 >= 0 and (lo - 1) not in covered:
                lo -= 1
            out.append((bit, lo, "0", DIM))
            bit = lo - 1
    unit = width / 32
    g = VGroup()
    cells = {}
    x = -width / 2
    for hi, lo, lbl, col in out:
        w = (hi - lo + 1) * unit
        r = Rectangle(width=w, height=h, stroke_color="#2a3140", stroke_width=1.5,
                      fill_color=col if col != DIM else BOX, fill_opacity=0.85 if col != DIM else 1)
        r.move_to([x + w / 2, 0, 0])
        t = M(lbl, size=size, color=BG if col != DIM else DIM)
        if t.width > w - 0.06:
            t.scale_to_fit_width(max(w - 0.06, 0.05))
        t.move_to(r)
        cell = VGroup(r, t)
        if show_bits and (lbl != "0" or hi == 31):
            hb = M(str(hi), size=11, color=DIM).next_to(r.get_corner(UL), UP, buff=0.04).shift(RIGHT * 0.08)
            cell.add(hb)
            if lo != hi and lbl != "0":
                lb = M(str(lo), size=11, color=DIM).next_to(r.get_corner(UR), UP, buff=0.04).shift(LEFT * 0.08)
                cell.add(lb)
        g.add(cell)
        if lbl != "0":
            cells[(hi, lo)] = cell
        x += w
    title = M(name, size=name_size, color=CSR).next_to(g, LEFT, buff=0.25)
    if show_bits and out[-1][2] == "0":
        z = M("0", size=11, color=DIM).next_to(g[-1][0].get_corner(UR), UP, buff=0.04).shift(LEFT * 0.08)
        g[-1].add(z)
    grp = VGroup(title, g)
    grp.move_to(ORIGIN)
    grp.cells = cells
    grp.title = title
    grp.row = g
    return grp


# --------------------------------------------------------------------------
# the lesson base class
# --------------------------------------------------------------------------
class TLesson(MLesson):
    course_subtitle = "Traps and interrupts on your RISC-V CPU"
    link_anchor = "t-lesson"

    def setup(self):
        super().setup()
        self._badge = None

    def intro(self):
        num = T(f"Lesson {int(self.lesson_id)}", size=30, color=DIM)
        ttl = T(self.lesson_title, size=50, weight=BOLD)
        if ttl.width > 12.8:
            ttl.scale_to_fit_width(12.8)
        sub = T(self.course_subtitle, size=24, color=DIM)
        g = VGroup(num, ttl, sub).arrange(DOWN, buff=0.35)
        bars = VGroup(*[Rectangle(width=1.7, height=0.12, fill_color=c, fill_opacity=1, stroke_width=0)
                        for c in (HW, SW, EXC, IRQ, CSR)]).arrange(RIGHT, buff=0.1)
        bars.next_to(g, DOWN, buff=0.6)
        self.play(FadeIn(num), Write(ttl), run_time=1.2)
        self.play(FadeIn(sub), LaggedStart(*[GrowFromEdge(b_, LEFT) for b_ in bars], lag_ratio=0.2))
        self.wait(1.0)
        self.play(FadeOut(VGroup(g, bars)))

    def badge(self, kind):
        """Show which world this part is in (top-right). badge(None) removes it."""
        new = None
        if kind:
            col = BADGE_COL[kind]
            t = T(kind, size=16, color=col, weight=BOLD)
            r = SurroundingRectangle(t, color=col, buff=0.1, stroke_width=2, corner_radius=0.05)
            new = VGroup(r, t).to_corner(UR, buff=0.25)
        if self._badge is not None and new is not None:
            self.play(ReplacementTransform(self._badge, new), run_time=0.4)
        elif new is not None:
            self.play(FadeIn(new), run_time=0.4)
        elif self._badge is not None:
            self.play(FadeOut(self._badge), run_time=0.4)
        self._badge = new

    def clear_all(self, keep_title=False):
        super().clear_all(keep_title=keep_title)
        self._badge = None

    def code(self, src, lang="c", size=17, max_w=13.2, max_h=5.9, title_gap=0.3):
        return super().code(src, lang=lang, size=size, max_w=max_w, max_h=max_h, title_gap=title_gap)

    def title_card(self, title, sub=None, color=FG):
        """A full-screen title between parts."""
        self.clear_all()
        t = T(title, size=54, weight=BOLD, color=color)
        g = VGroup(t)
        if sub:
            g.add(T(sub, size=26, color=DIM))
        g.arrange(DOWN, buff=0.35)
        line = Line(LEFT * 3, RIGHT * 3, color=color, stroke_width=3).next_to(g, DOWN, buff=0.4)
        self.play(FadeIn(g, shift=UP * 0.2), Create(line), run_time=1.0)
        return VGroup(g, line)

    def question(self, text, size=26):
        """A 'think about it' card for the viewer (bottom of the screen)."""
        q = T(text, size=size, color=ACCENT)
        if q.width > 12.6:
            q.scale_to_fit_width(12.6)
        box = SurroundingRectangle(q, color=ACCENT, buff=0.22, stroke_width=2.5, corner_radius=0.1)
        lbl = T("Think", size=16, color=BG, weight=BOLD)
        tag = VGroup(RoundedRectangle(corner_radius=0.06, width=lbl.width + 0.25, height=0.32,
                                      fill_color=ACCENT, fill_opacity=1, stroke_width=0), lbl)
        lbl.move_to(tag[0])
        tag.next_to(box, UP, buff=0, aligned_edge=LEFT)
        return VGroup(box, q, tag).to_edge(DOWN, buff=0.4)
