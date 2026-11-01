"""Figures for README.md, drawn with Manim (same style as the animated course).

Render all of them into docs/img/ with:   docs/figures/render.sh
Each scene draws one still picture; nothing moves.
"""
from manim import *

config.background_color = "#11151c"
config.frame_width = 16
config.frame_height = 9

FONT = "Inter"
MONO = "DejaVu Sans Mono"
FG, DIM, WIRE, BOX = "#e8eaed", "#8a93a0", "#9aa4b2", "#1c2330"
ACCENT, GOOD, BAD, HZ = "#ffd54f", "#66bb6a", "#ef5350", "#ff8a65"
SC = {"IF": "#4fc3f7", "ID": "#81c784", "EX": "#ffb74d", "MEM": "#ba68c8", "WB": "#f06292"}
STAGES = ["IF", "ID", "EX", "MEM", "WB"]
ICOL = ["#ffd54f", "#4dd0e1", "#ff8a65", "#aed581", "#9575cd"]


def T(s, size=18, color=FG, weight=NORMAL, font=FONT):
    return Text(s, font=font, font_size=size, color=color, weight=weight)


def M(s, size=16, color=FG):
    return Text(s, font=MONO, font_size=size, color=color)


def block(label, w, h, color=WIRE, size=16, fill=BOX, label_color=FG):
    r = RoundedRectangle(corner_radius=0.07, width=w, height=h, stroke_color=color,
                         stroke_width=2.5, fill_color=fill, fill_opacity=1)
    t = T(label, size=size, color=label_color)
    if t.width > w * 0.9:
        t.scale_to_fit_width(w * 0.9)
    return VGroup(r, t.move_to(r))


def mux(h=0.9, w=0.28, color=WIRE):
    return Polygon([-w / 2, h / 2, 0], [w / 2, h / 2 - 0.13, 0], [w / 2, -h / 2 + 0.13, 0],
                   [-w / 2, -h / 2, 0], stroke_color=color, stroke_width=2.5,
                   fill_color=BOX, fill_opacity=1)


def alu(h=1.6, w=0.8, label="ALU", size=16, color=WIRE):
    hh, n = h / 2, 0.16
    p = Polygon([-w / 2, hh, 0], [w / 2, hh * 0.45, 0], [w / 2, -hh * 0.45, 0], [-w / 2, -hh, 0],
                [-w / 2, -n, 0], [-w / 2 + 0.14, 0, 0], [-w / 2, n, 0],
                stroke_color=color, stroke_width=2.5, fill_color=BOX, fill_opacity=1)
    return VGroup(p, T(label, size=size).move_to(p.get_center() + RIGHT * 0.05))


def wire(*pts, color=WIRE, width=2.3, arrow=True, dashed=False):
    pts = [np.array([p[0], p[1], 0.0]) for p in pts]
    v = VMobject(stroke_color=color, stroke_width=width).set_points_as_corners(pts)
    if dashed:
        v = DashedVMobject(v, num_dashes=max(4, int(sum(np.linalg.norm(pts[i + 1] - pts[i])
                                                    for i in range(len(pts) - 1)) * 7)))
        v.set_stroke(color, width)
    g = VGroup(v)
    if arrow:
        d = pts[-1] - pts[-2]
        d = d / np.linalg.norm(d)
        n = np.array([-d[1], d[0], 0])
        e = pts[-1]
        g.add(Polygon(e, e - d * 0.13 + n * 0.065, e - d * 0.13 - n * 0.065,
                      stroke_width=0, fill_color=color, fill_opacity=1))
    return g


def fit(g, w=15.4, h=8.5):
    """Scale g to fit inside w x h (both), centred."""
    g.scale(min(w / g.width, h / g.height)).move_to(ORIGIN)
    return g


def dot(x, y, color=WIRE):
    return Dot([x, y, 0], radius=0.04, color=color)


def lab(s, x, y, size=12, color=DIM, mono=True):
    t = M(s, size=size, color=color) if mono else T(s, size=size, color=color)
    return t.move_to([x, y, 0])


