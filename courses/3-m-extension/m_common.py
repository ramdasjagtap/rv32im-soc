"""Helpers for course 3: the M extension on your pipelined CPU."""
from c_common import *

# colours for the pieces of arithmetic, used in every lesson
MCAND = "#4fc3f7"     # multiplicand / dividend
MPLIER = "#ffb74d"    # multiplier / divisor
PROD = "#81c784"      # product / quotient
REM = "#f06292"       # remainder
CARRY = "#ba68c8"     # carries, sums inside an adder tree


class MLesson(CLesson):
    course_subtitle = "The M extension on your pipelined CPU"
    link_anchor = "m-lesson"

    def intro(self):
        num = T(f"Lesson {int(self.lesson_id)}", size=30, color=DIM)
        ttl = T(self.lesson_title, size=50, weight=BOLD)
        if ttl.width > 12.8:
            ttl.scale_to_fit_width(12.8)
        sub = T(self.course_subtitle, size=24, color=DIM)
        g = VGroup(num, ttl, sub).arrange(DOWN, buff=0.35)
        bars = VGroup(*[Rectangle(width=1.4, height=0.12, fill_color=c, fill_opacity=1, stroke_width=0)
                        for c in (MCAND, MPLIER, PROD, REM, CARRY)]).arrange(RIGHT, buff=0.1)
        bars.next_to(g, DOWN, buff=0.6)
        self.play(FadeIn(num), Write(ttl), run_time=1.2)
        self.play(FadeIn(sub), LaggedStart(*[GrowFromEdge(b_, LEFT) for b_ in bars], lag_ratio=0.2))
        self.wait(1.0)
        self.play(FadeOut(VGroup(g, bars)))

    # ---- a row of bits in boxes ---------------------------------------------
    def bits(self, s, color=FG, cell=0.46, size=24, stroke=None, fill=BOX):
        """'1011' -> a row of boxes. Spaces leave an empty slot (for alignment)."""
        row = VGroup()
        for i, ch in enumerate(s):
            r = Square(cell, stroke_color=stroke or "#2a3140", stroke_width=1.5,
                       fill_color=fill, fill_opacity=1 if ch != " " else 0)
            if ch == " ":
                r.set_stroke(opacity=0)
            t = M(ch if ch != " " else "0", size=size, color=color)
            if ch == " ":
                t.set_opacity(0)
            t.move_to(r)
            row.add(VGroup(r, t))
        row.arrange(RIGHT, buff=0)
        row.cell = cell
        return row

    def table(self, header, rows, col_w, size=19, head_color=ACCENT, row_h=0.5, colors=None,
              mono_cols=()):
        """A simple table: list of strings per row, fixed column widths."""
        g = VGroup()
        x0 = -sum(col_w) / 2
        def mk(text, j, color, weight=NORMAL):
            f = M if j in mono_cols else T
            m = f(text, size=size, color=color) if f is M else T(text, size=size, color=color, weight=weight)
            if m.width > col_w[j] - 0.15:
                m.scale_to_fit_width(col_w[j] - 0.15)
            return m
        hdr = VGroup()
        x = x0
        for j, h in enumerate(header):
            m = T(h, size=size, color=head_color, weight=BOLD)
            if m.width > col_w[j] - 0.15:
                m.scale_to_fit_width(col_w[j] - 0.15)
            m.move_to([x + 0.08, 0, 0], aligned_edge=LEFT)
            hdr.add(m)
            x += col_w[j]
        g.add(hdr)
        line = Line([x0, -row_h / 2, 0], [x0 + sum(col_w), -row_h / 2, 0], color=DIM, stroke_width=1.5)
        g.add(line)
        body = VGroup()
        for i, row in enumerate(rows):
            r = VGroup()
            x = x0
            for j, cell in enumerate(row):
                col = (colors[i][j] if colors and colors[i] and colors[i][j] else FG)
                m = mk(cell, j, col)
                m.move_to([x + 0.08, -(i + 1) * row_h, 0], aligned_edge=LEFT)
                r.add(m)
                x += col_w[j]
            body.add(r)
        g.add(body)
        g.header, g.rule, g.body = hdr, line, body
        return g

    def eq(self, text, size=30, color=FG):
        return MathTex(text, font_size=size * 1.25, color=color)


def dis_lines(name, prog):
    """Instructions of one function in build/sw/<prog>/prog.dis, with call targets kept
    as a short comment ('jalr ra,300(ra)  # __umodsi3')."""
    out, on = [], False
    for l in read(f"build/sw/{prog}/prog.dis").splitlines():
        if l.endswith(f"<{name}>:"):
            on = True
            continue
        if on:
            if not l.strip():
                break
            parts = l.split("\t")
            if len(parts) < 3:
                continue
            ins = " ".join(parts[2:])
            code_, _, cmt = ins.partition("#")
            code_ = " ".join(re.sub(r"<[^>]*>", "", code_).split())
            sym = re.search(r"<([^>+]+)>", cmt)
            if sym and code_.split()[0] in ("jalr", "jal") and not sym.group(1).startswith(name):
                code_ += f"   # {sym.group(1)}"
            out.append(code_)
    return out


def dis_slice(name, prog, first, last):
    """The part of a function from the first line containing `first` to the next one
    containing `last`."""
    ls = dis_lines(name, prog)
    a = next(i for i, l in enumerate(ls) if first in l)
    z = next(i for i, l in enumerate(ls) if last in l and i >= a)
    return ls[a:z + 1]


def b(n, w):
    """n as a w-bit binary string (two's complement for negative n)."""
    return format(n & ((1 << w) - 1), f"0{w}b")


def grouped(n, w=32):
    """0x1234_5678 style hex."""
    h = format(n & ((1 << w) - 1), f"0{w // 4}X")
    return "0x" + "_".join(h[i:i + 4] for i in range(0, len(h), 4))
