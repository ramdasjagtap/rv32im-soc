"""Course 3, lesson 1 - What is the M extension, and why your CPU needs it."""
from m_common import *

# measured: rv32i build vs rv32im build of the same C programs (see README)
RESULTS = [
    ("sum10", 321, 180, 474, 272),
    ("strings", 958, 853, 1439, 1293),
    ("sort", 3902, 1414, 5576, 2000),
    ("fib", 2358, 627, 3285, 807),
    ("factorial", 7708, 1848, 11298, 2542),
    ("primes", 18391, 2581, 26558, 3646),
]


class M1_WhatIsM(MLesson):
    lesson_id = "01"
    lesson_title = "What is the M extension?"
    video_name = "m1_what_is_m"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Where we are")
        steps = [("course 1", "5-stage pipeline", SC["IF"]), ("course 2", "C programs run", SC["ID"]),
                 ("SoC", "dmem + decoder + I/O", SC["EX"]), ("now", "M extension", ACCENT)]
        boxes = VGroup(*[VGroup(block(a, 2.6, 0.9, color=c, size=22), T(s, size=17, color=DIM))
                         .arrange(DOWN, buff=0.15) for a, s, c in steps]).arrange(RIGHT, buff=0.6)
        arrows = VGroup(*[Arrow(boxes[i][0].get_right(), boxes[i + 1][0].get_left(), buff=0.06,
                                color=WIRE, stroke_width=3) for i in range(3)])
        self.say("Here is the road so far. In course one you built a five-stage pipeline. In course "
                 "two you ran C programs on it. Then you built a small SoC around it, with a sixteen "
                 "kilobyte data memory, an address decoder and an I/O port.",
                 LaggedStart(*[FadeIn(b_, shift=UP * 0.2) for b_ in boxes[:3]], lag_ratio=0.3),
                 LaggedStart(*[GrowArrow(a) for a in arrows[:2]], lag_ratio=0.3), run_time=2.5)
        self.say("Now we teach the CPU two things it cannot do yet: multiply and divide. That is "
                 "what the M extension is about.", GrowArrow(arrows[2]), FadeIn(boxes[3], shift=UP * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("RISC-V is built from pieces")
        rows = [("I", "base integer: add, load, store, branch...", "you have it", GOOD),
                ("M", "integer multiply and divide", "this course", ACCENT),
                ("A", "atomic memory operations", "", DIM),
                ("F / D", "floating point, single / double", "", DIM),
                ("C", "compressed 16-bit instructions", "", DIM),
                ("Zicsr", "control and status registers", "interrupts, later", DIM)]
        tab = VGroup()
        for i, (k, what, note, col) in enumerate(rows):
            r = VGroup(M(k, size=26, color=col).move_to([-5.2, 0, 0], aligned_edge=LEFT),
                       T(what, size=21).move_to([-3.4, 0, 0], aligned_edge=LEFT),
                       T(note, size=19, color=col).move_to([3.0, 0, 0], aligned_edge=LEFT))
            r.shift(UP * (2.0 - i * 0.7))
            tab.add(r)
        self.say("RISC-V is not one big instruction set. It is a small base, plus optional "
                 "extensions, each named with a letter.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in tab], lag_ratio=0.15), run_time=2)
        self.say("Your CPU has the base, the letter I: forty or so instructions for adding, loading, "
                 "storing and branching. Everything else is optional. A tiny controller may stop "
                 "there. A phone processor has almost all of them.",
                 Indicate(tab[0], color=GOOD, scale_factor=1.03))
        name = VGroup(M("RV32I", size=40, color=GOOD), M("→", size=40, color=DIM),
                      M("RV32IM", size=40, color=ACCENT)).arrange(RIGHT, buff=0.5).to_edge(DOWN, buff=0.6)
        self.say("M adds integer multiply and divide. Once your CPU has it, its name changes from "
                 "RV32I to RV32IM, and the compiler is allowed to use eight new instructions.",
                 Indicate(tab[1], color=ACCENT, scale_factor=1.03), FadeIn(name, shift=UP * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Life without M: libgcc")
        lp = dis_slice("print_int", "sum10", "addi s2,zero,0", "bltu")
        left = self.code("\n".join(lp), lang="asm", size=17, max_w=6.6, max_h=5.4).to_edge(LEFT, buff=0.4)
        self.note("rv32i, the digit loop of `print_int` (`build/sw/sum10/prog.dis`):\n\n```\n"
                  + "\n".join(lp) + "\n```")
        self.say("Remember course two. Your CPU has no multiply and no divide, so gcc calls helper "
                 "functions from libgcc instead. This is the digit loop of print int, the function "
                 "that prints a number, compiled for RV32I.", FadeIn(left))
        m1 = self.mark(left, "__umodsi3", color=BAD)
        m2 = self.mark(left, "__hidden___udivsi3", color=BAD)
        self.say("For every digit it calls two functions: umodsi3 for the remainder, and udivsi3 "
                 "for the quotient. Each call does long division one bit at a time, in software.",
                 Create(m1), Create(m2))
        cost = VGroup(T("print_int(987)", size=24, color=ACCENT),
                      T("364 instructions", size=34, weight=BOLD),
                      T("3 digits × 2 calls", size=20, color=DIM),
                      T("each call ≈ 60 instructions", size=20, color=DIM)).arrange(DOWN, buff=0.2)
        cost.next_to(left, RIGHT, buff=1.0)
        self.say("In course two you measured it: printing the number nine hundred eighty seven cost "
                 "three hundred sixty four instructions. Three digits, two calls per digit, about "
                 "sixty instructions per call.", FadeIn(cost, shift=LEFT * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The same loop with M")
        lp2 = dis_slice("print_int", "../sw-rv32im/sum10", "addi a3,zero,0", "bltu")
        left = self.code("\n".join(lp), lang="asm", size=16, max_w=6.3, max_h=5.4).to_edge(LEFT, buff=0.35)
        right = self.code("\n".join(lp2), lang="asm", size=16, max_w=6.3, max_h=5.4)
        right.next_to(left, RIGHT, buff=0.45).align_to(left, UP)
        h1 = T("-march=rv32i", size=20, color=DIM).next_to(left, DOWN, buff=0.2)
        h2 = T("-march=rv32im", size=20, color=ACCENT).next_to(right, DOWN, buff=0.2)
        self.note("rv32im, the same loop (`build/sw-rv32im/sum10/prog.dis`):\n\n```\n" + "\n".join(lp2) + "\n```")
        self.say("Now the same C code, compiled with march equals RV32IM. On the right, the calls "
                 "are gone.", FadeIn(left), FadeIn(right), FadeIn(h1), FadeIn(h2))
        k1 = self.mark(right, "remu", color=GOOD)
        k2 = self.mark(right, "divu", color=GOOD)
        self.say("remu computes the remainder, divu the quotient. One instruction each, right in the "
                 "loop. The whole print int function shrinks from forty seven instructions to twenty "
                 "five, and the program from one hundred forty three words to seventy six.",
                 Create(k1), Create(k2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The eight new instructions")
        hdr = ["funct3", "instruction", "what it computes"]
        data = [["000", "mul", "rd = low 32 bits of rs1 × rs2"],
                ["001", "mulh", "high 32 bits, signed × signed"],
                ["010", "mulhsu", "high 32 bits, signed × unsigned"],
                ["011", "mulhu", "high 32 bits, unsigned × unsigned"],
                ["100", "div", "rd = rs1 / rs2, signed"],
                ["101", "divu", "rd = rs1 / rs2, unsigned"],
                ["110", "rem", "rd = rs1 % rs2, signed"],
                ["111", "remu", "rd = rs1 % rs2, unsigned"]]
        cols = [[None, MCAND if i < 4 else MPLIER, None] for i in range(8)]
        tbl = self.table(hdr, data, [1.6, 2.2, 6.4], size=21, colors=cols, mono_cols=(0, 1), row_h=0.56)
        tbl.next_to(self._title_mob, DOWN, buff=0.45)
        self.say("Here they are. Four multiplies and four divides. All eight are R-type, register "
                 "with register, just like add and sub.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.12), run_time=2)
        self.say("Multiplying two 32-bit numbers gives a 64-bit result. mul gives you the low half. "
                 "The three mulh instructions give the high half, and they differ in whether the "
                 "operands are treated as signed or unsigned. Lesson two explains why that matters.",
                 *[Indicate(tbl.body[i], color=MCAND, scale_factor=1.02) for i in range(4)])
        self.say("div and divu give the quotient, rem and remu the remainder, again signed or "
                 "unsigned. Notice the pattern: funct3 alone tells you which of the eight it is.",
                 *[Indicate(tbl.body[i], color=MPLIER, scale_factor=1.02) for i in range(4, 8)])
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("How they are encoded")
        fields = [("funct7", 7), ("rs2", 5), ("rs1", 5), ("funct3", 3), ("rd", 5), ("opcode", 7)]
        unit = 0.36
        def row(vals, cols_):
            g = VGroup()
            for (name_, w), v, c in zip(fields, vals, cols_):
                r = Rectangle(width=w * unit, height=0.62, stroke_color=WIRE, stroke_width=2,
                              fill_color=BOX, fill_opacity=1)
                t = M(v, size=17, color=c)
                if t.width > w * unit - 0.08:
                    t.scale_to_fit_width(w * unit - 0.08)
                g.add(VGroup(r, t.move_to(r)))
            return g.arrange(RIGHT, buff=0)
        head = row([n for n, _ in fields], [DIM] * 6)
        add_ = row(["0000000", "rs2", "rs1", "000", "rd", "0110011"], [FG, DIM, DIM, FG, DIM, FG])
        sub_ = row(["0100000", "rs2", "rs1", "000", "rd", "0110011"], [FG, DIM, DIM, FG, DIM, FG])
        mul_ = row(["0000001", "rs2", "rs1", "000", "rd", "0110011"], [ACCENT, DIM, DIM, FG, DIM, FG])
        grid = VGroup(head, add_, sub_, mul_).arrange(DOWN, buff=0.22).shift(RIGHT * 0.9 + UP * 0.6)
        names = VGroup(*[M(n, size=24, color=c).next_to(r, LEFT, buff=0.35)
                         for n, r, c in [("add", add_, FG), ("sub", sub_, FG), ("mul", mul_, ACCENT)]])
        self.say("All eight use the R-type opcode, 0110011, the same as add and sub. What tells them "
                 "apart is funct7.", FadeIn(head), FadeIn(add_), FadeIn(names[0]))
        self.say("add has funct7 all zeros. sub sets bit five of funct7. And every M instruction sets "
                 "bit zero instead: funct7 equals 0000001.", FadeIn(sub_), FadeIn(names[1]),
                 FadeIn(mul_), FadeIn(names[2]))
        bit0 = SurroundingRectangle(mul_[0], color=ACCENT, buff=0.04)
        self.say("So decoding is easy: opcode 0110011 with funct7 0000001 means multiply or divide, "
                 "and funct3 says which one.", Create(bit0))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Your CPU today gets them wrong")
        src = self.code("""3'b000: alucontrol = (op5 & funct7_5) ? SUB : ADD;
3'b100: alucontrol = XOR;""", lang="verilog", size=20, max_h=1.4)
        self.note("From `code/aludec.v` (shortened): the ALU decoder only looks at `funct7[5]`.")
        self.say("What would your CPU do with a mul today? Your ALU decoder looks only at bit five "
                 "of funct7. For mul, that bit is zero.", FadeIn(src))
        wrong = VGroup(
            VGroup(M("mul a0, a1, a2", size=24, color=ACCENT), M("→", size=24, color=DIM),
                   T("computes ADD", size=24, color=BAD)).arrange(RIGHT, buff=0.4),
            VGroup(M("div a0, a1, a2", size=24, color=ACCENT), M("→", size=24, color=DIM),
                   T("computes XOR", size=24, color=BAD)).arrange(RIGHT, buff=0.4),
            VGroup(M("6 × 7", size=24), M("→", size=24, color=DIM),
                   T("13, not 42", size=24, color=BAD)).arrange(RIGHT, buff=0.4),
        ).arrange(DOWN, buff=0.35, aligned_edge=LEFT).next_to(src, DOWN, buff=0.6)
        self.say("So mul quietly computes an add, and div computes an exclusive or. Six times seven "
                 "gives thirteen. No error, no trap, just a wrong answer.",
                 LaggedStart(*[FadeIn(w, shift=RIGHT * 0.2) for w in wrong], lag_ratio=0.4), run_time=2)
        self.say("That is why, until now, we always compiled with march equals RV32I. The compiler "
                 "must never use an instruction your CPU does not really have.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What M will buy you")
        hdr = ["program", "instructions", "", "pipelined cycles", ""]
        data, cols = [], []
        for n, i1, i2, c1, c2 in RESULTS:
            data.append([n, f"{i1:,} → {i2:,}", f"{i1 / i2:.1f}×", f"{c1:,} → {c2:,}", f"{c1 / c2:.1f}×"])
            cols.append([None, None, GOOD, None, GOOD])
        tbl = self.table(["program", "instructions  rv32i → rv32im", "", "cycles  rv32i → rv32im", ""],
                         data, [2.2, 4.0, 1.2, 4.0, 1.2], size=20, colors=cols, row_h=0.6)
        tbl.next_to(self._title_mob, DOWN, buff=0.5)
        foot = T("measured in simulation, with a one-cycle multiply and divide in EX", size=18,
                 color=DIM).to_edge(DOWN, buff=0.5)
        self.note("| program | instructions rv32i | rv32im | cycles rv32i | rv32im |\n|---|---|---|---|---|\n"
                  + "\n".join(f"| {n} | {i1:,} | {i2:,} | {c1:,} | {c2:,} |" for n, i1, i2, c1, c2 in RESULTS))
        self.say("How much does it help? These are your own C programs from course two, compiled "
                 "both ways and run in simulation, with a multiply and divide unit that takes one "
                 "cycle.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.15), FadeIn(foot), run_time=2)
        self.say("Programs that hardly multiply barely change. strings is only ten percent faster.",
                 Indicate(tbl.body[1], color=ACCENT, scale_factor=1.02))
        self.say("But primes, which uses the remainder operator in its inner loop, goes from "
                 "eighteen thousand instructions to under three thousand. More than seven times "
                 "faster, from one new feature.", Indicate(tbl.body[5], color=GOOD, scale_factor=1.03))
        self.say("Keep the word one-cycle in mind. A fast divider is expensive, and in lesson six we "
                 "will see what a realistic divider costs and still keep most of this gain.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What changes in the CPU")
        cols_ = [("IF", "fetch", "no change"), ("ID", "control unit", "+ MulDiv bit"),
                 ("EX", "ALU", "+ mul/div unit\n+ result mux"), ("MEM", "data memory", "no change"),
                 ("WB", "write back", "no change")]
        stage = VGroup()
        for s, what, chg in cols_:
            changed = not chg.startswith("no")
            b_ = block(f"{s}\n{what}", 2.2, 1.3, color=SC[s], size=19)
            c_ = T(chg, size=17, color=ACCENT if changed else DIM)
            stage.add(VGroup(b_, c_).arrange(DOWN, buff=0.25))
        stage.arrange(RIGHT, buff=0.35).shift(UP * 0.7)
        hz = block("hazard unit: + stall while dividing", 7.0, 0.7, color=BAD, size=19)
        hz.next_to(stage, DOWN, buff=0.7)
        self.say("What has to change in your design? Less than you might think. Fetch, memory and "
                 "write back stay exactly as they are.", LaggedStart(*[FadeIn(s_) for s_ in stage],
                                                                   lag_ratio=0.15), run_time=1.5)
        self.say("Decode needs one new control bit that says: this is a multiply or divide. Execute "
                 "gets a new unit next to the ALU, and a mux that picks which result goes on.",
                 Indicate(stage[1], color=ACCENT, scale_factor=1.04), Indicate(stage[2], color=ACCENT,
                                                                             scale_factor=1.04))
        self.say("And because a good divider needs many cycles, the hazard unit learns a new trick: "
                 "hold the pipeline while the divider works. That is the most interesting part, in "
                 "lesson seven.", FadeIn(hz, shift=UP * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The plan for this course")
        plan = bullet_list([
            "2  Binary multiplication, signed and unsigned",
            "3  Shift-and-add and array multipliers",
            "4  Fast multipliers: Booth, Wallace trees, DSP blocks",
            "5  Binary division and the RISC-V rules",
            "6  Divider circuits: restoring, non-restoring, SRT, Newton",
            "7  M in your pipeline: modules and signals",
            "8  Verilog patterns, testing, and your steps",
        ], size=24, bullet="").next_to(self._title_mob, DOWN, buff=0.5)
        self.say("Here is the plan. First the arithmetic itself: how multiplication works in "
                 "binary, and the circuits that do it, from the simplest to the fastest.",
                 LaggedStart(*[FadeIn(p) for p in plan[:3]], lag_ratio=0.3), run_time=1.5)
        self.say("Then the same for division, including the special rules RISC-V has for dividing "
                 "by zero.", LaggedStart(*[FadeIn(p) for p in plan[3:5]], lag_ratio=0.3))
        self.say("And finally your pipeline: which modules change, which signals connect where, the "
                 "Verilog patterns you will need, and how we test it. You will write the RTL "
                 "yourself, as before.", LaggedStart(*[FadeIn(p) for p in plan[5:]], lag_ratio=0.3))
        self.clear_all()

        self.outro([
            "RISC-V = a base (I) plus optional extensions; M adds multiply and divide.",
            "8 R-type instructions: opcode 0110011, funct7 0000001, funct3 picks the operation.",
            "Without M, gcc calls libgcc: about 60 instructions per divide.",
            "Today your CPU would compute mul as add, so we compile with rv32i.",
            "Changes: one control bit, a unit in EX, a mux, and a divider stall.",
        ], next_title="Binary multiplication, signed and unsigned")