# =============================================================================
class PipelineDatapath(Scene):
    """The 5-stage datapath of code/datapath.v + riscv.v."""

    def construct(self):
        g = VGroup()
        regions = {"IF": (-7.95, -4.6), "ID": (-4.6, -1.4), "EX": (-1.4, 3.2),
                   "MEM": (3.2, 5.4), "WB": (5.4, 7.4)}
        for s, (a, b) in regions.items():
            g.add(Rectangle(width=b - a, height=8.3, stroke_width=0, fill_color=SC[s],
                            fill_opacity=0.08).move_to([(a + b) / 2, 0.1, 0]))
            g.add(T({"IF": "IF  fetch", "ID": "ID  decode", "EX": "EX  execute",
                     "MEM": "MEM  memory", "WB": "WB  write back"}[s],
                    size=17, color=SC[s], weight=BOLD).move_to([(a + b) / 2, -3.78, 0]))

        # ---------------- IF ----------------
        g.add(mux(1.25).move_to([-7.25, 0, 0]))
        g.add(lab("next PC", -7.25, -0.85, 11))
        g.add(block("PC", 0.5, 0.9, size=17).move_to([-6.65, 0, 0]))
        g.add(block("Instruction\nmemory", 1.15, 1.9, size=14).move_to([-5.55, 0, 0]))
        g.add(alu(0.75, 0.5, "+4", 13).move_to([-5.55, 2.0, 0]))
        g.add(wire((-7.11, 0), (-6.9, 0)), wire((-6.4, 0), (-6.125, 0)))
        g.add(wire((-6.27, 0), (-6.27, 2.75), (-4.72, 2.75), arrow=True))       # PC -> IF/ID
        g.add(wire((-6.27, 2.17), (-5.8, 2.17)), lab("4", -6.08, 1.83, 11))
        g.add(wire((-5.88, 1.83), (-5.8, 1.83)))
        g.add(wire((-5.3, 2.0), (-5.0, 2.0), (-5.0, 2.3), (-4.72, 2.3)))      # PC+4 -> IF/ID
        g.add(wire((-5.0, 2.3), (-5.0, 3.0), (-7.65, 3.0), (-7.65, 0.35), (-7.38, 0.35)))
        g.add(wire((-4.975, 0), (-4.72, 0)))                                   # Instr -> IF/ID
        g.add(dot(-6.27, 0), dot(-6.27, 2.17), dot(-5.0, 2.3))
        g.add(lab("PCF", -4.95, 2.88), lab("PCPlus4F", -5.05, 1.75, 10))

        # ---------------- ID ----------------
        g.add(block("Control unit", 1.55, 0.5, color=GOOD, size=14).move_to([-2.95, 1.75, 0]))
        g.add(block("Register\nfile", 1.45, 1.9, size=16).move_to([-2.95, 0.2, 0]))
        g.add(block("Extend", 1.25, 0.5, size=14).move_to([-2.95, -1.75, 0]))
        g.add(wire((-4.48, 0), (-4.1, 0), arrow=False), wire((-4.1, -2.3), (-4.1, 1.75), arrow=False))
        for y in (0.75, 0.4):
            g.add(wire((-4.1, y), (-3.675, y)))
        g.add(wire((-4.1, 1.75), (-3.725, 1.75)), wire((-4.1, -1.75), (-3.575, -1.75)))
        g.add(wire((-4.1, -2.3), (-1.52, -2.3)))                               # rd rs1 rs2
        g.add(lab("rd, rs1, rs2", -2.95, -2.15), lab("InstrD", -4.1, 2.0))
        g.add(wire((-4.48, 2.75), (-1.52, 2.75)), lab("PCD", -2.95, 2.9))
        g.add(wire((-4.48, 2.3), (-1.52, 2.3)), lab("PCPlus4D", -2.95, 2.45))
        g.add(wire((-2.225, 0.6), (-1.85, 0.6), (-1.85, 0.9), (-1.52, 0.9)))
        g.add(wire((-2.225, -0.2), (-1.85, -0.2), (-1.85, -0.3), (-1.52, -0.3)))
        g.add(wire((-2.325, -1.75), (-1.52, -1.75)))
        g.add(lab("RD1", -2.0, 0.45), lab("RD2", -2.0, -0.05), lab("ImmExt", -1.9, -1.6))
        g.add(wire((-2.175, 1.75), (-1.52, 1.75), color=GOOD, dashed=True))
        # write port from WB
        g.add(wire((-3.85, -3.25), (-3.85, -0.5), (-3.675, -0.5), color=SC["WB"]))
        g.add(wire((-3.85, -0.05), (-3.675, -0.05), color=SC["WB"]), dot(-3.85, -0.05, SC["WB"]))
        g.add(lab("WD3", -3.45, -0.5, 10), lab("A3", -3.5, -0.05, 10))

        # ---------------- EX ----------------
        g.add(mux(0.95).move_to([-0.55, 0.6, 0]), mux(0.95).move_to([-0.55, -0.6, 0]))
        g.add(lab("fwd A", -0.55, 1.2, 11, HZ), lab("fwd B", -0.55, -1.2, 11, HZ))
        g.add(mux(0.8).move_to([0.35, -0.8, 0]), lab("SrcB", 0.35, -1.32, 11))
        g.add(alu(1.9, 0.9, "ALU", 17).move_to([1.35, 0.0, 0]))
        g.add(alu(0.8, 0.5, "+", 15).move_to([1.3, 2.55, 0]))
        g.add(block("Branch\nunit", 0.85, 0.55, color=ACCENT, size=13).move_to([2.35, 1.1, 0]))
        g.add(wire((-1.28, 0.9), (-0.69, 0.9)), wire((-1.28, -0.3), (-0.69, -0.3)))
        g.add(lab("RD1E", -1.05, 1.05), lab("RD2E", -1.05, -0.15))
        g.add(wire((-0.41, 0.6), (0.9, 0.6)), lab("SrcAE", 0.3, 0.75))
        g.add(wire((-0.41, -0.6), (0.21, -0.6)))
        g.add(wire((-0.2, -0.6), (-0.2, -1.4), (3.08, -1.4)), dot(-0.2, -0.6))
        g.add(lab("WriteDataE", 1.6, -1.27))
        g.add(wire((-1.28, -1.75), (0.0, -1.75), (0.0, -1.0), (0.21, -1.0)), lab("ImmExtE", -0.7, -1.9))
        g.add(wire((0.49, -0.8), (0.7, -0.8), (0.7, -0.6), (0.9, -0.6)))
        g.add(wire((-1.28, 2.75), (1.05, 2.75)), lab("PCE", -0.1, 2.9))
        g.add(wire((0.75, 2.35), (1.05, 2.35)), lab("ImmExtE", 0.4, 2.47, 10))
        g.add(wire((-1.28, 2.3), (3.08, 2.3)), lab("PCPlus4E", 2.2, 2.45))
        g.add(wire((1.8, 0.0), (3.08, 0.0)), lab("ALUResultE", 2.45, -0.15))
        g.add(wire((1.8, 0.33), (2.1, 0.33), (2.1, 0.825)), lab("Zero", 2.35, 0.5, 10))
        g.add(wire((1.55, 2.55), (1.75, 2.55), (1.75, 3.25), (-7.75, 3.25), (-7.75, 0.0), (-7.38, 0.0),
                   color=SC["EX"]), lab("PCTargetE  (branch / jal target)", -2.5, 3.38, 11, SC["EX"]))
        g.add(wire((2.98, 0.0), (2.98, 3.5), (-7.85, 3.5), (-7.85, -0.35), (-7.38, -0.35),
                   color=SC["EX"], width=1.8), dot(2.98, 0.0),
              lab("ALUResultE & ~1  (jalr target)", -2.5, 3.63, 11, SC["EX"]))
        g.add(wire((-1.28, 1.75), (2.35, 1.75), (2.35, 1.375), color=GOOD, dashed=True))
        g.add(wire((2.35, 1.75), (3.08, 1.75), color=GOOD, dashed=True, arrow=False))
        g.add(lab("E  M  W", -0.8, 1.6, 11, GOOD), lab("BranchE, funct3E", 1.0, 1.6, 10, GOOD))

        # ---------------- MEM ----------------
        g.add(block("Data\nmemory", 1.1, 1.8, size=15).move_to([4.3, 0.2, 0]))
        g.add(block("FwdM", 0.85, 0.42, color=HZ, size=13).move_to([4.3, -1.85, 0]))
        g.add(wire((3.32, 0.0), (3.75, 0.0)))
        g.add(wire((3.32, -1.4), (3.5, -1.4), (3.5, -0.5), (3.75, -0.5)))
        g.add(wire((3.42, 0.0), (3.42, -0.95), (5.28, -0.95)), dot(3.42, 0.0))
        g.add(wire((4.3, -0.95), (4.3, -1.64)), dot(4.3, -0.95))
        g.add(wire((4.85, 0.15), (5.28, 0.15)))
        g.add(wire((3.32, 2.3), (5.28, 2.3)), wire((3.32, -2.3), (5.28, -2.3)))
        g.add(wire((3.32, 1.75), (5.28, 1.75), color=GOOD, dashed=True, arrow=False))
        g.add(lab("M  W", 3.55, 1.6, 11, GOOD), lab("RdM", 4.3, -2.15))
        g.add(wire((3.875, -1.85), (3.62, -1.85), (3.62, -2.75), (-0.95, -2.75), (-0.95, 0.3), (-0.69, 0.3),
                   color=HZ))
        g.add(wire((-0.95, -0.9), (-0.69, -0.9), color=HZ), dot(-0.95, -0.9, HZ))
        g.add(lab("FwdM (forward from MEM)", 1.3, -2.6, 11, HZ))

        # ---------------- WB ----------------
        g.add(mux(1.4, 0.3).move_to([6.5, 0.0, 0]), lab("result", 6.55, -0.95, 11))
        g.add(wire((5.52, 0.15), (6.35, 0.15)))
        g.add(wire((5.52, -0.95), (6.1, -0.95), (6.1, -0.45), (6.35, -0.45)))
        g.add(wire((5.52, 2.3), (6.2, 2.3), (6.2, 0.45), (6.35, 0.45)))
        g.add(lab("PC+4", 5.95, 2.45, 10), lab("ReadDataW", 5.95, 0.32, 10), lab("ALUResultW", 5.95, -1.1, 10))
        g.add(wire((6.65, 0.0), (7.1, 0.0), (7.1, -3.25), (-3.85, -3.25), color=SC["WB"], arrow=False))
        g.add(wire((-1.1, -3.25), (-1.1, 0.6), (-0.69, 0.6), color=SC["WB"]), dot(-1.1, -3.25, SC["WB"]))
        g.add(wire((-1.1, -0.6), (-0.69, -0.6), color=SC["WB"]), dot(-1.1, -0.6, SC["WB"]))
        g.add(lab("ResultW, RdW, RegWriteW  (write back, and forward from WB)", 2.0, -3.4, 11, SC["WB"]))
        g.add(wire((5.52, 1.75), (6.5, 1.75), (6.5, 0.7), color=GOOD, dashed=True))
        g.add(lab("W", 5.75, 1.6, 11, GOOD))

        # ---------------- pipeline registers ----------------
        for x, name, kind in [(-4.6, "IF/ID", "en + clear"), (-1.4, "ID/EX", "clear"),
                              (3.2, "EX/MEM", ""), (5.4, "MEM/WB", "")]:
            g.add(Rectangle(width=0.24, height=5.65, stroke_color=ACCENT, stroke_width=2.5,
                            fill_color="#3a3320", fill_opacity=1).move_to([x, 0.15, 0]))
            g.add(T(name, size=13, color=ACCENT, weight=BOLD).move_to([x, -2.93, 0]))
            if kind:
                g.add(T(kind, size=10, color=DIM).move_to([x, -3.09, 0]))

        # ---------------- hazard unit ----------------
        hz = block("Hazard unit", 3.0, 0.48, color=HZ, size=15).move_to([-2.4, 4.08, 0])
        g.add(hz, VGroup(
            T("in:  Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW, RegWriteM/W, ResultSrcE (load?), PCSrcE",
              size=11, color=DIM),
            T("out: StallF → PC   StallD, FlushD → IF/ID   FlushE → ID/EX   ForwardAE/BE → fwd muxes",
              size=11, color=HZ)).arrange(DOWN, aligned_edge=LEFT, buff=0.07)
              .next_to(hz, RIGHT, buff=0.3))
        g.add(wire((2.775, 1.1), (2.85, 1.1), (2.85, 3.84), color=ACCENT, dashed=True))
        g.add(T("PCSrcE", size=10, color=ACCENT).move_to([2.55, 3.05, 0]))

        fit(g, 15.6, 8.8)
        self.add(g)


