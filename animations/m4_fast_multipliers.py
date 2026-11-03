"""Course 3, lesson 4 - Fast multipliers: Booth recoding, Wallace trees and DSP blocks."""
from m_common import *

# Vivado, Artix-7 xc7a35t, post-route, same flow as `make syn-vivado` (see README)
FMAX_BASE, FMAX_MUL = 81.9, 67.0


def booth2(bits):
    """Radix-2 Booth digits, most significant first, for an n-bit two's complement string."""
    v = [int(c) for c in reversed(bits)] + []
    prev, out = 0, []
    for i in range(len(v)):
        pair = (v[i], prev)
        out.append({(0, 0): 0, (1, 1): 0, (0, 1): 1, (1, 0): -1}[pair])
        prev = v[i]
    return list(reversed(out))


def booth4(bits):
    """Radix-4 Booth digits, most significant first."""
    v = [int(c) for c in reversed(bits)]
    out = []
    for i in range(0, len(v), 2):
        lo = v[i - 1] if i > 0 else 0
        b0 = v[i]
        b1 = v[i + 1] if i + 1 < len(v) else v[-1]
        out.append(-2 * b1 + b0 + lo)
    return list(reversed(out))


def tree_levels(n):
    lv = [n]
    while n > 2:
        n = (n // 3) * 2 + n % 3
        lv.append(n)
    return lv


class M4_FastMultipliers(MLesson):
    lesson_id = "04"
    lesson_title = "Fast multipliers: Booth, Wallace trees, DSP blocks"
    video_name = "m4_fast_multipliers"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Two ways to go faster")
        p1 = VGroup(T("1", size=40, color=ACCENT, weight=BOLD),
                    T("make fewer partial products", size=28)).arrange(RIGHT, buff=0.4)
        p1s = T("Booth recoding: 32 rows become 16", size=22, color=DIM)
        p2 = VGroup(T("2", size=40, color=ACCENT, weight=BOLD),
                    T("add them in a tree, not a chain", size=28)).arrange(RIGHT, buff=0.4)
        p2s = T("carry-save adders, Wallace and Dadda trees", size=22, color=DIM)
        g = VGroup(VGroup(p1, p1s).arrange(DOWN, buff=0.15, aligned_edge=LEFT),
                   VGroup(p2, p2s).arrange(DOWN, buff=0.15, aligned_edge=LEFT)).arrange(DOWN, buff=0.8, aligned_edge=LEFT)
        self.say("The array multiplier from the last lesson has two problems. It makes thirty two "
                 "partial products, and it adds them one after the other, in a long chain.")
        self.say("So there are two ways to make it faster. Make fewer partial products. And add them in "
                 "a tree, so that many additions happen at the same time. Fast multipliers do both.",
                 FadeIn(g[0], shift=RIGHT * 0.2), FadeIn(g[1], shift=RIGHT * 0.2), run_time=1.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Booth's idea: a run of ones")
        r1 = VGroup(M("0111 1100", size=34, color=MPLIER), M("= 124", size=30)).arrange(RIGHT, buff=0.5)
        r2 = VGroup(M("1000 0000", size=34, color=GOOD), M("= 128", size=30)).arrange(RIGHT, buff=0.5)
        r3 = VGroup(M("- 0000 0100", size=34, color=BAD), M("=   4", size=30)).arrange(RIGHT, buff=0.5)
        VGroup(r1, r2, r3).arrange(DOWN, buff=0.35, aligned_edge=RIGHT).shift(LEFT * 2 + UP * 0.6)
        self.say("Look at the multiplier 0111 1100, one hundred twenty four. Normal multiplication makes "
                 "one partial product for each of its five ones: five additions.", FadeIn(r1))
        self.say("But a run of ones has a shortcut. 0111 1100 is the same as 1000 0000 minus 0000 0100. "
                 "One hundred twenty eight minus four.", FadeIn(r2), FadeIn(r3))
        win = T("five additions  →  one addition and one subtraction", size=26, color=ACCENT).to_edge(DOWN, buff=1.1)
        self.say("So instead of five additions, one addition and one subtraction. Andrew Booth found this "
                 "in 1950, and every fast multiplier since builds on it.", FadeIn(win))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Booth recoding, radix 2")
        hdr = ["bit i", "bit i-1", "digit", "meaning"]
        rows = [["0", "0", "0", "inside a run of zeros"], ["0", "1", "+1", "a run of ones ends: add"],
                ["1", "0", "-1", "a run of ones starts: subtract"], ["1", "1", "0", "inside a run of ones"]]
        colors = [[None, None, DIM, DIM], [None, None, GOOD, None], [None, None, BAD, None], [None, None, DIM, DIM]]
        tbl = self.table(hdr, rows, [1.3, 1.4, 1.2, 5.2], size=23, colors=colors, mono_cols=(0, 1, 2),
                         row_h=0.62).next_to(self._title_mob, DOWN, buff=0.5).shift(LEFT * 0.5)
        self.say("To find the add and subtract positions, Booth looks at each bit together with the bit "
                 "to its right. A one after a zero, reading from the right, starts a run: subtract. A zero "
                 "after a one ends a run: add. Two equal bits: nothing.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.2), run_time=2)
        bits = "01111100"
        dg = booth2(bits)
        top = self.bits(bits, MPLIER, cell=0.55, size=24)
        dig = VGroup(*[M(("+1" if d > 0 else "-1") if d else "0", size=20,
                         color=GOOD if d > 0 else BAD if d < 0 else DIM) for d in dg])
        for d, c in zip(dig, top):
            d.next_to(c, DOWN, buff=0.15)
        grp = VGroup(top, dig).next_to(tbl, DOWN, buff=0.55)
        self.say("For our example, the digits come out as plus one in the top position and minus one "
                 "at position two, zero everywhere else. That is exactly one hundred twenty eight minus "
                 "four.", FadeIn(top), LaggedStart(*[FadeIn(d) for d in reversed(dig)], lag_ratio=0.15))
        bonus = T("bonus: it works for signed two's complement numbers as they are", size=22, color=ACCENT) \
            .to_edge(DOWN, buff=0.4)
        self.say("A nice bonus: Booth recoding handles signed numbers directly. No separate fix for the "
                 "sign bit is needed. But radix two has a weakness: a pattern like 0101 0101 still gives "
                 "one digit per bit.", FadeIn(bonus))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Radix-4 Booth: half the partial products")
        hdr = ["3 bits", "digit", "partial product"]
        rows = [["000", "0", "0"], ["001", "+1", "+A"], ["010", "+1", "+A"], ["011", "+2", "+2A (shift)"],
                ["100", "-2", "-2A"], ["101", "-1", "-A"], ["110", "-1", "-A"], ["111", "0", "0"]]
        colors = [[MPLIER, DIM if r[1] == "0" else GOOD if "+" in r[1] else BAD, None] for r in rows]
        tbl = self.table(hdr, rows, [1.5, 1.3, 2.8], size=22, colors=colors, mono_cols=(0, 1, 2), row_h=0.5) \
            .next_to(self._title_mob, DOWN, buff=0.4).to_edge(LEFT, buff=0.8)
        self.say("The modified Booth algorithm, called radix four, fixes that. It steps two bits at a time, "
                 "and looks at three bits: the two new ones plus the one to the right.",
                 FadeIn(tbl.header), Create(tbl.rule), LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.1),
                 run_time=2)
        self.say("Each group gives a digit between minus two and plus two. And every one of those partial "
                 "products is easy: zero, the multiplicand, or the multiplicand shifted by one, possibly "
                 "negated.")
        dg4 = booth4(bits)
        top = self.bits(bits, MPLIER, cell=0.55, size=24).move_to([3.2, 1.2, 0])
        braces = VGroup()
        for k in range(4):
            pair = VGroup(top[2 * k], top[2 * k + 1])
            d = dg4[k]
            lab = M(f"{d:+d}" if d else "0", size=22, color=GOOD if d > 0 else BAD if d < 0 else DIM)
            br = Brace(pair, DOWN, buff=0.08, color=DIM)
            braces.add(VGroup(br, lab.next_to(br, DOWN, buff=0.08)))
        val = M("+2×64  0×16  -1×4  0×1  = 124", size=22, color=ACCENT).next_to(braces, DOWN, buff=0.4)
        self.say("Our example needs just two nonzero digits: plus two times sixty four, and minus one times "
                 "four. One hundred twenty four.", FadeIn(top), FadeIn(braces), FadeIn(val))
        half = T("32-bit multiplier: 32 partial products → 16 (17 for unsigned)", size=24, color=ACCENT) \
            .to_edge(DOWN, buff=0.5)
        self.say("The important part: one digit per two bits. A thirty two bit multiply now has sixteen "
                 "partial products instead of thirty two. Seventeen for unsigned numbers, because of one "
                 "extra digit on top.", FadeIn(half))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The carry-save adder: 3 numbers in, 2 out")
        a, b_, c_ = 0b0101, 0b0110, 0b0011
        s = a ^ b_ ^ c_
        cy = (a & b_) | (a & c_) | (b_ & c_)
        rows = VGroup(*[VGroup(M(n, size=26, color=col), self.bits(b(v, 4), col, cell=0.55, size=24))
                        .arrange(RIGHT, buff=0.4) for n, v, col in [("x  =  5", a, MCAND), ("y  =  6", b_, MCAND),
                                                                    ("z  =  3", c_, MCAND)]])
        rows.arrange(DOWN, buff=0.12, aligned_edge=RIGHT).move_to([-3.0, 1.0, 0])
        fas = VGroup(*[block("FA", 0.5, 0.45, color=CARRY, size=14).next_to(rows[2][1][i], DOWN, buff=0.3)
                       for i in range(4)])
        sr = VGroup(M("sum", size=24, color=PROD), self.bits(b(s, 4), PROD, cell=0.55, size=24)).arrange(RIGHT, buff=0.4)
        cr = VGroup(M("carry", size=24, color=CARRY), self.bits(b(cy, 4) + " ", CARRY, cell=0.55, size=24)).arrange(RIGHT, buff=0.4)
        sr.next_to(fas, DOWN, buff=0.3).align_to(rows, RIGHT)
        cr[1].next_to(sr[1], DOWN, buff=0.12).align_to(sr[1], RIGHT)
        cr[0].next_to(cr[1], LEFT, buff=0.4)
        self.say("Now the second trick. Normally an adder takes two numbers and makes one, and the carry has "
                 "to ripple through all bits. A carry-save adder takes three numbers and makes two.",
                 FadeIn(rows))
        self.say("It is just a row of full adders, one per bit position, that are not connected to each "
                 "other. Each one adds the three bits of its column, and outputs a sum bit and a carry bit.",
                 FadeIn(fas))
        self.say("The sums form one number. The carries form another, shifted one place left, because a "
                 "carry is worth twice as much. Nothing ripples, so it is as fast as a single full adder, "
                 "for any width.", FadeIn(sr), FadeIn(cr))
        chk = T(f"sum + carry = {s} + {cy * 2} = {s + 2 * cy} = 5 + 6 + 3", size=24, color=ACCENT).to_edge(RIGHT, buff=0.7).shift(DOWN * 0.3)
        self.say("Check: the sum is zero and the carry vector is fourteen. Zero plus fourteen is five plus "
                 "six plus three. We still owe one real addition at the end, but only one.", FadeIn(chk))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The Wallace tree")
        lv = tree_levels(16)
        cols = VGroup()
        for k, n in enumerate(lv):
            stack = VGroup(*[Rectangle(width=0.9, height=0.17, stroke_width=0,
                                       fill_color=PROD if k == 0 else CARRY, fill_opacity=0.85)
                             for _ in range(n)]).arrange(DOWN, buff=0.07)
            lab = T(str(n), size=22, color=ACCENT).next_to(stack, DOWN, buff=0.2)
            cols.add(VGroup(stack, lab))
        cols.arrange(RIGHT, buff=0.55, aligned_edge=DOWN).shift(DOWN * 0.2 + LEFT * 0.6)
        arrows = VGroup(*[Arrow(cols[i][0].get_right(), cols[i + 1][0].get_left(), buff=0.08, color=WIRE,
                                stroke_width=2.5, max_tip_length_to_length_ratio=0.3) for i in range(len(lv) - 1)])
        cpa = block("one fast\nfinal adder", 1.8, 1.0, color=GOOD, size=18).next_to(cols[-1], RIGHT, buff=0.5)
        ca = Arrow(cols[-1][0].get_right(), cpa.get_left(), buff=0.08, color=WIRE, stroke_width=2.5)
        self.say("Now put many carry-save adders together. Start with the sixteen partial products from "
                 "radix-four Booth.", FadeIn(cols[0]))
        self.say(f"Group them in threes and send each group through a carry-save adder. Every three rows "
                 f"become two, all at the same time. Sixteen rows become {lv[1]}.", GrowArrow(arrows[0]), FadeIn(cols[1]))
        self.say("Repeat. " + ", ".join(str(n) for n in lv[2:-1]) + f", and finally two. Each step costs only "
                 f"one full adder delay.", *[GrowArrow(a_) for a_ in arrows[1:]], *[FadeIn(c) for c in cols[2:]],
                 run_time=2)
        self.say(f"That is {len(lv) - 1} levels instead of fifteen additions in a chain. Then one fast adder, "
                 "with carry lookahead, adds the last two numbers. This shape is called a Wallace tree, after "
                 "Chris Wallace, who proposed it in 1964.", GrowArrow(ca), FadeIn(cpa))
        dad = T("Dadda tree: the same idea, reducing as late as possible, a few less adders", size=20, color=DIM) \
            .to_edge(DOWN, buff=0.4)
        self.say("A close relative, the Dadda tree, reduces the rows a bit more lazily and needs slightly "
                 "fewer adders. Same speed, same idea.", FadeIn(dad))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("A complete fast multiplier")
        parts = [("Booth\nrecoder", MPLIER), ("16 partial\nproducts", PROD), ("Wallace tree\n6 CSA levels", CARRY),
                 ("final\nadder", GOOD)]
        boxes, arrs = self.flow([p for p, _ in parts], [c for _, c in parts], w=2.4, h=1.2, size=18, buff=0.6)
        VGroup(boxes, arrs).shift(UP * 0.8)
        ins = VGroup(M("a", size=26, color=MCAND).next_to(boxes[1], UP, buff=0.4),
                     M("b", size=26, color=MPLIER).next_to(boxes[0], UP, buff=0.4))
        self.say("Put together, a fast multiplier looks like this. The recoder turns the multiplier into "
                 "Booth digits. Each digit selects a partial product of the multiplicand. The tree squeezes "
                 "them into two numbers, and the final adder makes the product.",
                 LaggedStart(*[FadeIn(b2) for b2 in boxes], lag_ratio=0.3), *[GrowArrow(a_) for a_ in arrs],
                 FadeIn(ins), run_time=2.5)
        pipe = VGroup(*[DashedLine(boxes[i].get_right() + RIGHT * 0.3 + UP * 0.9,
                                   boxes[i].get_right() + RIGHT * 0.3 + DOWN * 0.9, color=ACCENT)
                        for i in range(1, 3)])
        pl = T("pipeline registers: a result every cycle, 2 to 4 cycles latency", size=22, color=ACCENT) \
            .next_to(boxes, DOWN, buff=0.8)
        self.say("The delay now grows with the logarithm of the width, not with the width. Fast CPUs go "
                 "one step further: they put pipeline registers inside the multiplier. A multiply then "
                 "takes two to four cycles, but a new one can start every cycle.", Create(pipe), FadeIn(pl))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("On an FPGA: DSP blocks")
        dsp = block("DSP48E1\n25 × 18 multiplier\n+ 48-bit adder\n+ pipeline registers", 4.0, 2.4,
                    color=MCAND, size=20).shift(LEFT * 3.5 + UP * 0.3)
        self.say("On an FPGA you do not build any of this from logic cells. The chip already contains "
                 "hard-wired multipliers. On your Artix-7 they are called DSP48 blocks: a twenty five by "
                 "eighteen bit multiplier with an adder and optional registers.", FadeIn(dsp))
        split = VGroup(T("32 × 32 does not fit in one", size=22),
                       T("→ the tool splits it into pieces", size=22),
                       T("→ about four DSP blocks per product", size=22, color=ACCENT)).arrange(DOWN, buff=0.2, aligned_edge=LEFT)
        split.next_to(dsp, RIGHT, buff=0.8)
        self.say("A thirty two by thirty two product does not fit in one block, so the synthesis tool "
                 "splits it into pieces and uses several blocks, plus adders to combine them.", FadeIn(split))
        meas = self.table(["your pipeline on Artix-7", "Fmax", "DSP blocks"],
                          [["without M", f"{FMAX_BASE} MHz", "0"],
                           ["with a one-cycle multiply in EX", f"{FMAX_MUL} MHz", "12"]],
                          [5.4, 2.0, 2.2], size=22, colors=[[None, GOOD, None], [None, BAD, None]],
                          row_h=0.6).to_edge(DOWN, buff=0.6)
        self.say(f"We tried it on your pipeline. Adding a one-cycle multiply in the execute stage takes the "
                 f"maximum clock from {FMAX_BASE} megahertz down to {FMAX_MUL}. The test unit had three "
                 f"separate products and used twelve DSP blocks. One shared thirty three bit product would "
                 f"need fewer.", FadeIn(meas))
        self.say("That is a real cost, about eighteen percent of clock speed. But it buys a four to seven "
                 "times speedup on programs that multiply and divide. And the DSP registers give us a way "
                 "back, if we ever need it: a two-cycle multiply.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("All the multipliers side by side")
        hdr = ["multiplier", "cycles", "size", "where you find it"]
        rows = [["shift-and-add", "n", "tiny", "small microcontrollers"],
                ["array", "1 (slow)", "n² cells", "textbooks, small widths"],
                ["Booth + Wallace tree", "1", "large", "ASIC CPUs"],
                ["pipelined tree", "2 to 4", "large", "fast CPUs, one per cycle"],
                ["FPGA DSP blocks", "1 or 2", "a few DSPs", "your CPU"]]
        colors = [[None, BAD, GOOD, DIM], [None, None, BAD, DIM], [None, GOOD, BAD, DIM],
                  [None, None, BAD, DIM], [ACCENT, GOOD, GOOD, ACCENT]]
        tbl = self.table(hdr, rows, [3.6, 1.9, 2.4, 4.0], size=22, colors=colors, row_h=0.68) \
            .next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Here is the whole family side by side.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.25), run_time=2.5)
        pick = T("our choice: write  a * b  in Verilog and let synthesis use the DSP blocks", size=23,
                 color=ACCENT).to_edge(DOWN, buff=0.6)
        self.say("For your CPU the choice is easy. You write a star b in Verilog, and the synthesis tool maps "
                 "it onto DSP blocks. One cycle in the execute stage, no state machine, no stall. Lesson "
                 "eight shows the Verilog pattern.", Indicate(tbl.body[4], color=ACCENT, scale_factor=1.02),
                 FadeIn(pick))
        self.clear_all()

        self.outro([
            "Booth radix 2: a run of ones = one add and one subtract; signed for free.",
            "Radix-4 Booth: digits -2..+2, 16 partial products instead of 32.",
            "Carry-save adder: 3 numbers in, 2 out, one full-adder delay.",
            "Wallace tree: 16 rows to 2 in 6 levels, then one fast adder.",
            "On an FPGA: DSP blocks; one-cycle multiply on your pipeline: 81.9 → 67.0 MHz.",
        ], next_title="Binary division and the RISC-V rules")
