"""Course 5, lesson 2 - Polling versus interrupts."""
from t_common import *

# measured (data/measurements.md)
POLL_PASSES = 692        # echo.c: passes of the polling loop for one byte
POLL_CYCLES = 4132       # start bit -> program reads RXDATA
FRAME = 4340             # one character on the wire: 10 bits x 434 cycles
H_CYCLES = 25            # irq_echo.c: trap taken -> mret leaves EX
MAIN_PASSES = 702        # irq_echo.c: main's work++ loop in the same window
H_INSTR = 23             # on_uart: instructions (data/irq_echo.dis)


class T2_PollingVsInterrupts(TLesson):
    lesson_id = "02"
    lesson_title = "Polling versus interrupts"
    video_name = "t2_polling_vs_interrupts"

    def timeline(self, y, label, segs, total=FRAME, width=10.4):
        """segs: list of (cycles, colour, text). Returns the group."""
        x0 = -width / 2 + 1.0
        bar = VGroup()
        x = x0
        for cyc, col, txt in segs:
            w = max(width * cyc / total, 0.06)
            r = Rectangle(width=w, height=0.6, stroke_width=0, fill_color=col, fill_opacity=0.85)
            r.move_to([x + w / 2, y, 0])
            bar.add(r)
            x += w
        name = T(label, size=22, color=FG).next_to(bar, LEFT, buff=0.3)
        texts = VGroup()
        for (cyc, col, txt), r in zip(segs, bar):
            if txt:
                t = T(txt, size=17, color=BG if r.width > 3 else col, weight=BOLD)
                if r.width > 3:
                    t.move_to(r)
                else:
                    t.next_to(r, UP, buff=0.1)
                texts.add(t)
        return VGroup(name, bar, texts)

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Two ways to wait")
        q1 = T("Is there a byte?  No.  Is there a byte?  No.  Is there a byte? ...", size=24, color=BAD)
        q2 = T("\"Wake me when there is a byte.\"", size=24, color=IRQ)
        VGroup(q1, q2).arrange(DOWN, buff=0.9).shift(UP * 0.5)
        l1 = T("polling", size=20, color=BAD, weight=BOLD).next_to(q1, UP, buff=0.2)
        l2 = T("interrupt", size=20, color=IRQ, weight=BOLD).next_to(q2, UP, buff=0.2)
        self.say("There are exactly two ways for a processor to learn that something has happened "
                 "outside.", run_time=0.5)
        self.say("The first: keep asking. Is there a byte? No. Is there a byte? No. That is polling, "
                 "and it is what your echo program does today.", FadeIn(l1), FadeIn(q1))
        self.say("The second: let the device tell you. The processor goes about its business, and "
                 "when the byte arrives, the UART raises a signal and the processor is interrupted. "
                 "That is an interrupt.", FadeIn(l2), FadeIn(q2))
        self.clear_all(keep_title=True)

        axis = NumberLine(x_range=[0, FRAME, 1000], length=10.4, include_numbers=False,
                          color=DIM).shift(DOWN * 2.3 + RIGHT * 0.5)
        ticks = VGroup(*[T(str(v), size=15, color=DIM).next_to(axis.n2p(v), DOWN, buff=0.15)
                         for v in (0, 1000, 2000, 3000, 4000)])
        acap = T("clock cycles while one character arrives (10 bits x 434 cycles = 4340)", size=17,
                 color=DIM).next_to(ticks, DOWN, buff=0.15)
        poll = self.timeline(1.2, "polling", [(POLL_CYCLES, BAD, f"lw, andi, beq  x {POLL_PASSES}"),
                                              (FRAME - POLL_CYCLES, GOOD, "")])
        irq = self.timeline(-0.6, "interrupt", [(FRAME - H_CYCLES, GOOD, f"main: its own work, {MAIN_PASSES} loop passes"),
                                                (H_CYCLES, IRQ, "handler")])
        self.say("Let us draw both on the same time axis: the forty three hundred cycles during which "
                 "one character travels down the serial line at 115200 baud.",
                 Create(axis), FadeIn(ticks), FadeIn(acap))
        self.say(f"With polling, the processor spends {POLL_CYCLES} of them going round the same three "
                 "instructions. Red means the cycles are gone: nothing useful happens.", FadeIn(poll))
        self.say("With an interrupt, the processor keeps running its own program. Only when the stop "
                 "bit has arrived does it spend a short moment in a handler, the thin cyan sliver at "
                 "the end, and then it goes back.", FadeIn(irq))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Measured, not imagined")
        self.badge("MEASURED")
        src = data("irq_echo.c").strip("\n")
        shown = "\n".join(re.sub(r"\s*/\*.*?\*/", "", l).rstrip() for l in src.splitlines())
        shown = shown.replace("\n\n\n", "\n\n")
        c = self.code(shown, size=16, max_w=6.8, max_h=5.8).to_edge(LEFT, buff=0.3)
        self.note("`data/irq_echo.c`, the same echo, interrupt driven:\n\n```c\n" + src + "\n```")
        self.say("Is that picture honest? I built a reference copy of your pipeline with the trap "
                 "hardware this course recommends, and ran the same echo, written with an interrupt "
                 "handler. The copy is not in the repository: that hardware is yours to write.",
                 FadeIn(c))
        mh = self.mark_range(c, "void __attribute__", "UART_TXDATA = c;", color=IRQ)
        self.say("The handler does what get char and put char did: read the byte, clear receive "
                 "valid, convert, send. Do not worry yet about the attribute or the strange CSR lines; "
                 "lessons three to five explain every one of them.", Create(mh))
        mm = self.mark(c, "work++", color=GOOD)
        self.say("And main? Main no longer waits at all. It just counts, forever. That counter is our "
                 "stand-in for real work.", Create(mm))
        tab = self.table(["one character", "polling", "interrupt"],
                         [["cycles spent on it", f"{POLL_CYCLES}", f"{H_CYCLES}"],
                          ["useful work meanwhile", "none", f"{MAIN_PASSES} loop passes"],
                          ["share of the CPU", "100 %", "about 0.6 %"]],
                         [2.8, 1.25, 2.0], size=17, row_h=0.62,
                         colors=[[None, BAD, IRQ], [None, BAD, GOOD], [None, BAD, IRQ]])
        tab.next_to(c, RIGHT, buff=0.35).shift(DOWN * 0.3)
        self.say(f"Here are the measured numbers. The trap is taken in the very cycle the byte becomes "
                 f"valid, and {H_CYCLES} cycles later the handler has returned.",
                 FadeIn(tab.header), FadeIn(tab.rule), FadeIn(tab.body[0]))
        self.say(f"In the same window, main went round its loop {MAIN_PASSES} times. Compare that with "
                 f"the {POLL_PASSES} passes of pure waiting before. Same hardware, same byte, but the "
                 "processor's attention is free.", FadeIn(tab.body[1]))
        self.say(f"Twenty five cycles out of forty three hundred: about six tenths of one percent of the "
                 "processor.", FadeIn(tab.body[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Polling is not wrong")
        left = VGroup(T("poll when", size=26, color=BAD, weight=BOLD),
                      bullet_list(["events come back to back", "you have nothing else to do",
                                   "you need the lowest, most predictable delay"], size=21)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.3)
        right = VGroup(T("interrupt when", size=26, color=IRQ, weight=BOLD),
                       bullet_list(["events are rare or irregular", "the CPU has other work",
                                    "you want to sleep until something happens"], size=21)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.3)
        both = VGroup(left, right).arrange(RIGHT, buff=0.9, aligned_edge=UP)
        both.scale_to_fit_width(min(both.width, 12.6)).move_to(UP * 0.6)
        self.say("Now a word of caution, because engineering is about trade-offs. Polling is not "
                 "wrong. It is wrong for the echo program, which waits a long time for rare events.")
        self.say("Poll when events come back to back and you have nothing else to do. Then an "
                 "interrupt only adds the cost of entering and leaving a handler, for every single "
                 "event.", FadeIn(left, shift=RIGHT * 0.2))
        self.say("Interrupt when events are rare or irregular, or when the processor has other work, "
                 "or should sleep until something happens.", FadeIn(right, shift=LEFT * 0.2))
        boot = VGroup(sw_box("your bootloader", 3.6, 0.8, size=20),
                      T("bytes arrive back to back, nothing else to do: it stays polled", size=20, color=DIM)) \
            .arrange(RIGHT, buff=0.4).to_edge(DOWN, buff=1.3)
        self.say("Your bootloader is the perfect example. While a program streams in, the bytes "
                 "arrive one after another and there is nothing else to do. It stays polled, and that "
                 "is the right decision.", FadeIn(boot))
        dma = T("A third way, for large transfers: DMA, a small engine that copies data without the CPU.",
                size=19, color=DIM).to_edge(DOWN, buff=0.5)
        self.say("For completeness: large systems have a third way, direct memory access, a small "
                 "engine that moves whole blocks of data without the processor. We will not need it.",
                 FadeIn(dma))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Exceptions and interrupts")
        lt = VGroup(T("exception", size=30, color=EXC, weight=BOLD),
                    T("synchronous: caused by an instruction", size=20, color=DIM),
                    bullet_list(["illegal instruction", "ecall, ebreak", "misaligned access",
                                 "page fault (with virtual memory)"], size=21)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.25)
        rt = VGroup(T("interrupt", size=30, color=IRQ, weight=BOLD),
                    T("asynchronous: caused by the outside", size=20, color=DIM),
                    bullet_list(["timer", "a device: UART, button, network", "another core"], size=21)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.25)
        VGroup(lt, rt).arrange(RIGHT, buff=1.4, aligned_edge=UP).shift(UP * 0.5)
        self.say("Now some vocabulary, because the words matter. There are two kinds of events that "
                 "stop a program.")
        self.badge("EXCEPTION")
        self.say("An exception is synchronous. It is caused by the instruction itself: an illegal "
                 "word, an ecall, an ebreak, a misaligned access, a page fault in a machine with "
                 "virtual memory. Run the program again with the same input, and it happens at exactly "
                 "the same instruction.", FadeIn(lt, shift=RIGHT * 0.2))
        self.badge("INTERRUPT")
        self.say("An interrupt is asynchronous. It comes from outside: a timer, a device, another "
                 "core. It has nothing to do with the instruction that happens to be running. Run the "
                 "program again, and it lands somewhere else.", FadeIn(rt, shift=LEFT * 0.2))
        trap = VGroup(T("trap", size=30, color=CSR, weight=BOLD),
                      T("=  either one: the CPU stops the program and runs a handler", size=22)) \
            .arrange(RIGHT, buff=0.3).to_edge(DOWN, buff=1.0)
        self.badge(None)
        self.say("And the word for either one is trap. A trap stops the normal flow and runs a "
                 "handler. This is the RISC-V terminology, and we will use it from now on.", FadeIn(trap))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("One mechanism for both")
        steps = ["stop the program", "jump to the handler", "handle the cause", "return"]
        boxes, arrows = self.flow(steps, colors=[CSR, CSR, SW, GOOD], w=2.7, h=1.0, size=19, buff=0.5)
        VGroup(boxes, arrows).shift(UP * 0.6)
        self.say("Why should one mechanism serve both? Look at what has to happen. Stop the program. "
                 "Jump to a handler. Deal with the cause. Return.",
                 LaggedStart(*[FadeIn(b_) for b_ in boxes], lag_ratio=0.3),
                 LaggedStart(*[GrowArrow(a) for a in arrows], lag_ratio=0.3), run_time=2.5)
        diff = self.table(["", "exception", "interrupt"],
                          [["what caused it", "this instruction", "a device"],
                           ["return to", "the next instruction", "the same instruction"]],
                          [3.0, 3.4, 3.4], size=20, row_h=0.65,
                          colors=[[None, EXC, IRQ], [None, EXC, IRQ]]).shift(DOWN * 1.6)
        self.say("Only two details differ: what caused the trap, and where to come back to. The "
                 "hardware path is the same, so we build it once.", FadeIn(diff))
        self.say("The second row is subtle, and we will return to it in lesson four. An instruction "
                 "that caused an exception must not simply run again. An instruction that was "
                 "interrupted never ran at all, so it must.",
                 Indicate(diff.body[1], color=ACCENT, scale_factor=1.03))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What the hardware must provide")
        self.badge("CSR")
        need = [("where to go", "mtvec", "trap vector: the handler's address"),
                ("where we were", "mepc", "exception PC"),
                ("why", "mcause", "the cause code"),
                ("on / off switches", "mstatus.MIE, mie", "global and per-source enable"),
                ("what is waiting", "mip", "pending interrupts"),
                ("a way back", "mret", "an instruction, not a register")]
        rows = VGroup()
        for i, (what, name, expl) in enumerate(need):
            r = VGroup(T(what, size=22).move_to([-5.6, 0, 0], aligned_edge=LEFT),
                       M(name, size=22, color=CSR).move_to([-2.2, 0, 0], aligned_edge=LEFT),
                       T(expl, size=19, color=DIM).move_to([1.6, 0, 0], aligned_edge=LEFT))
            r.shift(UP * (2.0 - i * 0.62))
            rows.add(r)
        self.say("So, as an architect, write down what the hardware must provide. A list of "
                 "requirements, before any design.")
        self.say("Somewhere to go: the address of the handler, the trap vector, mtvec. Somewhere to "
                 "remember where we were: mepc. A record of why: mcause.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in rows[:3]], lag_ratio=0.4), run_time=2)
        self.say("Switches to turn interrupts on and off, globally with the MIE bit of mstatus, and "
                 "per source with mie. A way to see what is waiting: mip. And a way back: the "
                 "instruction mret.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in rows[3:]], lag_ratio=0.4), run_time=2)
        self.say("Notice that almost all of them are registers, but not ordinary ones. They control "
                 "the processor itself. RISC-V calls them control and status registers, CSRs, and "
                 "keeps them in a separate address space. To reach them, we first need new "
                 "instructions. That is the extension called Zicsr.",
                 *[Indicate(r[1], color=CSR, scale_factor=1.05) for r in rows[:5]])
        q = self.question("Why not make these ordinary memory-mapped registers, like the UART? What would go wrong?",
                          size=22)
        self.say("Here is a question to think about before the next lesson. Why not simply make these "
                 "ordinary memory-mapped registers, like the UART's? What could go wrong?", FadeIn(q))
        self.clear_all()

        self.outro([
            "Polling asks again and again; an interrupt lets the device signal the CPU.",
            f"Measured: polling spends {POLL_CYCLES} cycles per character, the handler {H_CYCLES}.",
            "Polling is still right when events come back to back: the bootloader stays polled.",
            "Exception: caused by an instruction. Interrupt: caused by the outside. Trap: either.",
            "The hardware needs mtvec, mepc, mcause, enables, pending bits, and mret.",
        ], next_title="Zicsr: six instructions for a second register file")