# =============================================================================
class PipeChart(VGroup):
    def __init__(self, instrs, n, cw=0.72, ch=0.46, lw=2.9, size=14):
        super().__init__()
        self.cw, self.ch, self.lw = cw, ch, lw
        for c in range(1, n + 1):
            self.add(T(str(c), size=12, color=DIM).move_to(self.pos(0, c)))
            for r in range(1, len(instrs) + 1):
                self.add(Rectangle(width=cw, height=ch, stroke_color="#2a3140", stroke_width=1)
                         .move_to(self.pos(r, c)))
        for r, s in enumerate(instrs, 1):
            self.add(M(s, size=size, color=ICOL[(r - 1) % 5] if not s.startswith("(") else DIM)
                     .move_to(self.pos(r, 1) + LEFT * (cw / 2 + 0.12), aligned_edge=RIGHT))

    def pos(self, r, c):
        return np.array([(c - 0.5) * self.cw, -r * self.ch, 0])

    def cell(self, r, c, text, color, op=0.9, tc="#11151c"):
        box = Rectangle(width=self.cw - 0.05, height=self.ch - 0.07, stroke_width=0,
                        fill_color=color, fill_opacity=op).move_to(self.pos(r, c))
        t = T(text, size=12, color=tc, weight=BOLD)
        if t.width > self.cw - 0.1:
            t.scale_to_fit_width(self.cw - 0.1)
        return VGroup(box, t.move_to(box))

    def stages(self, r, c0, skip=()):
        return VGroup(*[self.cell(r, c0 + i, s, SC[s]) for i, s in enumerate(STAGES) if i not in skip])

    def arrow(self, a, b, color):
        p0 = self.pos(*a) + DOWN * self.ch * 0.3
        p1 = self.pos(*b) + UP * self.ch * 0.3
        return Arrow(p0, p1, buff=0, color=color, stroke_width=4, tip_length=0.14,
                     max_tip_length_to_length_ratio=0.3)


