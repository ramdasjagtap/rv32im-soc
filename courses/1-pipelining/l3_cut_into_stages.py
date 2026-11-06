"""Lesson 3 - Cutting the single-cycle datapath into five stages."""

from common import *

CENTER = {s: (a + b) / 2 for s, (a, b) in REGION.items()}


class L3_CutIntoStages(Lesson):
    lesson_id = "03"
    lesson_title = "Cutting the datapath into stages"
    video_name = "03_cut_into_stages"

    def construct(self):
        self.intro()
        dp = Datapath()
        P = dp.parts

        # ------------------------------------------------------------------
        self.chapter("Step 1: find the five stages")
        self.say("Here is your single-cycle datapath again. Our first job is only to look at it "
                 "and decide which part belongs to which stage. We do not change anything yet.",
                 FadeIn(dp.base), run_time=1.5)
        groups = {
            "IF": (["pcmux", "pc", "imem", "add4"],
                   "Fetch owns the PC, the PC multiplexer, the instruction memory and the plus-4 adder."),
            "ID": (["ctrl", "rf", "ext"],
                   "Decode owns the control unit, the register file read ports, and the extend unit."),
            "EX": (["srcb", "alu", "addt"],
                   "Execute owns the SrcB multiplexer, the ALU and the branch-target adder."),
            "MEM": (["dmem"], "Memory owns the data memory."),
            "WB": (["resmux"],
                   "Write back owns the result multiplexer, and the wire that goes back to the "
                   "register file to write the destination register."),
        }
        for s in STAGES:
            keys, line = groups[s]
            self.say(line, FadeIn(dp.regions[s]),
                     *[P[k].rect.animate.set_stroke(SC[s], 4) for k in keys], run_time=0.9)
        self.say("One special case: the register file is drawn in decode, but it is used twice. "
                 "Decode reads it, and write back writes it. Remember that; it will matter later.",
                 Indicate(P["rf"], color=ACCENT, scale_factor=1.08))

        # ------------------------------------------------------------------
        self.chapter("Step 2: why we cannot just overlap")
        self.say("Now, the naive idea: just start a new instruction every 200 picoseconds, without "
                 "changing any hardware. What goes wrong?")
        a = self.tag("add x3,x4,x5", ICOL[1]).move_to(dp.pt(1.0, -2.35))
        b = self.tag("sub x6,x7,x8", ICOL[2]).move_to(dp.pt(-5.5, -2.35))
        self.say("Say the add is in the ALU. Its numbers came from the register file through plain "
                 "wires.", FadeIn(a))
        self.say("Now we fetch the next instruction, a subtract. The instruction memory output "
                 "changes immediately.", FadeIn(b))
        flash = dp.route((-4.85, 0.4), (-3.4, 0.4), (-3.4, 0.9), (-2.3, 0.9), (-1.6, 0.8),
                         (0.3, 0.8), (0.3, 0.65), (0.8, 0.4)).set_stroke(BAD, 6)
        q = T("?!", size=40, color=BAD, weight=BOLD).move_to(P["alu"])
        self.say("A wire holds only one value at a time. The subtract's register numbers rush "
                 "through the register file and change the ALU inputs while the add is still "
                 "being computed. The add gets the wrong numbers. Everything mixes up.",
                 ShowPassingFlash(flash, time_width=0.6), run_time=1.5)
        self.play(FadeIn(q, scale=1.5), P["alu"].rect.animate.set_stroke(BAD, 5))
        self.say("We need something that holds each instruction's values steady while the "
                 "next instruction moves in behind it.")
        self.play(FadeOut(q), FadeOut(a), FadeOut(b), P["alu"].rect.animate.set_stroke(SC["EX"], 4))

        # ------------------------------------------------------------------
        self.chapter("Step 3: insert pipeline registers")
        self.say("That something is a register: a row of flip-flops, exactly like your PC "
                 "register, just much wider. A register changes its output only at the rising "
                 "edge of the clock. Between edges it holds its value perfectly still.")
        for name in REG_X:
            self.say(f"Between every two stages we place one. This one is called {name.replace('/', ' slash ')}.",
                     GrowFromEdge(dp.regs[name], DOWN), run_time=0.8)
        self.say("Now every wire that crosses from one stage to the next goes through a "
                 "register. Each stage works only on what is stored in the register on its "
                 "left, and puts its answer into the register on its right.")
        self.say("Think of trays between workers on an assembly line. A worker takes the part "
                 "from the tray in front of them, works on it, and puts it in the next tray. "
                 "When the bell rings, which is the clock edge, all trays move forward at once.")
        self.say("And notice: the PC register you already have is really the first pipeline "
                 "register. It feeds the fetch stage.", Indicate(P["pc"], color=ACCENT))

        # ------------------------------------------------------------------
        self.chapter("What is stored in each register?")
        dp.everything.save_state()
        self.play(dp.everything.animate.scale(0.55).to_edge(UP, buff=0.9), run_time=1)
        contents = {
            "IF/ID": ["instruction", "PC", "PC + 4"],
            "ID/EX": ["register value 1", "register value 2", "immediate", "PC, PC + 4",
                      "rs1, rs2, rd", "control signals"],
            "EX/MEM": ["ALU result", "store data", "PC + 4", "rd", "control signals"],
            "MEM/WB": ["ALU result", "data read from memory", "PC + 4", "rd", "control signals"],
        }
        cols = VGroup()
        for name, items in contents.items():
            head = T(name, size=22, color=ACCENT, weight=BOLD)
            body = VGroup(*[T(i, size=17) for i in items]).arrange(DOWN, buff=0.12, aligned_edge=LEFT)
            cols.add(VGroup(head, body).arrange(DOWN, buff=0.2, aligned_edge=LEFT))
        cols.arrange(RIGHT, buff=0.6, aligned_edge=UP).to_edge(DOWN, buff=0.4)
        self.say("Each register must store everything that the later stages will still need, "
                 "because the earlier stage will be busy with a different instruction next cycle.")
        expl = {
            "IF/ID": "IF slash ID holds the fetched instruction and its PC.",
            "ID/EX": "ID slash EX holds the two register values, the immediate, the PC, the "
                     "register numbers, and the control signals for the later stages.",
            "EX/MEM": "EX slash MEM holds the ALU result, the data to store, the destination register "
                      "number, and the remaining control signals.",
            "MEM/WB": "MEM slash WB holds the value read from memory, the ALU result, the "
                      "destination register number and the write-back control signals.",
        }
        for c, name in zip(cols, contents):
            self.say(expl[name], FadeIn(c, shift=UP * 0.2), Indicate(dp.regs[name], color=ACCENT))
        self.say("Do not worry about memorising this list. In the next lesson we will see why "
                 "each of these must travel along, especially the destination register and the "
                 "control signals.")
        self.play(FadeOut(cols), Restore(dp.everything), run_time=1)

        # ------------------------------------------------------------------
        self.chapter("Step 4: watch the pipeline run")
        prog = ["lw x1,0(x2)", "add x3,x4,x5", "sub x6,x7,x8", "or x9,x10,x11", "and x12,x13,x14"]
        cyc = T("Cycle 0", size=26, color=ACCENT, weight=BOLD).to_corner(UR, buff=0.3)
        self.say("Let us run five instructions that do not depend on each other. Each coloured "
                 "tag shows which instruction is inside a stage. Watch what happens at every "
                 "clock edge.", FadeIn(cyc))
        tags = [self.tag(p, ICOL[i]) for i, p in enumerate(prog)]
        lines = {
            1: "Clock edge one: the load is fetched.",
            2: "Edge two: the load moves into decode, its values were caught by IF slash ID. "
               "The add is fetched behind it.",
            3: "Edge three: three instructions are inside the CPU at once.",
            4: "Edge four: four.",
            5: "Edge five: every stage is busy. Five instructions, five stages, one clock cycle each.",
            6: "Edge six: the load has written its result and leaves. One instruction finishes every cycle.",
        }
        on_screen = []
        for c in range(1, 10):
            anims = [Transform(cyc, T(f"Cycle {c}", size=26, color=ACCENT, weight=BOLD).move_to(cyc))]
            anims += [r.rect.animate(rate_func=there_and_back).set_fill(ACCENT, 0.9)
                      for r in dp.regs.values()]
            for i, t in enumerate(tags):
                k = c - 1 - i          # stage index of instruction i during cycle c
                if 0 <= k < 5:
                    tgt = dp.pt(CENTER[STAGES[k]], -2.35)
                    if k == 0:
                        t.move_to(tgt)
                        anims.append(FadeIn(t, shift=RIGHT * 0.3))
                        on_screen.append(t)
                    else:
                        anims.append(t.animate.move_to(tgt))
                elif k == 5:
                    anims.append(FadeOut(t, shift=RIGHT * 0.3))
            if c in lines:
                self.say(lines[c], *anims, run_time=0.9)
            else:
                self.play(*anims, run_time=0.9)
                self.wait(0.6)
        self.play(FadeOut(cyc))

        # ------------------------------------------------------------------
        self.chapter("What did we gain?")
        self.play(*[FadeOut(m) for m in self.mobjects if m is not self._title_mob])
        rows = VGroup(
            M("single-cycle clock = IF + ID + EX + MEM + WB   (whole path)", size=22),
            M("pipelined clock    = max(IF, ID, EX, MEM, WB)  (one stage)", size=22, color=GOOD),
        ).arrange(DOWN, buff=0.3, aligned_edge=LEFT).shift(UP * 1.6)
        self.say("What did we gain? Before, one clock period had to fit the whole path through "
                 "all five stages. Now it only has to fit the slowest single stage.", FadeIn(rows))
        stage_ns = [("instruction memory", 3.2, "IF"), ("register file", 1.0, "ID"),
                    ("SrcB mux + ALU", 2.9, "EX"), ("data memory", 2.2, "MEM"),
                    ("result mux + reg write", 1.0, "WB")]
        bars = VGroup()
        for i, (n, ns, s) in enumerate(stage_ns):
            y = 0.4 - i * 0.58
            r = Rectangle(width=ns * 1.3, height=0.42, fill_color=SC[s], fill_opacity=0.9,
                          stroke_width=0).move_to([-1.0 + ns * 0.65, y, 0])
            lab = T(n, size=18).move_to([-1.2, y, 0], aligned_edge=RIGHT)
            v = T(f"{ns} ns", size=18, color=DIM).next_to(r, RIGHT, buff=0.15)
            bars.add(VGroup(lab, r, v))
        note = T("logic delays from your Quartus report (wires not included)", size=18,
                 color=DIM).next_to(bars, DOWN, buff=0.3)
        self.say("Your own Quartus report splits the critical path into parts. Without the wires, "
                 "the instruction memory took about 3.2 nanoseconds, the register file 1, the mux "
                 "and ALU about 2.9, the data memory 2.2, and the write back about 1.",
                 LaggedStart(*[FadeIn(b, shift=RIGHT * 0.2) for b in bars], lag_ratio=0.2), FadeIn(note))
        self.say("In the single-cycle CPU, all of these add up in one clock period, plus all the "
                 "wire delay between them. After pipelining, each clock period holds only one of "
                 "them. You can realistically expect the maximum clock frequency to go up two to "
                 "four times. You will measure the real number with make bench.")
        self.say("The price is a little extra hardware: about 400 more flip-flops for the four "
                 "registers, and a few cycles lost to hazards, which we will fix in lessons 5 and 6.")
        self.clear_all()

        self.outro([
            "Mark which hardware belongs to IF, ID, EX, MEM and WB.",
            "Without registers, a new instruction would overwrite the old one's signals.",
            "Insert 4 pipeline registers: IF/ID, ID/EX, EX/MEM, MEM/WB.",
            "Each register stores everything later stages still need.",
            "At every clock edge, every instruction moves one stage to the right.",
        ], next_title="Signals that must travel with the instruction")

    def tag(self, text, color):
        t = M(text, size=14, color=color)
        r = RoundedRectangle(corner_radius=0.08, width=max(t.width + 0.2, 1.3), height=0.38,
                             stroke_color=color, stroke_width=2, fill_color=BG, fill_opacity=1)
        t.move_to(r)
        return VGroup(r, t)
