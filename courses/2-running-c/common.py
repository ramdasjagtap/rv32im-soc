"""Shared building blocks for the pipelining lessons.

Every lesson is a Manim scene that derives from `Lesson`.  A lesson talks to
the student through `self.say(text, *animations)`:

  * the animations are played,
  * the scene then waits long enough for the sentence to be read aloud
    (about 2.4 words per second),
  * the sentence is stored as a subtitle (Manim writes a .srt file next to
    the video), and
  * at the end of the render the whole narration is written, with
    timestamps, to scripts/<lesson>.md.

So the video, the subtitles and the reading script can never drift apart.
"""

import os
import re

from manim import *

# --------------------------------------------------------------------------
# look and feel
# --------------------------------------------------------------------------
FONT = "Inter"
MONO = "DejaVu Sans Mono"

BG = "#11151c"
FG = "#e8eaed"
DIM = "#6b7380"
WIRE = "#9aa4b2"
BOX = "#1c2330"
ACCENT = "#ffd54f"   # yellow: "look here"
GOOD = "#66bb6a"
BAD = "#ef5350"

# one colour per pipeline stage, used everywhere
STAGES = ["IF", "ID", "EX", "MEM", "WB"]
STAGE_NAME = {
    "IF": "Fetch",
    "ID": "Decode",
    "EX": "Execute",
    "MEM": "Memory",
    "WB": "Write back",
}
SC = {
    "IF": "#4fc3f7",
    "ID": "#81c784",
    "EX": "#ffb74d",
    "MEM": "#ba68c8",
    "WB": "#f06292",
}
# colours for "instruction 1, 2, 3 ..." tokens
ICOL = ["#ffd54f", "#4dd0e1", "#ff8a65", "#aed581", "#9575cd", "#f48fb1", "#90caf9"]

config.background_color = BG

HERE = os.path.dirname(os.path.abspath(__file__))
COURSE_URL = "https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99"  # online course page
WORDS_PER_SEC = 2.4


def T(text, size=28, color=FG, weight=NORMAL, font=FONT, **kw):
    """Plain text in the course font."""
    return Text(text, font=font, font_size=size, color=color, weight=weight, **kw)


def M(text, size=24, color=FG, **kw):
    """Monospace text (code, register names)."""
    return Text(text, font=MONO, font_size=size, color=color, **kw)


def bullet_list(items, size=26, color=FG, buff=0.28, bullet="•"):
    rows = VGroup(*[T(f"{bullet}  {s}", size=size, color=color) for s in items])
    rows.arrange(DOWN, aligned_edge=LEFT, buff=buff)
    return rows


def fmt_time(t):
    t = int(round(t))
    return f"{t // 60:02d}:{t % 60:02d}"


