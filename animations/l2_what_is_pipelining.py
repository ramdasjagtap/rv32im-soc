"""Lesson 2 - What is pipelining?"""

from common import *

LAUNDRY = {"Wash": "#4fc3f7", "Dry": "#ffb74d", "Fold": "#81c784"}
DELAY = {"IF": 200, "ID": 100, "EX": 200, "MEM": 200, "WB": 100}


class L2_WhatIsPipelining(Lesson):
    lesson_id = "02"
    lesson_title = "What is pipelining?"
    video_name = "02_what_is_pipelining"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("A laundry story")
        steps = VGroup(*[block(n, 1.8, 0.8, color=c, size=22) for n, c in LAUNDRY.items()])
        steps.arrange(RIGHT, buff=0.9).shift(UP * 0.8)
        arr = VGroup(*[Arrow(steps[i].get_right(), steps[i + 1].get_left(), color=WIRE, buff=0.1)
                       for i in range(2)])
        mins = VGroup(*[T("30 min", size=20, color=DIM).next_to(s, DOWN, buff=0.15) for s in steps])
        self.say("Forget computers for a minute. You have four loads of dirty clothes: A, B, C and D. "
                 "Every load goes through three machines: the washer, the dryer, and the folding table.",
                 LaggedStart(*[FadeIn(s, shift=UP * 0.2) for s in steps], lag_ratio=0.3), Create(arr))
        self.say("Each step takes 30 minutes. So one load needs one and a half hours from dirty to folded.",
                 FadeIn(mins))
        self.play(FadeOut(VGroup(steps, arr, mins)))

        loads = ["Load A", "Load B", "Load C", "Load D"]
        ch = PipeChart(loads, 12, cell_w=0.88, cell_h=0.62, label_w=1.9, size=16, label_size=22,
                       header="slot")
        ch.place(UP * 1.2)
        unit = T("1 slot = 30 minutes", size=18, color=DIM).next_to(ch, UP, buff=0.15).align_to(ch, RIGHT)
        self.play(FadeIn(ch), FadeIn(unit))

        seq_cells = VGroup()
        names = list(LAUNDRY)
        for r in range(4):
            row = VGroup(*[ch.cell(r + 1, 3 * r + k + 1, names[k], LAUNDRY[names[k]]) for k in range(3)])
            seq_cells.add(row)
        self.say("The slow way: finish load A completely, and only then start load B. "
                 "That is how our single-cycle CPU works: one instruction at a time.",
                 LaggedStart(*[FadeIn(c) for c in seq_cells[0]], lag_ratio=0.5), run_time=1.5)
        self.play(LaggedStart(*[FadeIn(c) for row in seq_cells[1:] for c in row], lag_ratio=0.25),
                  run_time=3)
        total = T("Done after 12 slots = 6 hours", size=28, color=BAD, weight=BOLD)
        total.next_to(ch, DOWN, buff=0.5)
        self.say("Four loads take twelve slots: six hours.", FadeIn(total))
        idle = SurroundingRectangle(Rectangle(width=ch.cw * 2, height=ch.ch).move_to(
            (ch.pos(1, 2) + ch.pos(1, 3)) / 2), color=ACCENT, buff=0.02)
        self.say("But look: while load A is in the dryer, the washer is empty. "
                 "While load A is being folded, both the washer and the dryer are empty. "
                 "Two machines out of three are always doing nothing.", Create(idle))
        self.play(FadeOut(idle))

        # pipelined version
        pipe_targets = VGroup()
        for r in range(4):
            pipe_targets.add(VGroup(*[ch.cell(r + 1, r + k + 1, names[k], LAUNDRY[names[k]])
                                      for k in range(3)]))
        total2 = T("Done after 6 slots = 3 hours", size=28, color=GOOD, weight=BOLD).move_to(total)
        self.say("The smart way: as soon as load A moves to the dryer, put load B into the washer. "
                 "As soon as A moves to folding, B moves to the dryer and C goes into the washer.",
                 Transform(seq_cells, pipe_targets), run_time=3)
        col4 = SurroundingRectangle(Rectangle(width=ch.cw, height=ch.ch * 3).move_to(
            (ch.pos(2, 3) + ch.pos(4, 3)) / 2), color=ACCENT, buff=0.02)
        self.say("Now, in slot three, all three machines are busy at the same time, each one "
                 "with a different load.", Create(col4))
        self.play(FadeOut(col4))
        self.say("All four loads are done after six slots: three hours instead of six. "
                 "That is pipelining.", Transform(total, total2))

        # ------------------------------------------------------------------
        self.chapter("Two words: latency and throughput")
        lat = VGroup(T("Latency", size=30, color=ACCENT, weight=BOLD),
                     T("time for ONE job, start to finish", size=22),
                     T("still 1.5 hours per load", size=22, color=DIM)).arrange(DOWN, buff=0.15)
        thr = VGroup(T("Throughput", size=30, color=GOOD, weight=BOLD),
                     T("how many jobs finish per hour", size=22),
                     T("one load every 30 minutes", size=22, color=DIM)).arrange(DOWN, buff=0.15)
        pair = VGroup(lat, thr).arrange(RIGHT, buff=1.4).to_edge(DOWN, buff=0.35)
        self.play(FadeOut(total), run_time=0.3)
        self.say("Notice something important. Each single load still needs one and a half hours. "
                 "This is called latency: the time for one job from start to finish. "
                 "Pipelining did not make it shorter.", FadeIn(lat, shift=UP * 0.2))
        self.say("What improved is throughput: how many jobs finish per hour. "
                 "Once the pipeline is full, a folded load comes out every 30 minutes.",
                 FadeIn(thr, shift=UP * 0.2))
        self.say("Remember this sentence: pipelining does not make one instruction faster; "
                 "it makes the whole program faster, because many instructions overlap.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The five stages of an instruction")
        desc = {
            "IF": "read the instruction from instruction memory, compute PC + 4",
            "ID": "control unit decodes it, read source registers, build immediate",
            "EX": "ALU computes (add, compare, address...), branch target",
            "MEM": "loads read / stores write the data memory",
            "WB": "write the result into the destination register",
        }
        rows = VGroup()
        for s in STAGES:
            tag = block(s, 1.2, 0.6, color=SC[s], size=22, fill=SC[s] + "33")
            nm = T(STAGE_NAME[s], size=24, color=SC[s], weight=BOLD)
            d = T(desc[s], size=20)
            if d.width > 7.0:
                d.scale_to_fit_width(7.0)
            t = T(f"{DELAY[s]} ps", size=20, color=DIM)
            rows.add(VGroup(tag, nm, d, t))
        for i, r in enumerate(rows):
            y = 1.7 - i * 0.85
            r[0].move_to([-5.9, y, 0])
            r[1].move_to([-5.05, y, 0], aligned_edge=LEFT)
            r[2].move_to([-2.75, y, 0], aligned_edge=LEFT)
            r[3].move_to([4.75, y, 0], aligned_edge=LEFT)
        self.say("A CPU instruction is just like a load of laundry: it goes through steps. "
                 "In lesson one we already saw them. We call them the five stages.")
        for s, r in zip(STAGES, rows):
            self.say(f"{STAGE_NAME[s]}, or {' '.join(s)}: {desc[s]}.", FadeIn(r, shift=RIGHT * 0.2),
                     run_time=0.8)
        self.say("The washer, dryer and folding table become the instruction memory, the register "
                 "file, the ALU, the data memory, and the register file write. Five machines, so "
                 "up to five instructions can be inside the CPU at the same time.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Five instructions in a pipeline")
        prog = ["lw   x1, 0(x2)", "add  x3, x4, x5", "sub  x6, x7, x8", "or   x9, x10, x11",
                "and  x12, x13, x14"]
        pc = PipeChart(prog, 9, cell_w=0.95, cell_h=0.66, label_w=3.4, size=18, label_size=20)
        pc.place(UP * 0.6)
        self.say("This drawing is called a pipeline diagram. Each row is one instruction. "
                 "Each column is one clock cycle. A coloured box tells you which stage the "
                 "instruction is in during that cycle.", FadeIn(pc))
        hl = Rectangle(width=pc.cw, height=pc.ch * 5 + 0.1, stroke_color=ACCENT, stroke_width=3)
        cells = {}
        for r in range(5):
            for k, s in enumerate(STAGES):
                cells[(r, r + k + 1)] = pc.cell(r + 1, r + k + 1, s, SC[s])
        explain = {
            1: "Cycle 1: the load is fetched.",
            2: "Cycle 2: the load moves to decode, and the add is fetched behind it.",
            3: "Cycle 3: three instructions are inside the CPU.",
            4: "Cycle 4: four.",
            5: "Cycle 5: all five stages are busy, each with a different instruction. The pipeline is full.",
            6: "From now on, one instruction finishes every single cycle.",
        }
        for c in range(1, 10):
            hl.move_to((pc.pos(1, c) + pc.pos(5, c)) / 2)
            new = [cells[k] for k in cells if k[1] == c]
            anims = [FadeIn(x, scale=0.8) for x in new]
            if c == 1:
                anims.append(Create(hl))
            if c in explain:
                self.say(explain[c], *anims, run_time=0.8)
            else:
                self.play(*anims, run_time=0.6)
                self.wait(0.4)
        self.play(FadeOut(hl))
        cmp = VGroup(
            T("single-cycle: 5 cycles x 800 ps = 4000 ps", size=24),
            T("pipelined:    9 cycles x 200 ps = 1800 ps", size=24, color=GOOD),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.2).next_to(pc, DOWN, buff=0.5)
        self.say("Let us compare. The single-cycle CPU needs 5 cycles of 800 picoseconds: "
                 "4000 picoseconds. The pipelined CPU needs 9 cycles, but each cycle is only "
                 "200 picoseconds: 1800 picoseconds.", FadeIn(cmp, shift=UP * 0.2))
        self.say("The first four cycles are spent filling the pipe. A real program runs "
                 "millions of instructions, so the filling time does not matter. In the long "
                 "run, one instruction finishes every 200 picoseconds instead of every 800. "
                 "That is four times more instructions per second.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Why 200 ps and not 160 ps?")
        scale = 0.012
        segs = VGroup()
        for s in STAGES:
            segs.add(Rectangle(width=DELAY[s] * scale, height=0.6, fill_color=SC[s], fill_opacity=0.9,
                               stroke_color=BG, stroke_width=2))
        segs.arrange(RIGHT, buff=0).shift(UP * 1.4)
        lbl = T("one instruction: 800 ps of work", size=22).next_to(segs, UP, buff=0.2)
        self.say("Why is the pipelined clock 200 picoseconds? The clock is one shared signal, "
                 "so every stage gets the same amount of time.", FadeIn(segs), FadeIn(lbl))
        slots = VGroup()
        for s in STAGES:
            box = Rectangle(width=200 * scale, height=0.6, stroke_color=SC[s], stroke_width=2)
            fill = Rectangle(width=DELAY[s] * scale, height=0.6, fill_color=SC[s], fill_opacity=0.9,
                             stroke_width=0)
            fill.align_to(box, LEFT)
            slots.add(VGroup(box, fill))
        slots.arrange(RIGHT, buff=0.08).shift(DOWN * 0.6)
        lbl2 = T("pipelined: every stage gets one 200 ps clock cycle", size=22).next_to(slots, UP, buff=0.2)
        self.say("That time must fit the slowest stage. Fetch, execute and memory need 200, so the "
                 "clock is 200. Decode and write back need only 100, so they wait half of their cycle.",
                 FadeIn(slots), FadeIn(lbl2))
        rule = T("clock period = slowest STAGE (not slowest instruction)", size=26, color=ACCENT,
                 weight=BOLD).shift(DOWN * 2.2)
        self.say("So the rule changes. Single-cycle: the clock fits the slowest instruction. "
                 "Pipelined: the clock fits the slowest stage. With five perfectly equal stages "
                 "we would get five times the speed. With our unequal stages we get four.",
                 Write(rule))
        self.say("Notice also that one instruction now takes five cycles of 200, that is 1000 "
                 "picoseconds, longer than 800. Latency got a bit worse; throughput got much better.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The catch")
        lines = bullet_list([
            "Hardware must be split: each stage needs its own copy of the data",
            "Control signals must travel with their instruction",
            "Instructions that need a result that is not ready yet (data hazards)",
            "Branches: we fetch before we know where to go (control hazards)",
        ], size=26).shift(DOWN * 0.2)
        self.say("Sounds too easy? There is a catch. Instructions in a program are not like "
                 "independent laundry loads. One instruction often needs the result of the one "
                 "just before it. And a branch decides where the next instruction comes from.")
        for l in lines:
            self.play(FadeIn(l, shift=RIGHT * 0.2), run_time=0.6)
        self.say("These four problems are what the rest of this course is about. We solve "
                 "them one at a time, and each solution is a small, clear piece of hardware.")
        self.clear_all()

        self.outro([
            "Pipelining = overlap the stages of different instructions.",
            "Latency (one instruction) stays the same or gets a bit longer.",
            "Throughput (instructions per second) goes up, ideally by the number of stages.",
            "RISC-V's five stages: Fetch, Decode, Execute, Memory, Write back.",
            "Pipelined clock period = the slowest stage.",
        ], next_title="Cutting the datapath into stages")
