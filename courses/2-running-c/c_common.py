"""Helpers for course 2: Running C on your RISC-V CPU."""
import os

from common import *

REPO = os.path.dirname(os.path.dirname(HERE))   # courses/<n>/ -> repository root
IMG = os.path.join(REPO, "docs", "img")
TERM_BG = "#0b0f14"


def read(path):
    with open(os.path.join(REPO, path)) as f:
        return f.read()


def dis_function(name, prog):
    """Disassembly lines of one function from build/sw/<prog>/prog.dis (address + instruction)."""
    lines, on = [], False
    for l in read(f"build/sw/{prog}/prog.dis").splitlines():
        if l.endswith(f"<{name}>:"):
            on = True
            continue
        if on:
            if not l.strip():
                break
            parts = l.split("\t")
            if len(parts) >= 3:
                ins = " ".join(parts[2:]).split("#")[0].strip()
                lines.append(f"{parts[0].strip():>4} {ins}")
    return lines


class CLesson(Lesson):
    course_subtitle = "Running C on your RISC-V CPU"
    link_anchor = "c-lesson"

    # ---- code on screen ----------------------------------------------------
    def code(self, src, lang="c", size=17, max_w=13.2, max_h=5.9, title_gap=0.3):
        c = Code(code_string=src.rstrip("\n"), language=lang, formatter_style="one-dark",
                 background="rectangle", add_line_numbers=False,
                 paragraph_config={"font": MONO, "font_size": size},
                 background_config={"fill_color": TERM_BG, "stroke_color": "#2a3140", "buff": 0.22})
        c.scale(min(max_w / c.width, max_h / c.height, 1.5))
        if self._title_mob is not None:
            c.next_to(self._title_mob, DOWN, buff=title_gap)
        c.src_lines = src.rstrip("\n").split("\n")
        return c

    def mark(self, c, *keys, color=ACCENT):
        rows = []
        for k in keys:
            for i, l in enumerate(c.src_lines):
                if k in l:
                    rows.append(c.code_lines[i])
                    break
            else:
                raise KeyError(k)
        return SurroundingRectangle(VGroup(*rows), color=color, buff=0.05, stroke_width=3)

    def mark_range(self, c, first, last, color=ACCENT):
        a = next(i for i, l in enumerate(c.src_lines) if first in l)
        b = next(i for i, l in enumerate(c.src_lines) if last in l and i >= a)
        return SurroundingRectangle(VGroup(*c.code_lines[a:b + 1]), color=color, buff=0.05,
                                    stroke_width=3)

    # ---- a terminal window ---------------------------------------------------
    def terminal(self, lines, size=19, width=None):
        rows = VGroup()
        for l in lines:
            if l.startswith("$ "):
                rows.add(VGroup(M("$", size=size, color=GOOD), M(l[2:], size=size, color=FG))
                         .arrange(RIGHT, buff=0.15))
            else:
                # an empty line still needs a height: an invisible character
                rows.add(M(l, size=size, color="#c9d1d9") if l.strip()
                         else M(".", size=size, color=TERM_BG))
        rows.arrange(DOWN, aligned_edge=LEFT, buff=0.12)
        w = max(rows.width + 0.6, width or 0)
        box = RoundedRectangle(corner_radius=0.1, width=w, height=rows.height + 0.75,
                               stroke_color="#2a3140", stroke_width=2, fill_color=TERM_BG, fill_opacity=1)
        dots = VGroup(*[Dot(radius=0.06, color=c) for c in ("#ff5f56", "#ffbd2e", "#27c93f")]) \
            .arrange(RIGHT, buff=0.1).move_to(box.get_corner(UL) + RIGHT * 0.35 + DOWN * 0.2)
        rows.move_to(box).shift(DOWN * 0.12)
        g = VGroup(box, dots, rows)
        g.rows = rows
        return g

    # ---- a row of boxes with arrows -----------------------------------------
    def flow(self, labels, colors=None, w=2.2, h=0.9, size=16, buff=0.55):
        boxes = VGroup(*[block(l, w, h, color=(colors[i] if colors else WIRE), size=size)
                         for i, l in enumerate(labels)]).arrange(RIGHT, buff=buff)
        arrows = VGroup(*[Arrow(boxes[i].get_right(), boxes[i + 1].get_left(), buff=0.05,
                                stroke_width=3, color=WIRE, max_tip_length_to_length_ratio=0.35)
                          for i in range(len(boxes) - 1)])
        return boxes, arrows

    def image(self, name, width=13.0):
        im = ImageMobject(os.path.join(IMG, name))
        im.scale_to_fit_width(width)
        return im


def pretty(src):
    """Wrap the long array initialiser of the sum examples so code fits on screen."""
    return src.replace("int numbers[10] = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};",
                       "int numbers[10] =\n    {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};")
