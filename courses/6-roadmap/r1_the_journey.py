"""Course 6, part 1 - The journey so far: from a single-cycle CPU to interrupts on the board."""
from r_common import *

# measured on this repository (README.md, "Where the numbers come from")
SC_NS, SC_MHZ = 26.4, 37.9          # single-cycle, Quartus, Cyclone IV (course 1)
CPI = "1.536"                       # logs/benchmark_report.txt: 25,999 instructions, 39,932 cycles
FMAX_NO_M, FMAX_DIV1 = 81.9, 10.5   # course 3: Vivado, Artix-7
WNS = 1.41                          # build/fpga/boot/timing.rpt at 50 MHz
LUTS = "4,294"                      # build/fpga/boot/utilization.rpt (8% of the Zynq-7020)
POLL_PASSES, POLL_CYCLES = 692, 4132
LOOP_IRQ = "20,961"                 # echo_irq.c: main's loop while five keys arrived


class R1_TheJourney(RLesson):
    lesson_id = "01"
    lesson_title = "The journey so far"
    video_name = "r1_the_journey"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Six weeks, one computer")
        self.badge("THE JOURNEY")
        st = self.stats([("6 weeks", "28 October to December"), ("131", "commits"),
                         ("~1,950", "lines of your Verilog and C"), ("20", "test targets in CI")],
                        size=46, buff=0.8).shift(UP * 1.2)
        self.say("Six weeks ago, on the twenty-eighth of October, this repository held one thing: a "
                 "single-cycle RISC-V processor, with a testbench. Today it holds a small computer that "
                 "runs C programs on a real FPGA board, loads them over a serial cable, and reacts to "
                 "interrupts.",
                 LaggedStart(*[FadeIn(s, shift=UP * 0.2) for s in st], lag_ratio=0.3), run_time=2.5)
        self.say("One hundred and thirty-one commits. About nineteen hundred and fifty lines of Verilog "
                 "and C, every one of them written by you. And twenty test targets that run on every "
                 "push.")
        steps = [("single-cycle", None), ("pipeline", None), ("C programs", None),
                 ("SoC + decoder", None), ("M extension", None), ("UART", None),
                 ("FPGA board", None), ("bootloader", None), ("traps + irq", None)]
        rd = self.road(steps, y=-1.5, size=17)
        self.say("This video walks the road once more, step by step. For each step: what you built, "
                 "why it was needed, one number that was measured, and how a C program got into the "
                 "machine and how its output got out.",
                 Create(rd.line), LaggedStart(*[AnimationGroup(FadeIn(d), FadeIn(l))
                                                for d, l in zip(rd.dots, rd.labels)], lag_ratio=0.15),
                 run_time=3)
        self.say("The next video looks forward: your own microcontroller, two cores, firmware and an "
                 "operating system, and where this project can lead in research.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 1: the single-cycle CPU")
        self.badge("HARDWARE")
        names = ["instruction\nmemory", "register\nfile", "ALU", "data\nmemory", "write\nback"]
        cols = [SC[s] for s in STAGES]
        chain = VGroup(*[box(n, 2.0, 1.1, color=c, size=17) for n, c in zip(names, cols)]) \
            .arrange(RIGHT, buff=0.45).shift(UP * 1.2)
        arrs = VGroup(*[arrow(chain[i].get_right(), chain[i + 1].get_left()) for i in range(4)])
        self.say("It started with the single-cycle CPU. Every instruction is fetched, decoded, "
                 "executed, and written back in one long clock cycle.",
                 LaggedStart(*[FadeIn(c) for c in chain], lag_ratio=0.2), FadeIn(arrs))
        brace = Brace(chain, DOWN, color=BAD)
        bt = T(f"one clock cycle must fit the slowest instruction, lw:  {SC_NS} ns  =  {SC_MHZ} MHz",
               size=22, color=BAD).next_to(brace, DOWN, buff=0.15)
        self.say(f"Simple, and correct: one instruction per cycle. But the clock must wait for the "
                 f"slowest instruction, the load, which passes through every block. Quartus measured "
                 f"{SC_NS} nanoseconds, so {SC_MHZ} megahertz.", GrowFromCenter(brace), FadeIn(bt))
        ref = T("frozen in ref/single_cycle: every later CPU is compared against it",
                size=21, color=DONE).to_edge(DOWN, buff=0.7)
        self.say("And it never went away. It is frozen in the folder ref slash single cycle, and to this "
                 "day every program that runs on your pipeline is compared, register by register, "
                 "against it.", FadeIn(ref))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 2: the five-stage pipeline")
        self.badge("HARDWARE")
        pc = PipeChart(["add x5, x1, x2", "sub x6, x5, x3", "lw  x7, 0(x6)", "or  x8, x7, x1"],
                       8, cell_w=0.95, cell_h=0.55, label_w=3.0, label_size=17)
        pc.place(UP * 0.9)
        rows = VGroup(pc.stage_cells(1, 1), pc.stage_cells(2, 2), pc.stage_cells(3, 3),
                      VGroup(pc.cell(4, 4, "IF", SC["IF"]), pc.cell(4, 5, "ID", SC["ID"]),
                             pc.cell(4, 6, "ID", SC["ID"], opacity=0.45), pc.cell(4, 7, "EX", SC["EX"]),
                             pc.cell(4, 8, "MEM", SC["MEM"])))
        self.say("Course one cut that long path into five stages, with four pipeline registers between "
                 "them. Now five instructions are in flight at once, and the clock only has to fit the "
                 "slowest stage.", FadeIn(pc), LaggedStart(*[FadeIn(r) for r in rows[:3]], lag_ratio=0.3))
        haz = self.table(["problem", "your fix", "cost"],
                         [["a result needed before it is written", "forwarding", "0 cycles"],
                          ["a load, used by the next instruction", "stall in decode", "1 cycle"],
                          ["a taken branch or a jump", "flush 2 instructions", "2 cycles"]],
                         [5.6, 3.8, 1.8], size=19, row_h=0.5).to_edge(DOWN, buff=0.5)
        self.say("Overlap has a price: hazards. A result that is needed before it is written back is "
                 "forwarded. A load followed by its use waits one cycle in decode. And a taken branch "
                 "flushes the two instructions fetched behind it.",
                 FadeIn(rows[3]), FadeIn(haz.header), FadeIn(haz.rule),
                 LaggedStart(*[FadeIn(r) for r in haz.body], lag_ratio=0.4), run_time=2.5)
        self.clear_all(keep_title=True)
        st = self.stats([(CPI, "cycles per instruction"), ("25,999", "instructions, 5 programs"),
                         ("0", "differences from the reference")], size=56).shift(UP * 0.4)
        self.badge("MEASURED")
        self.say(f"Your benchmark measured it: five programs, twenty-six thousand instructions, "
                 f"{CPI} cycles per instruction. A little more than one, because of the stalls and "
                 f"flushes, but every stage is now short. And every register and every word of memory "
                 f"matched the single-cycle reference.",
                 LaggedStart(*[FadeIn(s, shift=UP * 0.2) for s in st], lag_ratio=0.3))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 3: C on your CPU")
        self.badge("PC TOOLS")
        labels = ["fib.c", "gcc -O2\nrv32i", "linker\nlink.ld", "elf2hex", "text.hex\ndata.hex"]
        kinds = ["sw", "tool", "tool", "tool", "tool"]
        cl = [SW, TOOL, TOOL, TOOL, TOOL]
        fl = VGroup(*[box(l, 2.1, 1.0, color=c, kind=k, size=17) for l, k, c in zip(labels, kinds, cl)]) \
            .arrange(RIGHT, buff=0.45).shift(UP * 1.3)
        fa = VGroup(*[arrow(fl[i].get_right(), fl[i + 1].get_left()) for i in range(4)])
        self.say("Course two taught the machine C. The compiler turns a C file into RISC-V instructions, "
                 "the linker gives every function and variable its address, and a small script turns "
                 "the result into two hex files: one for instruction memory, one for data memory.",
                 LaggedStart(*[FadeIn(f) for f in fl], lag_ratio=0.2), FadeIn(fa), run_time=2.5)
        crt = self.code("_start:\n  la   sp, __stack_top   # 1. the stack: top of dmem\n"
                        "  ...                    # 2. clear .bss\n"
                        "  call main              # 3. run the C program\n"
                        "  sw   a0, 0(t0)         # 4. EXIT = main's return value",
                        lang="asm", size=19, max_w=7.6).next_to(fl, DOWN, buff=0.45)
        self.say("Before main can run, someone must set up the stack. That is crt zero, the start-up "
                 "code, in sw slash crt zero dot S. It points the stack pointer at the top of data memory, "
                 "clears the global variables, calls main, and reports main's return value.", FadeIn(crt))
        how = VGroup(T("in:   the testbench loads the hex files ($readmemh)", size=19),
                     T("out:  put_char writes CONSOLE, a testbench device", size=19),
                     T("check:  make c runs every program on both CPUs", size=19, color=DONE)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.18).next_to(crt, DOWN, buff=0.4)
        self.say("At this step, the program got in through the testbench, which loads the hex files "
                 "into the memories before reset. Output went out through CONSOLE, an address the "
                 "testbench watches. And make c ran every program on both CPUs and compared them.",
                 LaggedStart(*[FadeIn(h, shift=RIGHT * 0.2) for h in how], lag_ratio=0.4))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 4: the SoC and the address decoder")
        self.badge("HARDWARE")
        soc = Soc(scale=0.62, shift=UP * 0.95, timer=True, irq=False)
        self.say("A CPU alone is not a computer. Step eight put it into a system on a chip, soc dot v: "
                 "the core, an instruction memory, and a data bus.",
                 FadeIn(soc.chip), FadeIn(soc.chip_lbl), FadeIn(soc.core), FadeIn(soc.imem),
                 FadeIn(soc.instr_path), FadeIn(soc.data_path), run_time=1.5)
        mm = self.table(["address", "device", "select"],
                        [["0x0000_0000", "instruction memory (512 words)", "-"],
                         ["0x0001_0000", "data memory, 16 KB", "is_ram"],
                         ["0x1000_0000", "io port (CONSOLE, EXIT, LEDS)", "is_io"],
                         ["0x1000_1000", "UART", "is_uart"],
                         ["0x1000_2000", "timer (mtime, mtimecmp)", "is_timer"]],
                        [2.6, 5.4, 1.8], size=17, row_h=0.4, mono_cols=(0, 2)).to_edge(DOWN, buff=0.3)
        self.say("Every load and store now goes to the address decoder. It looks at the upper bits of "
                 "the address and raises exactly one select line. That table, the memory map, is the "
                 "contract between your hardware and every program.",
                 FadeIn(soc.dec), FadeIn(soc.dec_path), FadeIn(soc.dmem), FadeIn(soc.uart),
                 FadeIn(soc.timer), FadeIn(soc.io), FadeIn(mm.header), FadeIn(mm.rule),
                 LaggedStart(*[FadeIn(r) for r in mm.body], lag_ratio=0.2), run_time=3)
        self.say("Notice the pattern. Each new device so far took the same three things: a page in the "
                 "map, a select line from the decoder, and one more input on the read-data multiplexer. "
                 "Remember it: it is how your microcontroller will grow.",
                 Indicate(mm.body[3], color=ACCENT), Indicate(mm.body[4], color=ACCENT))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 5: the M extension")
        self.badge("HARDWARE")
        mul = box("mul, mulh...\nin EX, DSP blocks\n1 cycle", 4.2, 1.6, color=PROD, size=19).shift(LEFT * 3.3 + UP * 1.0)
        dv = box("div, rem\niterative divider\n1 bit per cycle, 32 cycles", 4.2, 1.6, color=REM, size=19) \
            .shift(RIGHT * 3.3 + UP * 1.0)
        self.say("Course three added multiply and divide, the M extension. A multiply fits in one cycle "
                 "in the execute stage, because the FPGA has hard multiplier blocks, the DSP slices.",
                 FadeIn(mul))
        fm = self.table(["design", "Fmax (Vivado, Artix-7)"],
                        [["RV32I, no M", f"{FMAX_NO_M} MHz"], ["+ one-cycle divide", f"{FMAX_DIV1} MHz"],
                         ["+ iterative divider", "back up"]],
                        [4.4, 4.2], size=20, row_h=0.5,
                        colors=[[None, None], [None, BAD], [None, DONE]]).to_edge(DOWN, buff=0.7)
        self.say(f"Division is different. A divider that finishes in one cycle is a chain of thirty-two "
                 f"subtractions. Vivado measured it: the clock would fall from {FMAX_NO_M} to "
                 f"{FMAX_DIV1} megahertz, for an instruction most programs rarely use.",
                 FadeIn(fm.header), FadeIn(fm.rule), FadeIn(fm.body[0]), FadeIn(fm.body[1]))
        self.say("So you built an iterative divider: one quotient bit per cycle, thirty-two cycles, "
                 "while the pipeline waits. A slow divide, and a fast clock for everything else. That "
                 "is the kind of trade-off computer architecture is made of.",
                 FadeIn(dv), FadeIn(fm.body[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 6: the UART")
        self.badge("HARDWARE")
        bits = ["idle", "start", "d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "stop"]
        lv = [1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 1]          # 'A' = 0x41, LSB first
        w = 1.05
        pts = []
        for i, v in enumerate(lv):
            y = 0.5 if v else -0.5
            pts += [[-5.8 + i * w, y, 0], [-5.8 + (i + 1) * w, y, 0]]
        wave = VMobject(stroke_color=ACCENT, stroke_width=4).set_points_as_corners(pts).shift(UP * 1.3)
        lbls = VGroup(*[T(b_, size=15, color=DIM).move_to([-5.8 + (i + 0.5) * w, 2.3, 0])
                        for i, b_ in enumerate(bits)])
        self.say("Then the machine learned to talk. Your UART sends a byte as a frame on one wire: a "
                 "start bit, eight data bits, lowest bit first, and a stop bit. Here is the letter A.",
                 Create(wave), FadeIn(lbls), run_time=2)
        calc = T("50 MHz / 115200 baud = 434 clock cycles per bit", size=24, color=ACCENT) \
            .next_to(wave, DOWN, buff=0.7)
        self.say("At a hundred and fifteen thousand two hundred baud and fifty megahertz, each bit lasts "
                 "four hundred and thirty-four clock cycles. uart_tx counts them to send, and uart_rx "
                 "samples in the middle of each bit to receive.", FadeIn(calc))
        regs = self.table(["offset", "register", ""],
                          [["+0", "TXDATA", "write a byte to send it"],
                           ["+4", "STATUS", "bit 0 tx_busy, bit 1 rx_valid"],
                           ["+8", "RXDATA", "the last byte received"]],
                          [1.4, 2.4, 5.6], size=19, row_h=0.45, mono_cols=(0, 1)).to_edge(DOWN, buff=0.5)
        self.say("Three registers at 0x1000_1000 make it a device that software can use. And put_char "
                 "stopped writing to a testbench address: it now sends real frames on a real wire.",
                 FadeIn(regs))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 7: on the PYNQ-Z2 board")
        self.badge("HARDWARE")
        clk = box("sysclk\n125 MHz", 1.9, 1.0, size=17).shift(LEFT * 5.4 + UP * 1.2)
        mmcm = box("MMCM\n125 to 50 MHz", 2.3, 1.0, size=17).next_to(clk, RIGHT, buff=0.5)
        sc = box("soc\nyour CPU", 2.3, 1.0, size=18, color=NEW).next_to(mmcm, RIGHT, buff=0.5)
        ch = box("CH340\nUSB serial", 2.1, 1.0, size=17).next_to(sc, RIGHT, buff=0.5)
        pcb = box("PC\nterminal", 1.6, 1.0, kind="tool", color=TOOL, size=17).next_to(ch, RIGHT, buff=0.5)
        chain = VGroup(clk, mmcm, sc, ch, pcb)
        ar = VGroup(arrow(clk.get_right(), mmcm.get_left()), arrow(mmcm.get_right(), sc.get_left()),
                    arrow(sc.get_right(), ch.get_left(), color=ACCENT),
                    arrow(ch.get_right(), pcb.get_left(), color=ACCENT))
        self.say("Step eight D took it out of simulation. fpga top wraps your SoC for the PYNQ-Z2 board: "
                 "a clock manager turns the board's 125 megahertz into fifty, and the UART pins go to a "
                 "small USB serial adapter, and from there to a terminal on the PC.",
                 LaggedStart(*[FadeIn(c) for c in chain], lag_ratio=0.2), FadeIn(ar), run_time=2.5)
        st = self.stats([(f"+{WNS} ns", "timing slack at 50 MHz"), (LUTS, "LUTs, 8% of the Zynq-7020"),
                         ("4", "DSP blocks")], size=44, color=DONE).shift(DOWN * 1.2)
        self.badge("MEASURED")
        self.say(f"Vivado met timing with {WNS} nanoseconds to spare, and the whole system used about "
                 f"four thousand three hundred lookup tables: eight percent of the chip. And on the sixth "
                 f"of November, the Fibonacci program printed its numbers from real silicon.",
                 LaggedStart(*[FadeIn(s, shift=UP * 0.2) for s in st], lag_ratio=0.3))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 8: the bootloader")
        self.badge("SOFTWARE")
        mem = VGroup(box("0x000  boot.c\nyour bootloader", 3.6, 1.2, kind="sw", color=SW, size=17),
                     box("0x200  the program\nsent over the UART", 3.6, 2.0, kind="sw", color=DONE, size=17)) \
            .arrange(DOWN, buff=0).to_edge(LEFT, buff=0.6).shift(DOWN * 0.2)
        ml = T("instruction memory", size=18, color=DIM).next_to(mem, UP, buff=0.15)
        self.say("One problem remained. A new program meant a new bitstream: minutes of Vivado for every "
                 "change. So you gave instruction memory a write port, and wrote a bootloader in C.",
                 FadeIn(mem), FadeIn(ml))
        term = self.terminal(["$ make load PROG=fib",
                              "sending fib (112 instruction words, 460 bytes, 40 ms) ...",
                              "bootloader: K (loaded, running at 0x200)",
                              "0 1 1 2 3 5 8 13 21 34 55 89 144 233 377"], size=16)
        term.scale_to_fit_width(min(term.width, 8.6)).next_to(mem, RIGHT, buff=0.45)
        self.say("It lives in the first five hundred and twelve bytes. It receives a program over the "
                 "serial line, writes it into instruction memory from address 0x200, answers K, and "
                 "jumps to it. The Fibonacci program is four hundred and sixty bytes: forty milliseconds on "
                 "the wire, instead of minutes in Vivado.", FadeIn(term))
        self.say("On the nineteenth of November it worked on the board. From then on, the board was a "
                 "computer you could program from the command line.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 9: traps and interrupts")
        self.badge("HARDWARE + SOFTWARE")
        tb = self.table(["step", "you built", "test"],
                        [["9a", "csr.v: Zicsr, mcycle, minstret", "test-csr: 35"],
                         ["9b", "mtvec, mepc, mcause, ecall, ebreak, mret, illegal", "test-trap: 21"],
                         ["9c", "precise traps: valid bits, flushes, priorities", "test-precise: 15"],
                         ["9d", "timer.v, the timer interrupt, LD3 blinks", "test-irq: 11"],
                         ["9e", "the UART receive interrupt", "test-irq-uart: 5"]],
                        [1.0, 7.8, 3.2], size=19, row_h=0.52,
                        colors=[[ACCENT, None, DONE]] * 5, mono_cols=(2,)).shift(UP * 0.6)
        self.say("Course five answered the last big question: how does a processor deal with the "
                 "unexpected? A key press, a timer, an illegal instruction, a request for help.",
                 FadeIn(tb.header), FadeIn(tb.rule))
        self.say("Five steps. The CSR instructions and the counters. The trap registers and the "
                 "instructions that enter and leave a trap. Then the hard part: precise traps in a "
                 "pipeline with five instructions in flight. Then the timer, and the UART interrupt.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in tb.body], lag_ratio=0.3), run_time=3)
        self.clear_all(keep_title=True)
        soc = Soc(scale=0.62, shift=UP * 0.8, timer=True, irq=True)
        self.say("This is your SoC today. Two new wires go into the core: one from the timer, one from "
                 "the UART's receiver.", FadeIn(soc.all), run_time=1.5)
        self.play(FadeOut(soc.all), run_time=0.5)
        cmp_ = self.table(["one key, echoed", "polling (echo.c)", "interrupt (echo_irq.c)"],
                          [["CPU time spent waiting", f"{POLL_CYCLES} cycles", "0"],
                           ["handler", "-", "about 25 cycles"],
                           ["main's own loop", f"{POLL_PASSES} useless passes",
                            f"{LOOP_IRQ} useful passes, 5 keys"]],
                          [4.4, 3.6, 4.6], size=20, row_h=0.6,
                          colors=[[None, BAD, DONE]] * 3).shift(UP * 0.4)
        self.badge("MEASURED")
        self.say(f"And here is what it bought. With polling, one key cost {POLL_CYCLES} cycles of "
                 f"waiting. With your interrupt, the handler takes about twenty-five cycles, and the "
                 f"rest of the time belongs to main. Last week your echo program counted "
                 f"{LOOP_IRQ} passes of its own loop while five keys came and went.",
                 FadeIn(cmp_))
        hon = T("9d and 9e are verified in simulation; the board run is your next step",
                size=20, color=NEXT).to_edge(DOWN, buff=0.6)
        self.say("To be exact: the timer and UART interrupts are verified in simulation, on the same "
                 "fpga top that goes to the board. Running them on the board is your next step.",
                 FadeIn(hon))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("How a C program got in, and out, at every step")
        self.badge("THE JOURNEY")
        hw = self.table(["step", "the program gets in", "the output gets out"],
                        [["pipeline, C", "the testbench: $readmemh", "CONSOLE, a testbench address"],
                         ["UART", "the testbench: $readmemh", "put_char, frames on uart_tx"],
                         ["FPGA board", "baked into the bitstream", "UART, CH340, PC terminal"],
                         ["bootloader", "make load: over the UART", "UART, CH340, PC terminal"],
                         ["interrupts", "make load (fpga-sim today)", "a handler answers each key"]],
                        [2.7, 4.6, 5.0], size=19, row_h=0.55,
                        colors=[[ACCENT, None, None]] * 5).shift(UP * 0.5)
        self.say("Let us put the C story in one table. At first, the testbench did everything: it loaded "
                 "the program and watched for output.",
                 FadeIn(hw.header), FadeIn(hw.rule), FadeIn(hw.body[0]))
        self.say("With the UART, output became real frames on a wire, still checked in simulation.",
                 FadeIn(hw.body[1]))
        self.say("On the board, the program was baked into the bitstream, and the output reached a real "
                 "terminal. With the bootloader, the program travels over the same cable.",
                 FadeIn(hw.body[2]), FadeIn(hw.body[3]))
        self.say("And with interrupts, the program no longer asks the hardware whether something "
                 "happened. The hardware tells it.", FadeIn(hw.body[4]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The safety net")
        self.badge("PC TOOLS")
        ci = self.terminal(["$ .test/ci.sh",
                            "PASS  make test           CPI 1.53",
                            "PASS  make test-m         29 M-extension tests",
                            "PASS  make test-uart      15 checks",
                            "PASS  make test-boot      7 checks",
                            "PASS  make test-precise   15 precise-trap tests",
                            "PASS  make test-irq-uart  2 checks",
                            "PASS  make c",
                            "all tests passed"], size=18).shift(LEFT * 2.2 + DOWN * 0.1)
        self.say("One thing made all of this possible at this speed: tests. Almost every step got its test "
                 "before the Verilog was written, and twenty test targets run on GitHub on every push.",
                 FadeIn(ci))
        why = VGroup(T("self-checking programs", size=21), T("the frozen reference CPU", size=21),
                     T("new tests tried on a broken design:", size=21),
                     T("they must catch the bug", size=21, color=DIM)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.25).next_to(ci, RIGHT, buff=0.6)
        self.say("Self-checking programs, a frozen reference to compare against, and new tests tried first "
                 "on a deliberately broken design, to prove they can fail. When you change "
                 "something big, the net tells you within two minutes what you broke.",
                 LaggedStart(*[FadeIn(w_, shift=RIGHT * 0.2) for w_ in why], lag_ratio=0.3))
        self.clear_all()

        self.outro([
            f"Single-cycle: CPI 1, but a {SC_NS} ns clock. Pipeline: CPI {CPI}, short stages.",
            "C runs through gcc, the linker, crt0 and your memory map.",
            "SoC, M extension, UART: a computer with a device bus and a serial port.",
            f"On the PYNQ-Z2 at 50 MHz, {LUTS} LUTs, loaded by your own bootloader.",
            "Traps and interrupts: the CPU reacts to the world instead of polling it.",
        ], next_title="The road ahead")
