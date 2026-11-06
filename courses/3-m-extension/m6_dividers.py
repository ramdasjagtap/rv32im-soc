"""Course 3, lesson 6 - Divider circuits: restoring, non-restoring, SRT, Newton-Raphson."""
from m_common import *

DD, DV, N = 11, 3, 4          # 1011 / 0011 = 3 remainder 2
FMAX = [("without M", 81.9, GOOD), ("+ one-cycle multiply", 67.0, MPLIER), ("+ one-cycle divide", 10.5, BAD)]
# measured cycles with a one-cycle M unit, and the divides each program executes
EST = [("sum10", 474, 272, 4), ("sort", 5576, 2000, 80), ("fib", 3285, 807, 52),
       ("factorial", 11298, 2542, 88), ("primes", 26558, 3646, 260)]
DIV_CYCLES = 32


def restoring_trace():
    R, Q, rows = 0, DD, []
    for c in range(1, N + 1):
        msb = (Q >> (N - 1)) & 1
        R = (R << 1) | msb
        Q = (Q << 1) & ((1 << N) - 1)
        t = R - DV
        ok = t >= 0
        rows.append((str(c), b(R, N + 1), str(t), "keep, q=1" if ok else "restore, q=0",
                     b(t if ok else R, N + 1), b(Q | int(ok), N)))
        if ok:
            R, Q = t, Q | 1
    return rows, Q, R


def nonrestoring_trace():
    R, Q, rows = 0, DD, []
    for c in range(1, N + 1):
        msb = (Q >> (N - 1)) & 1
        Q = (Q << 1) & ((1 << N) - 1)
        op = "subtract" if R >= 0 else "add"
        R = 2 * R + msb + (-DV if R >= 0 else DV)
        if R >= 0:
            Q |= 1
        rows.append((str(c), op, str(R), str(int(R >= 0)), b(Q, N)))
    fix = R < 0
    if fix:
        R += DV
    return rows, Q, R, fix


