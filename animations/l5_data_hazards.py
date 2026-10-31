"""Lesson 5 - Data hazards: forwarding and stalling."""

from common import *


def arrow_between(ch, a, b, color, start_edge=DOWN, end_edge=UP):
    p0 = ch.pos(*a) + start_edge * ch.ch * 0.3
    p1 = ch.pos(*b) + end_edge * ch.ch * 0.3
    return Arrow(p0, p1, buff=0, color=color, stroke_width=5, max_tip_length_to_length_ratio=0.18,
                 tip_length=0.18)


class L5_DataHazards(Lesson):
    lesson_id = "05"
    lesson_title = "Data hazards: forwarding and stalls"
    video_name = "05_data_hazards"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Instructions that depend on each other")
        prog = ["add  x1, x2, x3", "sub  x4, x1, x5", "or   x6, x1, x7", "and  x8, x1, x9",
                "xor  x10, x1, x11"]
        ch = PipeChart(prog, 9, cell_w=0.95, cell_h=0.66, label_w=3.4, size=18, label_size=20)
        ch.place(UP * 1.0)
        cells = VGroup(*[ch.stage_cells(r + 1, r + 1) for r in range(5)])
        self.say("Real programs are full of instructions that need the result of an earlier "
                 "instruction. Here, add writes x1, and the next four instructions all read x1.",
                 FadeIn(ch), LaggedStart(*[FadeIn(c) for c in cells], lag_ratio=0.2), run_time=2)
        x1s = VGroup(*[SurroundingRectangle(ch.labels[i], color=ACCENT, buff=0.04) for i in range(5)])
        self.play(Create(x1s), run_time=0.8)
        self.play(FadeOut(x1s))
        wb = SurroundingRectangle(cells[0][4], color=ACCENT, buff=0.03)
        self.say("When does x1 really get its new value? Only in write back, in cycle 5.",
                 Create(wb))
        reads = [(2, 3), (3, 4), (4, 5), (5, 6)]
        rboxes = VGroup(*[SurroundingRectangle(cells[r - 1][1], color=WIRE, buff=0.03) for r, c in reads])
        self.say("And when do the others read x1? In decode, when they read the register file: "
                 "cycles 3, 4, 5 and 6.", Create(rboxes))
        cols = [BAD, BAD, "#ffa726", GOOD]
        arrs = VGroup(*[arrow_between(ch, (1, 5), rc, col) for rc, col in zip(reads, cols)])
        self.say("Draw an arrow from where x1 is written to where it is read. The sub and the or "
                 "read x1 in cycles 3 and 4. That is before cycle 5. Their arrows go backwards "
                 "in time! They would read the old x1. The xor, in cycle 6, is fine.",
                 LaggedStart(*[GrowArrow(a) for a in arrs], lag_ratio=0.3), run_time=2)
        name = T("This is a data hazard (read after write)", size=26, color=BAD, weight=BOLD)
        name.to_edge(DOWN, buff=0.5)
        self.say("This is called a data hazard: an instruction wants to read a value that "
                 "an older instruction has not written yet. In the single-cycle CPU it could "
                 "never happen, because each instruction was completely finished before the next began.",
                 Write(name))
        self.play(FadeOut(name))

        # ------------------------------------------------------------------
        self.chapter("Fix 0: write first, read second")
        self.say("Look at the and instruction first. It reads x1 in cycle 5, the very same cycle "
                 "in which add writes it. Who wins?", Indicate(arrs[2], color=ACCENT))
        wave = VGroup()
        clk_pts = [(-3, -2.3), (-1.5, -2.3), (-1.5, -1.3), (0, -1.3), (0, -2.3), (1.5, -2.3),
                   (1.5, -1.3), (3, -1.3)]
        clk = VMobject(stroke_color=ACCENT, stroke_width=3).set_points_as_corners(
            [np.array([x, y, 0]) for x, y in clk_pts])
        clab = T("clk", size=20, color=ACCENT).next_to(clk, LEFT, buff=0.2)
        h1 = T("write (WB)", size=20, color=SC["WB"]).move_to([-0.75, -2.65, 0])
        h2 = T("read (ID)", size=20, color=SC["ID"]).move_to([0.75, -2.65, 0])
        bar = Line([0, -1.1, 0], [0, -2.9, 0], color=WIRE, stroke_width=1)
        cyc5 = T("cycle 5", size=18, color=DIM).move_to([0, -0.95, 0])
        fe = T("falling edge: write", size=16, color=SC["WB"]).move_to([0, -3.05, 0])
        h1.move_to([-0.75, -1.8, 0])
        h2.move_to([0.75, -1.8, 0])
        wave = VGroup(clk, clab, h1, h2, cyc5, fe)
        wave.shift(DOWN * 0.5)
        bg = BackgroundRectangle(wave, color=BG, fill_opacity=1, buff=0.15)
        self.say("Your register file writes on the rising clock edge, at the end of the cycle. "
                 "So during cycle 5 the and still reads the old value.")
        self.say("The trick from Harris and Harris: write on the falling edge instead, in the "
                 "middle of the cycle. The write happens in the first half, the read sees the "
                 "new value in the second half.", FadeIn(bg), Create(clk), FadeIn(clab),
                 FadeIn(h1), FadeIn(h2), FadeIn(cyc5), FadeIn(fe), run_time=2)
        code = M("always @(negedge clk)   // was: posedge", size=20, color=GOOD).next_to(bg, RIGHT, buff=0.3)
        if code.get_right()[0] > 7:
            code.next_to(bg, UP, buff=0.1)
        self.say("In Verilog that is one word in regfile.v: negedge instead of posedge. Now the and "
                 "is safe.", FadeIn(code), arrs[2].animate.set_color(GOOD))
        self.play(FadeOut(VGroup(bg, wave, code)))

        # ------------------------------------------------------------------
        self.chapter("Fix 1: just wait (stall)")
        self.say("For the sub and the or, the simplest fix is to wait: hold them in decode until "
                 "the add has written x1. Every waiting cycle puts a bubble, an empty slot, into "
                 "the pipeline. A compiler could also insert nop instructions to do the same.")
        ch2 = PipeChart(["add  x1, x2, x3", "(bubble)", "(bubble)", "sub  x4, x1, x5"], 8,
                        cell_w=0.8, cell_h=0.5, label_w=3.0, size=15, label_size=17)
        ch2.place(DOWN * 2.3)
        c2 = VGroup(ch2.stage_cells(1, 1), *[ch2.bubble(r, c) for r in (2, 3) for c in range(r, r + 5)],
                    ch2.stage_cells(4, 4))
        bg2 = BackgroundRectangle(ch2, color=BG, fill_opacity=1, buff=0.15)
        self.say("It works, but it is slow: two lost cycles after every instruction that "
                 "produces a value for its neighbour, and that happens all the time.",
                 FadeIn(bg2), FadeIn(ch2), FadeIn(c2))
        self.play(FadeOut(VGroup(bg2, ch2, c2)))

        # ------------------------------------------------------------------
        self.chapter("Fix 2: forwarding")
        self.play(FadeOut(arrs[3]), FadeOut(wb), FadeOut(rboxes))
        ex = SurroundingRectangle(cells[0][2], color=ACCENT, buff=0.03)
        self.say("Think again. When is x1 actually computed? Not in write back. The ALU computes "
                 "x2 plus x3 in the execute stage, in cycle 3. Write back only copies it into the "
                 "register file later.", Create(ex))
        f1 = arrow_between(ch, (1, 3), (2, 4), GOOD, start_edge=RIGHT * 0.9 + DOWN * 0.4,
                           end_edge=LEFT * 0.9 + UP * 0.4)
        f2 = arrow_between(ch, (1, 4), (3, 5), GOOD, start_edge=DOWN, end_edge=UP)
        self.say("In cycle 4, the sub needs x1 at its ALU input. And at that moment the answer is "
                 "sitting right there, in the EX slash MEM register. So instead of waiting, we "
                 "build a short-cut wire that sends it straight back to the ALU. This is called "
                 "forwarding, or bypassing.",
                 FadeOut(arrs[0]), GrowArrow(f1), run_time=1.5)
        self.say("In cycle 5, the or needs x1 at its ALU input. By then the add is in write back "
                 "and the value is in the MEM slash WB register. A second short-cut sends it back "
                 "from there.", FadeOut(arrs[1]), GrowArrow(f2), run_time=1.5)
        self.say("Both arrows now point forward in time. No waiting at all!")
        self.play(*[FadeOut(m) for m in [ch, cells, ex, f1, f2, arrs[2]]])

        # ---- the forwarding hardware ----
        self.chapter("The forwarding hardware")
        hw = self.forwarding_diagram()
        self.say("Here is the execute stage, zoomed in. Without forwarding, the ALU inputs come "
                 "only from the ID slash EX register: the values read from the register file.",
                 FadeIn(hw["base"]), run_time=1.5)
        self.say("We add a three-input multiplexer in front of each ALU input. Input zero zero: "
                 "the normal register value.", FadeIn(hw["muxes"]), run_time=1)
        self.say("Input one zero: ALUResultM, the result of the instruction one step ahead, "
                 "taken from the EX slash MEM register.", Create(hw["fwdM"]), run_time=1.5)
        self.say("Input zero one: ResultW, the result of the instruction two steps ahead, "
                 "coming from the write back stage.", Create(hw["fwdW"]), run_time=1.5)
        self.say("Who controls these muxes? A new small block called the hazard unit. It produces "
                 "two select signals, ForwardAE and ForwardBE.", FadeIn(hw["hz"]), run_time=1)
        self.say("Example: sub is in execute and add is one step ahead in memory. The hazard "
                 "unit selects ALUResultM, and the right value flows into the ALU.",
                 ShowPassingFlash(hw["fwdM"][0][0].copy().set_stroke(ACCENT, 8), time_width=0.5),
                 run_time=2)
        self.play(FadeOut(hw["all"]))

        self.chapter("The forwarding rule")
        rule = VGroup(
            M("if      (Rs1E == RdM  &&  RegWriteM  &&  Rs1E != 0)", size=19),
            M("ForwardAE = 2'b10;   // from MEM stage", size=19, color=GOOD),
            M("else if (Rs1E == RdW  &&  RegWriteW  &&  Rs1E != 0)", size=19),
            M("ForwardAE = 2'b01;   // from WB stage", size=19, color=GOOD),
            M("else        ForwardAE = 2'b00;   // register file", size=19, color=DIM),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.16).shift(UP * 1.2)
        rule[1].shift(RIGHT * 1.4)
        rule[3].shift(RIGHT * 1.4)
        self.say("Here is the whole rule for ALU input A, in Verilog. Rs1E is the source register "
                 "of the instruction in execute.", FadeIn(rule, shift=UP * 0.2))
        self.note("```verilog\n"
                  "if      ((Rs1E == RdM) && RegWriteM && (Rs1E != 0)) ForwardAE = 2'b10; // from MEM\n"
                  "else if ((Rs1E == RdW) && RegWriteW && (Rs1E != 0)) ForwardAE = 2'b01; // from WB\n"
                  "else                                                ForwardAE = 2'b00; // register file\n"
                  "// ForwardBE: the same, with Rs2E\n```")
        parts = [
            ("Rs1E == RdM", "First condition: the instruction in memory writes the very register "
                            "we want to read."),
            ("RegWriteM", "Second: it really writes a register. A store or a branch also has bits "
                          "in the rd field, but they mean nothing."),
            ("Rs1E != 0", "Third: the register is not x0. x0 is always zero, even if some instruction "
                          "tries to write it."),
            ("else if", "Why check memory before write back? If both stages write x1, the one in "
                        "memory is newer, so its value wins."),
        ]
        for key, line in parts:
            hit = None
            for r in rule:
                if key.replace(" ", "") in r.text.replace(" ", ""):
                    hit = r
                    break
            box = SurroundingRectangle(hit, color=ACCENT, buff=0.06) if hit else VGroup()
            self.say(line, Create(box))
            self.play(FadeOut(box), run_time=0.3)
        sameB = T("ForwardBE is the same, with Rs2E. That's the whole forwarding unit!", size=22,
                  color=ACCENT).next_to(rule, DOWN, buff=0.6)
        self.say("For ALU input B, copy the same rule and use Rs2E. That is the entire forwarding "
                 "unit. Note that Rs1 and Rs2 must now also travel into the ID slash EX register.",
                 FadeIn(sameB))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The one case forwarding cannot fix: load-use")
        prog = ["lw   x1, 0(x2)", "add  x3, x1, x4"]
        ch = PipeChart(prog, 7, cell_w=1.0, cell_h=0.7, label_w=3.3, size=18, label_size=20)
        ch.place(UP * 1.6)
        cl = VGroup(ch.stage_cells(1, 1), ch.stage_cells(2, 2))
        self.say("Forwarding has one weak spot: loads. Here a load writes x1 and the very next "
                 "instruction uses x1.", FadeIn(ch), FadeIn(cl))
        bad = arrow_between(ch, (1, 4), (2, 4), BAD, start_edge=DOWN * 0.2 + RIGHT * 0.6,
                            end_edge=UP * 0.2 + LEFT * 0.6)
        self.say("A load gets its value from data memory, so the value exists only at the end of "
                 "the memory stage, cycle 4. But the add needs it at the start of its execute "
                 "stage, also cycle 4. We would have to send the data back in time. Impossible.",
                 Indicate(cl[0][3], color=ACCENT), GrowArrow(bad), run_time=1.5)
        self.play(FadeOut(VGroup(ch, cl, bad)))

        ch = PipeChart(["lw   x1, 0(x2)", "(bubble)", "add  x3, x1, x4", "or   x5, x6, x7"], 9,
                       cell_w=0.95, cell_h=0.62, label_w=3.3, size=17, label_size=19)
        ch.place(UP * 1.1)
        ch.labels[1].set_color(DIM)
        lwc = ch.stage_cells(1, 1)
        addc = VGroup(ch.cell(3, 2, "IF", SC["IF"]), ch.cell(3, 3, "ID", SC["ID"]),
                      ch.cell(3, 4, "ID", SC["ID"], opacity=0.35, text_color=FG),
                      ch.cell(3, 5, "EX", SC["EX"]), ch.cell(3, 6, "MEM", SC["MEM"]),
                      ch.cell(3, 7, "WB", SC["WB"]))
        orc = VGroup(ch.cell(4, 3, "IF", SC["IF"]), ch.cell(4, 4, "IF", SC["IF"], opacity=0.35, text_color=FG),
                     ch.cell(4, 5, "ID", SC["ID"]), ch.cell(4, 6, "EX", SC["EX"]),
                     ch.cell(4, 7, "MEM", SC["MEM"]), ch.cell(4, 8, "WB", SC["WB"]))
        bub = VGroup(*[ch.bubble(2, c, t) for c, t in [(4, "nop"), (5, "nop"), (6, "nop")]])
        self.say("The only fix is to wait one cycle. This is called a stall.",
                 FadeIn(ch), FadeIn(lwc), FadeIn(addc[:2]), FadeIn(orc[:1]))
        self.say("In cycle 4, the add stays in decode, and the or stays in fetch. They simply "
                 "repeat their stage. A bubble, which does nothing, goes into execute instead.",
                 FadeIn(addc[2]), FadeIn(orc[1]), FadeIn(bub[0]), run_time=1.2)
        good = arrow_between(ch, (1, 4), (3, 5), GOOD)
        self.say("One cycle later the load has its data, and normal forwarding from the write "
                 "back stage delivers it to the add just in time.",
                 FadeIn(addc[3:]), FadeIn(orc[2:]), FadeIn(bub[1:]), GrowArrow(good), run_time=1.5)

        how = VGroup(
            M("lwStall = LoadE && (Rs1D == RdE || Rs2D == RdE);", size=19),
            M("StallF  = lwStall;  // PC keeps its value", size=19, color=GOOD),
            M("StallD  = lwStall;  // IF/ID keeps its value", size=19, color=GOOD),
            M("FlushE  = lwStall;  // ID/EX cleared = bubble", size=19, color=GOOD),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.14).to_edge(DOWN, buff=0.35)
        self.say("The hazard unit detects it like this: if the instruction in execute is a load, "
                 "and its destination is a source of the instruction in decode, then stall.",
                 FadeIn(how[0]))
        self.note("```verilog\n"
                  "lwStall = LoadE && ((Rs1D == RdE) || (Rs2D == RdE)); // LoadE: ResultSrcE == 3'b001\n"
                  "StallF  = lwStall;   // PC register keeps its value\n"
                  "StallD  = lwStall;   // IF/ID register keeps its value\n"
                  "FlushE  = lwStall;   // ID/EX register is cleared -> bubble\n```")
        self.say("Stalling means three things. Turn off the enable of the PC register, so the same "
                 "instruction is fetched again. Turn off the enable of IF slash ID, so the add "
                 "stays in decode. And clear ID slash EX to zero. All control signals zero means "
                 "a bubble: no register write, no memory write.",
                 LaggedStart(*[FadeIn(h) for h in how[1:]], lag_ratio=0.5), run_time=2)
        self.say("In your design, the instruction in execute is a load when ResultSrcE equals "
                 "zero zero one. A good compiler can often hide this cost by moving an "
                 "unrelated instruction in between the load and its use.")
        self.clear_all()

        self.outro([
            "Data hazard: an instruction reads a register before an older one wrote it.",
            "Register file writes on the falling edge: same-cycle read is fine.",
            "Forwarding: send ALUResultM or ResultW straight back to the ALU inputs.",
            "Hazard unit compares Rs1E/Rs2E with RdM/RdW to set ForwardAE/BE.",
            "Load-use: stall 1 cycle (StallF, StallD, FlushE), then forward.",
        ], next_title="Control hazards: branches and jumps")

    # ----------------------------------------------------------------------
    def forwarding_diagram(self):
        g = {}

        def reg(x, name):
            r = Rectangle(width=0.26, height=5.0, stroke_color=ACCENT, stroke_width=2.5,
                          fill_color="#3a3320", fill_opacity=1).move_to([x, -0.1, 0])
            return VGroup(r, T(name, size=16, color=ACCENT).next_to(r, UP, buff=0.08))

        rE, rM, rW = reg(-5.2, "ID/EX"), reg(1.3, "EX/MEM"), reg(4.2, "MEM/WB")

        def mux3(y):
            m = Polygon([-0.2, 0.75, 0], [0.2, 0.55, 0], [0.2, -0.55, 0], [-0.2, -0.75, 0],
                        stroke_color=GOOD, stroke_width=3, fill_color=BOX, fill_opacity=1)
            m.move_to([-2.9, y, 0])
            labs = VGroup(*[T(t, size=12, color=DIM).move_to([-2.98, y + dy, 0])
                            for t, dy in [("00", 0.45), ("01", 0.0), ("10", -0.45)]])
            return VGroup(m, labs)

        mA, mB = mux3(1.0), mux3(-1.2)
        alu = alu_shape(2.6, 1.0, "ALU").move_to([-0.6, -0.1, 0])
        dmem = block("Data\nMemory", 1.1, 1.3, size=15).move_to([2.75, 0.7, 0])
        rmux = mux_shape(0.9, 0.28).move_to([5.3, -0.1, 0])

        def w(*pts, color=WIRE, width=2.5):
            return wire(*pts, color=color, width=width)

        base_w = VGroup(
            w((-5.07, 1.45), (-3.1, 1.45)), w((-5.07, -0.75), (-3.1, -0.75)),
            w((-2.7, 1.0), (-1.6, 1.0), (-1.6, 0.6), (-1.1, 0.6)),
            w((-2.7, -1.2), (-1.6, -1.2), (-1.6, -0.8), (-1.1, -0.8)),
            w((-0.1, -0.1), (1.17, -0.1)),
            w((1.43, -0.1), (1.8, -0.1), (1.8, 0.7), (2.2, 0.7)),
            w((3.3, 0.7), (4.07, 0.7)),
            w((1.8, -0.1), (4.07, -0.1)),
            w((4.33, 0.7), (4.8, 0.7), (4.8, 0.1), (5.16, 0.1)),
            w((4.33, -0.1), (4.8, -0.1), (4.8, -0.3), (5.16, -0.3)),
            w((5.44, -0.1), (6.4, -0.1)),
        )
        labels = VGroup(
            T("RD1E", size=15, color=DIM).move_to([-4.3, 1.65, 0]),
            T("RD2E", size=15, color=DIM).move_to([-4.3, -0.55, 0]),
            T("SrcAE", size=15, color=DIM).move_to([-2.1, 1.2, 0]),
            T("SrcBE", size=15, color=DIM).move_to([-2.1, -1.0, 0]),
            T("ALUResultE", size=15, color=DIM).move_to([0.55, 0.1, 0]),
            T("ResultW", size=15, color=DIM).move_to([6.0, 0.1, 0]),
        )
        g["base"] = VGroup(rE, rM, rW, base_w, alu, dmem, rmux, labels,
                           T("Execute", size=22, color=SC["EX"], weight=BOLD).move_to([-1.9, -3.2, 0]),
                           T("Memory", size=22, color=SC["MEM"], weight=BOLD).move_to([2.75, -3.2, 0]),
                           T("Write back", size=22, color=SC["WB"], weight=BOLD).move_to([5.4, -3.2, 0]))
        g["muxes"] = VGroup(mA, mB)
        fM = VGroup(
            w((1.8, -0.1), (1.8, -2.4), (-3.6, -2.4), (-3.6, 0.55), (-3.1, 0.55), color=SC["MEM"], width=3.5),
            w((-3.6, -1.65), (-3.1, -1.65), color=SC["MEM"], width=3.5),
            T("ALUResultM", size=16, color=SC["MEM"]).move_to([-0.8, -2.2, 0]),
        )
        fW = VGroup(
            w((6.0, -0.1), (6.0, -2.85), (-3.85, -2.85), (-3.85, 1.0), (-3.1, 1.0), color=SC["WB"], width=3.5),
            w((-3.85, -1.2), (-3.1, -1.2), color=SC["WB"], width=3.5),
            T("ResultW", size=16, color=SC["WB"]).move_to([1.2, -2.65, 0]),
        )
        g["fwdM"], g["fwdW"] = fM, fW
        hz = block("Hazard Unit", 1.9, 0.55, color=ACCENT, size=17).move_to([-2.9, 2.9, 0])
        sel = VGroup(
            DashedLine([-2.95, 2.62, 0], [-2.95, 1.72, 0], color=ACCENT),
            DashedLine([-2.3, 2.62, 0], [-2.3, 1.95, 0], color=ACCENT),
            DashedLine([-2.3, 1.95, 0], [-2.0, 1.95, 0], color=ACCENT),
            DashedLine([-2.0, 1.95, 0], [-2.0, -0.45, 0], color=ACCENT),
            DashedLine([-2.0, -0.45, 0], [-2.9, -0.45, 0], color=ACCENT),
            T("ForwardAE", size=14, color=ACCENT).move_to([-4.0, 2.2, 0]),
            T("ForwardBE", size=14, color=ACCENT).move_to([-1.35, 2.2, 0]),
        )
        g["hz"] = VGroup(hz, sel)
        g["all"] = VGroup(g["base"], g["muxes"], fM, fW, g["hz"])
        g["all"].shift(DOWN * 0.2)
        return g
