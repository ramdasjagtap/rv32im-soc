"""Course 3, lesson 2 - Binary multiplication, signed and unsigned."""
from m_common import *


def and_gate(size=0.5, color=WIRE):
    """A small AND gate symbol (flat back, round front)."""
    h = size
    body = VMobject(stroke_color=color, stroke_width=2.5)
    body.set_points_as_corners([[0.0, h / 2, 0], [-h / 2, h / 2, 0], [-h / 2, -h / 2, 0], [0.0, -h / 2, 0]])
    arc = Arc(radius=h / 2, start_angle=-PI / 2, angle=PI, stroke_color=color, stroke_width=2.5)
    return VGroup(body, arc)


class M2_BinaryMultiply(MLesson):
    lesson_id = "02"
    lesson_title = "Binary multiplication, signed and unsigned"
    video_name = "m2_binary_multiply"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Multiplying by hand")
        rows = ["   23", "×  14", "-----", "   92", "  23 ", "-----", "  322"]
        cols = [MCAND, MPLIER, DIM, PROD, PROD, DIM, ACCENT]
        hand = VGroup(*[M(r, size=44, color=c) for r, c in zip(rows, cols)]).arrange(DOWN, buff=0.12,
                                                                                    aligned_edge=RIGHT)
        hand.shift(LEFT * 3.2)
        notes = VGroup(T("23 × 4", size=24, color=PROD), T("23 × 1, shifted one place", size=24, color=PROD),
                       T("add the rows", size=24, color=ACCENT))
        notes[0].next_to(hand[3], RIGHT, buff=1.0)
        notes[1].next_to(hand[4], RIGHT, buff=1.0).align_to(notes[0], LEFT)
        notes[2].next_to(hand[6], RIGHT, buff=1.0).align_to(notes[0], LEFT)
        self.say("Let's start with something you learned in school. Twenty three times fourteen.",
                 FadeIn(hand[:3]))
        self.say("You multiply twenty three by each digit of fourteen, one digit at a time. Times "
                 "four gives ninety two. Times one gives twenty three, written one place to the "
                 "left, because that digit is worth ten.", FadeIn(hand[3]), FadeIn(notes[0]),
                 FadeIn(hand[4]), FadeIn(notes[1]), run_time=1.5)
        self.say("Those rows are called partial products. Add them up and you have the answer, three "
                 "hundred twenty two. A hardware multiplier does exactly this, only in binary.",
                 FadeIn(hand[5:]), FadeIn(notes[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The same in binary")
        A, B = 0b1011, 0b1101
        top = self.bits("    1011", MCAND, cell=0.55, size=26)
        mid = self.bits("    1101", MPLIER, cell=0.55, size=26)
        pps = [self.bits(" " * (4 - j) + ("1011" if (B >> j) & 1 else "0000") + " " * j, PROD,
                         cell=0.55, size=26) for j in range(4)]
        res = self.bits(b(A * B, 8), ACCENT, cell=0.55, size=26)
        grid = VGroup(top, mid, *pps, res).arrange(DOWN, buff=0.08, aligned_edge=LEFT).shift(LEFT * 2.6 + DOWN * 0.2)
        rule1 = Line(mid.get_corner(DL) + DOWN * 0.04, mid.get_corner(DR) + DOWN * 0.04, color=DIM)
        rule2 = Line(pps[3].get_corner(DL) + DOWN * 0.04, pps[3].get_corner(DR) + DOWN * 0.04, color=DIM)
        lab = VGroup(T("11  (multiplicand)", size=22, color=MCAND).next_to(top, RIGHT, buff=0.5),
                     T("× 13  (multiplier)", size=22, color=MPLIER).next_to(mid, RIGHT, buff=0.5))
        self.say("Now in binary. Eleven, which is 1011, times thirteen, which is 1101. The first "
                 "number is the multiplicand, the second is the multiplier.",
                 FadeIn(top), FadeIn(mid), FadeIn(lab), Create(rule1))
        why = ["The lowest bit of the multiplier is a one. So the first partial product is just the "
               "multiplicand: 1011.",
               "The next bit is a zero. Zero times anything is zero, so this row is all zeros, shifted "
               "one place to the left.",
               "The next bit is one again: another copy of 1011, shifted two places.",
               "And the top bit is one: a copy shifted three places."]
        for j in range(4):
            hl = SurroundingRectangle(mid[7 - j], color=ACCENT, buff=0.03)
            self.say(why[j], Create(hl), FadeIn(pps[j], shift=DOWN * 0.15), run_time=0.8)
            self.play(FadeOut(hl), run_time=0.2)
        self.say("Add the four rows and you get 10001111. That is one hundred forty three, which is "
                 "eleven times thirteen. It works.", Create(rule2), FadeIn(res, shift=DOWN * 0.15))
        easy = T("In binary every partial product is\neither 0 or a shifted copy of the multiplicand.",
                 size=24, color=ACCENT).to_edge(RIGHT, buff=0.6).shift(DOWN * 0.8)
        self.say("Binary makes it much easier than decimal. There is no times table. Every partial "
                 "product is either zero, or a copy of the multiplicand, shifted.", FadeIn(easy))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("One bit of a partial product is an AND gate")
        g = and_gate(0.9).shift(LEFT * 1.0)
        ina = wire((-3.2, 0.25), (-1.45, 0.25), arrow=False)
        inb = wire((-3.2, -0.25), (-1.45, -0.25), arrow=False)
        out = wire((-0.55, 0), (1.0, 0))
        la = M("a[i]", size=26, color=MCAND).next_to(ina, LEFT, buff=0.2)
        lb = M("b[j]", size=26, color=MPLIER).next_to(inb, LEFT, buff=0.2)
        lo = M("pp[j][i]", size=26, color=PROD).next_to(out, RIGHT, buff=0.2)
        tt = self.table(["a", "b", "a·b"], [["0", "0", "0"], ["0", "1", "0"], ["1", "0", "0"], ["1", "1", "1"]],
                        [0.8, 0.8, 0.9], size=22, mono_cols=(0, 1, 2)).shift(RIGHT * 4.8 + UP * 0.6)
        self.say("Look at one bit of a partial product. It is bit i of the multiplicand, if bit j of "
                 "the multiplier is one. Otherwise it is zero.", Create(g), Create(ina), Create(inb),
                 Create(out), FadeIn(la), FadeIn(lb), FadeIn(lo))
        self.say("One times one is one, anything with a zero is zero. That is exactly an AND gate. "
                 "So making all partial products is cheap: one AND gate per bit.", FadeIn(tt))
        cnt = VGroup(T("4 × 4 bits:   16 AND gates, then add 4 rows", size=24),
                     T("32 × 32 bits:  1,024 AND gates, then add 32 rows", size=24, color=ACCENT)) \
            .arrange(DOWN, buff=0.3, aligned_edge=LEFT).to_edge(DOWN, buff=0.8)
        self.say("For four bits that is sixteen AND gates. For thirty two bits it is one thousand and "
                 "twenty four. The hard part is not making the rows. The hard part is adding thirty two "
                 "rows quickly. Lessons three and four are all about that.", FadeIn(cnt, shift=UP * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("How wide is the product?")
        ex = VGroup(M("1111 × 1111 = 1110 0001", size=30),
                    T("15 × 15 = 225: four bits times four bits needs eight bits", size=22, color=DIM)) \
            .arrange(DOWN, buff=0.2).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("How many bits does the answer need? Try the biggest four-bit numbers. Fifteen times "
                 "fifteen is two hundred twenty five, which needs eight bits.", FadeIn(ex))
        bar = VGroup(
            block("product[63:32]", 5.2, 0.9, color=MPLIER, size=22),
            block("product[31:0]", 5.2, 0.9, color=MCAND, size=22)).arrange(RIGHT, buff=0).shift(DOWN * 0.4)
        l1 = T("mulh, mulhsu, mulhu", size=22, color=MPLIER).next_to(bar[0], DOWN, buff=0.3)
        l2 = T("mul", size=22, color=MCAND).next_to(bar[1], DOWN, buff=0.3)
        l3 = T("32 bits × 32 bits = 64 bits", size=24, color=ACCENT).next_to(bar, UP, buff=0.3)
        self.say("In general, n bits times n bits gives two n bits. Your registers are thirty two bits, "
                 "so the full product is sixty four bits, and it does not fit in one register.",
                 FadeIn(bar), FadeIn(l3))
        self.say("That is why RISC-V splits it. mul writes the low thirty two bits. The mulh "
                 "instructions write the high thirty two bits. A program that needs all sixty four "
                 "bits simply does both.", FadeIn(l2), FadeIn(l1))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Signed numbers: two's complement")
        w = VGroup()
        for i, (bit, wt) in enumerate(zip("1111", ["-8", "4", "2", "1"])):
            c = VGroup(self.bits(bit, BAD if i == 0 else FG, cell=0.7, size=32),
                       M(wt, size=22, color=BAD if i == 0 else DIM)).arrange(DOWN, buff=0.15)
            w.add(c)
        w.arrange(RIGHT, buff=0.15).shift(UP * 0.8 + LEFT * 2.5)
        uns = T("unsigned:  8 + 4 + 2 + 1 = 15", size=26).next_to(w, RIGHT, buff=1.0).shift(UP * 0.3)
        sig = T("signed:  -8 + 4 + 2 + 1 = -1", size=26, color=BAD).next_to(uns, DOWN, buff=0.3, aligned_edge=LEFT)
        self.say("Now signed numbers. Your CPU uses two's complement. The bits are the same, only the "
                 "meaning of the top bit changes.", FadeIn(w))
        self.say("Unsigned, 1111 is eight plus four plus two plus one, fifteen. Signed, the top bit is "
                 "worth minus eight instead of plus eight, so 1111 is minus one.", FadeIn(uns), FadeIn(sig))
        q = T("Does the multiplier need to know which one it is?", size=26, color=ACCENT).to_edge(DOWN, buff=1.0)
        self.say("So the same bits can be fifteen or minus one. Does the multiplier care?", FadeIn(q))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The low half does not care")
        hdr = ["", "as numbers", "8-bit product", "high half", "low half"]
        rows = [["unsigned", "15 × 3 = 45", "0010 1101", "0010", "1101"],
                ["signed", "-1 × 3 = -3", "1111 1101", "1111", "1101"]]
        colors = [[None, None, None, MPLIER, GOOD], [None, None, None, BAD, GOOD]]
        tbl = self.table(hdr, rows, [1.9, 2.8, 2.8, 1.8, 1.8], size=24, colors=colors, mono_cols=(2, 3, 4),
                         row_h=0.75).next_to(self._title_mob, DOWN, buff=0.8)
        self.say("Try it. Take 1111 times 0011. Unsigned, that is fifteen times three, forty five. "
                 "Signed, it is minus one times three, minus three.", FadeIn(tbl.header), Create(tbl.rule),
                 FadeIn(tbl.body))
        lo = SurroundingRectangle(VGroup(tbl.body[0][4], tbl.body[1][4]), color=GOOD, buff=0.1)
        hi = SurroundingRectangle(VGroup(tbl.body[0][3], tbl.body[1][3]), color=BAD, buff=0.1)
        self.say("Look at the low four bits: 1101 in both cases. The low half of a product is the same "
                 "whether you call the numbers signed or unsigned.", Create(lo))
        self.say("The high half is different: 0010 unsigned, 1111 signed. So one mul instruction is "
                 "enough for the low half, but the high half needs to know the signs. That is why there "
                 "are three mulh instructions.", Create(hi))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Sign extension fixes the high half")
        s1 = VGroup(M("1111", size=30, color=FG), M("→", size=30, color=DIM),
                    M("1111 1111", size=30, color=BAD), T("signed: copy the sign bit", size=22, color=BAD)) \
            .arrange(RIGHT, buff=0.4)
        s2 = VGroup(M("1111", size=30, color=FG), M("→", size=30, color=DIM),
                    M("0000 1111", size=30, color=MCAND), T("unsigned: fill with zeros", size=22, color=MCAND)) \
            .arrange(RIGHT, buff=0.4)
        VGroup(s1, s2).arrange(DOWN, buff=0.5, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.8)
        self.say("Here is the trick that fixes it. Before multiplying, make both numbers twice as wide. "
                 "A signed number is extended by copying its sign bit. An unsigned number is extended "
                 "with zeros. Neither changes the value.", FadeIn(s1), FadeIn(s2), run_time=1.5)
        rule = T("extend both operands to 2n bits, multiply, keep the low 2n bits:\n"
                 "the result is the correct 2n-bit product", size=24, color=ACCENT).shift(DOWN * 1.2)
        self.say("Then multiply them like unsigned numbers and keep the low two n bits. The answer is "
                 "the correct product, signed or unsigned, because the low half never cares.", FadeIn(rule))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("One multiplier for all four")
        hdr = ["instruction", "rs1 extended with", "rs2 extended with", "keep bits"]
        rows = [["mul", "(either)", "(either)", "[31:0]"],
                ["mulh", "sign bit", "sign bit", "[63:32]"],
                ["mulhsu", "sign bit", "zero", "[63:32]"],
                ["mulhu", "zero", "zero", "[63:32]"]]
        colors = [[MCAND, None, None, GOOD]] + [[MCAND, BAD if r[1] == "sign bit" else None,
                                                 BAD if r[2] == "sign bit" else None, MPLIER] for r in rows[1:]]
        tbl = self.table(hdr, rows, [2.3, 3.2, 3.2, 2.0], size=23, colors=colors, mono_cols=(0, 3),
                         row_h=0.68).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("So the four multiply instructions differ only in how each operand is extended, and "
                 "which half is kept.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.2), run_time=1.5)
        x33 = VGroup(M("a33 = { sign_a & a[31], a }", size=24, color=MCAND),
                     M("b33 = { sign_b & b[31], b }", size=24, color=MPLIER),
                     M("p = a33 × b33   (signed, 33 × 33 bits)", size=24, color=PROD)) \
            .arrange(DOWN, buff=0.22, aligned_edge=LEFT).next_to(tbl, DOWN, buff=0.6)
        self.say("A neat consequence: you do not need four multipliers. Add just one extra bit on the "
                 "left of each operand, the sign bit or a zero, and use one signed thirty three by "
                 "thirty three bit multiplier. Bits thirty one to zero give mul, bits sixty three to "
                 "thirty two give the mulh family.", FadeIn(x33, shift=UP * 0.2), run_time=1.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("A 32-bit example")
        hdr = ["instruction", "as numbers", "result in rd"]
        rows = [["mul", "low half, any signs", "0xFFFF_FFFE"],
                ["mulh", "-1 × 2 = -2", "0xFFFF_FFFF"],
                ["mulhsu", "-1 × 2 = -2", "0xFFFF_FFFF"],
                ["mulhu", "4,294,967,295 × 2", "0x0000_0001"]]
        colors = [[MCAND, None, GOOD], [MCAND, None, BAD], [MCAND, None, BAD], [MCAND, None, MPLIER]]
        tbl = self.table(hdr, rows, [3.9, 3.8, 3.0], size=23, colors=colors, mono_cols=(2,), row_h=0.72) \
            .next_to(self._title_mob, DOWN, buff=1.3)
        given = M("rs1 = 0xFFFF_FFFF    rs2 = 0x0000_0002", size=24, color=ACCENT).next_to(tbl, UP, buff=0.35)
        self.say("One last example with real thirty two bit values. rs1 is all ones and rs2 is two.",
                 FadeIn(given), FadeIn(tbl.header), Create(tbl.rule))
        self.say("mul gives the low half, all ones except the last bit, the same for every sign.",
                 FadeIn(tbl.body[0]))
        self.say("For mulh, rs1 is minus one, and minus one times two is minus two. The sixty four bit "
                 "minus two has a high half of all ones. mulhsu gives the same here, because rs2 is "
                 "positive either way.", FadeIn(tbl.body[1]), FadeIn(tbl.body[2]))
        self.say("For mulhu, rs1 is about four billion. Times two needs thirty three bits, so the high "
                 "half is just one. Same bits in, three different answers. The tests in lesson eight "
                 "use cases exactly like these.", FadeIn(tbl.body[3]))
        self.clear_all()

        self.outro([
            "Partial products: each row is 0 or a shifted copy of the multiplicand.",
            "One partial-product bit = an AND gate; the hard part is adding the rows.",
            "n × n bits = 2n bits: mul keeps the low half, mulh* the high half.",
            "The low half is the same for signed and unsigned operands.",
            "Sign- or zero-extend to 33 bits: one signed multiplier does all four.",
        ], next_title="Shift-and-add and array multipliers")