class Hazards(Scene):
    """Forwarding, load-use stall and branch flush as pipeline charts."""

    def construct(self):
        g = VGroup()
        # 1. forwarding
        c1 = PipeChart(["add x1, x2, x3", "sub x4, x1, x5", "or  x6, x1, x7"], 7)
        a = VGroup(c1, c1.stages(1, 1), c1.stages(2, 2), c1.stages(3, 3),
                   c1.arrow((1, 3), (2, 4), GOOD), c1.arrow((1, 4), (3, 5), GOOD))
        # 2. load-use
        c2 = PipeChart(["lw  x1, 0(x2)", "(bubble)", "add x3, x1, x4"], 7)
        b = VGroup(c2, c2.stages(1, 1),
                   *[c2.cell(2, c, "nop", "#3a4150", tc=DIM) for c in (4, 5, 6)],
                   c2.cell(3, 2, "IF", SC["IF"]), c2.cell(3, 3, "ID", SC["ID"]),
                   c2.cell(3, 4, "ID", SC["ID"], op=0.35, tc=FG), c2.cell(3, 5, "EX", SC["EX"]),
                   c2.cell(3, 6, "MEM", SC["MEM"]), c2.cell(3, 7, "WB", SC["WB"]),
                   c2.arrow((1, 4), (3, 5), GOOD))
        # 3. taken branch
        c3 = PipeChart(["beq x1, x1, L", "add (wrong path)", "sub (wrong path)", "L: or ..."], 7)
        cc = VGroup(c3, c3.stages(1, 1), c3.cell(2, 2, "IF", SC["IF"]), c3.cell(2, 3, "ID", SC["ID"]),
                    c3.cell(3, 3, "IF", SC["IF"]),
                    *[c3.cell(2, c, "flush", "#3a4150", tc=DIM) for c in (4, 5, 6)],
                    *[c3.cell(3, c, "flush", "#3a4150", tc=DIM) for c in (4, 5)],
                    c3.stages(4, 4)[:4])
        texts = [
            ("Forwarding: no waiting",
             "The ALU result is already in EX/MEM (or MEM/WB)\nwhen the next instruction needs it, so the\nhazard unit routes it straight back to the ALU."),
            ("Load-use: one bubble",
             "Load data only exists at the end of MEM. The add\nwaits one cycle in ID (StallF, StallD), a bubble\nenters EX (FlushE), then the value is forwarded."),
            ("Taken branch: two flushed",
             "The branch is decided in EX. The two instructions\nfetched behind it are cleared (FlushD, FlushE)\nand fetch restarts at the target."),
        ]
        rows = VGroup()
        for chart, (head, body) in zip([a, b, cc], texts):
            tx = VGroup(T(head, size=22, color=ACCENT, weight=BOLD), T(body, size=15, color=FG))
            tx.arrange(DOWN, aligned_edge=LEFT, buff=0.18)
            rows.add(VGroup(chart, tx).arrange(RIGHT, buff=1.0, aligned_edge=UP))
        rows.arrange(DOWN, buff=0.55, aligned_edge=LEFT)
        g.add(rows)
        fit(g)
        self.add(g)


