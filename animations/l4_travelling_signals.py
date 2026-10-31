"""Lesson 4 - Signals that must travel with the instruction."""

from common import *

CENTER = {s: (a + b) / 2 for s, (a, b) in REGION.items()}
TAG_Y = -2.45


class L4_TravellingSignals(Lesson):
    lesson_id = "04"
    lesson_title = "Signals that must travel with the instruction"
    video_name = "04_travelling_signals"

    def tag(self, text, color):
        t = M(text, size=13, color=color)
        r = RoundedRectangle(corner_radius=0.08, width=max(t.width + 0.2, 1.2), height=0.36,
                             stroke_color=color, stroke_width=2, fill_color=BG, fill_opacity=1)
        t.move_to(r)
        return VGroup(r, t)

    def chip(self, text, color):
        t = T(text, size=14, color=BG, weight=BOLD)
        r = RoundedRectangle(corner_radius=0.06, width=0.55, height=0.28, stroke_width=0,
                             fill_color=color, fill_opacity=1)
        t.move_to(r)
        return VGroup(r, t)

    def construct(self):
        self.intro()
        dp = Datapath()
        P, W = dp.parts, dp.wires
        self.chapter("Where we are")
        self.say("We cut the datapath into five stages with four pipeline registers. "
                 "But if you build exactly this, it will not work yet. Three kinds of "
                 "information still use plain wires that skip the registers. Let us find them.",
                 FadeIn(VGroup(*dp.regions.values(), dp.base, *dp.regs.values())), run_time=1.5)

        # ------------------------------------------------------------------
        self.chapter("Problem 1: the control signals")
        self.say("The control unit sits in decode. It looks at the opcode and produces signals "
                 "like ALUSrc, ALUControl, MemWrite, RegWrite and ResultSrc.",
                 Indicate(P["ctrl"], color=GOOD))
        users = [("srcb", "ALUSrc"), ("alu", "ALUControl"), ("dmem", "MemWrite"), ("resmux", "ResultSrc")]
        boxes = VGroup(*[SurroundingRectangle(P[k], color=GOOD, buff=0.06) for k, _ in users])
        labs = VGroup(*[T(n, size=14, color=GOOD).next_to(P[k], UP, buff=0.1) for k, n in users])
        self.say("But look where these signals are used: ALUSrc and ALUControl in execute, "
                 "MemWrite in memory, ResultSrc and RegWrite in write back.",
                 Create(boxes), FadeIn(labs))
        lw = self.tag("lw x1,0(x2)", ICOL[0]).move_to(dp.pt(CENTER["ID"], TAG_Y))
        add = self.tag("add x3,x4,x5", ICOL[1]).move_to(dp.pt(CENTER["ID"], TAG_Y))
        self.say("Suppose the load is in decode. The control unit says: memory read, write a register.",
                 FadeIn(lw))
        bad = T("control unit now decodes the add,\nbut the load in EX needs the load's signals!",
                size=18, color=BAD).move_to(dp.pt(2.4, -3.35))
        self.say("One cycle later, the load is in execute and needs its ALU signals. But the control "
                 "unit is already decoding the next instruction, the add. Its outputs now describe "
                 "the add, not the load. The load would be executed with the wrong signals.",
                 lw.animate.move_to(dp.pt(CENTER["EX"], TAG_Y)), FadeIn(add, shift=RIGHT * 0.3))
        self.play(FadeIn(bad), P["alu"].rect.animate.set_stroke(BAD, 5))
        self.wait(2)
        self.play(FadeOut(bad), FadeOut(boxes), FadeOut(labs), FadeOut(add),
                  P["alu"].rect.animate.set_stroke(WIRE, 2.5),
                  lw.animate.move_to(dp.pt(CENTER["ID"], TAG_Y)))

        self.say("The fix: decode once, in the decode stage, and then let the control signals "
                 "ride along with their instruction, through the pipeline registers, until the "
                 "stage that uses them.")
        chips = VGroup(self.chip("E", SC["EX"]), self.chip("M", SC["MEM"]), self.chip("W", SC["WB"]))
        legend = VGroup(
            T("E = execute signals: ALUSrc, ALUControl, Branch, Jump", size=17, color=SC["EX"]),
            T("M = memory signals: MemWrite", size=17, color=SC["MEM"]),
            T("W = write-back signals: RegWrite, ResultSrc", size=17, color=SC["WB"]),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.08).to_corner(DR, buff=0.15)
        lbg = BackgroundRectangle(legend, color=BG, fill_opacity=0.92, buff=0.1)

        def at(stage_x, n):
            ys = [2.18, 1.85, 1.52][3 - n:]
            return [dp.pt(stage_x, y) for y in ys]

        for c, p in zip(chips, at(-1.15, 3)):
            c.move_to(p)
        self.say("We sort the control signals into three bundles: E for execute, M for memory, "
                 "and W for write back.", FadeIn(chips, shift=RIGHT * 0.2), FadeIn(lbg), FadeIn(legend))

        flash = [r.rect.animate(rate_func=there_and_back).set_fill(ACCENT, 0.9) for r in dp.regs.values()]
        self.say("Clock edge: all three bundles are saved in ID slash EX together with the load. "
                 "In execute, the E bundle is used by the SrcB mux and the ALU. Its job is done.",
                 lw.animate.move_to(dp.pt(CENTER["EX"], TAG_Y)),
                 *[c.animate.move_to(p) for c, p in zip(chips, at(0.25, 3))], *flash)
        self.play(chips[0].animate.move_to(P["alu"].get_center()).scale(0.6).set_opacity(0), run_time=0.8)
        flash = [r.rect.animate(rate_func=there_and_back).set_fill(ACCENT, 0.9) for r in dp.regs.values()]
        self.say("Next edge: M and W move into EX slash MEM. The data memory uses M to decide "
                 "whether to write.",
                 lw.animate.move_to(dp.pt(CENTER["MEM"], TAG_Y)),
                 *[c.animate.move_to(p) for c, p in zip(chips[1:], at(3.55, 2))], *flash)
        self.play(chips[1].animate.move_to(P["dmem"].get_center()).scale(0.6).set_opacity(0), run_time=0.8)
        flash = [r.rect.animate(rate_func=there_and_back).set_fill(ACCENT, 0.9) for r in dp.regs.values()]
        self.say("Last edge: W arrives in write back, and tells the result mux what to pick and "
                 "the register file whether to write.",
                 lw.animate.move_to(dp.pt(CENTER["WB"], TAG_Y)),
                 chips[2].animate.move_to(at(5.6, 1)[0]), *flash)
        self.play(chips[2].animate.move_to(P["resmux"].get_center()).scale(0.6).set_opacity(0), run_time=0.8)
        self.say("So the control unit itself does not change at all. We only add flip-flops to "
                 "carry its outputs along. The bundles get smaller as they go, because each "
                 "stage takes what it needs.")
        self.play(FadeOut(lbg), FadeOut(legend), FadeOut(lw), FadeOut(chips))

        # ------------------------------------------------------------------
        self.chapter("Problem 2: the destination register rd")
        prog = [("and x12,x13,x14", "IF"), ("or x9,x10,x11", "ID"), ("sub x6,x7,x8", "EX"),
                ("add x3,x4,x5", "MEM"), ("lw x1,0(x2)", "WB")]
        tags = VGroup(*[self.tag(t, ICOL[4 - i]).move_to(dp.pt(CENTER[s], TAG_Y))
                        for i, (t, s) in enumerate(prog)])
        self.say("The second problem is sneaky, and almost everyone gets it wrong the first time. "
                 "Here is the pipeline in cycle five. The load is in write back, ready to write x1.",
                 FadeIn(tags))
        a3 = W["a3"].copy().set_color(BAD)
        self.say("Which register does the register file write? Its write address comes from "
                 "bits 11 to 7 of the instruction, through this short wire.",
                 Create(a3), Indicate(W["a3"], color=BAD))
        oops = T("rd = x9 (from the 'or' in decode!)", size=18, color=BAD).next_to(P["rf"], UP, buff=0.1)
        oops.shift(DOWN * 0.05)
        obg = BackgroundRectangle(oops, color=BG, fill_opacity=0.9)
        self.say("But in the pipeline, that wire comes out of IF slash ID, which holds the "
                 "instruction in decode: the or. So the load's data would be written into x9 "
                 "instead of x1. Wrong register! The or just gave the load its own address.",
                 FadeIn(obg), FadeIn(oops), Indicate(tags[1], color=BAD))
        self.wait(1)
        self.play(FadeOut(tags), FadeOut(obg), FadeOut(oops))

        rd_fwd = wire((-3.4, -1.6), (-3.4, -2.05), (5.25, -2.05), (5.25, -2.75), (-3.1, -2.75),
                      (-3.1, 0.2), (-3.0, 0.2), color=GOOD, width=3.5)
        rd_fwd.scale(DP_SCALE, about_point=ORIGIN).shift(DP_SHIFT)
        names = VGroup(*[T(n, size=14, color=GOOD).move_to(dp.pt(x, -2.27)) for n, x in
                         [("RdD", -2.6), ("RdE", 0.8), ("RdM", 3.55), ("RdW", 5.6)]])
        self.say("The fix: carry rd along with the instruction. Bits 11 to 7 go into ID slash EX, "
                 "then EX slash MEM, then MEM slash WB, and only that last copy, RdW, is used as "
                 "the write address.", FadeOut(a3), W["a3"].animate.set_opacity(0.15),
                 Create(rd_fwd), FadeIn(names), run_time=3)
        self.say("Now when the load reaches write back, the register file gets both the data and "
                 "the register number from the same instruction: write x1. Correct!")
        self.say("The same goes for RegWrite. The write enable and the write address and the "
                 "write data must all come from the write back stage.")

        # ------------------------------------------------------------------
        self.chapter("Problem 3: the PC travels too")
        pc_hl = W["pc_up"].copy().set_color(ACCENT).set_stroke(width=5)
        pcn = VGroup(*[T(n, size=14, color=ACCENT).move_to(dp.pt(x, 2.9)) for n, x in
                       [("PCF", -5.0), ("PCD", -2.3), ("PCE", 0.0)]])
        self.say("The third one: the branch target adder in execute computes PC plus immediate. "
                 "Which PC? Not the PC register; that already points two instructions further. "
                 "It must be the PC of the branch itself, so the PC also travels: PCF, PCD, PCE.",
                 Create(pc_hl), FadeIn(pcn), run_time=2)
        self.say("Likewise, jal and jalr write PC plus 4 into rd in write back. So PC plus 4 travels "
                 "all the way to the end: PCPlus4D, E, M, W.")
        self.play(FadeOut(pc_hl), FadeOut(pcn))

        # ------------------------------------------------------------------
        self.chapter("Naming signals by stage")
        self.play(*[FadeOut(m) for m in self.mobjects if m is not self._title_mob])
        rows = [
            ("single-cycle", "pipelined", ""),
            ("PC", "PCF  PCD  PCE", "travels to EX"),
            ("Instr", "InstrF  InstrD", "decoded in ID"),
            ("Instr[11:7]", "RdD  RdE  RdM  RdW", "write address in WB"),
            ("RegWrite", "RegWriteD  E  M  W", "used in WB"),
            ("MemWrite", "MemWriteD  E  M", "used in MEM"),
            ("ALUResult", "ALUResultE  M  W", "made in EX"),
            ("PCPlus4", "PCPlus4F  D  E  M  W", "for jal/jalr"),
        ]
        tbl = VGroup()
        for i, (a, b, c) in enumerate(rows):
            col = DIM if i == 0 else FG
            r = VGroup(M(a, size=19, color=col), M(b, size=19, color=ACCENT if i else col),
                       T(c, size=18, color=DIM))
            r[0].move_to([-5.4, 0, 0], aligned_edge=LEFT)
            r[1].move_to([-2.2, 0, 0], aligned_edge=LEFT)
            r[2].move_to([2.6, 0, 0], aligned_edge=LEFT)
            r.shift(UP * (2.3 - i * 0.55))
            tbl.add(r)
        self.say("With so many copies of the same signal, we need a naming rule. Harris and "
                 "Harris, the book your design follows, adds one letter at the end: F, D, E, M or "
                 "W, for the stage where that copy lives.", FadeIn(tbl[0]))
        self.say("For example, the instruction is InstrF in fetch and InstrD in decode. The "
                 "destination register is RdD, RdE, RdM and RdW.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in tbl[1:]], lag_ratio=0.25),
                 run_time=3)
        rule = T("Golden rule: logic in stage X uses only signals ending in X.", size=24,
                 color=GOOD, weight=BOLD).to_edge(DOWN, buff=0.5)
        self.say("This gives you a golden rule for debugging: logic in the execute stage may only "
                 "use signals that end in E. If you see an E signal mixed with a D signal in the "
                 "same expression, you probably found a bug. The only exceptions are the hazard "
                 "signals of the next two lessons.", Write(rule))
        self.clear_all()

        self.outro([
            "Control signals are decoded once in ID, then ride along in the registers.",
            "They are grouped by where they are used: E, M and W bundles.",
            "rd must travel to WB; the register file writes RdW, not Instr[11:7].",
            "PC travels to EX (branch target), PC + 4 travels to WB (jal/jalr).",
            "Name every signal by stage: F, D, E, M, W.",
        ], next_title="Data hazards and forwarding")
