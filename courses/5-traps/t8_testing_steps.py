"""Course 5, lesson 8 - Testing, the board demo, and your steps."""
from t_common import *


def trace_rows():
    """The interesting lines of data/trap_trace.txt (the reference run of data/trap_test.S)."""
    rows = []
    for l in data("trap_trace.txt").splitlines():
        if l.startswith("#") or not l.strip():
            continue
        rows.append(" ".join(l.split()))
    return rows


class T8_TestingSteps(TLesson):
    lesson_id = "08"
    lesson_title = "Testing, the board demo, and your steps"
    video_name = "t8_testing_steps"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("How you will know it works")
        self.badge("PC TOOLS")
        tests = self.table(["test", "what it checks"],
                           [["make test-csr", "csr.v alone: six instructions, x0 rules, bad addresses, counters"],
                            ["make test-trap", "a program: illegal word, ecall, ebreak, mepc, mcause, forwarding"],
                            ["make test-irq", "timer interrupts landing at the worst possible moments"],
                            ["make c", "irq_echo and a timer program, next to all the old C programs"]],
                           [3.0, 9.6], size=20, mono_cols=(0,), row_h=0.62)
        tests.next_to(self._title_mob, DOWN, buff=0.7)
        self.say("This is the last lesson. We close the way every step of this project has closed: with tests. "
                 "As before, you write the hardware, and I write the testbenches.",
                 FadeIn(tests.header), FadeIn(tests.rule))
        texts = ["The first tests your CSR unit on its own, outside the pipeline.",
                 "The second runs a program on the whole CPU that traps on purpose, again and again.",
                 "The third is the cruel one. It aims timer interrupts at the most awkward moments in the pipeline.",
                 "And the C programs, the interrupt driven echo and a timer program, run next to every program "
                 "you already have. Nothing that worked before may break."]
        for row, t in zip(tests.body, texts):
            self.say(t, FadeIn(row, shift=RIGHT * 0.2))
        wait = T("These tests are not in the repository yet: they will be waiting for you at each step.",
                 size=22, color=ACCENT).to_edge(DOWN, buff=0.6)
        self.say("These tests do not exist yet. I will write them, and they will be waiting for you at each step.", FadeIn(wait))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What test-csr will check")
        self.badge("CSR")
        checks = bullet_list([
            "csrrw, csrrs, csrrc and the three immediate forms: old value to rd, new value to the CSR",
            "csrrs and csrrc with rs1 = x0 only read: the CSR must not change",
            "a write to a read-only CSR (address bits 11:10 = 11) is an illegal instruction",
            "an address you did not implement is an illegal instruction too",
            "mcycle counts every clock; minstret counts only completed instructions",
        ], size=23, buff=0.32).next_to(self._title_mob, DOWN, buff=0.7)
        if checks.width > 12.6:
            checks.scale_to_fit_width(12.6)
        checks.to_edge(LEFT, buff=0.8)
        narr = ["First, the six instructions: the old value to rd, the new value into the CSR, in one step.",
                "Then the rule you will most likely forget: set and clear with x0 as the source are pure reads.",
                "A write to a CSR whose top two address bits are one, one, is illegal.",
                "So is any address you did not implement. Trapping, instead of returning zero, lets software "
                "find out what your CPU supports.",
                "And the counters. minstret counts only instructions that complete: bubbles and flushed "
                "instructions must not count."]
        for r, n in zip(checks, narr):
            self.say(n, FadeIn(r, shift=RIGHT * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What test-trap will check")
        self.badge("EXCEPTION")
        rows = trace_rows()
        term = self.terminal(rows[:15], size=17)
        if term.height > 5.6:
            term.scale_to_fit_height(5.6)
        term.next_to(self._title_mob, DOWN, buff=0.35).to_edge(RIGHT, buff=0.5)
        self.note("Reference run of `data/trap_test.S` (`data/trap_trace.txt`):\n\n```\n" +
                  data("trap_trace.txt").rstrip() + "\n```")
        lst = VGroup(
            T("0x18  illegal word 0x00000000", size=20),
            T("0x1c  ecall", size=20),
            T("0x20  ebreak", size=20),
            T("      mscratch: set, clear", size=20),
            T("0x48  write to a read-only CSR", size=20),
            T("      forwarding through CSRs", size=20),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.3)
        lst.next_to(term, LEFT, buff=0.5).align_to(term, UP).shift(DOWN * 0.3)
        self.say("For the trap test, we already know the right answers. This is a reference run of the test "
                 "program on the reference design, cycle by cycle.", FadeIn(term))
        self.say("The program starts with the word zero at address 0x18. That must trap with cause two, illegal "
                 "instruction, and mepc must be 0x18. The handler adds four and returns to 0x1c.",
                 FadeIn(lst[0]))
        self.say("There sits an ecall, cause eleven, then an ebreak, cause three. Then it sets and clears bits "
                 "in mscratch and checks the values that come back: 0xf0, 0xff, and 0xfc.",
                 FadeIn(lst[1]), FadeIn(lst[2]), FadeIn(lst[3]))
        self.say("It writes to the read-only cycle counter: that must trap as illegal. And it uses a CSR value "
                 "in the very next instruction, to check that forwarding works in both directions.",
                 FadeIn(lst[4]), FadeIn(lst[5]))
        self.say("The cycle numbers may differ slightly with your design. The values may not.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Interrupts at the worst moments")
        self.badge("INTERRUPT")
        cases = self.table(["the interrupt arrives when EX holds ...", "the danger"],
                           [["a bubble", "mepc = 0: take it only for a valid instruction"],
                            ["a load, with a load-use stall behind it", "the stall freezes the PC: the trap must win"],
                            ["a taken branch", "mepc must be the branch, the branch runs again"],
                            ["a divide", "do not take it: wait until the divide has left EX"],
                            ["a CSR write", "the write must not happen: it runs again after mret"],
                            ["the handler's own first instruction", "MIE is 0: no second trap"]],
                           [5.6, 7.0], size=19, row_h=0.55)
        cases.next_to(self._title_mob, DOWN, buff=0.55)
        self.say("Now the interrupt test. In lesson six you saw why a pipeline makes interrupts hard. "
                 "The test aims at each of those moments on purpose.", FadeIn(cases.header), FadeIn(cases.rule))
        narr = ["A bubble has no program counter: your valid bit must hold the interrupt back.",
                "A load with a dependent instruction behind it: the stall and the trap collide, and the trap must win.",
                "A taken branch: mepc is the branch itself, and it runs again after mret.",
                "A divide in the middle of its thirty three cycles: our design waits.",
                "A CSR write: if it is the victim, the write must not happen.",
                "And interrupts back to back: MIE is cleared on entry, so the handler never interrupts itself."]
        for row, n in zip(cases.body, narr):
            self.say(n, FadeIn(row, shift=RIGHT * 0.2))
        self.clear_all()

        self.chapter("One of them, cycle by cycle")
        instrs = ["90: lw t2,0(sp)", "94: add t3,t2,s1", "98: li t4,7", "handler: csrr a0,mcause"]
        ch = PipeChart(instrs, 8, cell_w=1.15, cell_h=0.62, label_w=4.4, size=17, label_size=19)
        ch.place([0, 0.2, 0])
        self.say("Here is the second case, drawn out. The load from the test program is in the execute stage, "
                 "and the add behind it needs the loaded value: a load-use stall is coming.",
                 FadeIn(ch), FadeIn(ch.stage_cells(1, 1, ["IF", "ID"])), FadeIn(ch.stage_cells(2, 2, ["IF"])))
        ex = ch.cell(1, 3, "EX", EXC)
        idc = ch.cell(2, 3, "ID", SC["ID"])
        ifc = ch.cell(3, 3, "IF", SC["IF"])
        bolt = T("interrupt", size=18, color=IRQ).next_to(ch.pos(0, 3), UP, buff=0.15)
        self.say("In cycle three the timer interrupt arrives. The load is a valid instruction in EX, so it "
                 "becomes the victim: mepc gets 0x90, the address of the load.",
                 FadeIn(ex), FadeIn(idc), FadeIn(ifc), FadeIn(bolt))
        fl = VGroup(ch.cell(1, 4, "flushed", "#3a4150", text_color=EXC),
                    ch.cell(2, 4, "flushed", "#3a4150", text_color=EXC),
                    ch.cell(3, 4, "flushed", "#3a4150", text_color=EXC))
        self.say("The trap wins over the stall. The load does not go on to the memory stage, and the add and "
                 "the next instruction are flushed. None of them leaves any trace.", FadeIn(fl))
        hc = ch.stage_cells(4, 4)
        lat = T("handler in EX 3 cycles after the interrupt (measured)", size=20, color=GOOD)
        lat.next_to(ch, DOWN, buff=0.45)
        self.say("In cycle four the PC already points at the handler. Its first instruction reaches EX in cycle "
                 "six, three cycles after the interrupt: the same three cycles we measured on the reference design.",
                 FadeIn(hc), FadeIn(lat))
        self.say("After mret, the load at 0x90 runs again from the start, and this time the stall happens as "
                 "usual. The program never knows it was interrupted.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Nested traps")
        self.badge("EXCEPTION")
        nest = VGroup(
            T("main  ->  interrupt: mepc = address in main", size=23),
            T("handler  ->  ecall: mepc = address in the handler", size=23, color=EXC),
            T("mret  ->  back into the handler ... never back to main", size=23, color=EXC),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.4).next_to(self._title_mob, DOWN, buff=0.8)
        self.say("One more corner, and this one is about software. What if the handler itself traps? Say it "
                 "executes an ecall.", FadeIn(nest[0]))
        self.say("The trap overwrites mepc with the address inside the handler. The address in main, the only "
                 "way home, is gone.", FadeIn(nest[1]))
        self.say("After two mrets, the program is lost. Real operating systems handle this by saving mepc and "
                 "mcause on the stack before anything can trap again. Our handlers are small, so the rule is "
                 "simpler: a handler must never trap.", FadeIn(nest[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The goal on the board")
        self.badge("HARDWARE + SOFTWARE")
        soc = Soc(scale=0.78, shift=UP * 0.35, timer=True, irq=True)
        self.say("Now the goal for the board. This is the system you will have at the end: the timer at "
                 "0x1000_2000, and two interrupt wires into the core.", FadeIn(soc.all))
        goals = VGroup(
            T("LED 0 blinks: the timer interrupt", size=21, color=IRQ),
            T("the UART echoes every key: the receive interrupt", size=21, color=IRQ),
            T("and main? it counts prime numbers the whole time", size=21, color=GOOD),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.16).to_edge(DOWN, buff=0.25)
        bg = BackgroundRectangle(goals, color=BG, fill_opacity=0.92, buff=0.12)
        self.add(bg)
        w_t = soc.irq_wires[1][0].copy().set_stroke(color=ACCENT, width=6)
        w_u = soc.irq_wires[0][0].copy().set_stroke(color=ACCENT, width=6)
        self.say("Three things at once, on one core. LED zero blinks, driven only by the timer interrupt.",
                 FadeIn(goals[0]), ShowPassingFlash(w_t, time_width=0.5), run_time=1.5)
        self.say("Every key you type comes back in upper case, driven only by the receive interrupt.",
                 FadeIn(goals[1]), ShowPassingFlash(w_u, time_width=0.5), run_time=1.5)
        self.say("And main does its own work: it counts prime numbers and never looks at a device. That is "
                 "the whole point of this course, in one demo.", FadeIn(goals[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Your steps")
        self.badge("YOUR DESIGN")
        steps = self.table(["step", "you write", "done when"],
                           [["9a", "csr.v: Zicsr, mcycle, minstret", "test-csr passes, C reads the cycle count"],
                            ["9b", "trap CSRs, ecall, ebreak, mret, illegal", "a trap runs the handler, mret returns"],
                            ["9c", "precise traps: valid bits, flushes, priorities", "correct mepc after a load, branch, divide"],
                            ["9d", "timer.v and the timer interrupt", "LED 0 blinks from an interrupt"],
                            ["9e", "the UART receive interrupt", "the echo no longer polls"]],
                           [1.0, 5.7, 5.9], size=19, row_h=0.62, mono_cols=(0,))
        steps.next_to(self._title_mob, DOWN, buff=0.6)
        self.note("| Step | You write | Done when |\n|---|---|---|\n"
                  "| 9a | `csr.v`: the Zicsr instructions, `mcycle`, `minstret` | `make test-csr` passes, C code reads the cycle count |\n"
                  "| 9b | `mstatus`, `mtvec`, `mepc`, `mcause`, `mtval`; `ecall`, `ebreak`, `mret`; illegal instruction | a test program traps, its handler runs, `mret` returns to the right place |\n"
                  "| 9c | precise traps in the pipeline: valid bits, flushes, priorities | a trap right after a load, a branch or a divide still gives the correct `mepc` |\n"
                  "| 9d | `timer.v` (`mtime`/`mtimecmp`) and the timer interrupt | a C program blinks LED 0 from an interrupt, in simulation and on the board |\n"
                  "| 9e | the UART receive interrupt | the echo program no longer polls |")
        self.say("Here is the plan, in five steps, each small enough to finish and test on its own.",
                 FadeIn(steps.header), FadeIn(steps.rule))
        narr = ["Step 9a: the CSR unit and the six instructions, with the two counters. Done when the unit test "
                "passes and a C program can read the cycle count.",
                "Step 9b: the trap registers, ecall, ebreak, mret, and the illegal instruction check. Done when "
                "a test program traps, its handler runs, and mret comes back to the right place.",
                "Step 9c: making traps precise in the pipeline. Valid bits, flushes, priorities. Done when a trap "
                "right after a load, a branch or a divide still gives the correct mepc.",
                "Step 9d: the timer and its interrupt. Done when LED zero blinks from an interrupt, in "
                "simulation and on the board.",
                "Step 9e: the UART receive interrupt. Done when the echo program no longer polls."]
        for row, n in zip(steps.body, narr):
            self.say(n, FadeIn(row, shift=RIGHT * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Before you write any Verilog")
        self.badge(None)
        qs = VGroup(
            T("1.  Which pipeline stage reads and writes the CSRs, and why?", size=23),
            T("2.  Which rs1 value does a CSR write use: from the register file, or after forwarding?", size=23),
            T("     And which funct3 bit chooses the 5-bit immediate?", size=23),
            T("3.  How does minstret tell a real instruction from a bubble?", size=23),
            T("4.  What is the maindec row for opcode 1110011?", size=23),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.32).next_to(self._title_mob, DOWN, buff=0.7)
        if qs.width > 12.8:
            qs.scale_to_fit_width(12.8)
        qs[2].shift(RIGHT * 0.45)
        self.say("Before our last session, I asked you four questions. You have now seen everything you need to "
                 "answer them.", FadeIn(qs[0]))
        self.say("Which stage owns the CSRs. Which value of rs1 a CSR write must use. Think of an addi right "
                 "before a csrw. And which funct3 bit picks the immediate.", FadeIn(qs[1]), FadeIn(qs[2]))
        self.say("How minstret can tell a real instruction from a bubble. And what the main decoder's row for "
                 "the SYSTEM opcode should look like.", FadeIn(qs[3]), FadeIn(qs[4]))
        send = T("Write your answers down, send them to me, and then start step 9a.", size=24, color=ACCENT)
        send.to_edge(DOWN, buff=0.7)
        self.say("Write your answers down before you write any Verilog, and send them to me. A design you can "
                 "explain in four sentences is a design you can build.", FadeIn(send))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Where this leads")
        lead = bullet_list([
            "a real-time operating system: a timer tick switches between tasks",
            "catching bugs: an illegal instruction stops and reports where it happened",
            "measuring time on the board: mcycle, instead of a CYCLES register that reads 0",
            "next on the roadmap: branch prediction, and the official compliance tests",
        ], size=24, buff=0.34).next_to(self._title_mob, DOWN, buff=0.8)
        if lead.width > 12.6:
            lead.scale_to_fit_width(12.6)
        lead.to_edge(LEFT, buff=0.8)
        narr = ["Traps open doors. With a timer tick, a small operating system can switch between tasks.",
                "A bug stops the machine and tells you where.",
                "mcycle measures real time on the board.",
                "And the roadmap continues: branch prediction, and the official compliance tests."]
        for r, n in zip(lead, narr):
            self.say(n, FadeIn(r, shift=RIGHT * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.outro([
            "Four tests will be waiting: test-csr, test-trap, test-irq, and the C programs",
            "Interrupts must be tested at the worst moments: bubbles, stalls, branches, divides",
            "A handler must never trap: a second trap overwrites mepc",
            "The goal: timer, UART and main working at once on the PYNQ-Z2",
            "Five steps, 9a to 9e, each finished and tested on its own",
        ])
        bye = T("You built a CPU that can be interrupted. Now make it precise.", size=28, color=ACCENT)
        bye.to_edge(DOWN, buff=0.6)
        self.say("When we started, your CPU could only add and branch. Soon it will stop, answer the world, and "
                 "come back exactly where it was. That is what makes a processor a computer. "
                 "Thank you for following this course. Now go and build it.", FadeIn(bye))
        self.wait(2.0)