# =============================================================================
class SocModules(Scene):
    """soc_top: core, memories, ports, and where the planned SoC parts go."""

    def construct(self):
        g = VGroup()
        soc = RoundedRectangle(corner_radius=0.15, width=13.0, height=7.4, stroke_color=DIM,
                               stroke_width=2).move_to([-1.0, -0.1, 0])
        g.add(soc, T("soc_top  (bench/rtl/soc_top.v)", size=16, color=DIM).next_to(soc, UP, buff=0.08)
              .align_to(soc, LEFT))
        core = RoundedRectangle(corner_radius=0.12, width=5.6, height=6.2, stroke_color=ACCENT,
                                stroke_width=3, fill_color="#171d27", fill_opacity=1).move_to([-1.6, -0.15, 0])
        g.add(core, T("riscv  (code/riscv.v)  5-stage core", size=17, color=ACCENT, weight=BOLD)
              .next_to(core.get_top(), DOWN, buff=0.2))
        ctrl = block("controller (c)\nmaindec + aludec\ndecode in ID", 2.45, 1.2, color=GOOD, size=14)
        bu = block("branchunit (bu)\nPCSrc in EX", 2.45, 0.9, color=ACCENT, size=14)
        hz = block("hazard (hu)\nforward / stall / flush", 2.45, 0.9, color=HZ, size=14)
        dp = block("datapath (dp)\nPC, IF/ID, register file,\nextend, ID/EX, forwarding,\n"
                   "ALU, EX/MEM, MEM/WB,\nresult mux", 2.6, 3.6, color=WIRE, size=14)
        left = VGroup(ctrl, bu, hz).arrange(DOWN, buff=0.3)
        VGroup(left, dp).arrange(RIGHT, buff=0.3).move_to(core).shift(DOWN * 0.25)
        g.add(left, dp)
        g.add(T("the ID/EX, EX/MEM and MEM/WB control registers live in riscv.v", size=12, color=DIM)
              .next_to(core.get_bottom(), UP, buff=0.12))
        imem = block("imem\n512 x 32\nasynchronous read", 1.9, 1.5, color=SC["IF"], size=14).move_to([-6.25, 1.4, 0])
        dmem = block("dmem\n64 x 32\nbyte / half / word", 1.9, 1.7, color=SC["MEM"], size=14).move_to([4.15, -0.3, 0])
        g.add(imem, dmem)
        cl, cr = core.get_left()[0], core.get_right()[0]
        il, dl = imem.get_right()[0], dmem.get_left()[0]
        g.add(wire((cl, 1.75), (il, 1.75)), M("PC", 12, DIM).move_to([(cl + il) / 2, 1.9, 0]))
        g.add(wire((il, 1.05), (cl, 1.05)), M("Instr", 12, DIM).move_to([(cl + il) / 2, 1.2, 0]))
        names = ["ALUResult (address)", "WriteData", "MemWrite", "MemFunct3"]
        for y, n in zip([0.45, 0.1, -0.25, -0.6], names):
            g.add(wire((cr, y), (dl, y), width=2), M(n, 11, DIM).move_to([(cr + dl) / 2, y + 0.13, 0]))
        g.add(wire((dl, -1.1), (cr, -1.1), width=2), M("ReadData", 11, DIM).move_to([(cr + dl) / 2, -0.97, 0]))
        plan = RoundedRectangle(corner_radius=0.12, width=3.1, height=5.8, stroke_color=BAD,
                                stroke_width=2).move_to([7.4, -0.2, 0])
        plan = DashedVMobject(plan, num_dashes=60).set_stroke(BAD, 2)
        g.add(plan, T("planned (roadmap)", size=16, color=BAD, weight=BOLD).move_to([7.4, 2.35, 0]))
        items = VGroup(*[block(s, 2.55, 0.62, color=BAD, size=13, fill="#2a1d1f") for s in
                         ["bus / address decoder", "UART  (MMIO)", "timer + interrupts", "boot ROM + RAM",
                          "branch predictor"]]).arrange(DOWN, buff=0.22).move_to([7.4, -0.45, 0])
        g.add(items)
        fit(g)
        self.add(g)


