"""Lesson 6 - Control hazards: branches and jumps."""

from common import *


class L6_ControlHazards(Lesson):
    lesson_id = "06"
    lesson_title = "Control hazards: branches and jumps"
    video_name = "06_control_hazards"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("When is the next instruction not PC + 4?")
        self.say("Fetch always grabs the next instruction at PC plus 4. That is right most of the "
                 "time, but not after a taken branch or a jump. Then the next instruction lives "
                 "somewhere else.")
        prog = ["beq  x1, x2, L", "add  x5, x6, x7", "sub  x8, x9, x10", "L: or  x11, x1, x2"]
        ch = PipeChart(prog, 8, cell_w=1.0, cell_h=0.7, label_w=3.6, size=18, label_size=20)
        ch.place(UP * 1.0)
        self.play(FadeIn(ch))
        b = ch.stage_cells(1, 1)
        self.play(FadeIn(b))
        self.say("Here is a beq that jumps to label L. Where is the decision made? In execute: "
                 "the ALU subtracts x1 minus x2 and checks the zero flag, and the branch target "
                 "adder computes PC plus offset. Both in cycle 3.",
                 Indicate(b[2], color=ACCENT, scale_factor=1.1), run_time=1.5)
        wrong = VGroup(ch.cell(2, 2, "IF", SC["IF"]), ch.cell(2, 3, "ID", SC["ID"]),
                       ch.cell(3, 3, "IF", SC["IF"]))
        self.say("But the fetch stage did not wait. In cycles 2 and 3 it already fetched the add "
                 "and the sub, the instructions right after the branch.",
                 LaggedStart(*[FadeIn(w) for w in wrong], lag_ratio=0.4), run_time=1.5)
        x = VGroup(*[Cross(w, stroke_color=BAD, stroke_width=4) for w in wrong])
        self.say("If the branch is taken, these two should never have run! In the single-cycle "
                 "CPU this problem did not exist, because the branch was finished before the "
                 "next fetch. This is called a control hazard.", Create(x))
        self.play(FadeOut(VGroup(b, wrong, x)))

        # ------------------------------------------------------------------
        self.chapter("Option 1: always wait")
        st = VGroup(ch.stage_cells(1, 1), ch.bubble(2, 2, "stall"), ch.bubble(2, 3, "stall"),
                    ch.stage_cells(4, 4))
        self.say("Simple option: after every branch, stop fetching until we know. That costs "
                 "two cycles for every branch, taken or not. Too slow.", FadeIn(st))
        self.play(FadeOut(st))

        # ------------------------------------------------------------------
        self.chapter("Option 2: predict not taken, flush if wrong")
        self.say("Better option: guess. We guess that the branch is not taken, and keep fetching "
                 "at PC plus 4 as usual. If the guess is right, we lose nothing at all.")
        nt = VGroup(ch.stage_cells(1, 1), ch.stage_cells(2, 2), ch.stage_cells(3, 3))
        ok = T("not taken: the guess was right, no cycles lost", size=22, color=GOOD).next_to(ch, DOWN, buff=0.4)
        self.say("Not taken: the add and the sub were exactly the right instructions. Perfect.",
                 FadeIn(nt), FadeIn(ok))
        self.play(FadeOut(nt), FadeOut(ok))

        tk1 = VGroup(ch.stage_cells(1, 1), ch.cell(2, 2, "IF", SC["IF"]), ch.cell(2, 3, "ID", SC["ID"]),
                     ch.cell(3, 3, "IF", SC["IF"]))
        self.say("Taken: at the end of cycle 3 the branch says: wrong guess, go to L.", FadeIn(tk1))
        fl = VGroup(*[ch.bubble(2, c, "flush") for c in (4, 5, 6)],
                    *[ch.bubble(3, c, "flush") for c in (4, 5)])
        tgt = ch.stage_cells(4, 4)
        self.say("So in cycle 4 we flush the two wrong instructions: we turn them into bubbles by "
                 "clearing the IF slash ID and ID slash EX registers. They never reach memory or "
                 "write back, so they cannot do any damage.", FadeIn(fl))
        self.say("At the same time, the PC is loaded with the branch target, and the correct "
                 "instruction at L is fetched in cycle 4.", FadeIn(tgt))
        pen = T("taken branch costs 2 cycles (the branch penalty)", size=22, color=BAD).next_to(ch, DOWN, buff=0.4)
        self.say("Cost of a taken branch: two lost cycles. This is called the branch penalty.", FadeIn(pen))
        self.say("Jumps, jal and jalr, are always taken, so in this simple design they always pay "
                 "the two cycles as well. jalr is handled the same way, only its target comes "
                 "from the ALU.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The hardware for flushing")
        dp = Datapath()
        self.play(FadeIn(VGroup(*dp.regions.values(), dp.base, *dp.regs.values())), run_time=1)
        t = dp.wires["target"].copy().set_color(ACCENT).set_stroke(width=5)
        self.say("In hardware, the branch decision moves to execute. Your controller decides the "
                 "branch in the same module as decoding; now that small case statement on funct3 "
                 "and the zero flag must use the execute-stage copies: funct3E and ZeroE. "
                 "It produces PCSrcE.", Indicate(dp.parts["alu"], color=ACCENT))
        self.say("PCSrcE selects PCTargetE as the next PC, through this long wire back to the PC "
                 "multiplexer.", Create(t), run_time=1.5)
        fd = T("FlushD", size=18, color=BAD, weight=BOLD).next_to(dp.regs["IF/ID"], DOWN, buff=0.05)
        fe = T("FlushE", size=18, color=BAD, weight=BOLD).next_to(dp.regs["ID/EX"], DOWN, buff=0.05)
        self.say("And the hazard unit gets two more outputs. FlushD clears IF slash ID, FlushE "
                 "clears ID slash EX.",
                 dp.regs["IF/ID"].rect.animate.set_stroke(BAD, 5), dp.regs["ID/EX"].rect.animate.set_stroke(BAD, 5),
                 FadeIn(fd), FadeIn(fe))
        code = VGroup(
            M("PCSrcE = (BranchE & BranchTakenE) | JumpE;", size=19),
            M("FlushD = PCSrcE;", size=19, color=GOOD),
            M("FlushE = lwStall | PCSrcE;", size=19, color=GOOD),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.12)
        bg = BackgroundRectangle(code, color=BG, fill_opacity=0.95, buff=0.2)
        VGroup(bg, code).to_corner(DR, buff=0.2)
        self.say("Only three lines of logic. FlushE is also used by the load stall from the "
                 "last lesson, so the two conditions are OR-ed together.", FadeIn(bg), FadeIn(code))
        self.note("```verilog\n"
                  "PCSrcE = (BranchE & BranchTakenE) | JumpE;  // decided in Execute\n"
                  "FlushD = PCSrcE;                             // clear IF/ID\n"
                  "FlushE = lwStall | PCSrcE;                   // clear ID/EX\n```")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What will it cost on your benchmark?")
        mix = [("ALU (R and I)", 41.0), ("load", 16.0), ("store", 14.2), ("branch", 13.5), ("jump", 15.3)]
        rows = VGroup()
        for i, (n, p) in enumerate(mix):
            col = ACCENT if n in ("branch", "jump", "load") else WIRE
            r = Rectangle(width=p * 0.12, height=0.38, fill_color=col, fill_opacity=0.85, stroke_width=0)
            r.move_to([-2.5 + p * 0.06, 2.0 - i * 0.5, 0])
            lab = T(n, size=18).move_to([-2.7, 2.0 - i * 0.5, 0], aligned_edge=RIGHT)
            v = T(f"{p:.1f} %", size=18, color=DIM).next_to(r, RIGHT, buff=0.12)
            rows.add(VGroup(lab, r, v))
        cap = T("instruction mix of your 5 benchmark programs (logs/benchmark_report.txt)", size=17,
                color=DIM).next_to(rows, UP, buff=0.25)
        self.say("Now we can estimate the cost with your own benchmark numbers. This is the "
                 "instruction mix your benchmark measured over all five programs.",
                 FadeIn(cap), LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in rows], lag_ratio=0.2))
        calc = VGroup(
            M("CPI = 1", size=20),
            M("    + 0.153 x 2          jumps, always 2 cycles      = 0.31", size=20),
            M("    + 0.135 x 0.61 x 2   branches, 61% taken          = 0.16", size=20),
            M("    + up to 0.16 x 1     loads followed by a use     <= 0.16", size=20),
            M("    = about 1.5", size=22, color=ACCENT),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.12).next_to(rows, DOWN, buff=0.5)
        for c in calc[1:4]:
            c.shift(RIGHT * 0.66)
        calc[4].shift(RIGHT * 0.66)
        self.say("Jumps are 15 percent of instructions and each costs 2 cycles. Branches are 13.5 "
                 "percent, about 61 percent of them are taken, and each taken one costs 2. Loads "
                 "are 16 percent, and some of them are followed by a use, costing 1.",
                 LaggedStart(*[FadeIn(c) for c in calc[:4]], lag_ratio=0.3), run_time=2)
        self.say("Together: a CPI of about one and a half. So the pipeline needs about one and a "
                 "half cycles per instruction instead of one.", FadeIn(calc[4]))
        self.play(FadeOut(rows), FadeOut(cap), calc.animate.to_edge(UP, buff=1.0))
        perf = VGroup(
            M("time = instructions x CPI x clock period", size=24, color=FG),
            M("single-cycle:  N x 1.0 x 26.4 ns = N x 26.4 ns", size=22),
            M("pipelined:     N x 1.5 x  9 ns   = N x 13.5 ns   (if Fmax ~ 3x)", size=22, color=GOOD),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.2).next_to(calc, DOWN, buff=0.6)
        self.say("Is that bad? No! Remember the formula: time equals number of instructions, "
                 "times CPI, times clock period.", FadeIn(perf[0]))
        self.say("If pipelining makes your clock about three times faster, say 9 nanoseconds "
                 "instead of 26.4, then even with a CPI of 1.5 the program runs about twice as "
                 "fast. These are estimates; your make bench run will give the real numbers.",
                 FadeIn(perf[1]), FadeIn(perf[2]), run_time=1.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Better tricks, for later")
        tips = bullet_list([
            "Decide branches in ID instead of EX: penalty 1 cycle instead of 2",
            "Static prediction: guess backward branches (loops) taken",
            "Dynamic prediction: remember what each branch did last time (2-bit counters)",
            "Branch target buffer: know the target already in fetch",
        ], size=24).shift(DOWN * 0.1)
        self.say("Real processors fight this penalty with clever tricks: deciding branches earlier, "
                 "and branch predictors that remember what each branch did last time. They are "
                 "great next projects, but first get the simple version working.",
                 LaggedStart(*[FadeIn(t, shift=RIGHT * 0.2) for t in tips], lag_ratio=0.4), run_time=3)
        self.clear_all()

        self.outro([
            "Control hazard: we fetch before the branch is decided.",
            "Predict not taken: keep fetching PC + 4.",
            "Taken branch or jump: flush IF/ID and ID/EX, load PCTargetE.",
            "FlushD = PCSrcE,  FlushE = lwStall | PCSrcE.",
            "Estimated CPI about 1.5, but a much faster clock: overall a win.",
        ], next_title="The Verilog recipe, step by step")
