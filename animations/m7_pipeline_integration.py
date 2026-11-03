"""Course 3, lesson 7 - M in your pipeline: modules and signals."""
from m_common import *


def wave(levels, x0, y, step, color, h=0.32):
    """A digital waveform: levels is a string of '0'/'1', one per cycle."""
    pts = []
    for i, lv in enumerate(levels):
        yy = y + (h if lv == "1" else 0)
        if pts and abs(pts[-1][1] - yy) > 1e-6:
            pts.append((x0 + i * step, yy))
        if not pts:
            pts.append((x0, yy))
        pts.append((x0 + (i + 1) * step, yy))
    v = VMobject(stroke_color=color, stroke_width=3)
    v.set_points_as_corners([[p[0], p[1], 0] for p in pts])
    return v


class M7_PipelineIntegration(MLesson):
    lesson_id = "07"
    lesson_title = "M in your pipeline: modules and signals"
    video_name = "m7_pipeline_integration"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Which stage?")
        st = VGroup(*[block(f"{s}\n{STAGE_NAME[s]}", 2.1, 1.2, color=SC[s], size=19) for s in STAGES]) \
            .arrange(RIGHT, buff=0.3).shift(UP * 0.8)
        self.say("Where in your pipeline should multiply and divide happen? Think about what they need and "
                 "what they produce.", FadeIn(st))
        why = bullet_list(["needs rs1 and rs2, after forwarding: available in EX",
                           "produces a value for rd, like an add: written back by WB",
                           "does not touch memory"], size=24).next_to(st, DOWN, buff=0.7)
        self.say("They need two register values, exactly like add. Those are ready in execute, after the "
                 "forwarding muxes. They produce a result for rd, exactly like add. So they belong in execute, "
                 "right next to the ALU.", LaggedStart(*[FadeIn(w_) for w_ in why], lag_ratio=0.3),
                 Indicate(st[2], color=SC["EX"], scale_factor=1.06), run_time=2)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Decode: one new control bit")
        src = self.code("""// controller.v: today it only sees funct7[5]
.funct7b5(InstrD[30])

// new: the whole funct7, and one more output
input  wire [6:0] funct7,         // InstrD[31:25]
output wire       MulDiv,         // 1 = mul/div/rem instruction

assign MulDiv = (op == 7'b0110011) && (funct7 == 7'b0000001);""", lang="verilog", size=19, max_h=4.2)
        self.note("```verilog\n// controller.v\ninput  wire [6:0] funct7,   // InstrD[31:25]\noutput wire       MulDiv,\n"
                  "assign MulDiv = (op == 7'b0110011) && (funct7 == 7'b0000001);\n```")
        self.say("Start in decode. Your controller only receives bit five of funct7 today. It needs all seven "
                 "bits, so that it can recognise funct7 equals 0000001.", FadeIn(src))
        self.say("Then one comparison makes the new control bit. Call it MulDiv: one for any of the eight M "
                 "instructions. Everything else the main decoder already does for R-type stays the same: "
                 "RegWrite is one, ALUSrc is zero, ResultSrc picks the ALU result.",
                 Create(self.mark(src, "assign MulDiv", color=ACCENT)))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("ID/EX: carry it to execute")
        old = M("today:  regE_ctrl  floprc #(16)\n  d = { RegWriteD, ResultSrcD, MemWriteD, ALUSrcD,\n"
                "        ALUControlD, BranchD, JumpD, JalrD, InstrD[14:12] }", size=20, color=DIM)
        new = M("new:    regE_ctrl  #(17)\n  d = { ..., InstrD[14:12], MulDivD }\n"
                "  q = { ..., funct3E,       MulDivE }", size=20, color=ACCENT)
        VGroup(old, new).arrange(DOWN, buff=0.6, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.8)
        self.say("The bit is needed in execute, so it travels through the ID/EX register with the other "
                 "control signals. Your regE_ctrl is sixteen bits wide. It becomes seventeen.", FadeIn(old), FadeIn(new))
        f3 = T("funct3E already reaches EX (your branch unit uses it): it selects which of the 8 operations",
               size=21, color=GOOD).to_edge(DOWN, buff=1.0)
        self.say("Good news: funct3 already travels to execute, because your branch unit needs it. So funct3E "
                 "will select which of the eight operations to do. No other new signal is needed in decode.",
                 FadeIn(f3))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Execute: a unit next to the ALU")
        fa = mux_shape(1.0, 0.32).move_to([-5.2, 1.3, 0])
        fb = mux_shape(1.0, 0.32).move_to([-5.2, -1.0, 0])
        fal = T("forward A", size=15, color=DIM).next_to(fa, DOWN, buff=0.1)
        fbl = T("forward B", size=15, color=DIM).next_to(fb, DOWN, buff=0.1)
        alu = alu_shape(1.4, 0.8, "ALU").move_to([-1.6, 1.9, 0])
        mul = block("multiplier\n(1 cycle)", 2.0, 0.9, color=MCAND, size=17).move_to([-1.6, 0.35, 0])
        div = block("divider\n(32+ cycles)", 2.0, 0.9, color=MPLIER, size=17).move_to([-1.6, -1.2, 0])
        rmux = mux_shape(2.6, 0.4).move_to([1.6, 0.35, 0])
        reg = Rectangle(width=0.26, height=5.0, stroke_color=ACCENT, stroke_width=2.5, fill_color="#3a3320",
                        fill_opacity=1).move_to([3.6, 0.3, 0])
        regl = T("EX/MEM", size=16, color=ACCENT).next_to(reg, UP, buff=0.1)
        ws = VGroup(
            wire((-5.04, 1.3), (-3.8, 1.3), (-3.8, 2.25), (-2.0, 2.25)),        # SrcA -> ALU
            wire((-3.8, 1.3), (-3.8, 0.55), (-2.6, 0.55)),                       # SrcA -> mul
            wire((-3.8, 0.55), (-3.8, -1.0), (-2.6, -1.0)),                      # SrcA -> div
            wire((-5.04, -1.0), (-4.3, -1.0), (-4.3, 0.15), (-2.6, 0.15)),       # B -> mul
            wire((-4.3, -1.0), (-4.3, -1.4), (-2.6, -1.4)),                      # B -> div
            wire((-4.3, 0.15), (-4.3, 1.55), (-2.0, 1.55)),                      # B -> ALU (via SrcB mux)
            wire((-1.2, 1.9), (0.6, 1.9), (0.6, 1.2), (1.4, 1.2)),               # ALU -> mux
            wire((-0.6, 0.35), (1.4, 0.35)),                                     # mul -> mux
            wire((-0.6, -1.2), (0.6, -1.2), (0.6, -0.5), (1.4, -0.5)),           # div -> mux
            wire((1.8, 0.35), (3.47, 0.35)),                                     # mux -> EX/MEM
        )
        sa = M("SrcA", size=17, color=MCAND).next_to(fa, UP, buff=0.12)
        sb = M("WriteDataE", size=17, color=MPLIER).next_to(fb, UP, buff=0.12)
        out = M("ExResultE", size=17, color=ACCENT).move_to([2.6, 0.65, 0])
        sel = VGroup(M("MulDivE", size=16, color=ACCENT), M("funct3E[2]", size=16, color=ACCENT)) \
            .arrange(DOWN, buff=0.05).next_to(rmux, DOWN, buff=0.15)
        f3l = M("funct3E", size=16, color=DIM).move_to([-1.6, -2.1, 0])
        self.say("Now the heart of it, the execute stage. The two forwarding muxes deliver rs1 and rs2: "
                 "SrcA and WriteDataE. Today they feed only the ALU.",
                 FadeIn(fa), FadeIn(fb), FadeIn(fal), FadeIn(fbl), FadeIn(alu), Create(ws[0]), Create(ws[5]),
                 FadeIn(sa), FadeIn(sb))
        self.say("Add the multiplier and the divider next to the ALU, fed by the same two values. Use "
                 "WriteDataE, the forwarded rs2, not SrcB, which can be an immediate. funct3E tells both units "
                 "which operation to do.", FadeIn(mul), FadeIn(div), *[Create(ws[i]) for i in (1, 2, 3, 4)],
                 FadeIn(f3l), run_time=1.5)
        self.say("A new mux after them picks the result. If MulDivE is zero, the ALU result as before. If it "
                 "is one, funct3E bit two tells multiply from divide: zero means a mul, one means div or rem.",
                 FadeIn(rmux), *[Create(ws[i]) for i in (6, 7, 8)], FadeIn(sel), run_time=1.5)
        self.say("The chosen value, call it ExResultE, goes into the EX/MEM register in the place where "
                 "ALUResultE goes today. From there on, the pipeline cannot tell a multiply from an add.",
                 Create(ws[9]), FadeIn(reg), FadeIn(regl), FadeIn(out))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Forwarding works unchanged")
        ch = PipeChart(["mul x5, x1, x2", "add x6, x5, x3"], 6, cell_w=1.1, cell_h=0.62, label_w=3.4, size=18)
        ch.place([0.3, 1.2, 0])
        self.add(ch)
        cells = [ch.stage_cells(1, 1), ch.stage_cells(2, 2)]
        self.say("What about hazards? Take a multiply, and an add that needs its result right away.",
                 FadeIn(ch), FadeIn(cells[0]), FadeIn(cells[1]))
        arr = Arrow(ch.pos(1, 4) + DOWN * 0.15, ch.pos(2, 4) + UP * 0.15 + LEFT * 0.1, buff=0.05, color=ACCENT,
                    stroke_width=4)
        txt = T("ForwardAE = 10: the product comes from the EX/MEM register,\nin the ALUResult slot, exactly like an add result",
                size=21, color=ACCENT).next_to(ch, DOWN, buff=0.6)
        self.say("In cycle four the add is in execute and the mul is in memory. Its product sits in the EX/MEM "
                 "register, in the slot where an ALU result would be. Your hazard unit already forwards from "
                 "there. Nothing to change.", GrowArrow(arr), FadeIn(txt))
        self.say("So a one-cycle multiply is free: one new control bit, one new unit, one new mux. The divider "
                 "is the hard part.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The divider holds execute")
        ch = PipeChart(["div x5, x1, x2", "add x6, x5, x3", "or  x7, x1, x2"], 11, cell_w=0.92, cell_h=0.58,
                       label_w=3.3, size=16)
        ch.place([0.2, 1.0, 0])
        self.add(ch)
        D = 5                                             # EX cycles for the div in this picture
        div_cells = VGroup(ch.cell(1, 1, "IF", SC["IF"]), ch.cell(1, 2, "ID", SC["ID"]),
                           *[ch.cell(1, 3 + k, "EX", SC["EX"], opacity=0.85 if k == D - 1 else 0.45) for k in range(D)],
                           ch.cell(1, 3 + D, "MEM", SC["MEM"]), ch.cell(1, 4 + D, "WB", SC["WB"]))
        add_cells = VGroup(ch.cell(2, 2, "IF", SC["IF"]),
                           *[ch.cell(2, 3 + k, "ID", SC["ID"], opacity=0.85 if k == D - 1 else 0.3) for k in range(D)],
                           ch.cell(2, 3 + D, "EX", SC["EX"]), ch.cell(2, 4 + D, "MEM", SC["MEM"]),
                           ch.cell(2, 5 + D, "WB", SC["WB"]))
        or_cells = VGroup(*[ch.cell(3, 3 + k, "IF", SC["IF"], opacity=0.85 if k == D - 1 else 0.3) for k in range(D)],
                          ch.cell(3, 3 + D, "ID", SC["ID"]), ch.cell(3, 4 + D, "EX", SC["EX"]),
                          ch.cell(3, 5 + D, "MEM", SC["MEM"]), ch.cell(3, 6 + D, "WB", SC["WB"]))
        cap = T("(a 5-cycle divide, so the chart fits; yours takes about 34)", size=18, color=DIM).next_to(ch, UP, buff=0.15)
        self.say("Now a divide. Its result needs many cycles, so the divide has to stay in execute until the "
                 "divider is done. Here I drew a five-cycle divider so that the chart fits on the screen.",
                 FadeIn(ch), FadeIn(cap), FadeIn(div_cells), run_time=1.5)
        self.say("Everything behind it must wait too. The add stays in decode, and the or stays in fetch, "
                 "exactly like a load-use stall, only longer.", FadeIn(add_cells), FadeIn(or_cells))
        bub = T("and MEM gets a bubble every waiting cycle", size=21, color=BAD).next_to(ch, DOWN, buff=0.5)
        self.say("And the stage after execute must not see a half-finished divide. While the divide waits, a "
                 "bubble, a do-nothing, goes into memory every cycle. When the divider is done, the divide "
                 "moves on, and the add gets the quotient through normal forwarding.", FadeIn(bub))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The hazard unit: two new outputs")
        EQS = ["divStall = DivE & ~DivDone", "StallF   = lwStall | divStall", "StallD   = lwStall | divStall",
               "StallE   = divStall                (new)", "FlushM   = divStall                (new)",
               "FlushE   = lwStall | PCSrcE        (unchanged)"]
        eqs = VGroup(
            M("divStall = DivE & ~DivDone", size=24, color=ACCENT),
            M("StallF   = lwStall | divStall", size=24),
            M("StallD   = lwStall | divStall", size=24),
            M("StallE   = divStall                (new)", size=24, color=MPLIER),
            M("FlushM   = divStall                (new)", size=24, color=BAD),
            M("FlushE   = lwStall | PCSrcE        (unchanged)", size=24, color=DIM),
        ).arrange(DOWN, buff=0.22, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.5).shift(LEFT * 0.5)
        self.note("Hazard unit with the divider stall:\n\n```\n" + "\n".join(EQS) + "\n```\n\n"
                  "`DivE` = MulDivE & funct3E[2] (a div/divu/rem/remu is in EX).")
        self.say("In the hazard unit this becomes a handful of equations. divStall is one while a divide is in "
                 "execute and the divider is not done yet. DivE means MulDivE and funct3E bit two.", FadeIn(eqs[0]))
        self.say("While divStall is one, fetch and decode freeze. You already have StallF and StallD for "
                 "loads: just OR the divider in.", FadeIn(eqs[1]), FadeIn(eqs[2]))
        self.say("Two outputs are new. StallE freezes the ID/EX register, so the divide stays in execute. "
                 "FlushM clears the EX/MEM register, which is the bubble.", FadeIn(eqs[3]), FadeIn(eqs[4]))
        self.say("FlushE needs no change. A load-use stall cannot happen while a divide sits in execute, "
                 "because the instruction in execute is not a load. And PCSrcE is zero, because it is not a "
                 "branch either.", FadeIn(eqs[5]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Registers that need new ports")
        hdr = ["register", "today", "needs", "connected to"]
        rows = [["regE (ID/EX data)", "floprc", "an enable", "en = ~StallE"],
                ["regE_ctrl", "floprc #(16)", "an enable, +1 bit", "en = ~StallE"],
                ["regM (EX/MEM data)", "flopr", "a clear", "clear = FlushM"],
                ["regM_ctrl", "flopr #(8)", "a clear", "clear = FlushM"]]
        colors = [[None, DIM, MPLIER, ACCENT], [None, DIM, MPLIER, ACCENT], [None, DIM, BAD, ACCENT], [None, DIM, BAD, ACCENT]]
        tbl = self.table(hdr, rows, [3.6, 2.4, 3.0, 3.0], size=22, colors=colors, mono_cols=(1, 3), row_h=0.66) \
            .next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Those two new signals need somewhere to go. Your ID/EX registers are floprc today: they can "
                 "clear, but not hold. They need an enable, driven by not StallE.", FadeIn(tbl.header),
                 Create(tbl.rule), FadeIn(tbl.body[0]), FadeIn(tbl.body[1]))
        self.say("Your EX/MEM registers are plain flopr today: they cannot clear. They need a clear input, "
                 "driven by FlushM.", FadeIn(tbl.body[2]), FadeIn(tbl.body[3]))
        tip = T("you already wrote both kinds: flopenrc (IF/ID) and floprc (ID/EX)", size=22, color=GOOD) \
            .to_edge(DOWN, buff=0.7)
        self.say("You already have both kinds of flip-flop. flopenrc, with enable and clear, is your IF/ID "
                 "register. floprc is your ID/EX register. It is mostly a matter of swapping module names.",
                 FadeIn(tip))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The divider handshake")
        x0, step, n = -3.4, 0.42, 20
        names = ["clk", "DivE", "start", "busy", "DivDone", "divStall"]
        cols = [DIM, MPLIER, GOOD, ACCENT, PROD, BAD]
        lv = {"clk": None,
              "DivE": "0" + "1" * 18 + "0",
              "start": "0" + "1" + "0" * 18,
              "busy": "00" + "1" * 16 + "00",
              "DivDone": "0" * 18 + "1" + "0",
              "divStall": "0" + "1" * 17 + "00"}
        g = VGroup()
        for i, (nm, c) in enumerate(zip(names, cols)):
            y = 2.0 - i * 0.82
            lab = M(nm, size=20, color=c).move_to([x0 - 0.3, y + 0.15, 0], aligned_edge=RIGHT)
            if nm == "clk":
                w_ = wave("01" * n, x0, y, step / 2, c, h=0.32)
            else:
                w_ = wave(lv[nm], x0, y, step, c)
            g.add(VGroup(lab, w_))
        gap = T("… 32 cycles …", size=18, color=DIM).move_to([x0 + step * 10, -3.0, 0])
        self.say("How does the divider talk to the pipeline? With a small handshake, the same idea as the "
                 "state machine from lesson three.", FadeIn(g[0]), FadeIn(g[1]))
        self.say("When a divide reaches execute, DivE goes high. In that first cycle the divider sees start, "
                 "copies its operands, and becomes busy.", FadeIn(g[2]), FadeIn(g[3]))
        self.say("After the last step, DivDone is high for exactly one cycle, with the result. divStall is DivE "
                 "and not DivDone, so the stall ends right in that cycle, and the divide moves on to memory.",
                 FadeIn(g[4]), FadeIn(g[5]), FadeIn(gap))
        warn = T("copy the operands at start: the forwarding sources move on while you wait!", size=22,
                 color=BAD).to_edge(DOWN, buff=0.3)
        self.say("One trap. The operands are valid in the first cycle only. If an operand was forwarded from "
                 "the memory stage, that instruction leaves the pipeline while the divide waits. So the divider "
                 "must copy both operands into its own registers when start comes.", FadeIn(warn))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("All the new signals")
        hdr = ["signal", "width", "from", "to"]
        rows = [["funct7", "7", "InstrD[31:25]", "controller"],
                ["MulDivD / MulDivE", "1", "controller", "regE_ctrl → EX mux"],
                ["funct3E", "3", "regE_ctrl (exists)", "multiplier, divider, mux"],
                ["MulResE, DivResE", "32", "the two units", "result mux"],
                ["ExResultE", "32", "result mux", "regM (replaces ALUResultE)"],
                ["DivE, DivDone", "1", "EX", "hazard unit"],
                ["StallE", "1", "hazard unit", "regE, regE_ctrl enable"],
                ["FlushM", "1", "hazard unit", "regM, regM_ctrl clear"]]
        colors = [[ACCENT, DIM, None, None] for _ in rows]
        tbl = self.table(hdr, rows, [3.6, 1.2, 3.4, 4.4], size=21, colors=colors, mono_cols=(0,), row_h=0.56) \
            .next_to(self._title_mob, DOWN, buff=0.45)
        self.note("| signal | width | from | to |\n|---|---|---|---|\n" + "\n".join("| " + " | ".join(r) + " |" for r in rows))
        self.say("Here is every new signal in one table, with where it comes from and where it goes. Keep this "
                 "next to you while you write the RTL.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.15), run_time=3)
        self.say("Notice what is not in the table: nothing in fetch, nothing in memory, nothing in write back, "
                 "and no change to forwarding.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Cases to think through")
        cases = bullet_list([
            "div, then an instruction that uses its result",
            "two divides back to back",
            "lw, then a div that uses the loaded value (load-use stall first)",
            "div, then a taken branch right behind it",
            "mul right after a div, and a div right after a mul",
            "divide by zero, and 0x8000_0000 / -1, inside the pipeline",
        ], size=24).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Before you write any code, think these cases through on paper, cycle by cycle, with the "
                 "chart from before. Each one tests a different corner of the stall logic.",
                 LaggedStart(*[FadeIn(c) for c in cases], lag_ratio=0.25), run_time=3)
        self.say("Two divides back to back is a good example. The second one arrives in execute in the cycle "
                 "after the first leaves. DivDone must be low again by then, or the second divide would not "
                 "start.", Indicate(cases[1], color=ACCENT, scale_factor=1.03))
        self.say("The test programs in the next lesson contain every one of these cases.")
        self.clear_all()

        self.outro([
            "M lives in EX, next to the ALU, fed by SrcA and WriteDataE.",
            "Decode: MulDiv = (op == 0110011) && (funct7 == 0000001); carry it in regE_ctrl.",
            "A result mux picks ALU, multiplier or divider; forwarding is unchanged.",
            "Divider: divStall = DivE & ~DivDone; new StallE and FlushM.",
            "ID/EX gets an enable, EX/MEM gets a clear; copy the operands at start.",
        ], next_title="Verilog patterns, testing, and your steps")