# =============================================================================
class TestFlow(Scene):
    """How make test and make bench work."""

    def construct(self):
        g = VGroup()
        prog = block("test program\n.test/programs/*.S", 2.6, 1.0, size=15)
        hexf = block("program .hex", 2.0, 0.7, size=15)
        ref = block("single-cycle CPU\nref/single_cycle (frozen)", 3.1, 1.0, color=GOOD, size=15)
        dut = block("your pipelined CPU\ncode/", 3.1, 1.0, color=ACCENT, size=15)
        cmp_ = block("compare all 31 registers\nand all of data memory", 3.3, 1.0, size=15)
        res = block("PASS / FAIL\n+ cycles, CPI", 2.2, 1.0, color=GOOD, size=15)
        prog.move_to([-6.2, 2.0, 0]); hexf.move_to([-3.4, 2.0, 0])
        ref.move_to([0.2, 2.9, 0]); dut.move_to([0.2, 1.1, 0])
        cmp_.move_to([3.85, 2.0, 0]); res.move_to([7.0, 2.0, 0])
        g.add(prog, hexf, ref, dut, cmp_, res)
        g.add(wire((prog.get_right()[0], 2.0), (hexf.get_left()[0], 2.0)))
        hx = hexf.get_right()[0]
        g.add(wire((hx, 2.0), (hx + 0.35, 2.0), (hx + 0.35, 2.9), (ref.get_left()[0], 2.9)))
        g.add(wire((hx + 0.35, 2.0), (hx + 0.35, 1.1), (dut.get_left()[0], 1.1)))
        cl = cmp_.get_left()[0]
        g.add(wire((ref.get_right()[0], 2.9), (cl - 0.3, 2.9), (cl - 0.3, 2.2), (cl, 2.2)))
        g.add(wire((dut.get_right()[0], 1.1), (cl - 0.3, 1.1), (cl - 0.3, 1.8), (cl, 1.8)))
        g.add(wire((cmp_.get_right()[0], 2.0), (res.get_left()[0], 2.0)))
        g.add(T("make test  =  .test/compare.sh", size=22, color=ACCENT, weight=BOLD).move_to([-4.6, 3.75, 0]))
        g.add(T("riscv64-unknown-elf-as", size=12, color=DIM).next_to(hexf, DOWN, buff=0.1).shift(LEFT * 0.25))
        g.add(T("halt address from the reference; the pipeline runs until it stays in its final  j .  loop",
                size=12, color=DIM).move_to([0.9, 0.3, 0]))
        # bench lane
        y = -2.0
        sim = block("simulation\ninstructions + mix (reference)\ncycles (pipeline)", 3.3, 1.2, color=SC["IF"], size=14)
        syn = block("synthesis\nVivado  Quartus  Yosys", 3.3, 1.0, color=SC["MEM"], size=14)
        rep = block("report.py\nexecution time = IC x CPI x Tclk", 3.6, 1.0, size=14)
        out = block("README results\n+ single-cycle comparison", 3.2, 1.0, color=GOOD, size=14)
        sim.move_to([-5.4, y + 0.75, 0]); syn.move_to([-5.4, y - 0.95, 0])
        rep.move_to([-0.6, y, 0]); out.move_to([4.4, y, 0])
        g.add(sim, syn, rep, out)
        rl = rep.get_left()[0]
        g.add(wire((sim.get_right()[0], y + 0.75), (rl - 0.35, y + 0.75), (rl - 0.35, y + 0.2), (rl, y + 0.2)))
        g.add(wire((syn.get_right()[0], y - 0.95), (rl - 0.35, y - 0.95), (rl - 0.35, y - 0.2), (rl, y - 0.2)))
        g.add(lab("Fmax, critical path, area, power", -1.55, y - 1.15, 12, mono=False))
        g.add(wire((rep.get_right()[0], y), (out.get_left()[0], y)))
        g.add(T("make bench", size=22, color=ACCENT, weight=BOLD).move_to([-5.9, -0.25, 0]))
        fit(g)
        self.add(g)


