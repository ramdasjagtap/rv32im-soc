"""Course 3, lesson 5 - Binary division and the RISC-V rules."""
from m_common import *

DD, DV, NB = 147, 11, 8        # 147 / 11 = 13 remainder 4


def long_division():
    """Bit-by-bit unsigned long division, as done on paper."""
    r, q, rows = 0, 0, []
    for i in range(NB - 1, -1, -1):
        bit = (DD >> i) & 1
        r = (r << 1) | bit
        fits = r >= DV
        before = r
        if fits:
            r -= DV
        q = (q << 1) | int(fits)
        rows.append((str(NB - i), str(bit), str(before), "yes" if fits else "no", str(int(fits)), str(r)))
    return rows, q, r


def trunc_div(a, b_):
    q = abs(a) // abs(b_)
    if (a < 0) != (b_ < 0):
        q = -q
    return q, a - q * b_


class M5_BinaryDivide(MLesson):
    lesson_id = "05"
    lesson_title = "Binary division and the RISC-V rules"
    video_name = "m5_binary_divide"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Long division by hand")
        lines = [("147 ÷ 11", FG), ("14 ÷ 11 = 1, remainder 3", MCAND), ("bring down the 7: 37", DIM),
                 ("37 ÷ 11 = 3, remainder 4", MCAND), ("answer: 13, remainder 4", ACCENT)]
        g = VGroup(*[T(t, size=30, color=c) for t, c in lines]).arrange(DOWN, buff=0.3, aligned_edge=LEFT)
        g.shift(LEFT * 1.5)
        self.say("Division is the harder sibling of multiplication. Here is how you learned it: one "
                 "hundred forty seven divided by eleven.", FadeIn(g[0]))
        self.say("Eleven fits into fourteen once, with three left over. Bring down the next digit, seven, "
                 "to make thirty seven. Eleven fits into that three times, with four left over.",
                 FadeIn(g[1]), FadeIn(g[2]), FadeIn(g[3]), run_time=1.5)
        self.say("So the quotient is thirteen and the remainder is four. Notice the important difference "
                 "to multiplication: each step needs the remainder of the step before. You cannot do the "
                 "steps in parallel.", FadeIn(g[4]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Long division in binary")
        rows, q, r = long_division()
        hdr = ["step", "next bit", "remainder", "≥ 1011 ?", "quotient bit", "new remainder"]
        data = [[s, bit, b(int(bf), 5), fit, qb, b(int(rr), 4)] for s, bit, bf, fit, qb, rr in rows]
        colors = [[None, MCAND, None, GOOD if f == "yes" else DIM, PROD, REM] for _, _, _, f, _, _ in data]
        given = M(f"1001 0011 ÷ 1011     ({DD} ÷ {DV})", size=26, color=ACCENT).next_to(self._title_mob, DOWN, buff=0.35)
        tbl = self.table(hdr, data, [1.0, 1.5, 2.0, 1.8, 2.2, 2.4], size=21, colors=colors,
                         mono_cols=(1, 2, 4, 5), row_h=0.5).next_to(given, DOWN, buff=0.35)
        self.note(f"{DD} ÷ {DV} in binary:\n\n| step | next bit | remainder | fits? | q bit | new remainder |\n"
                  "|---|---|---|---|---|---|\n" + "\n".join("| " + " | ".join(r_) + " |" for r_ in data))
        self.say("In binary it is the same, with one big simplification. The divisor either fits once, or "
                 "not at all. So each step is just a comparison and maybe a subtraction.",
                 FadeIn(given), FadeIn(tbl.header), Create(tbl.rule))
        self.say("We bring down one bit of the dividend at a time into the remainder. The first bits make "
                 "one, then one-zero, then 100, then 1001. All smaller than 1011, so the first four quotient bits "
                 "are zero.", LaggedStart(*[FadeIn(r_) for r_ in tbl.body[:4]], lag_ratio=0.4),
                 run_time=2)
        self.say("At step five the remainder is 10010, eighteen. That is at least eleven: the quotient bit "
                 "is one, and we subtract eleven to leave seven.", FadeIn(tbl.body[4]))
        self.say("We keep going, one bit per step, until all eight bits are used.",
                 LaggedStart(*[FadeIn(r_) for r_ in tbl.body[5:]], lag_ratio=0.4), run_time=1.5)
        res = VGroup(M(f"quotient  = {b(q, 8)} = {q}", size=24, color=PROD),
                     M(f"remainder = {b(r, 4)} = {r}", size=24, color=REM)).arrange(DOWN, buff=0.12, aligned_edge=LEFT)
        res.to_edge(DOWN, buff=0.3).to_edge(RIGHT, buff=0.8)
        self.say(f"Reading the quotient bits from top to bottom gives thirteen, and the final remainder is "
                 f"four. Eight bits took eight steps. Thirty two bits take thirty two.", FadeIn(res))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What the answer means")
        eq = M("dividend = quotient × divisor + remainder", size=30, color=ACCENT).shift(UP * 1.4)
        ex = M("147 = 13 × 11 + 4", size=30).next_to(eq, DOWN, buff=0.5)
        rule = T("and the remainder is smaller than the divisor", size=24, color=DIM).next_to(ex, DOWN, buff=0.5)
        self.say("Whatever the method, the result must satisfy one equation: the dividend equals the "
                 "quotient times the divisor, plus the remainder. One hundred forty seven equals thirteen "
                 "times eleven plus four.", FadeIn(eq), FadeIn(ex))
        self.say("And the remainder must be smaller than the divisor. For positive numbers that settles "
                 "everything. For negative numbers there is a choice to make.", FadeIn(rule))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Signed division rounds toward zero")
        cases = [(7, 2), (-7, 2), (7, -2), (-7, -2)]
        data, colors = [], []
        for a, d in cases:
            qq, rr = trunc_div(a, d)
            data.append([f"{a} / {d}", str(qq), str(rr), f"{qq} × {d} + {rr} = {a}"])
            colors.append([None, PROD, REM, DIM])
        tbl = self.table(["division", "quotient", "remainder", "check"], data, [2.4, 1.9, 2.0, 4.2], size=24,
                         colors=colors, mono_cols=(0, 1, 2, 3), row_h=0.68).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Seven divided by two is three, remainder one. But what is minus seven divided by two? "
                 "Minus three, or minus four?", FadeIn(tbl.header), Create(tbl.rule), FadeIn(tbl.body[0]))
        self.say("RISC-V, like C, rounds the quotient toward zero. So minus seven divided by two is minus "
                 "three, and the remainder is minus one, because minus three times two plus minus one is "
                 "minus seven.", FadeIn(tbl.body[1]))
        self.say("The rule to remember: the remainder always has the sign of the dividend. Seven divided "
                 "by minus two gives remainder plus one. Minus seven divided by minus two gives remainder "
                 "minus one.", FadeIn(tbl.body[2]), FadeIn(tbl.body[3]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Signed division with an unsigned divider")
        steps = [("1. make both positive", "|a|,  |b|", MCAND),
                 ("2. divide unsigned", "q = |a| / |b|,   r = |a| % |b|", PROD),
                 ("3. fix the quotient", "if the signs of a and b differ:  q = -q", MPLIER),
                 ("4. fix the remainder", "if a was negative:  r = -r", REM)]
        rows_ = VGroup()
        for t, m_, c in steps:
            rows_.add(VGroup(T(t, size=24, color=c).move_to([-5.6, 0, 0], aligned_edge=LEFT),
                             M(m_, size=22).move_to([-1.0, 0, 0], aligned_edge=LEFT)))
        rows_.arrange(DOWN, buff=0.45, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.7)
        self.say("Hardware usually does not build a separate signed divider. It reuses the unsigned one in "
                 "four steps.", FadeIn(rows_[0]))
        self.say("Make both numbers positive, by negating the negative ones. Divide them as unsigned "
                 "numbers.", FadeIn(rows_[1]))
        self.say("Then fix the signs. If exactly one of the two was negative, negate the quotient. If the "
                 "dividend was negative, negate the remainder, so that it gets the dividend's sign.",
                 FadeIn(rows_[2]), FadeIn(rows_[3]))
        ex = M("-7 / 2:   7 / 2 = 3 r 1   →   q = -3,  r = -1", size=24, color=ACCENT).to_edge(DOWN, buff=0.8)
        self.say("Minus seven divided by two: seven divided by two is three, remainder one. The signs "
                 "differ, so the quotient becomes minus three. The dividend was negative, so the remainder "
                 "becomes minus one. Exactly the table from before.", FadeIn(ex))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Dividing by zero")
        q0 = T("x / 0 = ?", size=44, weight=BOLD).shift(UP * 1.6)
        self.say("Now the awkward question. What happens when a program divides by zero?", FadeIn(q0))
        other = T("many CPUs (x86, for example) raise an exception", size=24, color=DIM).next_to(q0, DOWN, buff=0.5)
        rv = T("RISC-V never traps on divide: it returns a fixed answer", size=26, color=ACCENT).next_to(other, DOWN, buff=0.3)
        self.say("Many processors stop the program with an exception. An x86 PC does that. RISC-V decided "
                 "differently: division never traps. It just returns a fixed, well-defined answer.",
                 FadeIn(other), FadeIn(rv))
        hdr = ["instruction", "rs2 = 0 gives", "as a number"]
        data = [["divu", "0xFFFF_FFFF", "all ones"], ["remu", "rs1", "the dividend"],
                ["div", "0xFFFF_FFFF", "-1"], ["rem", "rs1", "the dividend"]]
        tbl = self.table(hdr, data, [2.4, 3.0, 3.0], size=24, colors=[[MPLIER, PROD, DIM], [MPLIER, REM, DIM],
                                                                    [MPLIER, PROD, DIM], [MPLIER, REM, DIM]],
                         mono_cols=(0, 1), row_h=0.6).next_to(rv, DOWN, buff=0.5)
        self.say("The quotient is all ones, and the remainder is the dividend itself. The same for signed and "
                 "unsigned.", FadeIn(tbl))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Why all ones? The divider gives it for free")
        trace = VGroup(M("divisor = 0000", size=26, color=MPLIER),
                       M("every step:  remainder ≥ 0 ?  always yes", size=26, color=GOOD),
                       M("→ every quotient bit = 1", size=26, color=PROD),
                       M("→ subtracting 0 changes nothing: remainder = dividend", size=26, color=REM)) \
            .arrange(DOWN, buff=0.3, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.7)
        self.say("Those values are not random. Run the unsigned long division with a divisor of zero.",
                 FadeIn(trace[0]))
        self.say("At every step the question is: is the remainder at least zero? The answer is always yes. "
                 "So every quotient bit is one, and subtracting zero leaves the dividend untouched.",
                 FadeIn(trace[1]), FadeIn(trace[2]), FadeIn(trace[3]), run_time=1.5)
        warn = T("signed divide: skip the sign fix-up when rs2 = 0, or -5 / 0 would give +1", size=23,
                 color=BAD).to_edge(DOWN, buff=0.9)
        self.say("So an unsigned divider produces the RISC-V answer without any special case. Careful with "
                 "signed division though. Minus five divided by zero would get its quotient negated by step "
                 "three, and all ones negated is plus one. Your divider must skip the fix-up when the "
                 "divisor is zero.", FadeIn(warn))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Overflow: the one signed case that does not fit")
        ov = VGroup(M("-2,147,483,648 / -1 = +2,147,483,648", size=28),
                    T("but the largest 32-bit signed number is +2,147,483,647", size=24, color=BAD)) \
            .arrange(DOWN, buff=0.3).shift(UP * 1.2)
        self.say("There is one more trap-worthy case. The most negative thirty two bit number, minus two to "
                 "the thirty one, divided by minus one, should give plus two to the thirty one. That does "
                 "not fit in thirty two signed bits.", FadeIn(ov))
        ans = self.table(["instruction", "result"], [["div  0x8000_0000, -1", "0x8000_0000  (the dividend)"],
                                                     ["rem  0x8000_0000, -1", "0"]],
                         [4.6, 5.0], size=24, colors=[[MPLIER, PROD], [MPLIER, REM]], mono_cols=(0, 1),
                         row_h=0.6).next_to(ov, DOWN, buff=0.7)
        self.say("RISC-V defines that too. The quotient is the dividend itself, minus two to the thirty one, "
                 "and the remainder is zero. Conveniently, that is what the four-step method gives anyway: "
                 "the negation wraps around to the same number.", FadeIn(ans))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Why no traps?")
        why = bullet_list([
            "no exception path in the pipeline: simpler hardware",
            "C already says dividing by zero is undefined",
            "software that cares adds one branch:  beq rs2, zero, error",
            "your tests will check all of these corner cases",
        ], size=26).next_to(self._title_mob, DOWN, buff=0.7)
        self.say("Why did RISC-V choose this? A trap would need an exception path through the pipeline, and "
                 "you do not even have exceptions yet. C already treats division by zero as undefined. And "
                 "a program that wants to catch it can test the divisor with one branch.",
                 LaggedStart(*[FadeIn(w_, shift=RIGHT * 0.2) for w_ in why[:3]], lag_ratio=0.4), run_time=2.5)
        self.say("For you as the designer this means: no trap, but these exact values. Divide by zero and "
                 "the overflow case are the first things the testbench will check.", FadeIn(why[3]))
        self.clear_all()

        self.outro([
            "Long division: one quotient bit per step, each step needs the last remainder.",
            "dividend = quotient × divisor + remainder; RISC-V rounds toward zero.",
            "The remainder has the sign of the dividend.",
            "Signed: divide the absolute values, then fix the signs.",
            "x / 0: quotient all ones, remainder x.  MIN / -1: quotient MIN, remainder 0.",
        ], next_title="Divider circuits: restoring, non-restoring, SRT, Newton")