# --------------------------------------------------------------------------
# narration-driven scene
# --------------------------------------------------------------------------
class Lesson(Scene):
    lesson_id = "00"
    lesson_title = "Untitled"
    course_subtitle = "From a single-cycle CPU to a pipelined CPU"
    link_anchor = "lesson"          # the page link is COURSE_URL#<link_anchor>-<n>
    video_name = None  # filled automatically from the file name

    def setup(self):
        self._lines = []        # (start, end, chapter, text)
        self._chapter = None
        self._chapters = []     # (start, title)
        self._title_mob = None

    # ---- narration --------------------------------------------------------
    def say(self, text, *anims, run_time=None, extra=0.0, lag=None):
        """Play `anims` while `text` is being read, then wait until it is read."""
        text = " ".join(text.split())
        need = len(text.split()) / WORDS_PER_SEC + 0.7 + extra
        start = self.time
        if anims:
            kw = {}
            if run_time is not None:
                kw["run_time"] = run_time
            if lag is not None:
                kw["lag_ratio"] = lag
            self.play(*anims, **kw)
        spent = self.time - start
        if spent < need:
            self.wait(need - spent)
        end = self.time
        self._lines.append((start, end, self._chapter, text))
        self._subtitle(text, start, end)

    def _subtitle(self, text, start, end):
        # split long narration into subtitle-sized chunks (~18 words)
        sentences = re.split(r"(?<=[.!?])\s+", text)
        chunks, cur = [], ""
        for s in sentences:
            if cur and len((cur + " " + s).split()) > 18:
                chunks.append(cur)
                cur = s
            else:
                cur = (cur + " " + s).strip()
        if cur:
            chunks.append(cur)
        total = sum(len(c.split()) for c in chunks)
        t = start
        for c in chunks:
            d = (end - start) * len(c.split()) / total
            self.add_subcaption(c, duration=d, offset=t - self.time)
            t += d

    def note(self, markdown):
        """Put extra material (e.g. code) into the reading script at this point."""
        self._lines.append((self.time, self.time, self._chapter, "\x00" + markdown))

    def pause(self, t=1.0):
        self.wait(t)

    # ---- titles ------------------------------------------------------------
    def chapter(self, title, card=False):
        """Start a new chapter: it becomes a heading in the reading script."""
        self._chapter = title
        self._chapters.append((self.time, title))
        new = T(title, size=30, weight=BOLD).to_edge(UP, buff=0.3)
        if card:
            self.clear_all()
            big = T(title, size=48, weight=BOLD)
            self.play(FadeIn(big, shift=UP * 0.3), run_time=0.8)
            self.wait(1.0)
            self.play(big.animate.become(new), run_time=0.8)
            self._title_mob = big
        elif self._title_mob is None:
            self.play(FadeIn(new), run_time=0.5)
            self._title_mob = new
        else:
            self.play(Transform(self._title_mob, new), run_time=0.6)

    def clear_all(self, keep_title=False):
        mobs = [m for m in self.mobjects if not (keep_title and m is self._title_mob)]
        if mobs:
            self.play(*[FadeOut(m) for m in mobs], run_time=0.6)
        if not keep_title:
            self._title_mob = None

    def intro(self):
        num = T(f"Lesson {int(self.lesson_id)}", size=30, color=DIM)
        ttl = T(self.lesson_title, size=50, weight=BOLD)
        sub = T(self.course_subtitle, size=24, color=DIM)
        g = VGroup(num, ttl, sub).arrange(DOWN, buff=0.35)
        bars = VGroup(*[Rectangle(width=1.4, height=0.12, fill_color=SC[s], fill_opacity=1,
                                  stroke_width=0) for s in STAGES]).arrange(RIGHT, buff=0.1)
        bars.next_to(g, DOWN, buff=0.6)
        self.play(FadeIn(num), Write(ttl), run_time=1.2)
        self.play(FadeIn(sub), LaggedStart(*[GrowFromEdge(b, LEFT) for b in bars], lag_ratio=0.2))
        self.wait(1.0)
        self.play(FadeOut(VGroup(g, bars)))

    def outro(self, recap, next_title=None):
        self.chapter("Recap")
        rows = bullet_list(recap, size=26).next_to(self._title_mob, DOWN, buff=0.6)
        if rows.width > 12.5:
            rows.scale_to_fit_width(12.5)
        rows.to_edge(LEFT, buff=0.9)
        for r, line in zip(rows, recap):
            self.say(line, FadeIn(r, shift=RIGHT * 0.2))
        if next_title:
            nxt = T(f"Next: {next_title}", size=28, color=ACCENT).to_edge(DOWN, buff=0.6)
            self.say(f"In the next lesson: {next_title}.", FadeIn(nxt))
        self.wait(1.5)

    # ---- write the reading script -------------------------------------------
    def tear_down(self):
        name = self.video_name or type(self).__name__
        os.makedirs(os.path.join(HERE, "scripts"), exist_ok=True)
        path = os.path.join(HERE, "scripts", f"{name}.md")
        out = [f"# Lesson {int(self.lesson_id)}: {self.lesson_title}", ""]
        out.append(f"Video: [watch online]({COURSE_URL}#{self.link_anchor}-{int(self.lesson_id)}) "
                   f"(length {fmt_time(self.time)}), or `videos/{name}.mp4` after `./render.sh`. "
                   f"Subtitles: `videos/{name}.srt`.")
        out.append("")
        out.append("Read each paragraph while the video shows the matching picture. "
                   "The time in brackets is where it starts in the video, so you can "
                   "pause, rewind or jump straight to a part.")
        out.append("")
        out.append("## Contents")
        out.append("")
        for t, c in self._chapters:
            out.append(f"* `{fmt_time(t)}` {c}")
        out.append("")
        last = object()
        for start, end, chap, text in self._lines:
            if chap != last:
                out.append(f"## {chap or 'Introduction'}")
                out.append("")
                last = chap
            if text.startswith("\x00"):
                out.append(text[1:])
            else:
                out.append(f"**[{fmt_time(start)}]** {text}")
            out.append("")
        with open(path, "w") as f:
            f.write("\n".join(out))