# =============================================================================
class Roadmap(Scene):
    def construct(self):
        steps = [
            ("done", "5-stage pipeline", "forwarding, stalls, flushes.\nCPI 1.54, checked against\nthe single-cycle CPU", GOOD),
            ("1", "C on the CPU", "memory map, linker script,\ncrt0, bigger memories,\nconsole + exit through MMIO", SC["IF"]),
            ("2", "SoC", "bus and address decoder,\nUART, timer, GPIO,\nrunning on the FPGA board", SC["EX"]),
            ("3", "Interrupts", "CSRs (Zicsr), mtvec, mepc,\nmcause, mret, precise traps\nin the pipeline", SC["MEM"]),
            ("4", "Boot", "boot ROM at the reset vector\nloads a program over UART\ninto RAM and jumps to it", SC["WB"]),
            ("5", "Branch prediction", "BTB, 2-bit counters and a\nreturn stack, measured with\nmake bench", ACCENT),
        ]
        cards = VGroup()
        for tag, head, body, col in steps:
            circle = Circle(radius=0.45, stroke_color=col, stroke_width=4, fill_color=BOX, fill_opacity=1)
            num = T("✓" if tag == "done" else tag, size=30, color=col, weight=BOLD).move_to(circle)
            h = T(head, size=28, color=col, weight=BOLD)
            b = T(body, size=19, color=FG)
            text = VGroup(h, b).arrange(DOWN, aligned_edge=LEFT, buff=0.15)
            card = VGroup(VGroup(circle, num), text).arrange(RIGHT, buff=0.3, aligned_edge=UP)
            frame = RoundedRectangle(corner_radius=0.15, width=card.width + 0.5, height=card.height + 0.45,
                                     stroke_color=col, stroke_width=2, fill_color="#161c25",
                                     fill_opacity=1).move_to(card)
            cards.add(VGroup(frame, card))
        w = max(c.width for c in cards)
        hgt = max(c.height for c in cards)
        for c in cards:
            c[0].stretch_to_fit_width(w).stretch_to_fit_height(hgt)
            c[1].align_to(c[0], LEFT).shift(RIGHT * 0.25)
        grid = VGroup(*cards).arrange_in_grid(rows=2, cols=3, buff=(0.45, 0.45))
        g = VGroup(grid)
        fit(g, 15.4, 8.4)
        self.add(g)
