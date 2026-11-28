"""Course 5, lesson 4 - Machine mode and the trap CSRs."""
from t_common import *

DIM_FILL = "#5c6470"     # a field we do not implement


def tags_below(reg, names, color=IRQ, size=17):
    """Readable names under the narrow one-bit fields of a reg_fields() register."""
    g = VGroup()
    for (hi, lo), name in names.items():
        cell = reg.cells[(hi, lo)]
        g.add(M(name, size=size, color=color).next_to(cell[0], DOWN, buff=0.1))
    return g


def trace_lines():
    """The lines of data/trap_trace.txt without the comment header."""
    return [l.rstrip() for l in data("trap_trace.txt").splitlines() if l.strip() and not l.startswith("#")]


class T4_MachineMode(TLesson):
    lesson_id = "04"
    lesson_title = "Machine mode and the trap CSRs"
    video_name = "t4_machine_mode"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Privilege modes in one minute")
        self.badge("CSR")
        modes = VGroup()
        for name, sub, col in [("Machine  (M)", "full control of the hardware", CSR),
                               ("Supervisor  (S)", "an operating system kernel", WIRE),
                               ("User  (U)", "application programs", WIRE)]:
            r = Rectangle(width=5.4, height=1.0, stroke_color=col, stroke_width=2.5, fill_color=BOX,
                          fill_opacity=1)
            t = VGroup(T(name, size=26, color=col, weight=BOLD), T(sub, size=18, color=DIM)) \
                .arrange(DOWN, buff=0.08).move_to(r)
            modes.add(VGroup(r, t))
        modes.arrange(DOWN, buff=0.25).next_to(self._title_mob, DOWN, buff=0.5).shift(LEFT * 2.2)
        self.say("RISC-V defines privilege modes. Machine mode can do everything. Supervisor mode is meant "
                 "for an operating system kernel, user mode for application programs. Each mode may only "
                 "touch the CSRs of its own level and below.",
                 LaggedStart(*[FadeIn(m, shift=DOWN * 0.15) for m in modes], lag_ratio=0.25), run_time=2)
        dim = VGroup(modes[1], modes[2])
        ours = VGroup(T("our CPU:", size=24, color=NEW, weight=BOLD),
                      T("always in machine mode", size=24, color=NEW)).arrange(DOWN, aligned_edge=LEFT, buff=0.1)
        ours.next_to(modes[0], RIGHT, buff=0.7)
        arr = Arrow(ours.get_left(), modes[0].get_right(), buff=0.12, color=NEW, stroke_width=3)
        self.say("Only machine mode is required. A small core for bare-metal programs, like ours, runs in "
                 "machine mode all the time. So every CSR in this course starts with the letter m, and every "
                 "trap goes to machine mode.", dim.animate.set_opacity(0.3), FadeIn(ours), GrowArrow(arr))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("mstatus: the global switch")
        self.badge("CSR")
        ms = reg_fields("mstatus  0x300", [(12, 11, "MPP", CSR), (7, 7, "MPIE", IRQ), (3, 3, "MIE", IRQ)],
                        width=10.2)
        ms.next_to(self._title_mob, DOWN, buff=0.9)
        ms_t = tags_below(ms, {(7, 7): "MPIE", (3, 3): "MIE"})
        self.say("Let us meet the registers one by one, starting with mstatus, at 0x300. It has many fields "
                 "for the larger modes. We need three of them.", FadeIn(ms), FadeIn(ms_t))
        expl = VGroup(
            VGroup(M("MIE ", size=24, color=IRQ), T("bit 3: machine interrupt enable, the global switch", size=24)),
            VGroup(M("MPIE", size=24, color=IRQ), T("bit 7: the previous MIE, saved when a trap is taken", size=24)),
            VGroup(M("MPP ", size=24, color=CSR), T("bits 12-11: the previous mode; for us always 11, machine", size=24)),
        )
        for e in expl:
            e.arrange(RIGHT, buff=0.35)
        expl.arrange(DOWN, buff=0.35, aligned_edge=LEFT).next_to(ms, DOWN, buff=1.0)
        self.say("MIE, bit three, is the global interrupt switch. When it is zero, no interrupt is taken at "
                 "all. Exceptions still happen: an illegal instruction cannot be switched off.",
                 FadeIn(expl[0]), Indicate(ms.cells[(3, 3)], color=ACCENT))
        self.say("MPIE, bit seven, is where the hardware keeps the old value of MIE while a trap is being "
                 "handled. And MPP, bits twelve and eleven, remembers the mode before the trap. With only "
                 "machine mode it is fixed at one one. You can wire it as a constant.",
                 FadeIn(expl[1]), FadeIn(expl[2]), Indicate(ms.cells[(7, 7)], color=ACCENT))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("mtvec: where to go")
        self.badge("CSR")
        mt = reg_fields("mtvec  0x305", [(31, 2, "BASE: handler address, bits 31-2", CSR), (1, 0, "MODE", ACCENT)],
                        width=10.2)
        mt.next_to(self._title_mob, DOWN, buff=0.9)
        self.say("mtvec, at 0x305, holds the address of the trap handler. Its two lowest bits are used for "
                 "something else, the mode, so the handler must start at a multiple of four.", FadeIn(mt))
        rows = [["0", "direct", "every trap jumps to BASE"],
                ["1", "vectored", "interrupts jump to BASE + 4 x cause"]]
        tbl = self.table(["MODE", "name", "where the PC goes"], rows, [1.6, 2.2, 6.0], size=24, row_h=0.6,
                         colors=[[GOOD, GOOD, GOOD], [DIM, DIM, DIM]])
        tbl.next_to(mt, DOWN, buff=0.8)
        self.say("Mode zero, direct: every trap, exception or interrupt, jumps to the same address. Mode one, "
                 "vectored: interrupts jump to an entry in a table, one per cause, which saves the handler a "
                 "few instructions.", FadeIn(tbl.header), Create(tbl.rule), FadeIn(tbl.body))
        ch = T("our choice: direct. One handler reads mcause and decides.", size=24, color=NEW) \
            .next_to(tbl, DOWN, buff=0.7)
        self.say("We choose direct mode. It is the simplest hardware, one address, and the handler finds out "
                 "the reason by reading mcause. A single mux input, instead of an adder.", FadeIn(ch))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("mepc, mcause, mtval: where and why")
        self.badge("CSR")
        mc = reg_fields("mcause  0x342", [(31, 31, "I", IRQ), (30, 0, "code", EXC)], width=9.6)
        mc.next_to(self._title_mob, DOWN, buff=0.75)
        self.say("When a trap is taken, mepc, at 0x341, receives the address of the instruction that was "
                 "interrupted or that caused the exception. mcause, at 0x342, receives the reason: bit thirty "
                 "one says interrupt or not, the rest is a code.", FadeIn(mc))
        rows = [["0", "2", "illegal instruction", "yes"],
                ["0", "3", "breakpoint (ebreak)", "yes"],
                ["0", "11", "ecall from machine mode", "yes"],
                ["0", "0, 4, 6", "misaligned fetch, load, store", "no"],
                ["1", "7", "machine timer interrupt", "yes"],
                ["1", "11", "machine external interrupt", "yes"],
                ["1", "3", "machine software interrupt", "no"]]
        cols = []
        for r in rows:
            c = EXC if r[0] == "0" else IRQ
            cols.append([c, c, FG if r[3] == "yes" else DIM, GOOD if r[3] == "yes" else DIM])
        tbl = self.table(["I", "code", "cause", "in our CPU"], rows, [0.9, 1.6, 5.4, 2.0], size=21,
                         row_h=0.44, colors=cols, mono_cols=(0, 1))
        tbl.next_to(mc, DOWN, buff=0.55)
        self.note("| interrupt | code | cause | ours |\n|---|---|---|---|\n" +
                  "\n".join("| " + " | ".join(r) + " |" for r in rows))
        self.say("Here are the codes that matter to us. Exceptions, with bit thirty one clear: two is an "
                 "illegal instruction, three a breakpoint, eleven an ecall from machine mode.",
                 FadeIn(tbl.header), Create(tbl.rule), FadeIn(tbl.body[:3]))
        self.say("Misaligned accesses have their own codes, but your design does not produce them. "
                 "Interrupts, with bit thirty one set: seven is the machine timer, eleven the machine "
                 "external interrupt, which for us is the UART.", FadeIn(tbl.body[3:]))
        mtv = T("mtval  0x343: extra information (a bad address, the bad instruction). Zero is allowed.",
                size=20, color=DIM).to_edge(DOWN, buff=0.3)
        self.say("Finally mtval, at 0x343, can hold extra information, such as the bad instruction. The "
                 "specification allows it to be always zero, and that is what we will do.", FadeIn(mtv))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("mie and mip: which interrupts")
        self.badge("INTERRUPT")
        f_ie = [(11, 11, "MEIE", IRQ), (7, 7, "MTIE", IRQ), (3, 3, "MSIE", DIM_FILL)]
        f_ip = [(11, 11, "MEIP", IRQ), (7, 7, "MTIP", IRQ), (3, 3, "MSIP", DIM_FILL)]
        r_ie = reg_fields("mie  0x304", f_ie, width=10.2)
        r_ip = reg_fields("mip  0x344", f_ip, width=10.2)
        r_ip.title.set_color(CSR)
        both = VGroup(r_ie, r_ip).arrange(DOWN, buff=1.0).next_to(self._title_mob, DOWN, buff=0.8)
        r_ip.row.align_to(r_ie.row, LEFT)
        r_ip.title.next_to(r_ip.row, LEFT, buff=0.25)
        t_ie = tags_below(r_ie, {(11, 11): "MEIE", (7, 7): "MTIE", (3, 3): "MSIE"})
        t_ip = tags_below(r_ip, {(11, 11): "MEIP", (7, 7): "MTIP", (3, 3): "MSIP"})
        both.add(t_ie, t_ip)
        self.say("Two registers with the same layout decide which interrupt may fire. mip, interrupt "
                 "pending, at 0x344, shows which devices are asking right now. mie, interrupt enable, at "
                 "0x304, says which of them we are willing to hear.", FadeIn(r_ie), FadeIn(r_ip), FadeIn(t_ie),
                 FadeIn(t_ip))
        self.say("Bit seven is the timer, bit eleven the external interrupt, bit three a software interrupt "
                 "between cores, which we do not need. In your design the two mip bits are simply wires: "
                 "irq_timer and irq_ext, coming from the devices.",
                 Indicate(r_ip.cells[(7, 7)], color=ACCENT), Indicate(r_ip.cells[(11, 11)], color=ACCENT))
        cond = M("take an interrupt  =  MIE  and  (mie & mip) != 0", size=28, color=ACCENT) \
            .next_to(both, DOWN, buff=0.7)
        self.say("So an interrupt is taken when the global switch MIE is one and at least one bit is set in "
                 "both mie and mip. Three switches in a row: the device asks, the program allows this "
                 "device, the program allows interrupts at all.", FadeIn(cond))
        scr = T("mscratch  0x340: one spare register for the handler", size=20, color=DIM).to_edge(DOWN, buff=0.3)
        self.say("One more, mscratch at 0x340, is a plain read and write register. It gives a handler a safe "
                 "place to keep one value, for example a pointer to a save area.", FadeIn(scr))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Trap entry: one clock edge")
        self.badge("HARDWARE")
        entry = [("mepc", "<-", "PC of the instruction"),
                 ("mcause", "<-", "the reason"),
                 ("MPIE", "<-", "MIE"),
                 ("MIE", "<-", "0"),
                 ("PC", "<-", "mtvec")]
        rows = VGroup()
        for a, op, b_ in entry:
            rows.add(VGroup(M(a, size=26, color=CSR if a != "PC" else SC["IF"]),
                            M(op, size=26, color=DIM), M(b_, size=26, color=FG)))
        for r in rows:
            r[0].move_to([-4.6, 0, 0], aligned_edge=LEFT)
            r[1].move_to([-2.6, 0, 0])
            r[2].move_to([-1.9, 0, 0], aligned_edge=LEFT)
        rows.arrange(DOWN, buff=0.28, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.55).shift(LEFT * 2.0)
        brace = Brace(rows, RIGHT, color=ACCENT)
        bl = T("all at the same\nclock edge", size=22, color=ACCENT).next_to(brace, RIGHT, buff=0.2)
        self.say("Now the heart of it. When the hardware takes a trap, five things happen, all at the same "
                 "clock edge.", FadeIn(brace), FadeIn(bl))
        self.say("mepc receives the PC of the instruction. mcause receives the reason.",
                 FadeIn(rows[0]), FadeIn(rows[1]))
        self.say("MPIE receives the current MIE, and MIE becomes zero, so the handler starts with interrupts "
                 "switched off. And the PC receives mtvec: the next instruction fetched is the first "
                 "instruction of the handler.", FadeIn(rows[2]), FadeIn(rows[3]), FadeIn(rows[4]))
        ret = [("PC", "<-", "mepc"), ("MIE", "<-", "MPIE"), ("MPIE", "<-", "1")]
        rrows = VGroup()
        for a, op, b_ in ret:
            rrows.add(VGroup(M(a, size=26, color=CSR if a != "PC" else SC["IF"]), M(op, size=26, color=DIM),
                             M(b_, size=26, color=FG)))
        for r in rrows:
            r[0].move_to([-4.6, 0, 0], aligned_edge=LEFT)
            r[1].move_to([-2.6, 0, 0])
            r[2].move_to([-1.9, 0, 0], aligned_edge=LEFT)
        rrows.arrange(DOWN, buff=0.28, aligned_edge=LEFT)
        hdr = M("mret", size=26, color=SW, weight=BOLD)
        grp = VGroup(hdr, rrows).arrange(DOWN, buff=0.25, aligned_edge=LEFT)
        grp.next_to(rows, DOWN, buff=0.55).align_to(rows, LEFT)
        self.say("The way back is one instruction, mret. It does the opposite: the PC receives mepc, MIE gets "
                 "back its saved value from MPIE, and MPIE is set to one.", FadeIn(grp))
        self.say("Notice that nothing here saves the thirty two general registers. The hardware saves only "
                 "what it is about to destroy: the PC and the interrupt switch. Everything else is the "
                 "software's job, which is the subject of lesson five.",
                 Indicate(rows[0], color=ACCENT), Indicate(rows[2], color=ACCENT))
        self.note("Trap entry (one clock edge): `mepc <- PC`, `mcause <- cause`, `MPIE <- MIE`, `MIE <- 0`, "
                  "`PC <- mtvec`.\n\n`mret`: `PC <- mepc`, `MIE <- MPIE`, `MPIE <- 1`.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("A real run, step by step")
        self.badge("MEASURED")
        prog = self.code("0x18:  .word 0x00000000   # illegal\n"
                         "0x1c:  ecall\n"
                         "0x20:  ebreak\n"
                         "       ...\n"
                         "handler:\n"
                         "    csrr a0, mcause\n"
                         "    blt  a0, zero, irq  # bit 31: interrupt\n"
                         "    sw   a0, 0(s11)     # report the cause\n"
                         "    csrr a1, mepc\n"
                         "    addi a1, a1, 4\n"
                         "    csrw mepc, a1\n"
                         "    mret", lang="asm", size=18, max_w=6.7, max_h=5.4)
        prog.to_edge(LEFT, buff=0.35).next_to(self._title_mob, DOWN, buff=0.35).to_edge(LEFT, buff=0.35)
        tl = trace_lines()
        tr = self.terminal(tl[:9], size=16)
        tr.next_to(prog, RIGHT, buff=0.35).align_to(prog, UP)
        if tr.get_right()[0] > 6.9:
            tr.scale_to_fit_width(6.9 - prog.get_right()[0] - 0.35).next_to(prog, RIGHT, buff=0.35).align_to(prog, UP)
        self.note("From `data/trap_test.S` (a test program) and `data/trap_trace.txt` (a run on the reference "
                  "design with traps taken in EX):\n\n```\n" + "\n".join(tl) + "\n```")
        self.say("Let us watch real traps. This is part of a test program from the data folder, and next to it "
                 "the trace of a run on a reference copy of the pipeline that implements exactly what we have "
                 "described.", FadeIn(prog), FadeIn(tr))
        r = tr.rows
        self.say("At address 0x18 the program contains the word zero. That is not a valid instruction. At "
                 "cycle nine the trap is taken: mepc becomes 0x18, mcause becomes two, illegal instruction.",
                 Create(self.mark(prog, "0x18:")), Create(SurroundingRectangle(r[0], color=EXC, buff=0.04)))
        self.say("The handler reads mcause. Bit thirty one is clear, so it is an exception. It reports the "
                 "cause, two, adds four to mepc and executes mret. At cycle eighteen the PC is back at 0x1c.",
                 Create(self.mark_range(prog, "csrr a0", "mret", color=SW)),
                 Create(SurroundingRectangle(VGroup(r[1], r[2]), color=SW, buff=0.04)))
        self.say("At 0x1c sits an ecall: trap, cause eleven, back to 0x20. At 0x20 an ebreak: cause three, "
                 "back to 0x24. Three different exceptions, one handler, and the program continues after each "
                 "one.", Create(SurroundingRectangle(VGroup(*r[3:9]), color=EXC, buff=0.04)))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Plus four, or not")
        self.badge("SOFTWARE")
        left = VGroup(T("exception", size=30, color=EXC, weight=BOLD),
                      T("the instruction itself is the problem", size=22),
                      M("mepc = its own address", size=22, color=FG),
                      M("handler: mepc + 4", size=24, color=ACCENT),
                      T("otherwise mret runs it again,\nand it traps again, forever", size=20, color=DIM)) \
            .arrange(DOWN, buff=0.3)
        right = VGroup(T("interrupt", size=30, color=IRQ, weight=BOLD),
                       T("the instruction never ran", size=22),
                       M("mepc = its own address", size=22, color=FG),
                       M("handler: leave mepc alone", size=24, color=ACCENT),
                       T("mret runs it now,\nas if nothing had happened", size=20, color=DIM)) \
            .arrange(DOWN, buff=0.3)
        VGroup(left, right).arrange(RIGHT, buff=1.6).next_to(self._title_mob, DOWN, buff=0.6)
        sep = DashedLine(UP * 2.0, DOWN * 2.0, color=DIM).move_to(VGroup(left, right))
        self.say("Why did the handler add four? For both kinds of trap, mepc names the same instruction: the "
                 "one in charge when the trap was taken. What differs is whether that instruction should run "
                 "again.", FadeIn(left[0]), FadeIn(right[0]), Create(sep))
        self.say("An ecall or an illegal word is itself the reason for the trap. Return to it, and it traps "
                 "again, forever. So the handler moves mepc on by four, to the next instruction.",
                 LaggedStart(*[FadeIn(x) for x in left[1:]], lag_ratio=0.3), run_time=2)
        tl = trace_lines()
        irq_lines = [l for l in tl if "80000007" in l or "MRET  -> 000000a0" in l]
        self.say("An interrupted instruction, on the other hand, never ran. It must run after the handler, so "
                 "mepc stays as it is.", LaggedStart(*[FadeIn(x) for x in right[1:]], lag_ratio=0.3),
                 run_time=2)
        tt = self.terminal(irq_lines, size=17).to_edge(DOWN, buff=0.3)
        self.say("The same trace shows it. The timer interrupt was taken with mepc 0xa0, and mret went back "
                 "to 0xa0, not 0xa4. Why it arrived fifteen cycles after the timer fired is a story for "
                 "lesson six.", FadeIn(tt))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Why MIE is cleared on entry")
        self.badge("INTERRUPT")
        steps = VGroup(*[T(s, size=24, color=c) for s, c in [
            ("1.  the UART receives a byte: rx_valid = 1, so MEIP = 1", IRQ),
            ("2.  MIE = 1 and MEIE = 1: the trap is taken", FG),
            ("3.  the handler starts. MEIP is still 1: the device is still asking", IRQ),
            ("4.  if MIE were still 1, the very next instruction would trap again", EXC),
        ]]).arrange(DOWN, buff=0.35, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("One last detail: why does the hardware clear MIE when it takes a trap? Follow a UART "
                 "interrupt.", FadeIn(steps[0]))
        self.say("A byte arrives, rx_valid becomes one, and so does the external pending bit. Interrupts are "
                 "enabled, so the trap is taken.", FadeIn(steps[1]))
        self.say("Our interrupt lines are levels, not pulses. The pending bit stays one until the handler "
                 "tells the UART that the byte has been taken. If MIE were still one, the handler's first "
                 "instruction would be interrupted by the same request, again and again.",
                 FadeIn(steps[2]), FadeIn(steps[3]))
        fix = T("so: MIE = 0 during the handler, MIE = MPIE again at mret", size=24, color=GOOD) \
            .next_to(steps, DOWN, buff=0.55)
        self.say("Clearing MIE gives the handler time to deal with the device. mret restores MIE from MPIE as "
                 "it returns.", FadeIn(fix))
        q = self.question("The handler forgets to clear the UART's rx_valid. What happens after mret?")
        self.say("And here is a question to think about. Suppose the handler forgets to clear rx_valid. What "
                 "happens right after mret? Pause and work it out.", FadeIn(q))
        self.pause(2.0)
        self.say("mret sets MIE back to one, the pending bit is still one, so the trap is taken again at once. "
                 "The program never gets past its next instruction: the handler runs forever, for one byte.",
                 Indicate(steps[3], color=EXC))
        self.clear_all()

        self.outro([
            "our CPU always runs in machine mode",
            "mstatus: MIE is the global switch, MPIE keeps its old value",
            "mtvec: the handler address, direct mode",
            "mepc: which instruction.  mcause: why",
            "an interrupt fires when MIE is set and mie and mip share a bit",
            "trap entry: five changes at one clock edge.  mret undoes them",
            "exceptions return to mepc plus four, interrupts to mepc",
        ], next_title="The software side: handlers in C")