# --------------------------------------------------------------------------
# hardware symbols
# --------------------------------------------------------------------------
def block(label, w, h, color=WIRE, size=18, fill=BOX):
    r = RoundedRectangle(corner_radius=0.08, width=w, height=h, stroke_color=color,
                         stroke_width=2.5, fill_color=fill, fill_opacity=1)
    t = T(label, size=size, color=FG)
    if t.width > w * 0.9:
        t.scale_to_fit_width(w * 0.9)
    t.move_to(r)
    g = VGroup(r, t)
    g.rect, g.label = r, t
    return g


def mux_shape(h=0.9, w=0.3, color=WIRE):
    # trapezoid: tall on the left (inputs), short on the right (output)
    p = Polygon([-w / 2, h / 2, 0], [w / 2, h / 2 - 0.15, 0], [w / 2, -h / 2 + 0.15, 0],
                [-w / 2, -h / 2, 0], stroke_color=color, stroke_width=2.5,
                fill_color=BOX, fill_opacity=1)
    p.rect = p
    return p


def alu_shape(h=1.6, w=0.8, label="ALU", color=WIRE, size=18):
    hh, n = h / 2, 0.18
    pts = [[-w / 2, hh, 0], [w / 2, hh * 0.45, 0], [w / 2, -hh * 0.45, 0], [-w / 2, -hh, 0],
           [-w / 2, -n, 0], [-w / 2 + 0.15, 0, 0], [-w / 2, n, 0]]
    p = Polygon(*pts, stroke_color=color, stroke_width=2.5, fill_color=BOX, fill_opacity=1)
    t = T(label, size=size)
    if t.width > w * 0.7:
        t.scale_to_fit_width(w * 0.7)
    t.move_to(p.get_center() + RIGHT * 0.06)
    g = VGroup(p, t)
    g.rect, g.label = p, t
    return g


def wire(*pts, color=WIRE, width=2.5, arrow=True):
    pts = [np.array([p[0], p[1], 0.0]) for p in pts]
    w = VMobject(stroke_color=color, stroke_width=width)
    w.set_points_as_corners(pts)
    if arrow:
        d = pts[-1] - pts[-2]
        d = d / np.linalg.norm(d)
        n = np.array([-d[1], d[0], 0.0])
        e = pts[-1]
        tip = Polygon(e, e - d * 0.14 + n * 0.07, e - d * 0.14 - n * 0.07,
                      stroke_width=0, fill_color=color, fill_opacity=1)
        g = VGroup(w, tip)
        g.path = w
        return g
    w.path = w
    return w


def dot(p, color=WIRE):
    return Dot([p[0], p[1], 0], radius=0.045, color=color)


# --------------------------------------------------------------------------
# the datapath (drawn to match code/datapath.v, simplified)
# --------------------------------------------------------------------------
REG_X = {"IF/ID": -3.9, "ID/EX": -0.75, "EX/MEM": 2.35, "MEM/WB": 4.75}
REGION = {"IF": (-7.15, -3.9), "ID": (-3.9, -0.75), "EX": (-0.75, 2.35),
          "MEM": (2.35, 4.75), "WB": (4.75, 6.5)}


DP_SCALE = 0.93
DP_SHIFT = np.array([0.1, -0.3, 0.0])


