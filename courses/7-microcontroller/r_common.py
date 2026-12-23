"""Helpers for course 6: the journey so far, and the road ahead.

Same look as course 5 (t_common.py): hardware blue with square corners, software orange with
round corners, PC tools grey and dashed. Every number shown was measured on this repository;
see README.md, "Where the numbers come from".
"""
from t_common import *

DONE = GOOD          # built and tested
NEXT = ACCENT        # the road ahead
IDEA = "#ce93d8"     # research directions

BADGE_COL.update({"THE JOURNEY": HW, "THE ROAD AHEAD": NEXT, "RESEARCH": IDEA,
                  "APPLICATIONS": SW, "TWO CORES": IRQ, "OS": CSR})


class RLesson(TLesson):
    course_subtitle = "The journey so far, and the road ahead"
    link_anchor = "r-lesson"

    def intro(self):
        num = T(f"Part {int(self.lesson_id)}", size=30, color=DIM)
        ttl = T(self.lesson_title, size=50, weight=BOLD)
        if ttl.width > 12.8:
            ttl.scale_to_fit_width(12.8)
        sub = T(self.course_subtitle, size=24, color=DIM)
        g = VGroup(num, ttl, sub).arrange(DOWN, buff=0.35)
        bars = VGroup(*[Rectangle(width=1.4, height=0.12, fill_color=c, fill_opacity=1, stroke_width=0)
                        for c in (SC["IF"], SC["ID"], SC["EX"], SC["MEM"], SC["WB"], IRQ, CSR)]) \
            .arrange(RIGHT, buff=0.1)
        bars.next_to(g, DOWN, buff=0.6)
        self.play(FadeIn(num), Write(ttl), run_time=1.2)
        self.play(FadeIn(sub), LaggedStart(*[GrowFromEdge(b_, LEFT) for b_ in bars], lag_ratio=0.15))
        self.wait(1.0)
        self.play(FadeOut(VGroup(g, bars)))

    # ---- big numbers ---------------------------------------------------------
    def stats(self, items, size=60, color=ACCENT, buff=1.2):
        """[(value, label), ...] -> a row of big numbers with captions."""
        return VGroup(*[VGroup(T(v, size=size, weight=BOLD, color=color),
                               T(l, size=20, color=DIM)).arrange(DOWN, buff=0.15)
                        for v, l in items]).arrange(RIGHT, buff=buff)

    # ---- a horizontal road of milestones ------------------------------------
    def road(self, items, width=11.6, y=0.0, color=DONE, size=16):
        """items: list of (short label, colour or None). Dots on a line, labels alternate
        above and below. Returns VGroup(line, dots, labels) with .dots and .labels."""
        n = len(items)
        x0, x1 = -width / 2, width / 2
        line = Line([x0 - 0.2, y, 0], [x1 + 0.2, y, 0], color=DIM, stroke_width=3)
        dots, labels = VGroup(), VGroup()
        for i, (lbl, col) in enumerate(items):
            x = x0 + (x1 - x0) * i / (n - 1)
            c = col or color
            d = Dot([x, y, 0], radius=0.11, color=c)
            t = T(lbl, size=size, color=c)
            if t.width > 1.9:
                t.scale_to_fit_width(1.9)
            t.next_to(d, UP if i % 2 == 0 else DOWN, buff=0.22)
            dots.add(d)
            labels.add(t)
        g = VGroup(line, dots, labels)
        g.dots, g.labels, g.line = dots, labels, line
        return g

    def checklist(self, rows, size=21, buff=0.2):
        """rows: (text, state) with state 'done', 'next' or 'idea'."""
        sym = {"done": ("✓", DONE), "next": ("○", NEXT), "idea": ("◇", IDEA)}
        g = VGroup()
        for text, st in rows:
            s, c = sym[st]
            g.add(VGroup(T(s, size=size + 2, color=c, weight=BOLD), T(text, size=size))
                  .arrange(RIGHT, buff=0.25))
        return g.arrange(DOWN, aligned_edge=LEFT, buff=buff)


def box(label, w, h, color=HW, size=17, kind="hw"):
    f = {"hw": hw_box, "sw": sw_box, "tool": tool_box}[kind]
    return f(label, w, h, size=size, color=color)


def arrow(a, b, color=WIRE, width=3, buff=0.06, tip=0.18):
    return Arrow(a, b, buff=buff, stroke_width=width, color=color,
                 max_tip_length_to_length_ratio=tip)