class M6_Dividers(MLesson):
    lesson_id = "06"
    lesson_title = "Divider circuits: restoring, non-restoring, SRT, Newton"
    video_name = "m6_dividers"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("The restoring divider")
        rq = VGroup(block("R  remainder", 3.0, 0.9, color=REM, size=20),
                    block("Q  dividend → quotient", 3.6, 0.9, color=PROD, size=20)).arrange(RIGHT, buff=0)
        rq.move_to([0.9, -0.4, 0])
        sh = T("{R, Q} shifts left by one every cycle", size=18, color=DIM).next_to(rq, DOWN, buff=0.15)
        dv = block("D  divisor", 2.4, 0.8, color=MPLIER, size=20).move_to([-4.6, 2.0, 0])
        sub = alu_shape(1.4, 0.85, "−", size=28).move_to([-1.6, 1.5, 0])
        mux = mux_shape(0.9, 0.3).move_to([-0.2, 1.5, 0])
        ws = VGroup(wire((-3.4, 2.0), (-2.03, 2.0)),
                    wire((-0.6, 0.05), (-0.6, 0.6), (-2.6, 0.6), (-2.6, 1.0), (-2.03, 1.0)),
                    wire((-1.17, 1.5), (-0.35, 1.5)),
                    wire((-0.6, 0.6), (-0.6, 1.2), (-0.35, 1.2)),
                    wire((-0.05, 1.5), (0.4, 1.5), (0.4, 0.05)))
        sign = T("result ≥ 0 ?\n→ quotient bit,\n   mux select", size=17, color=ACCENT).move_to([2.6, 1.7, 0])
        sgw = DashedLine([-1.6, 2.0, 0], [-1.6, 2.6, 0], color=ACCENT)
        sgw2 = DashedLine([-1.6, 2.6, 0], [1.5, 2.6, 0], color=ACCENT)
        self.say("Long division in hardware looks a lot like the shift-and-add multiplier, run backwards. "
                 "One register pair, R and Q. Q starts with the dividend, R starts at zero.", FadeIn(rq), FadeIn(sh))
        self.say("Every cycle the pair shifts left by one. That brings the next dividend bit into R, like "
                 "bringing down a digit on paper.", Indicate(rq, color=ACCENT, scale_factor=1.03))
        self.say("A subtractor computes R minus the divisor. If the result is not negative, the divisor "
                 "fit: keep the result, and the new quotient bit is one. If it went negative, keep the old "
                 "R, and the quotient bit is zero. A mux makes that choice.",
                 FadeIn(dv), FadeIn(sub), FadeIn(mux), *[Create(w_) for w_ in ws], run_time=2)
        self.say("The quotient bit goes into the empty spot at the right end of Q. After n cycles, Q holds "
                 "the quotient and R the remainder.", Create(sgw), Create(sgw2), FadeIn(sign))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step by step: 1011 ÷ 0011")
        rows, q, r = restoring_trace()
        hdr = ["cycle", "R after shift", "R - D", "decision", "new R", "Q"]
        colors = [[None, REM, GOOD if int(t) >= 0 else BAD, GOOD if "keep" in d else DIM, REM, PROD]
                  for _, _, t, d, _, _ in rows]
        tbl = self.table(hdr, [list(x) for x in rows], [1.2, 2.3, 1.4, 2.6, 1.8, 1.6], size=22, colors=colors,
                         mono_cols=(1, 2, 4, 5), row_h=0.66).next_to(self._title_mob, DOWN, buff=0.9)
        given = M("11 ÷ 3:   D = 0011,   Q starts as 1011,   R = 0", size=24, color=ACCENT).next_to(tbl, UP, buff=0.35)
        self.note("Restoring division, 1011 ÷ 0011:\n\n| cycle | R after shift | R−D | decision | new R | Q |\n"
                  "|---|---|---|---|---|---|\n" + "\n".join("| " + " | ".join(x) + " |" for x in rows))
        self.say("Let's divide eleven by three with four-bit registers.", FadeIn(given), FadeIn(tbl.header),
                 Create(tbl.rule))
        self.say("Cycles one and two: the shifted R is one, then two. Both are smaller than three, the "
                 "subtraction goes negative, so we restore and the quotient bits are zero.",
                 FadeIn(tbl.body[0]), FadeIn(tbl.body[1]), run_time=1.2)
        self.say("Cycle three: R is five. Five minus three is two, not negative: keep it, quotient bit one. "
                 "Cycle four: R is five again, keep two, another one.", FadeIn(tbl.body[2]), FadeIn(tbl.body[3]),
                 run_time=1.2)
        fin = T(f"Q = {b(q, 4)} = {q},   R = {b(r, 4)} = {r}", size=26, color=ACCENT).to_edge(DOWN, buff=0.7)
        self.say("Q now holds 0011, three, and R holds two. Eleven is three times three plus two.", FadeIn(fin))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Non-restoring division")
        rule = VGroup(T("R ≥ 0:   shift, subtract D, quotient bit from the new sign", size=24),
                      T("R < 0:   shift, add D, quotient bit from the new sign", size=24),
                      T("at the end: if R < 0, add D once", size=24, color=DIM)) \
            .arrange(DOWN, buff=0.25, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.5)
        self.say("The restoring divider has a mux after the subtractor, on the critical path. The "
                 "non-restoring divider gets rid of it with a clever observation.")
        self.say("If R went negative, do not undo it. Next cycle, instead of subtracting the divisor, add it. "
                 "Shifting a negative R and adding D lands exactly where restoring and then subtracting "
                 "would have landed.", FadeIn(rule[0]), FadeIn(rule[1]))
        rows, q, r, fix = nonrestoring_trace()
        tbl = self.table(["cycle", "operation", "new R", "q bit", "Q"], [list(x) for x in rows],
                         [1.3, 2.4, 1.6, 1.4, 1.6], size=22,
                         colors=[[None, MPLIER, REM, PROD, PROD] for _ in rows], mono_cols=(2, 3, 4),
                         row_h=0.58).next_to(rule, DOWN, buff=0.5)
        self.say("So every cycle does exactly one addition or one subtraction, chosen by the sign of R. "
                 "Here is eleven divided by three again.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(x) for x in tbl.body], lag_ratio=0.4), run_time=2)
        self.say(f"Same quotient, {q}. If R ends up negative, one final addition corrects the remainder. "
                 "Here it ended positive, so the remainder is simply two.", FadeIn(rule[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Faster: radix 4 and SRT")
        r4 = VGroup(T("radix 4: two quotient bits per cycle", size=26, color=ACCENT),
                    T("which of 0, D, 2D, 3D fits?  → three comparisons per cycle", size=22),
                    T("32-bit divide in 16 cycles", size=22, color=GOOD)).arrange(DOWN, buff=0.18, aligned_edge=LEFT)
        srt = VGroup(T("SRT division (Sweeney, Robertson, Tocher)", size=26, color=ACCENT),
                     T("quotient digits may be negative: -2 … +2", size=22),
                     T("→ a guess from a few top bits is good enough", size=22),
                     T("→ a small lookup table, no full comparison", size=22),
                     T("used in many fast CPUs", size=22, color=GOOD)).arrange(DOWN, buff=0.18, aligned_edge=LEFT)
        VGroup(r4, srt).arrange(DOWN, buff=0.6, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.5).to_edge(LEFT, buff=0.8)
        self.say("One bit per cycle means thirty two cycles. To go faster, produce two quotient bits per "
                 "cycle. That is radix four. But now each cycle must find out whether zero, one, two or "
                 "three times the divisor fits, which needs three subtractors.", FadeIn(r4), run_time=1.5)
        self.say("SRT division, named after Sweeney, Robertson and Tocher, makes this cheaper. It allows "
                 "negative quotient digits. A slightly wrong guess can be corrected in the next step, so the "
                 "guess only needs a few top bits of the remainder, looked up in a small table.", FadeIn(srt),
                 run_time=1.5)
        bug = T("1994: Pentium FDIV bug, 5 missing entries in that table → wrong divisions", size=22,
                color=BAD).to_edge(DOWN, buff=0.5)
        self.say("That table can be dangerous. In 1994 Intel's Pentium had five missing entries in its SRT "
                 "table, and some divisions came out wrong in the fourth significant digit. The recall cost "
                 "Intel about four hundred seventy five million dollars. Test your corner cases.", FadeIn(bug))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Newton-Raphson: divide by multiplying")
        f = MathTex(r"x_{k+1} = x_k \,(2 - d\,x_k)", font_size=48, color=ACCENT).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("A completely different approach: do not divide at all. Compute the reciprocal, one over d, "
                 "and multiply by it. The Newton-Raphson iteration finds the reciprocal using only "
                 "multiplications and a subtraction.", Write(f))
        xs, x, d = [], 1.3, 0.75
        for k in range(4):
            xs.append((k, x, abs(x - 1 / d)))
            x = x * (2 - d * x)
        data = [[str(k), f"{xv:.10f}", f"{err:.1e}"] for k, xv, err in xs]
        tbl = self.table(["k", "x_k  (aiming at 1 / 0.75 = 1.3333...)", "error"], data, [0.8, 6.0, 2.2], size=22,
                         colors=[[None, PROD, BAD]] * 4, mono_cols=(0, 1, 2), row_h=0.58).next_to(f, DOWN, buff=0.5)
        self.say("Watch it find one over zero point seven five. Start with a rough guess, one point three. "
                 "After one step the error drops from three hundredths to eight ten-thousandths, then to half a "
                 "millionth.", FadeIn(tbl.header), Create(tbl.rule), LaggedStart(*[FadeIn(x_) for x_ in tbl.body],
                                                                               lag_ratio=0.4), run_time=2)
        dbl = T("the number of correct bits doubles every step: 8 → 16 → 32", size=24, color=ACCENT).to_edge(DOWN, buff=0.6)
        self.say("The number of correct bits doubles with every step. Start from an eight bit guess out of a "
                 "small table, and two steps give thirty two bits. Floating point units and GPUs divide like "
                 "this, because they already have a fast multiplier.", FadeIn(dbl))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Why not divide in one cycle?")
        self.say("Why not simply build the divider as one big combinational circuit, like the array "
                 "multiplier? Because every division step needs the remainder from the step before, with a "
                 "full carry chain in each. Thirty two subtractions in a row.")
        bars = VGroup()
        for i, (name, mhz, col) in enumerate(FMAX):
            bar = Rectangle(width=mhz / 81.9 * 6.6, height=0.6, stroke_width=0, fill_color=col, fill_opacity=0.85)
            lab = T(name, size=22).next_to(bar, LEFT, buff=0.3)
            val = T(f"{mhz} MHz", size=22, color=col).next_to(bar, RIGHT, buff=0.2)
            bars.add(VGroup(bar, lab, val))
        for i, g in enumerate(bars):
            g[0].move_to([-2.6, 1.2 - i * 1.0, 0], aligned_edge=LEFT)
            g[1].next_to(g[0], LEFT, buff=0.3)
            g[2].next_to(g[0], RIGHT, buff=0.2)
        cap = T("your pipeline on Artix-7, Vivado, post-route", size=18, color=DIM).next_to(bars, DOWN, buff=0.4)
        self.say("We measured it on your pipeline with Vivado. Without M, eighty one point nine megahertz. "
                 "With a one-cycle multiply, sixty seven.", FadeIn(bars[0]), FadeIn(bars[1]), FadeIn(cap))
        self.say("With a one-cycle divide as well: ten point five megahertz. The critical path went through "
                 "three hundred thirteen levels of logic, and the CPU grew from about sixteen hundred to "
                 "forty two hundred lookup tables.", FadeIn(bars[2]))
        sad = T("every add, load and branch would run 8 times slower, just to make divides fast", size=22,
                color=BAD).to_edge(DOWN, buff=0.5)
        self.say("And the clock is shared by every instruction. Every add, every load, every branch would "
                 "run eight times slower, so that the rare divide can finish in one cycle. A bad trade.", FadeIn(sad))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Dividers side by side")
        hdr = ["divider", "cycles (32-bit)", "hardware", "where"]
        rows_ = [["restoring / non-restoring", "about 32", "one adder", "small CPUs, your CPU"],
                 ["radix-4 SRT", "about 16", "adders + table", "fast CPUs"],
                 ["Newton-Raphson", "10 to 20", "needs a fast multiplier", "FPUs, GPUs"],
                 ["combinational array", "1", "huge, 300 logic levels", "nowhere sensible"]]
        colors = [[ACCENT, None, GOOD, ACCENT], [None, None, None, DIM], [None, None, None, DIM], [None, GOOD, BAD, BAD]]
        tbl = self.table(hdr, rows_, [4.0, 2.4, 3.6, 3.0], size=22, colors=colors, row_h=0.7) \
            .next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Side by side. For your CPU, the simple iterative divider is the right choice: one adder, "
                 "about thirty two cycles, and the clock stays fast.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(x) for x in tbl.body], lag_ratio=0.25), run_time=2.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Does a slow divide kill the speedup?")
        data, cols = [], []
        for n, c_i, c_m1, nd in EST:
            c_slow = c_m1 + nd * DIV_CYCLES
            data.append([n, f"{c_i:,}", f"{c_m1:,}", f"{c_slow:,}", f"{c_i / c_slow:.1f}×"])
            cols.append([None, DIM, GOOD, ACCENT, GOOD])
        tbl = self.table(["program", "rv32i", "M, 1-cycle divide", "M, 32-cycle divide", "speedup"], data,
                         [2.2, 2.0, 3.0, 3.2, 1.6], size=22, colors=cols, row_h=0.6).next_to(self._title_mob, DOWN, buff=0.6)
        note = T("cycles; the 32-cycle column adds 32 stall cycles per divide executed (an estimate)", size=18,
                 color=DIM).to_edge(DOWN, buff=0.5)
        self.note("| program | rv32i cycles | M, 1-cycle divide | M, 32-cycle divide (estimate) |\n|---|---|---|---|\n"
                  + "\n".join(f"| {n} | {c_i:,} | {c_m1:,} | {c_m1 + nd * DIV_CYCLES:,} |" for n, c_i, c_m1, nd in EST))
        self.say("But does a thirty two cycle divide throw away the gain from lesson one? Let's estimate it: "
                 "count the divides each program executes, and charge thirty two extra cycles for each.",
                 FadeIn(tbl.header), Create(tbl.rule), LaggedStart(*[FadeIn(x) for x in tbl.body], lag_ratio=0.2),
                 FadeIn(note), run_time=2.5)
        self.say("primes does two hundred sixty divides. Even with the slow divider it is still more than twice "
                 "as fast as without M, because one hardware divide replaces a sixty-instruction library call.",
                 Indicate(tbl.body[4], color=ACCENT, scale_factor=1.02))
        early = T("bonus trick: skip leading zero bits (early out) → small numbers divide in fewer cycles",
                  size=20, color=ACCENT).next_to(note, UP, buff=0.3)
        self.say("And there is a cheap trick for later. Most numbers in real programs are small. A divider can "
                 "skip the leading zero bits of the dividend, and finish small divisions in a few cycles.",
                 FadeIn(early))
        self.clear_all()

        self.outro([
            "Restoring: shift, subtract, keep or restore; one quotient bit per cycle.",
            "Non-restoring: add or subtract by the sign of R, no mux on the path.",
            "Radix-4 SRT: 2 bits per cycle with a lookup table (the Pentium FDIV bug).",
            "Newton-Raphson: reciprocal by multiplying, correct bits double each step.",
            "One-cycle divide: 10.5 MHz. Our choice: iterative, about 32 cycles, stall.",
        ], next_title="M in your pipeline: modules and signals")