class Datapath:
    """The single-cycle datapath.  Pipeline registers sit in the gaps that are
    already left between the stages, so 'cutting' it needs no re-layout."""

    def __init__(self):
        p = {}
        # ---- IF ----
        p["pcmux"] = mux_shape(0.9, 0.28).move_to([-6.6, 0.4, 0])
        p["pc"] = block("PC", 0.5, 0.8, size=20).move_to([-5.95, 0.4, 0])
        p["imem"] = block("Instruction\nMemory", 1.05, 1.7, size=15).move_to([-4.85, 0.4, 0])
        p["add4"] = alu_shape(0.75, 0.5, "+4", size=14).move_to([-4.85, 2.15, 0])
        # ---- ID ----
        p["ctrl"] = block("Control Unit", 1.4, 0.55, color=GOOD, size=15).move_to([-2.3, 1.85, 0])
        p["rf"] = block("Register\nFile", 1.4, 2.0, size=18).move_to([-2.3, 0.2, 0])
        p["ext"] = block("Extend", 1.2, 0.55, size=16).move_to([-2.3, -1.6, 0])
        # ---- EX ----
        p["srcb"] = mux_shape(0.9, 0.28).move_to([0.0, -0.5, 0])
        p["alu"] = alu_shape(1.6, 0.8, "ALU").move_to([1.0, 0.2, 0])
        p["addt"] = alu_shape(0.8, 0.5, "+", size=18).move_to([1.0, 2.5, 0])
        # ---- MEM ----
        p["dmem"] = block("Data\nMemory", 1.3, 1.8, size=17).move_to([3.55, 0.0, 0])
        # ---- WB ----
        p["resmux"] = mux_shape(0.9, 0.28).move_to([5.55, 0.0, 0])
        self.parts = p

        w = {}
        w["pc_out"] = wire((-5.7, 0.4), (-5.375, 0.4))                           # PC -> imem
        w["pc_up"] = wire((-5.5, 0.4), (-5.5, 2.7), (0.75, 2.7), arrow=True)       # PC -> target adder
        w["pc_add4"] = wire((-5.5, 2.32), (-5.075, 2.32))
        w["four"] = wire((-5.35, 1.98), (-5.075, 1.98))
        w["add4_out"] = wire((-4.625, 2.15), (-4.45, 2.15), (-4.45, 3.0), (-6.95, 3.0),
                             (-6.95, 0.65), (-6.74, 0.65))
        w["mux_pc"] = wire((-6.46, 0.4), (-6.2, 0.4))
        w["instr"] = wire((-4.325, 0.4), (-3.4, 0.4), arrow=False)                # instr bus
        w["ibus"] = wire((-3.4, -1.6), (-3.4, 1.85), arrow=False)
        w["a1"] = wire((-3.4, 0.9), (-3.0, 0.9))
        w["a2"] = wire((-3.4, 0.55), (-3.0, 0.55))
        w["a3"] = wire((-3.4, 0.2), (-3.0, 0.2))
        w["i_ctrl"] = wire((-3.4, 1.85), (-3.0, 1.85))
        w["i_ext"] = wire((-3.4, -1.6), (-2.9, -1.6))
        w["rd1"] = wire((-1.6, 0.8), (0.3, 0.8), (0.3, 0.65), (0.6, 0.65))
        w["rd2"] = wire((-1.6, -0.3), (-0.14, -0.3))
        w["wd"] = wire((-0.4, -0.3), (-0.4, -1.2), (2.7, -1.2), (2.7, -0.5), (2.9, -0.5))
        w["imm"] = wire((-1.7, -1.6), (-0.3, -1.6), (-0.3, -0.7), (-0.14, -0.7))
        w["imm_up"] = wire((-0.3, -0.7), (-0.3, 2.3), (0.75, 2.3))
        w["srcb_alu"] = wire((0.14, -0.5), (0.6, -0.5))
        w["alu_out"] = wire((1.4, 0.2), (2.9, 0.2))
        w["alu_byp"] = wire((1.9, 0.2), (1.9, -1.55), (5.1, -1.55), (5.1, -0.2), (5.41, -0.2))
        w["rdata"] = wire((4.2, 0.2), (5.41, 0.2))
        w["result"] = wire((5.69, 0.0), (6.2, 0.0), (6.2, -2.9), (-3.2, -2.9), (-3.2, -0.4),
                           (-3.0, -0.4))
        w["target"] = wire((1.25, 2.5), (1.6, 2.5), (1.6, 3.3), (-7.05, 3.3), (-7.05, 0.15),
                           (-6.74, 0.15))
        w["ctrl_bus"] = DashedVMobject(
            Line([-1.6, 1.85, 0], [5.55, 1.85, 0]), num_dashes=40).set_stroke(GOOD, 2)
        w["ctrl_bus"].path = Line([-1.6, 1.85, 0], [5.55, 1.85, 0])
        self.wires = w
        self.dots = VGroup(*[dot(q) for q in [(-5.5, 0.4), (-5.5, 2.32), (-3.4, 0.4),
                                              (-0.4, -0.3), (-0.3, -0.7), (1.9, 0.2)]])

        self.ctrl_label = T("control signals", size=14, color=GOOD).move_to([0.95, 1.6, 0])
        self.four_label = T("4", size=14).move_to([-5.45, 1.98, 0])

        self.regs = {}
        for name, x in REG_X.items():
            r = Rectangle(width=0.24, height=5.5, stroke_color=ACCENT, stroke_width=2.5,
                          fill_color="#3a3320", fill_opacity=1).move_to([x, 0.15, 0])
            lbl = T(name, size=16, color=ACCENT).next_to(r, UP, buff=0.12)
            tri = Polygon([x - 0.12, -2.6, 0], [x, -2.45, 0], [x + 0.12, -2.6, 0],
                          stroke_color=ACCENT, stroke_width=2)   # clock symbol
            g = VGroup(r, tri, lbl)
            g.rect, g.label = r, lbl
            self.regs[name] = g

        self.regions = {}
        for s, (x0, x1) in REGION.items():
            r = Rectangle(width=x1 - x0, height=6.9, stroke_width=0, fill_color=SC[s],
                          fill_opacity=0.10).move_to([(x0 + x1) / 2, 0.2, 0])
            lbl = T(s, size=22, color=SC[s], weight=BOLD).move_to([(x0 + x1) / 2, -3.3, 0])
            self.regions[s] = VGroup(r, lbl)

        self.base = VGroup(*self.wires.values(), self.dots, self.ctrl_label, self.four_label,
                           *self.parts.values())
        self.everything = VGroup(*self.regions.values(), self.base, *self.regs.values())
        # fit to the frame, below the title
        self.everything.scale(DP_SCALE, about_point=ORIGIN).shift(DP_SHIFT)

    def pt(self, x, y):
        """Design coordinates -> screen coordinates."""
        return np.array([x, y, 0.0]) * DP_SCALE + DP_SHIFT

    def route(self, *pts):
        """An invisible path through design coordinates (for moving tokens)."""
        v = VMobject()
        v.set_points_as_corners([self.pt(*p) for p in pts])
        return v

    def wire_list(self, *names):
        return VGroup(*[self.wires[n] for n in names])

    def path(self, name):
        return self.wires[name].path


