"""Course 5, lesson 6 - Precise traps in a pipeline."""
from t_common import *

FLUSH = "#5a3a40"       # a squashed slot
SQ_TXT = "#ef9a9a"


def chart(instrs, n, y=0.9, cell_w=0.86, label_w=3.6, size=16, label_size=17):
    ch = PipeChart(instrs, n, cell_w=cell_w, cell_h=0.56, label_w=label_w, size=size,
                   label_size=label_size)
    ch.place([0.2, y, 0])
    return ch


def squash(ch, row, col, text="flush"):
    return ch.cell(row, col, text, FLUSH, opacity=1, text_color=SQ_TXT)


def col_mark(ch, col, color, label, rows):
    """A vertical frame around one clock cycle, with a label under it."""
    top = ch.pos(1, col) + UP * ch.ch / 2
    bot = ch.pos(rows, col) + DOWN * ch.ch / 2
    r = Rectangle(width=ch.cw + 0.04, height=top[1] - bot[1] + 0.1, stroke_color=color, stroke_width=3)
    r.move_to((top + bot) / 2)
    t = T(label, size=16, color=color).next_to(r, DOWN, buff=0.1)
    return VGroup(r, t)


class T6_PreciseTraps(TLesson):
    lesson_id = "06"
    lesson_title = "Precise traps in a pipeline"
    video_name = "t6_precise_traps"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Five instructions in flight")
        self.badge("HARDWARE")
        prog = ["sw t0, 0(sp)", "addi t0, t0, 1", "ecall", "lw a5, 0(a4)", "add a6, a5, a1"]
        stages = VGroup()
        for i, s in enumerate(STAGES):
            ins = prog[4 - i]
            b = block(f"{s}\n{ins}", 2.35, 1.2, color=SC[s], size=18)
            stages.add(b)
        stages.arrange(RIGHT, buff=0.18).shift(UP * 1.2)
        arrow_t = Arrow(stages.get_left() + DOWN * 1.0, stages.get_right() + DOWN * 1.0, buff=0,
                        color=DIM, stroke_width=2.5)
        lt = T("younger", size=17, color=DIM).next_to(arrow_t.get_start(), DOWN, buff=0.15)
        rt = T("older", size=17, color=DIM).next_to(arrow_t.get_end(), DOWN, buff=0.15).shift(LEFT * 0.3)
        self.say("In a single-cycle CPU a trap is easy: one instruction runs, you stop it, you jump. In your "
                 "pipeline, five instructions are in flight at once, each one partly done.", FadeIn(stages, lag_ratio=0.15), run_time=2)
        self.say("Older ones on the right, younger ones on the left. The ecall in execute must trap. What should "
                 "happen to the other four?", GrowArrow(arrow_t), FadeIn(lt), FadeIn(rt),
                 Indicate(stages[2], color=EXC, scale_factor=1.08))
        rules = VGroup(
            T("A trap is precise when:", size=24, color=ACCENT, weight=BOLD),
            T("1.  every older instruction has completed", size=23),
            T("2.  the trapping instruction and every younger one has had no effect", size=23),
            T("3.  mepc holds the address of exactly the trapping instruction", size=23),
        ).arrange(DOWN, buff=0.22, aligned_edge=LEFT).next_to(arrow_t, DOWN, buff=0.75)
        older = SurroundingRectangle(VGroup(stages[3], stages[4]), color=GOOD, buff=0.08)
        younger = SurroundingRectangle(VGroup(stages[0], stages[1]), color=EXC, buff=0.08)
        self.say("The trap must be precise. Three conditions.", FadeIn(rules[0]))
        self.say("One: every older instruction completes normally.", FadeIn(rules[1]), Create(older))
        self.say("Two: the trapping instruction and everything younger has no effect at all, as if never fetched.", FadeIn(rules[2]), Create(younger))
        self.say("Three: mepc names exactly the trapping instruction, so mret can resume as if nothing happened.", FadeIn(rules[3]))
        self.note("**Precise trap:** older instructions complete; the trapping one and all younger ones have no "
                  "effect; `mepc` = the address of the trapping instruction.")
        hist = T("Early fast pipelines gave up on this (imprecise interrupts). Doing it right is a classic\n"
                 "problem in computer architecture: Smith and Pleszkun, 1985.", size=19, color=DIM)
        hist.to_edge(DOWN, buff=0.35)
        self.say("Some early fast machines gave up and reported imprecise interrupts. Doing it right became a "
                 "classic problem, studied by Smith and Pleszkun in 1985.",
                 FadeIn(hist))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Where each problem is found")
        boxes = VGroup(*[block(f"{s}\n{STAGE_NAME[s]}", 2.3, 1.0, color=SC[s], size=19) for s in STAGES]) \
            .arrange(RIGHT, buff=0.22).shift(UP * 1.6)
        found = [
            ("misaligned fetch\n(none for us:\nPC is always\na multiple of 4)", DIM),
            ("illegal word\necall, ebreak\nmret", EXC),
            ("unknown CSR\naddress\n+ interrupts\n(our choice)", EXC),
            ("load/store\nfaults\n(none for us)", DIM),
            ("nothing", DIM),
        ]
        labs = VGroup()
        for b_, (txt, col) in zip(boxes, found):
            t = T(txt, size=17, color=col if col != DIM else DIM).next_to(b_, DOWN, buff=0.35)
            labs.add(t)
        self.say("First, where is each problem discovered?", FadeIn(boxes, lag_ratio=0.1))
        self.say("Fetch: nothing, your PC is always a multiple of four.", FadeIn(labs[0]))
        self.say("Decode recognises an illegal word, ecall, ebreak and mret.", FadeIn(labs[1]))
        self.say("Execute finds an unknown CSR address, and it is where we will let interrupts in.", FadeIn(labs[2]))
        self.say("Memory and write back: nothing, your loads and stores never fault.", FadeIn(labs[3]), FadeIn(labs[4]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Which stage takes the trap?")
        tb = self.table(["take it in", "on the right path?", "can see", "to flush", "latency"],
                        [["ID", "not sure yet", "decode problems", "IF", "shortest"],
                         ["EX", "yes", "everything we have", "IF, ID", "+1 cycle"],
                         ["MEM", "yes", "+ load/store faults", "IF, ID, EX", "+2 cycles"],
                         ["WB", "yes", "everything", "IF to MEM", "+3 cycles"]],
                        [1.6, 2.6, 3.4, 2.0, 1.8], size=20, row_h=0.62,
                        colors=[[EXC, EXC, None, None, None], [GOOD, GOOD, GOOD, None, None],
                                None, None])
        tb.next_to(self._title_mob, DOWN, buff=0.7)
        self.say("Now the decision. A later stage sees more problems, but throws away more work and reacts "
                 "more slowly.", FadeIn(tb.header), Create(tb.rule))
        self.say("Decode looks tempting, but your branches resolve in execute. The branch in front of an ecall "
                 "may still be taken, and then the ecall is on the wrong path. Trapping on it would be a bug.", FadeIn(tb.body[0]))
        self.say("In execute every older branch is already resolved: the instruction is truly part of the program.", FadeIn(tb.body[1]))
        self.say("Memory and write back only pay off if loads or stores can fault. Yours cannot.", FadeIn(tb.body[2]), FadeIn(tb.body[3]))
        dec = T("Decision: take every trap in EX", size=30, color=GOOD, weight=BOLD).next_to(tb, DOWN, buff=0.6)
        sub = T("the earliest stage on the right path, and the latest stage where anything can go wrong",
                size=20, color=DIM).next_to(dec, DOWN, buff=0.2)
        self.say("So: take every trap in execute. The earliest stage on the right path, and the latest where "
                 "anything can go wrong.",
                 FadeIn(dec), FadeIn(sub), Indicate(tb.body[1], color=GOOD))
        self.note("**Decision:** take every trap (exceptions and interrupts) in EX. ID is not safe: an older "
                  "branch is resolved in EX and may make the instruction in ID a wrong-path instruction. "
                  "MEM and WB would only help if loads and stores could fault.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("A trap is a taken branch, plus three things")
        self.badge("EXCEPTION")
        rows = ["addi t0, t0, 1", "sw t0, 0(sp)", "ecall", "lw a5, 0(a4)", "add a6, a5, a1",
                "handler: csrr a0, mcause"]
        ch = chart(rows, 9, y=1.0)
        self.say("Cycle by cycle: two older instructions, the ecall, and two younger ones behind it.", FadeIn(ch))
        c1 = ch.stage_cells(1, 1)
        c2 = ch.stage_cells(2, 2)
        c3 = VGroup(ch.stage_cells(3, 3, ["IF", "ID", "EX"]), squash(ch, 3, 6))
        c4 = VGroup(ch.stage_cells(4, 4, ["IF", "ID"]), squash(ch, 4, 6))
        c5 = VGroup(ch.stage_cells(5, 5, ["IF"]), squash(ch, 5, 6))
        c6 = ch.stage_cells(6, 6)
        self.add(c1, c2)
        self.play(FadeIn(c1), FadeIn(c2), FadeIn(c3[0]), FadeIn(c4[0]), FadeIn(c5[0]))
        mk = col_mark(ch, 5, EXC, "cycle 5: ecall in EX, TrapE = 1", 6)
        self.say("In cycle five the ecall is in execute and the trap is taken. The older two, in memory and "
                 "write back, simply finish.",
                 Create(mk), Indicate(VGroup(c1[3], c1[4], c2[2], c2[3], c2[4]), color=GOOD))
        self.say("The younger two are thrown away, exactly as for a taken branch: FlushD and FlushE.",
                 FadeIn(c4[1]), FadeIn(c5[1]))
        self.say("In cycle six the handler is fetched from mtvec.", FadeIn(c6))
        extras = VGroup(
            T("what a branch does not do:", size=21, color=ACCENT),
            T("1.  the trapping instruction itself must not reach MEM  ->  FlushM", size=20),
            T("2.  the next PC is mtvec, not the branch target", size=20),
            T("3.  the CSRs change: mepc, mcause, MPIE, MIE", size=20),
        ).arrange(DOWN, buff=0.13, aligned_edge=LEFT).next_to(ch, DOWN, buff=0.75).to_edge(LEFT, buff=1.0)
        self.say("So a trap is a taken branch with three extras. One: the trapping instruction itself must not "
                 "reach memory. FlushM squashes it, the clear your divider already uses.", FadeIn(extras[0]), FadeIn(extras[1]),
                 FadeIn(c3[1]))
        self.say("Two: the next PC is mtvec. Three: the CSRs are written in the same clock edge.", FadeIn(extras[2]), FadeIn(extras[3]))
        self.say("And mret is just a jump in execute, to mepc.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Interrupts pick a victim")
        self.badge("INTERRUPT")
        rows = ["lw a5, 0(a4)", "addi a5, a5, 1", "sw a5, 0(a3)", "beq a5, zero, L", "add a2, a2, a5",
                "handler: addi sp, sp, -16"]
        ch = chart(rows, 9, y=1.0)
        cells = VGroup(ch.stage_cells(1, 1), ch.stage_cells(2, 2),
                       ch.stage_cells(3, 3, ["IF", "ID", "EX"]), ch.stage_cells(4, 4, ["IF", "ID"]),
                       ch.stage_cells(5, 5, ["IF"]))
        self.say("An interrupt belongs to no instruction: it comes from a wire. The hardware must pick one.",
                 FadeIn(ch), FadeIn(cells))
        mk = col_mark(ch, 5, IRQ, "cycle 5: irq arrives, the store in EX is the victim", 6)
        self.say("Our rule: the victim is whatever is in execute. Here, a store to the UART.", Create(mk))
        sq = VGroup(squash(ch, 3, 6), squash(ch, 4, 6), squash(ch, 5, 6))
        h = ch.stage_cells(6, 6)
        self.say("Then everything happens as for the ecall, victim squashed too.", FadeIn(sq), FadeIn(h))
        why = VGroup(
            T("without FlushM the store would happen now and again after mret:", size=20, color=ACCENT),
            T("the UART would send the same character twice", size=20, color=EXC),
            T("mepc = the victim's PC  (no +4: it has not run yet)", size=20, color=GOOD),
        ).arrange(DOWN, buff=0.14, aligned_edge=LEFT).next_to(ch, DOWN, buff=0.75)
        self.say("Why squash it? mret returns to this very store. Without FlushM, the UART would send the "
                 "character twice.", FadeIn(why[0]), FadeIn(why[1]))
        self.say("So mepc gets the victim's own address, no plus four: it has not run yet.", FadeIn(why[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Bubbles have no PC")
        rows = ["lw t2, 0(sp)", "add t3, t2, s1", "li t4, 7"]
        ch = chart(rows, 8, y=1.6)
        lw = ch.stage_cells(1, 1)
        add = VGroup(ch.cell(2, 2, "IF", SC["IF"]), ch.cell(2, 3, "ID", SC["ID"]), ch.cell(2, 4, "ID", SC["ID"]),
                     ch.stage_cells(2, 5, ["EX", "MEM", "WB"]))
        li = VGroup(ch.cell(3, 3, "IF", SC["IF"]), ch.cell(3, 4, "IF", SC["IF"]),
                    ch.stage_cells(3, 5, ["ID", "EX", "MEM", "WB"]))
        bub = ch.bubble(2, 4, "")
        exl = T("in cycle 4, EX holds a bubble", size=19, color=ACCENT)
        self.say("A subtle problem. In the load-use case your hazard unit stalls the add and puts a bubble "
                 "into execute.",
                 FadeIn(ch), FadeIn(lw), FadeIn(add), FadeIn(li))
        mk = col_mark(ch, 4, IRQ, "irq here?", 3)
        self.say("An interrupt arrives in cycle four. Execute holds that bubble, and FlushE made its PCE zero.", Create(mk))
        bad = T("mepc = PCE = 0x0000_0000   ->   mret would restart the program from address 0",
                size=20, color=EXC).next_to(ch, DOWN, buff=0.85)
        self.say("Take it there, and mret restarts the program from address zero. A bubble cannot be a victim.", FadeIn(bad))
        self.play(FadeOut(bad), FadeOut(mk))
        chain = VGroup()
        names = ["ValidD", "ValidE", "ValidM", "ValidW"]
        for i, n in enumerate(names):
            b_ = block(n, 1.9, 0.62, color=NEW, size=18)
            chain.add(b_)
        chain.arrange(RIGHT, buff=0.55).next_to(ch, DOWN, buff=0.75)
        arrs = VGroup(*[Arrow(chain[i].get_right(), chain[i + 1].get_left(), buff=0.05, color=NEW,
                              stroke_width=3, max_tip_length_to_length_ratio=0.3) for i in range(3)])
        one = M("1", size=22, color=NEW).next_to(chain[0], LEFT, buff=0.55)
        a0 = Arrow(one.get_right(), chain[0].get_left(), buff=0.05, color=NEW, stroke_width=3,
                   max_tip_length_to_length_ratio=0.3)
        self.say("The fix: a valid bit that travels with every instruction.",
                 FadeIn(one), GrowArrow(a0), FadeIn(chain), *[GrowArrow(a) for a in arrs])
        rules = VGroup(
            T("a flush or a stall bubble clears it (the same clear as the register it rides in)", size=19),
            T("interrupts are taken only when ValidE = 1", size=19, color=IRQ),
            T("minstret counts ValidW: only instructions that really complete", size=19, color=CSR),
        ).arrange(DOWN, buff=0.12, aligned_edge=LEFT).next_to(chain, DOWN, buff=0.4)
        self.say("Flushes and bubbles clear it. The interrupt waits for a valid instruction: one cycle later, "
                 "the add is the victim.", FadeIn(rules[0]), FadeIn(rules[1]))
        self.say("The same bit answers a question from last time: minstret counts ValidW.", FadeIn(rules[2]))
        self.note("Valid bits: `ValidD`, `ValidE`, `ValidM`, `ValidW`, cleared by the same flush/clear as their "
                  "pipeline register. Interrupts only when `ValidE = 1`; `minstret` counts `ValidW`.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Priorities: a trap beats a branch and a stall")
        br = VGroup(
            T("A taken branch and a trap in the same cycle", size=24, color=ACCENT, weight=BOLD),
            T("the trap wins: next PC = mtvec, mepc = the branch's own PC", size=21),
            T("after mret the branch runs again and is taken again: nothing is lost", size=21, color=GOOD),
        ).arrange(DOWN, buff=0.2, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.6)
        self.badge("HARDWARE")
        self.say("A taken branch in execute and an interrupt, in the same cycle. Which wins?", FadeIn(br[0]))
        self.say("The trap. mepc gets the branch's address, and after mret it runs again. So the redirect is "
                 "the last mux before the PC.", FadeIn(br[1]), FadeIn(br[2]))
        fl = read("code/flopenrc.v").splitlines()
        a = next(i for i, l in enumerate(fl) if "always" in l)
        src = "\n".join(l.replace("\t", "    ").rstrip() for l in fl[a:a + 7])
        c = self.code(src, lang="verilog", size=22, max_h=3.4, max_w=7.0)
        c.next_to(br, DOWN, buff=0.7).to_edge(LEFT, buff=0.7)
        self.say("Stalls are sneakier. If the victim is a load with a load-use stall behind it, StallF and "
                 "StallD freeze the PC and IF/ID registers.", FadeIn(c))
        self.say("In your flopenrc, clear sits inside enable: while en is zero, clear does nothing.", Create(self.mark(c, "if(en)")), Create(self.mark(c, "if(clear)", color=EXC)))
        rule = VGroup(
            T("so during a trap:", size=20, color=ACCENT),
            M("StallF, StallD  only when no redirect", size=19, color=FG),
            M("FlushD, FlushE  also on a redirect", size=19, color=FG),
            M("FlushM          also on a trap", size=19, color=FG),
        ).arrange(DOWN, buff=0.16, aligned_edge=LEFT).next_to(c, RIGHT, buff=0.6)
        self.say("So a stall would block the trap. The rule: a redirect switches the stalls off and the "
                 "flushes on.", FadeIn(rule))
        self.note("Priority: a trap beats a taken branch (mepc = the branch's PC) and beats a stall. "
                  "`flopenrc` only clears when `en = 1`, so StallF and StallD must be 0 while a trap or mret "
                  "redirects the PC.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The divider")
        rows = ["div t5, s1, t4", "beqz s0, loop"]
        ch = PipeChart(rows, 11, cell_w=0.86, cell_h=0.56, label_w=3.2, size=16, label_size=17)
        ch.place([0.1, 1.5, 0])
        d = VGroup(ch.cell(1, 1, "IF", SC["IF"]), ch.cell(1, 2, "ID", SC["ID"]),
                   *[ch.cell(1, k, "EX", SC["EX"]) for k in range(3, 9)], ch.cell(1, 9, "...", SC["EX"]),
                   ch.cell(1, 10, "MEM", SC["MEM"]), ch.cell(1, 11, "WB", SC["WB"]))
        b_ = VGroup(ch.cell(2, 2, "IF", SC["IF"]), *[ch.cell(2, k, "ID", SC["ID"]) for k in range(3, 10)],
                    ch.cell(2, 10, "EX", SC["EX"]), ch.cell(2, 11, "MEM", SC["MEM"]))
        self.say("Your divide sits in execute for thirty-three cycles.",
                 FadeIn(ch), FadeIn(d), FadeIn(b_))
        mk = col_mark(ch, 5, IRQ, "irq arrives", 2)
        self.say("An interrupt arrives in the middle. Two options.", Create(mk))
        opts = self.table(["option", "how", "latency", "cost"],
                          [["abort", "kill the divider, squash the div, redo it later", "short", "divider needs a kill input"],
                           ["wait", "no interrupt while EX holds a divide", "up to ~34 cycles", "one AND gate"]],
                          [1.4, 5.6, 2.4, 3.6], size=19, row_h=0.6,
                          colors=[None, [GOOD, GOOD, None, GOOD]])
        opts.next_to(ch, DOWN, buff=0.8)
        self.say("Abort: kill the divider and redo the divide later. Fast, but the divider needs a kill input.",
                 FadeIn(opts.header), Create(opts.rule), FadeIn(opts.body[0]))
        self.say("Or wait: no interrupt while execute holds a divide. One more term, divider untouched. Our choice.", FadeIn(opts.body[1]))
        meas = T("measured: a timer interrupt during a divide was taken 15 cycles later (worst case about 34)",
                 size=20, color=GOOD).to_edge(DOWN, buff=0.4)
        self.badge("MEASURED")
        self.say("Measured: fifteen cycles late, worst case about thirty-four. Nothing, next to a four thousand "
                 "cycle UART byte.", FadeIn(meas))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("CSR instructions live in EX too")
        self.badge("CSR")
        pts = VGroup(
            T("csrrw, csrrs, csrrc read and write the CSR in EX", size=22),
            T("safe: nothing older than EX can still trap in your pipeline", size=22, color=GOOD),
            T("the old value goes into ExResultE, like a mul result", size=22),
            T("so forwarding to the next instruction needs no new paths", size=22, color=GOOD),
        ).arrange(DOWN, buff=0.22, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.55)
        self.say("CSR instructions work in execute too. Safe, because nothing older can still trap.", FadeIn(pts[0]), FadeIn(pts[1]))
        self.say("The old value goes into ExResultE, so forwarding just works.",
                 FadeIn(pts[2]), FadeIn(pts[3]))
        tst = [l for l in data("trap_test.S").splitlines()]
        a = next(i for i, l in enumerate(tst) if "li   t0, 5" in l)
        snippet = "\n".join(l.rstrip() for l in tst[a:a + 5])
        c = self.code(snippet, lang="asm", size=19, max_h=2.4)
        c.next_to(pts, DOWN, buff=0.45).to_edge(LEFT, buff=1.0)
        res = T("reference run: result 0x6a  =  6 + 100", size=21, color=GOOD).next_to(c, RIGHT, buff=0.6)
        self.say("This test forwards into the CSR write and out of the CSR read. Six plus one hundred: the "
                 "reference run printed hex six A.", FadeIn(c), FadeIn(res))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Latency, measured")
        self.badge("MEASURED")
        x0, step = -5.6, 1.6
        axis = Line([x0, 0.6, 0], [x0 + 7 * step, 0.6, 0], color=DIM, stroke_width=2)
        ticks = VGroup()
        for k in range(8):
            ticks.add(Line([x0 + k * step, 0.5, 0], [x0 + k * step, 0.7, 0], color=DIM))
            ticks.add(T(str(k), size=18, color=DIM).move_to([x0 + k * step, 0.25, 0]))
        cyc = T("cycles after the interrupt line rises", size=18, color=DIM).next_to(axis, DOWN, buff=1.25)
        ev = [
            (0, "irq rises,\ntrap taken in EX", IRQ),
            (1, "fetch from\nmtvec", HW),
            (3, "handler's first\ninstruction in EX", GOOD),
        ]
        evs = VGroup()
        for k, txt, col in ev:
            dt = Dot([x0 + k * step, 0.6, 0], color=col, radius=0.09)
            t = T(txt, size=18, color=col).next_to(dt, UP if k != 1 else DOWN, buff=0.3 if k != 1 else 0.55)
            evs.add(VGroup(dt, t))
        self.say("Finally, latency. The trap is taken in the very cycle the interrupt line rises.", Create(axis), FadeIn(ticks), FadeIn(cyc), FadeIn(evs[0]))
        self.say("Three cycles later the handler's first instruction is in execute.", FadeIn(evs[1]), FadeIn(evs[2]))
        tb = self.table(["case", "trap taken", "handler in EX"],
                        [["valid instruction in EX", "same cycle", "+3 cycles"],
                         ["bubble in EX", "next valid one", "+3 after that"],
                         ["divide in EX", "+15 (test), worst ~34", "+3 after that"]],
                        [4.2, 3.6, 2.8], size=19, row_h=0.56)
        tb.next_to(cyc, DOWN, buff=0.5)
        self.say("A bubble delays it a cycle, a divide up to thirty-four. Compare that with six hundred and "
                 "ninety-two polling passes.", FadeIn(tb))
        self.clear_all()

        # ------------------------------------------------------------------
        self.badge(None)
        q = self.question("An ecall waits in ID while a divide holds EX, and a timer interrupt arrives.\n"
                          "In what order does each thing happen, and what is mepc each time?", size=24)
        q.move_to(ORIGIN)
        self.say("A question for paper: an ecall waits in decode, a divide holds execute, a timer interrupt "
                 "arrives. In what order does each thing happen, and what is mepc each time?", FadeIn(q))
        self.pause(2.0)
        self.play(FadeOut(q))

        self.outro([
            "Precise: older instructions finish, the trapping one and younger ones vanish, mepc is exact",
            "Take every trap in EX: the first stage on the right path, nothing faults later",
            "A trap is a taken branch plus FlushM, PC = mtvec and the CSR update",
            "Valid bits: no interrupt on a bubble, and minstret counts ValidW",
            "A trap beats a branch and a stall; no interrupt while a divide is in EX",
        ], next_title="The hardware plan: modules and signals")
