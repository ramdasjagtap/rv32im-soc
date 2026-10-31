"""Lesson 1 - Why do we need a pipelined CPU?"""

from common import *

# textbook stage delays (Patterson & Hennessy), in picoseconds
DELAY = {"IF": 200, "ID": 100, "EX": 200, "MEM": 200, "WB": 100}


class L1_WhyPipeline(Lesson):
    lesson_id = "01"
    lesson_title = "Why do we need a pipelined CPU?"
    video_name = "01_why_pipeline"

    def construct(self):
        self.intro()
        dp = Datapath()
        P, W = dp.parts, dp.wires

        # ------------------------------------------------------------------
        self.chapter("The CPU you already built")
        self.say("This is the CPU you built: a single-cycle RISC-V processor. "
                 "Single-cycle means that every instruction starts and finishes inside "
                 "one tick of the clock.", FadeIn(dp.base), run_time=2)
        self.say("Before we change anything, let us name the parts, because we will "
                 "talk about them all the time.")
        tour = [
            ("pc", "The PC, the program counter, holds the address of the instruction we are running."),
            ("imem", "The instruction memory gives us the 32-bit instruction stored at that address."),
            ("add4", "This adder computes PC plus 4, the address of the next instruction."),
            ("ctrl", "The control unit looks at the opcode and decides what every other part must do."),
            ("rf", "The register file holds the 32 registers, x0 to x31. It reads the two source registers."),
            ("ext", "The extend unit builds the 32-bit immediate from the bits inside the instruction."),
            ("alu", "The ALU does the math: add, subtract, compare, shift."),
            ("addt", "This second adder computes the branch target: PC plus the immediate."),
            ("dmem", "The data memory is used only by loads and stores."),
            ("resmux", "And this multiplexer picks which value is written back into the register file."),
        ]
        for key, line in tour:
            box = SurroundingRectangle(P[key], color=ACCENT, buff=0.08, corner_radius=0.05)
            self.say(line, Create(box), run_time=0.6)
            self.play(FadeOut(box), run_time=0.3)

        # ------------------------------------------------------------------
        self.chapter("Following one instruction: lw")
        instr = M("lw  x5, 8(x6)", size=26, color=ACCENT).to_corner(UR, buff=0.35).shift(DOWN * 0.55)
        tracker = ValueTracker(0)
        anchor = np.array([-6.7, 2.95, 0])
        clock = always_redraw(lambda: VGroup(
            T("time used:", size=22, color=DIM),
            T(f"{int(round(tracker.get_value()))} ps", size=30, color=ACCENT, weight=BOLD))
            .arrange(RIGHT, buff=0.2).move_to(anchor, aligned_edge=LEFT))
        self.say("Let us follow one instruction: load word, l w x5, 8 of x6. "
                 "It reads x6, adds 8, reads data memory at that address and puts the "
                 "value into x5. It is the longest trip any instruction makes.",
                 FadeIn(instr), FadeIn(clock))
        self.say("We will use simple textbook numbers for how long each part takes, "
                 "measured in picoseconds. One picosecond is a millionth of a millionth of a second.")

        tok = Dot(radius=0.11, color=ACCENT).move_to(dp.pt(-5.95, 0.4))
        self.play(FadeIn(tok, scale=2), run_time=0.4)
        legs = [
            ("IF", [(-5.95, 0.4), (-4.85, 0.4)], "imem",
             "Step one, fetch: the PC goes into the instruction memory and the instruction comes out. 200 picoseconds."),
            ("ID", [(-4.85, 0.4), (-3.4, 0.4), (-3.4, 0.9), (-2.3, 0.9)], "rf",
             "Step two, decode: the control unit decodes it and the register file reads x6. 100 picoseconds."),
            ("EX", [(-2.3, 0.8), (0.3, 0.8), (0.3, 0.65), (1.0, 0.4)], "alu",
             "Step three, execute: the ALU adds x6 plus 8 to make the memory address. 200 picoseconds."),
            ("MEM", [(1.0, 0.2), (3.55, 0.2)], "dmem",
             "Step four, memory: the data memory reads the word at that address. 200 picoseconds."),
            ("WB", [(3.55, 0.2), (5.55, 0.2), (5.55, 0.0), (6.2, 0.0), (6.2, -2.9), (-3.2, -2.9),
                    (-3.2, -0.4), (-2.6, -0.4)], "rf",
             "Step five, write back: the value travels back and is written into x5. 100 picoseconds."),
        ]
        total = 0
        for stage, pts, key, line in legs:
            total += DELAY[stage]
            hl = P[key].rect.copy().set_stroke(SC[stage], 6).set_fill(opacity=0)
            self.say(line,
                     MoveAlongPath(tok, dp.route(*pts)),
                     tok.animate.set_color(SC[stage]),
                     tracker.animate.set_value(total),
                     FadeIn(hl), run_time=1.6)
            self.play(FadeOut(hl), run_time=0.3)
        self.play(FadeOut(tok))
        clock.clear_updaters()
        box = SurroundingRectangle(clock, color=ACCENT, buff=0.12)
        self.say("Add it up: 800 picoseconds. So the clock period must be at least 800 "
                 "picoseconds. If the clock ticked any faster, the load would not have "
                 "finished when the next tick arrives, and x5 would get garbage.", Create(box))
        self.play(FadeOut(box))

        # ------------------------------------------------------------------
        self.chapter("The slowest instruction sets the clock")
        self.play(FadeOut(dp.base), FadeOut(instr), FadeOut(clock))
        scale = 0.0085
        rows = [("lw   (load)", ["IF", "ID", "EX", "MEM", "WB"]),
                ("sw   (store)", ["IF", "ID", "EX", "MEM"]),
                ("add  (R-type)", ["IF", "ID", "EX", "WB"]),
                ("beq  (branch)", ["IF", "ID", "EX"])]
        x0, y0 = -3.6, 2.0
        legend = VGroup(*[VGroup(Square(0.22, fill_color=SC[s], fill_opacity=1, stroke_width=0),
                                 T(STAGE_NAME[s], size=18)).arrange(RIGHT, buff=0.1) for s in STAGES])
        legend.arrange(RIGHT, buff=0.4).to_edge(DOWN, buff=0.45)
        self.play(FadeIn(legend))
        bars, wastes = VGroup(), VGroup()
        for i, (name, stages) in enumerate(rows):
            y = y0 - i * 1.15
            lab = M(name, size=22).move_to([x0 - 0.3, y, 0], aligned_edge=RIGHT)
            segs, x = VGroup(), x0
            for s in stages:
                wdt = DELAY[s] * scale
                segs.add(Rectangle(width=wdt, height=0.55, fill_color=SC[s], fill_opacity=0.9,
                                   stroke_color=BG, stroke_width=2).move_to([x + wdt / 2, y, 0]))
                x += wdt
            ps = sum(DELAY[s] for s in stages)
            val = T(f"{ps} ps", size=20).next_to(segs, RIGHT, buff=0.15)
            bars.add(VGroup(lab, segs, val))
            if ps < 800:
                wd = (800 - ps) * scale
                wr = Rectangle(width=wd, height=0.55, stroke_color=BAD, stroke_width=2,
                               fill_color=BAD, fill_opacity=0.15).move_to([x + wd / 2, y, 0])
                wt = T(f"waits {800 - ps} ps", size=18, color=BAD).move_to(wr)
                wastes.add(VGroup(wr, wt))
        self.say("Different instructions need different parts of the CPU. A load uses all five steps.",
                 FadeIn(bars[0][0]), LaggedStart(*[GrowFromEdge(r, LEFT) for r in bars[0][1]], lag_ratio=0.3),
                 FadeIn(bars[0][2]))
        self.say("A store does not write a register: 700 picoseconds. An add does not touch "
                 "data memory: 600. A branch only compares two registers: 500.",
                 *[FadeIn(b) for b in bars[1:]], lag=0.4)
        line800 = DashedLine([x0 + 800 * scale, y0 + 0.6, 0], [x0 + 800 * scale, y0 - 4.1, 0],
                             color=ACCENT)
        clk_lab = T("clock period = 800 ps", size=20, color=ACCENT).next_to(line800, UP, buff=0.05)
        self.say("But a clock has only one speed. It must be slow enough for the slowest "
                 "instruction, the load. So every instruction gets 800 picoseconds.",
                 Create(line800), FadeIn(clk_lab))
        self.say("The store, the add and the branch finish early and then simply wait for "
                 "the clock. That waiting time is wasted.",
                 *[FadeIn(w) for w in wastes], *[FadeOut(b[2]) for b in bars[1:]])
        self.say("This is the first problem of a single-cycle CPU: the clock is set by the "
                 "single worst path in the whole design, even if that path is rarely used.")

        # ------------------------------------------------------------------
        self.chapter("Your own benchmark says the same")
        self.play(*[FadeOut(m) for m in [bars, wastes, line800, clk_lab, legend]])
        hdr = T("make bench, Intel Cyclone IV (Quartus)", size=24, color=DIM).shift(UP * 2.3)
        big = VGroup(T("min clock period  26.4 ns", size=34, weight=BOLD),
                     T("Fmax  37.9 MHz", size=34, weight=BOLD, color=ACCENT)).arrange(DOWN, buff=0.25)
        big.next_to(hdr, DOWN, buff=0.4)
        self.say("Now look at the real numbers your own benchmark measured. On the Cyclone 4 "
                 "FPGA, your CPU needs a clock period of 26.4 nanoseconds, so the maximum "
                 "clock frequency is only 37.9 megahertz.", FadeIn(hdr), FadeIn(big))
        chain_names = [("instruction\nmemory", "IF"), ("register\nfile", "ID"), ("SrcB mux", "EX"),
                       ("ALU", "EX"), ("data\nmemory", "MEM"), ("result\nmux", "WB"),
                       ("register\nfile", "WB")]
        chain = VGroup(*[block(n, 1.45, 0.85, color=SC[s], size=16) for n, s in chain_names])
        chain.arrange(RIGHT, buff=0.32).next_to(big, DOWN, buff=0.8)
        arrows = VGroup(*[Arrow(chain[i].get_right(), chain[i + 1].get_left(), buff=0.03,
                                stroke_width=3, max_tip_length_to_length_ratio=0.5, color=WIRE)
                          for i in range(len(chain) - 1)])
        cp = T("critical path reported by Quartus", size=20, color=DIM).next_to(chain, DOWN, buff=0.3)
        self.say("And this is the critical path Quartus reported: instruction memory, register "
                 "file, SrcB mux, ALU, data memory, result mux, and back into the register file.",
                 LaggedStart(*[FadeIn(c, shift=RIGHT * 0.2) for c in chain], lag_ratio=0.15),
                 Create(arrows), FadeIn(cp), run_time=3)
        self.say("That is exactly the load path we just traced by hand. Your CPU runs every "
                 "add and every branch at the speed of a load.")
        self.play(*[FadeOut(m) for m in [hdr, big, chain, arrows, cp]])

        # ------------------------------------------------------------------
        self.chapter("Most of the hardware is idle")
        self.play(FadeIn(dp.base))
        self.say("There is a second, hidden problem. Watch which parts are busy while the "
                 "load runs. A part lights up only while it is actually working.")
        order = [("IF", ["pc", "imem", "add4", "pcmux"]), ("ID", ["ctrl", "rf", "ext"]),
                 ("EX", ["srcb", "alu", "addt"]), ("MEM", ["dmem"]), ("WB", ["resmux", "rf"])]
        allparts = VGroup(*P.values())
        self.play(allparts.animate.set_opacity(0.25), run_time=0.6)
        for s, keys in order:
            grp = VGroup(*[P[k] for k in keys])
            lab = T(f"{STAGE_NAME[s]} busy, everything else idle", size=22, color=SC[s]).to_edge(DOWN, buff=0.25)
            self.play(grp.animate.set_opacity(1), *[P[k].rect.animate.set_stroke(SC[s], 5) for k in keys],
                      FadeIn(lab), run_time=0.5)
            self.wait(0.8)
            self.play(grp.animate.set_opacity(0.25), *[P[k].rect.animate.set_stroke(WIRE, 2.5) for k in keys],
                      FadeOut(lab), run_time=0.4)
        self.say("See it? While the data memory works, the instruction memory, the register "
                 "file and the ALU do nothing. Each part is busy only for a small slice of "
                 "the 800 picoseconds, and idle for the rest.")
        self.play(allparts.animate.set_opacity(1), run_time=0.5)
        self.say("It is like a restaurant with one cook who takes your order, cooks the food, "
                 "serves it and washes the plate, and only then takes the next order. "
                 "The stove stands cold while the plate is being washed.")

        # ------------------------------------------------------------------
        self.chapter("The big idea")
        idea = T("What if every part worked on a DIFFERENT instruction\nat the same time?",
                 size=32, color=ACCENT, weight=BOLD).to_edge(DOWN, buff=0.35)
        bg = BackgroundRectangle(idea, color=BG, fill_opacity=0.9, buff=0.15)
        self.say("So here is the big idea. What if every part worked on a different instruction "
                 "at the same time? While the data memory handles one instruction, the ALU "
                 "could already work on the next one, and the instruction memory could fetch "
                 "the one after that.", FadeIn(bg), Write(idea))
        self.say("That idea is called pipelining. It does not make one instruction faster, "
                 "but it lets many more instructions finish every second.")
        self.clear_all()

        self.outro([
            "Single-cycle: every instruction finishes in one clock cycle (CPI = 1).",
            "The clock period must fit the slowest instruction, the load: 800 ps.",
            "Faster instructions (add, branch) just wait. That time is wasted.",
            "Each hardware part is busy only for a small part of the cycle.",
            "Pipelining keeps every part busy, each on a different instruction.",
        ], next_title="What is pipelining?")