# --------------------------------------------------------------------------
# pipeline chart: rows = instructions, columns = clock cycles
# --------------------------------------------------------------------------
class PipeChart(VGroup):
    def __init__(self, instrs, ncycles, cell_w=0.85, cell_h=0.52, label_w=3.2, size=17,
                 label_size=18, header="Cycle"):
        super().__init__()
        self.cw, self.ch, self.size = cell_w, cell_h, size
        self.n, self.rows = ncycles, len(instrs)
        self.origin = np.array([-(label_w + ncycles * cell_w) / 2 + label_w, 0, 0])
        heads = VGroup()
        for c in range(1, ncycles + 1):
            heads.add(T(str(c), size=size, color=DIM).move_to(self.pos(0, c)))
        cap = T(header, size=size, color=DIM).next_to(heads[0], LEFT, buff=0.3)
        cap.align_to(self.pos(1, 1) + LEFT * (label_w - 0.15), LEFT)
        grid = VGroup()
        for r in range(1, self.rows + 1):
            for c in range(1, ncycles + 1):
                grid.add(Rectangle(width=cell_w, height=cell_h, stroke_color="#2a3140",
                                   stroke_width=1).move_to(self.pos(r, c)))
        labels = VGroup()
        for r, s in enumerate(instrs, start=1):
            lab = M(s, size=label_size, color=ICOL[(r - 1) % len(ICOL)])
            lab.move_to(self.pos(r, 1) + LEFT * (cell_w / 2 + 0.15), aligned_edge=RIGHT)
            labels.add(lab)
        self.heads, self.cap, self.grid, self.labels = heads, cap, grid, labels
        self.add(grid, heads, cap, labels)

    def pos(self, row, col):
        return self.origin + np.array([(col - 0.5) * self.cw, -row * self.ch, 0]) + \
            self.get_center() * 0 + self._shift()

    def _shift(self):
        return getattr(self, "_off", np.zeros(3))

    def place(self, point):
        """Move the chart so that its centre is at `point` (keeps pos() valid)."""
        before = self.get_center()
        self.move_to(point)
        self._off = self._shift() + (self.get_center() - before)
        return self

    def cell(self, row, col, text, color, opacity=0.85, text_color=BG):
        r = Rectangle(width=self.cw - 0.06, height=self.ch - 0.08, stroke_width=0,
                      fill_color=color, fill_opacity=opacity).move_to(self.pos(row, col))
        t = T(text, size=self.size, color=text_color, weight=BOLD)
        if t.width > self.cw - 0.12:
            t.scale_to_fit_width(self.cw - 0.12)
        t.move_to(r)
        return VGroup(r, t)

    def stage_cells(self, row, first_col, stages=STAGES):
        return VGroup(*[self.cell(row, first_col + i, s, SC[s]) for i, s in enumerate(stages)])

    def bubble(self, row, col, text="nop"):
        return self.cell(row, col, text, "#3a4150", text_color=DIM)
