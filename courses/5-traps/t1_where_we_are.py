"""Course 5, lesson 1 - Where we are, and what is missing."""
from t_common import *

# measured (data/measurements.md): echo.c, one byte at 115200 baud, 50 MHz
POLL_PASSES = 692
POLL_CYCLES = 4132


class T1_WhereWeAre(TLesson):
    lesson_id = "01"
    lesson_title = "Where we are, and what is missing"
    video_name = "t1_where_we_are"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("The machine you built")
        self.badge("HARDWARE")
        soc = Soc(scale=0.82, shift=DOWN * 0.15)
        self.say("Let us begin by looking at what you have built. This is your system on a chip, "
                 "exactly as it is in soc dot v today.",
                 FadeIn(soc.chip), FadeIn(soc.chip_lbl), FadeIn(soc.core), run_time=1.5)
        self.say("In the middle, a five-stage pipelined processor that implements RV32IM: the base "
                 "integer instructions, plus multiply and divide.",
                 Indicate(soc.core.strip, color=ACCENT, scale_factor=1.05))
        self.say("On the left, the instruction memory, five hundred twelve words, which now has a "
                 "write port. On the right, a data bus with an address decoder, sixteen kilobytes of "
                 "data memory, your UART at 0x1000_1000, and a small I/O port.",
                 FadeIn(soc.imem), FadeIn(soc.instr_path), FadeIn(soc.dec), FadeIn(soc.dmem),
                 FadeIn(soc.uart), FadeIn(soc.io), FadeIn(soc.data_path), FadeIn(soc.dec_path),
                 run_time=2.5)
        self.say("And it does not only live in simulation. It runs on the PYNQ-Z2 board. A "
                 "bootloader that you wrote in C receives a program over the serial line, stores it "
                 "in instruction memory, and jumps to it.",
                 FadeIn(soc.pins), Indicate(soc.uart, color=ACCENT, scale_factor=1.03))
        self.say("That is a real computer. But if we look closely, we find three things that every "
                 "practical computer can do, and yours cannot. This lesson is about those three gaps.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Gap 1: the CPU can only wait by looping")
        self.badge("SOFTWARE")
        src = data("echo.c").strip("\n")
        c = self.code(src, size=17, max_w=6.0, max_h=5.4).to_edge(LEFT, buff=0.4)
        self.note("`sw/examples/echo.c`:\n\n```c\n" + src + "\n```")
        self.say("Here is the echo program from the examples. It waits for a character, turns "
                 "lower case into upper case, and sends it back.", FadeIn(c))
        m = self.mark(c, "get_char", color=ACCENT)
        self.say("The interesting line is get char. How does the program wait for a key? Let us look "
                 "at what the compiler made of it.", Create(m))
        rows = dis_file("echo_main.dis")
        loop = [r for r in rows if r.split(":")[0].strip() in ("bc", "c0", "c4")]
        right = self.code("\n".join(loop), lang="asm", size=19, max_w=6.4, max_h=2.0)
        right.next_to(c, RIGHT, buff=0.5).align_to(c, UP)
        lbl = T("the loop inside get_char (data/echo_main.dis)", size=17, color=DIM) \
            .next_to(right, DOWN, buff=0.15)
        self.note("The polling loop from `data/echo_main.dis`:\n\n```\n" + "\n".join(loop) + "\n```")
        self.say("Three instructions. Load the UART status register. Keep only bit one, receive "
                 "valid. If it is zero, branch back and load again.", FadeIn(right), FadeIn(lbl))
        self.say("This is called polling. The processor asks the device, again and again: do you "
                 "have something for me? Do you have something for me now?")
        self.clear_all(keep_title=True)

        # pipeline chart of one pass
        instrs = ["bc: lw a5,0(a4)", "c0: andi a5,a5,2", "c4: beq a5,zero,bc", "c8: lw a3,0(a2)",
                  "cc: sw a6,0(a4)", "bc: lw a5,0(a4)"]
        pc = PipeChart(instrs, 9, cell_w=0.9, cell_h=0.55, label_w=3.4, label_size=17)
        pc.place(UP * 0.6)
        cells = VGroup()
        cells.add(pc.stage_cells(1, 1))
        cells.add(VGroup(pc.cell(2, 2, "IF", SC["IF"]), pc.cell(2, 3, "ID", SC["ID"]),
                         pc.cell(2, 4, "ID", SC["ID"], opacity=0.45), pc.cell(2, 5, "EX", SC["EX"]),
                         pc.cell(2, 6, "MEM", SC["MEM"]), pc.cell(2, 7, "WB", SC["WB"])))
        cells.add(VGroup(pc.cell(3, 3, "IF", SC["IF"]), pc.cell(3, 4, "IF", SC["IF"], opacity=0.45),
                         pc.cell(3, 5, "ID", SC["ID"]), pc.cell(3, 6, "EX", SC["EX"]),
                         pc.cell(3, 7, "MEM", SC["MEM"]), pc.cell(3, 8, "WB", SC["WB"])))
        fl1 = VGroup(pc.cell(4, 5, "IF", SC["IF"], opacity=0.3), pc.bubble(4, 6, "flush"))
        fl2 = VGroup(pc.bubble(5, 6, "flush"))
        nxt = VGroup(pc.cell(6, 7, "IF", SC["IF"]), pc.cell(6, 8, "ID", SC["ID"]),
                     pc.cell(6, 9, "EX", SC["EX"]))
        self.say("Let us follow one pass of this loop through your pipeline, cycle by cycle.",
                 FadeIn(pc), FadeIn(cells[0]))
        self.say("The and-immediate needs the loaded value, so it waits one cycle in decode: the "
                 "load-use stall your hazard unit inserts.", FadeIn(cells[1]), FadeIn(cells[2]))
        self.say("The branch is resolved in execute, in cycle six. It is taken, so the two "
                 "instructions fetched behind it are flushed.", FadeIn(fl1), FadeIn(fl2))
        brace = BraceBetweenPoints(pc.pos(7, 1) + LEFT * 0.42 + DOWN * 0.1,
                                   pc.pos(7, 7) + LEFT * 0.42 + DOWN * 0.1, DOWN, color=ACCENT)
        bt = T("one pass = 6 cycles", size=22, color=ACCENT).next_to(brace, DOWN, buff=0.1)
        self.say("And in cycle seven the same load is fetched again. One pass costs six cycles, "
                 "and only three of them do anything.", FadeIn(nxt), GrowFromCenter(brace), FadeIn(bt))
        self.clear_all(keep_title=True)

        self.badge("MEASURED")
        big = VGroup(
            VGroup(T(f"{POLL_PASSES}", size=72, weight=BOLD, color=BAD),
                   T("passes of the loop", size=22, color=DIM)).arrange(DOWN, buff=0.15),
            VGroup(T(f"{POLL_CYCLES}", size=72, weight=BOLD, color=BAD),
                   T("cycles of waiting", size=22, color=DIM)).arrange(DOWN, buff=0.15),
        ).arrange(RIGHT, buff=2.0).shift(UP * 0.6)
        cap = T("for ONE character at 115200 baud, CPU at 50 MHz  (data/measurements.md)", size=20,
                color=DIM).next_to(big, DOWN, buff=0.6)
        self.say("How often does it go round? I measured it on your SoC in simulation, with the UART "
                 "at 115200 baud and the clock at fifty megahertz, exactly as on the board.",
                 FadeIn(cap))
        self.say(f"For one single character, the loop ran {POLL_PASSES} times. That is {POLL_CYCLES} "
                 "clock cycles, about six cycles per pass, just to learn that a key was pressed.",
                 LaggedStart(*[FadeIn(b_, shift=UP * 0.2) for b_ in big], lag_ratio=0.4))
        self.say("Waste is only half of the problem. The deeper problem is that during all this time "
                 "the processor can do nothing else. It cannot blink an LED, it cannot compute, it "
                 "cannot watch a second device. Its attention belongs to one loop.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Gap 2: mistakes go unnoticed")
        self.badge("HARDWARE")
        word = VGroup(T("Suppose the CPU fetches this word:", size=24, color=DIM),
                      M("0x00000000", size=44, color=EXC)).arrange(DOWN, buff=0.3).shift(UP * 1.8)
        self.say("Second gap. Suppose the processor fetches the word zero. Every bit is zero. Is "
                 "that an instruction?", FadeIn(word))
        self.say("No. Its opcode, the lowest seven bits, is all zeros, and RISC-V defines no "
                 "instruction with that opcode. In fact, the all-zero word is deliberately illegal, "
                 "so that running into empty memory can be caught.")
        md = read("code/maindec.v").splitlines()
        a = next(i for i, l in enumerate(md) if "default" in l)
        snippet = "\n".join(l.rstrip() for l in md[a:a + 4])
        cd = self.code(snippet, lang="verilog", size=20, max_w=11.5, max_h=2.0).next_to(word, DOWN, buff=0.5)
        self.note("The `default:` row of `code/maindec.v`:\n\n```verilog\n" + snippet + "\n```")
        self.say("So what does your CPU do with it? Look at the default row of your main decoder. "
                 "Register write zero, memory write zero, no branch, no jump.", FadeIn(cd))
        res = T("result: it behaves like a nop, and the CPU moves on", size=26, color=EXC) \
            .next_to(cd, DOWN, buff=0.45)
        self.say("Nothing is written anywhere. The illegal word quietly behaves like a no-op, and the "
                 "processor fetches the next word, and the next.", FadeIn(res))
        self.say("Imagine a bad function pointer, or a jump into data. Your CPU slides through "
                 "garbage, and the only symptom you ever see is a wrong answer, much later. A real "
                 "machine stops at once and reports two facts: what went wrong, and where.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Gap 3: no sense of time, no way to ask for help")
        rows = self.table(["want", "today"],
                          [["wait 1 second", "a loop, counted by hand"],
                           ["measure cycles on the board", "CYCLES reads 0 (testbench only)"],
                           ["ask for a service (ecall)", "nowhere to go"]],
                          [5.6, 6.2], size=22, row_h=0.75).shift(UP * 0.5)
        self.say("The third gap is really two. First, time. Your SoC has no timer. If a program "
                 "wants to wait one second, it runs an empty loop whose length you counted by hand.",
                 FadeIn(rows.header), FadeIn(rows.rule), FadeIn(rows.body[0]))
        self.say("The cycle counter in runtime dot h is a testbench device: in simulation it works, "
                 "on the board it reads zero.", FadeIn(rows.body[1]))
        self.say("Second, help. The instruction ecall is how a program asks an operating system for "
                 "a service. On your CPU, there is simply nowhere for it to go.", FadeIn(rows.body[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The cure: the trap")
        self.badge("HARDWARE + SOFTWARE")
        prog = VGroup(*[M(s, size=20) for s in ["add  ...", "lw   ...", "sw   ...", "beq  ...",
                                                    "addi ..."]]).arrange(DOWN, aligned_edge=LEFT, buff=0.22)
        pbox = sw_box("", prog.width + 0.8, prog.height + 0.7)
        prog.move_to(pbox)
        plbl = T("your program", size=20, color=SW).next_to(pbox, UP, buff=0.12)
        pg = VGroup(pbox, prog, plbl).move_to(LEFT * 3.5 + DOWN * 0.3)
        hand = VGroup(*[M(s, size=20) for s in ["save registers", "find the cause", "handle it",
                                                    "mret"]]).arrange(DOWN, aligned_edge=LEFT, buff=0.22)
        hbox = sw_box("", hand.width + 0.8, hand.height + 0.7, color=CSR)
        hand.move_to(hbox)
        hg = VGroup(hbox, hand)
        ht = T("trap handler", size=20, color=CSR).next_to(hbox, UP, buff=0.12)
        hg.add(ht)
        hg.move_to(RIGHT * 3.5 + DOWN * 0.3)
        self.say("All three gaps have the same cure. We need a way for the hardware to stop the "
                 "normal flow of a program, jump to a known piece of code, and later come back as if "
                 "nothing had happened.", FadeIn(pg), FadeIn(hg))
        pout = np.array([pbox.get_right()[0] + 0.1, prog[2].get_y(), 0])
        go = CurvedArrow(pout + UP * 0.1, hbox.get_left() + UP * 0.6,
                         angle=-TAU / 8, color=EXC)
        back = CurvedArrow(hbox.get_left() + DOWN * 0.7, pout + DOWN * 0.15,
                           angle=-TAU / 8, color=GOOD)
        g1 = T("jump to a known address,\nremember where and why", size=18, color=EXC) \
            .next_to(go, UP, buff=0.1)
        g2 = T("return", size=18, color=GOOD).next_to(back, DOWN, buff=0.1)
        self.say("That mechanism is called a trap. The hardware jumps to a handler, and it "
                 "remembers two things: where the program was, and why it was stopped.",
                 Create(go), FadeIn(g1))
        self.say("When the handler is done, one special instruction returns to exactly that place.",
                 Create(back), FadeIn(g2))
        causes = VGroup(T("a key arrives", size=20, color=IRQ), T("an illegal word", size=20, color=EXC),
                        T("the timer rings", size=20, color=IRQ), T("ecall", size=20, color=EXC)) \
            .arrange(RIGHT, buff=0.7).to_edge(DOWN, buff=0.5)
        self.say("A key arriving, an illegal instruction, a timer reaching its alarm, a program "
                 "asking for help: all of them become traps, handled by the same machinery.",
                 LaggedStart(*[FadeIn(c_, shift=UP * 0.2) for c_ in causes], lag_ratio=0.3))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The road through this course")
        plan = [("1", "Where we are, and what is missing"), ("2", "Polling versus interrupts"),
                ("3", "Zicsr: six instructions for the CSRs"), ("4", "Machine mode and the trap CSRs"),
                ("5", "The software side: handlers in C"), ("6", "Precise traps in a pipeline"),
                ("7", "The hardware plan: modules and signals"), ("8", "Testing, the board demo, your steps")]
        col = VGroup(*[VGroup(M(n, size=20, color=ACCENT), T(t, size=21)).arrange(RIGHT, buff=0.3)
                       for n, t in plan]).arrange(DOWN, aligned_edge=LEFT, buff=0.22)
        col.to_edge(LEFT, buff=0.8).next_to(self._title_mob, DOWN, buff=0.5).to_edge(LEFT, buff=0.8)
        self.say("Here is our road. First the idea: why interrupts, and when polling is still the "
                 "right choice. Then the instructions that reach the control and status registers, "
                 "the extension called Zicsr.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in col[:3]], lag_ratio=0.3))
        self.say("Then the registers of machine mode, and the software that runs when a trap "
                 "happens.", LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in col[3:5]], lag_ratio=0.3))
        self.say("And then the heart of the matter for a computer architect: how to take a trap "
                 "precisely in a pipeline with five instructions in flight. We finish with the plan "
                 "for your hardware and the tests that will check it.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in col[5:]], lag_ratio=0.3))
        steps = self.table(["step", "you build"],
                           [["9a", "csr.v: Zicsr, mcycle, minstret"],
                            ["9b", "trap CSRs, ecall, ebreak, mret, illegal"],
                            ["9c", "precise traps in the pipeline"],
                            ["9d", "timer + timer interrupt"],
                            ["9e", "UART receive interrupt"]],
                           [1.0, 5.2], size=19, row_h=0.5, colors=[[ACCENT, None]] * 5)
        steps.to_edge(RIGHT, buff=0.5).align_to(col, UP)
        self.say("As always, you write the Verilog. The course gives you the decisions and the "
                 "reasons behind them, in five steps, nine A to nine E.", FadeIn(steps))
        q =self.question("Name one program you would write if the CPU could do two things at once.", size=22)
        self.say("Before we continue, a question for you. Think of one program you would write if "
                 "your processor could pay attention to two things at once.", FadeIn(q))
        self.clear_all()

        self.outro([
            "Your SoC runs RV32IM programs on the board, loaded by your bootloader.",
            f"Polling one character costs {POLL_PASSES} passes, {POLL_CYCLES} cycles, and all of the CPU's attention.",
            "An illegal word such as 0x00000000 runs as a nop: errors go unnoticed.",
            "No timer, and ecall has nowhere to go.",
            "The cure for all three is one mechanism: the trap.",
        ], next_title="Polling versus interrupts")
