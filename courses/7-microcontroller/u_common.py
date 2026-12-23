"""Helpers for course 7: finish your microcontroller.

Same look as courses 5 and 6. Green (NEW) marks the parts the student adds in this course.
The skeletons on screen are the ones of the written page: they were filled in and simulated
in a private reference design (see README.md, "Where the numbers come from").
"""
import common
from r_common import *

PAGE = "https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3"
common.COURSE_URL = PAGE          # the reading scripts link to this course's own page
INK = BG

BADGE_COL.update({"YOU WRITE THIS": NEW, "THE IDEA": ACCENT, "C SIDE": SW, "TESTS": GOOD,
                  "TODAY": HW, "REFERENCE DESIGN": GOOD})


class ULesson(RLesson):
    course_subtitle = "Finish your microcontroller"
    link_anchor = "u-lesson"

    def intro(self):
        TLesson.intro(self)

    def body(self, mob, dy=-0.25, w=12.9, h=6.1):
        """Fit a picture into the area under the title."""
        s = min(1, w / mob.width, h / mob.height)
        return mob.scale(s).move_to([0, dy, 0])

    def cols(self, *mobs, buff=0.6, dy=-0.25, w=13.2, h=6.1):
        return self.body(VGroup(*mobs).arrange(RIGHT, buff=buff, aligned_edge=UP), dy, w, h)

    def head(self, text, mob, color=ACCENT, size=22):
        return VGroup(T(text, size=size, color=color, weight=BOLD), mob).arrange(
            DOWN, aligned_edge=LEFT, buff=0.3)

    # tight frames: the listings of this course are dense
    def mark(self, c, *keys, color=ACCENT):
        m = super().mark(c, *keys, color=color)
        return m.stretch_to_fit_height(m.height - 0.07).set_stroke(width=2.5)

    def mark_range(self, c, first, last, color=ACCENT):
        m = super().mark_range(c, first, last, color=color)
        return m.stretch_to_fit_height(m.height - 0.07).set_stroke(width=2.5)

    # ---- a timing diagram ---------------------------------------------------
    def wave(self, rows, labels=(), width=11.6, name_w=2.3, row_h=0.72, amp=0.4, size=19):
        """rows: (name, '00110', colour). labels: (time, text). .rows[i], .labels, .x(t)."""
        n = max(len(r[1]) for r in rows)
        u = (width - name_w) / n
        x0 = -width / 2 + name_w
        g, rs, ls = VGroup(), VGroup(), VGroup()
        for t, txt in labels:
            x = x0 + t * u
            ls.add(VGroup(DashedLine([x, 0.55, 0], [x, -len(rows) * row_h + 0.1, 0], color=DIM,
                                     stroke_width=1.5),
                          T(txt, size=16, color=DIM).move_to([x, 0.75, 0])))
        for i, (name, bits, col) in enumerate(rows):
            y = -i * row_h
            pts, prev = [], None
            for k, c in enumerate(bits):
                yy = y + (amp / 2 if c == "1" else -amp / 2)
                if prev is None or yy != prev:
                    pts.append([x0 + k * u, yy, 0])
                pts.append([x0 + (k + 1) * u, yy, 0])
                prev = yy
            p = VMobject(stroke_color=col, stroke_width=3.5).set_points_as_corners(
                [np.array(q, float) for q in pts])
            nm = M(name, size=size, color=col).move_to([-width / 2, y, 0], aligned_edge=LEFT)
            if nm.width > name_w - 0.2:
                nm.scale_to_fit_width(name_w - 0.2).move_to([-width / 2, y, 0], aligned_edge=LEFT)
            rs.add(VGroup(nm, p))
        g.add(ls, rs)
        g.rows, g.labels = rs, ls
        return g

    # ---- the chip: what exists, what is extended, what is new ----------------
    def chip(self, done=False):
        cells = [("CPU", "RV32IM, 5 stages", 0, 0, 2, "have"), ("Traps", "CSRs, precise", 2, 0, 1, "have"),
                 ("INTC", "who called?", 3, 0, 1, "new"), ("Block RAM", "64 + 64 KB", 0, 1, 2, "new"),
                 ("DMA", "moves blocks", 2, 1, 1, "new"), ("Timer", "64-bit", 3, 1, 1, "have"),
                 ("UART", "115200 baud", 0, 2, 1, "have"), ("GPIO", "32 pins", 1, 2, 1, "have"),
                 ("SPI", "+ done interrupt", 2, 2, 1, "ext"), ("I2C", "+ done interrupt", 3, 2, 1, "ext"),
                 ("PWM", "4 channels", 0, 3, 2, "new"), ("ADC", "12 bits, 6 pins", 2, 3, 2, "new")]
        g, by = VGroup(), {}
        cw, ch, gap = 2.35, 1.12, 0.14
        for name, sub, c, r, span, st in cells:
            w = span * cw + (span - 1) * gap
            col = HW if st == "have" else NEW
            fill = NEW if (st == "new" or done) else BOX
            if done and st == "have":
                fill, col = HW, HW
            tc = INK if fill != BOX else FG
            b_ = Rectangle(width=w, height=ch, stroke_color=col, stroke_width=2.5, fill_color=fill,
                           fill_opacity=0.92 if fill != BOX else 1)
            t = VGroup(T(name, size=22, weight=BOLD, color=tc), T(sub, size=15, color=tc)) \
                .arrange(DOWN, buff=0.1)
            t.move_to(b_)
            cell = VGroup(b_, t)
            cell.move_to([c * (cw + gap) + w / 2, -r * (ch + gap) - ch / 2, 0])
            by[name] = cell
            g.add(cell)
        fr = SurroundingRectangle(g, color=DIM, buff=0.22, stroke_width=2, corner_radius=0.12)
        out = VGroup(fr, g)
        out.cells, out.frame, out.by = g, fr, by
        return out

    def regs(self, rows, w=(1.5, 2.3, 7.2), size=19, row_h=0.6):
        t = self.table(["offset", "register", "meaning"], rows, list(w), size=size, row_h=row_h,
                       mono_cols=(0, 1), colors=[[HW, NEW, None]] * len(rows))
        return t

    def tests(self, items, intro_text):
        """The 'how you know it works' chapter: one spoken line per test.
        items: (short text on screen, narration)."""
        self.chapter("How you know it works")
        self.badge("TESTS")
        rows = self.checklist([(a, "next") for a, _ in items], size=23, buff=0.42)
        if rows.width > 12.4:
            rows.scale_to_fit_width(12.4)
        rows.move_to([0, 0.1, 0]).to_edge(LEFT, buff=0.9)
        self.say(intro_text)
        for r, (_, text) in zip(rows, items):
            self.say(text, FadeIn(r, shift=RIGHT * 0.2))
        self.clear_all()

    def think(self, shown, spoken, size=23):
        """A question to stop on. The answers are on the written page."""
        q = self.question(shown, size=size)
        self.say(spoken, FadeIn(q))
        self.pause(3.0)
        return q


def skel_part(src, first, last):
    """Lines of a listing from the first containing `first` to the next containing `last`."""
    ls = src.split("\n")
    a = next(i for i, l in enumerate(ls) if first in l)
    z = next(i for i, l in enumerate(ls) if last in l and i >= a)
    part = ls[a:z + 1]
    ind = min(len(l) - len(l.lstrip()) for l in part if l.strip())
    return "\n".join(l[ind:].rstrip() for l in part)
