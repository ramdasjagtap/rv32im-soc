"""Course 6, part 2 - The road ahead: your own microcontroller, two cores, firmware and an OS,
research directions and applications."""
from r_common import *

CPI = "1.536"
LUT_MEM = "2,444"      # build/fpga/boot/utilization.rpt: LUTs used as memory (imem, dmem)


class R2_TheRoadAhead(RLesson):
    lesson_id = "02"
    lesson_title = "The road ahead"
    video_name = "r2_the_road_ahead"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Where you stand")
        self.badge("THE ROAD AHEAD")
        have = self.checklist([("RV32IM core, 5-stage pipeline", "done"), ("Zicsr, machine-mode traps", "done"),
                               ("timer and two interrupt lines", "done"), ("UART, 115200 baud", "done"),
                               ("bootloader, runs on the board", "done"), ("20 tests in CI", "done")], size=21)
        miss = self.checklist([("GPIO, PWM, SPI, I2C", "next"), ("an interrupt controller", "next"),
                               ("memories in block RAM, flash boot", "next"), ("a debug port (JTAG)", "next"),
                               ("atomics, a second core", "next"), ("privilege modes, an MMU", "next")], size=21)
        h1 = T("you have", size=24, color=DONE, weight=BOLD)
        h2 = T("still missing", size=24, color=NEXT, weight=BOLD)
        c1 = VGroup(h1, have).arrange(DOWN, aligned_edge=LEFT, buff=0.35)
        c2 = VGroup(h2, miss).arrange(DOWN, aligned_edge=LEFT, buff=0.35)
        VGroup(c1, c2).arrange(RIGHT, buff=1.2, aligned_edge=UP).shift(DOWN * 0.2)
        self.say("Look at what you have. A pipelined RV32IM core, machine-mode traps, a timer, two "
                 "interrupt lines, a UART, a bootloader, and a test suite. Small commercial RISC-V "
                 "microcontrollers are built around the same kind of core.",
                 FadeIn(h1), LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in have], lag_ratio=0.2),
                 run_time=2.5)
        self.say("What they have and you do not, is mostly around the core: more peripherals, an "
                 "interrupt controller, bigger memories, a debug port. And at the far end, a second core "
                 "and the hardware an operating system needs.",
                 FadeIn(h2), LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in miss], lag_ratio=0.2),
                 run_time=2.5)
        self.clear_all(keep_title=True)
        roads = VGroup(box("Road 1\nyour own\nmicrocontroller", 3.6, 2.0, color=NEXT, size=21),
                       box("Road 2\ntwo cores", 3.6, 2.0, color=IRQ, size=21),
                       box("Road 3\nfirmware, bootloader\nand an OS", 3.6, 2.0, color=CSR, size=21)) \
            .arrange(RIGHT, buff=0.6).shift(UP * 0.6)
        rs = T("and alongside them: research directions, and real applications", size=22, color=IDEA) \
            .next_to(roads, DOWN, buff=0.7)
        self.say("From here, three roads lead on. Your own microcontroller. A processor with two cores. "
                 "And the software stack on top: firmware, a real bootloader, an operating system.",
                 LaggedStart(*[FadeIn(r_, shift=UP * 0.2) for r_ in roads], lag_ratio=0.4), run_time=2)
        self.say("Alongside them run research questions this design can answer, and applications it is "
                 "already useful for. Let us take the roads one at a time.", FadeIn(rs))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Road 1: your own microcontroller")
        self.badge("HARDWARE")
        core = box("RV32IM core\n+ traps", 2.6, 1.6, size=19).move_to(LEFT * 4.6 + UP * 0.4)
        ic = box("interrupt\ncontroller", 2.0, 1.1, color=NEXT, size=16).next_to(core, DOWN, buff=0.7)
        bus_x = -1.6
        devs = [("block RAM: imem, dmem", NEXT), ("UART", DONE), ("timer", DONE), ("GPIO", NEXT),
                ("PWM", NEXT), ("SPI -> flash, SD card", NEXT), ("I2C -> sensors", NEXT)]
        dv = VGroup(*[box(n, 4.0, 0.56, color=c, size=16) for n, c in devs]).arrange(DOWN, buff=0.14)
        dv.move_to([1.3, 0.1, 0])
        bus = Line([bus_x, dv[0].get_y(), 0], [bus_x, dv[-1].get_y(), 0], color=SC["MEM"], stroke_width=4)
        taps = VGroup(*[arrow([bus_x, d.get_y(), 0], d.get_left(), color=SC["MEM"], tip=0.3) for d in dv])
        cb = Line(core.get_right(), [bus_x, core.get_y(), 0], color=SC["MEM"], stroke_width=4)
        irq = arrow(ic.get_top(), core.get_bottom(), color=IRQ)
        il = T("irq lines from every device", size=15, color=IRQ).next_to(ic, DOWN, buff=0.15)
        leg = VGroup(T("green: you have it", size=17, color=DONE), T("yellow: next", size=17, color=NEXT)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.1).to_corner(DR, buff=0.4)
        self.say("Road one. A microcontroller is a core plus the things a device needs to sense and "
                 "control the world. Pins it can switch and read, that is GPIO. Pulse width modulation, "
                 "to drive motors and dim LEDs. SPI and I2C, the two serial buses that connect flash "
                 "chips, SD cards and almost every sensor.",
                 FadeIn(core), Create(cb), Create(bus), FadeIn(taps), FadeIn(dv), FadeIn(leg), run_time=3)
        self.say("You already know how to add each one. It is the recipe from your UART and your timer: "
                 "a page in the memory map, a few registers, a select line from the decoder, and, if it "
                 "needs attention, an interrupt line.", Indicate(dv[1], color=DONE), Indicate(dv[2], color=DONE))
        self.say("With many interrupt lines, the core needs an interrupt controller: it collects them, "
                 "decides which one wins, and lets the handler read which device it was. RISC-V calls the "
                 "standard one the PLIC.", FadeIn(ic), Create(irq), FadeIn(il))
        self.clear_all(keep_title=True)

        gp = self.table(["0x1000_3000 +", "GPIO register", "meaning"],
                        [["0x0", "OUT", "write: drive the output pins"],
                         ["0x4", "IN", "read: the level on every pin"],
                         ["0x8", "DIR", "1 = output, 0 = input, per pin"],
                         ["0xC", "IRQ_EN", "interrupt when an input pin changes"]],
                        [2.6, 2.6, 6.4], size=20, row_h=0.52, mono_cols=(0, 1)).shift(UP * 1.2)
        self.say("Here is what a first GPIO block could look like, at the next free page, 0x1000_3000. "
                 "Four registers. A button on an input pin with its interrupt enabled is your third "
                 "interrupt source, and a good first test for an interrupt controller.", FadeIn(gp))
        up = self.table(["upgrade", "why"],
                        [["memories in block RAM", f"{LUT_MEM} LUTs hold them today; ~600 KB of block RAM is free"],
                         ["boot from SPI flash", "the program survives power-off, no PC needed"],
                         ["a debug port (JTAG)", "GDB breakpoints on the board, via OpenOCD"],
                         ["a standard bus (AXI4-Lite)", "reuse IP, and reach the board's 512 MB of DDR3"]],
                        [4.2, 8.4], size=20, row_h=0.6, colors=[[NEXT, None]] * 4).shift(UP * 0.4)
        self.say(f"Four upgrades turn it into a microcontroller you could build a product on. Move the "
                 f"memories into block RAM: today {LUT_MEM} lookup tables hold them, and the chip has "
                 f"about six hundred kilobytes of block RAM waiting. Block RAM reads take one clock, so "
                 f"the fetch stage has to ask one cycle earlier.",
                 FadeOut(gp), FadeIn(up.header), FadeIn(up.rule), FadeIn(up.body[0]))
        self.say("Boot from an SPI flash chip, so the program survives power-off. Add a debug port, so "
                 "GDB can stop your CPU on the board. And put the devices on a standard bus such as AXI4 "
                 "Lite, so you can reuse other people's IP, and reach the five hundred and twelve "
                 "megabytes of DDR3 memory on the PYNQ-Z2.",
                 LaggedStart(*[FadeIn(r) for r in up.body[1:]], lag_ratio=0.4), run_time=2.5)
        self.clear_all(keep_title=True)

        pr = VGroup(
            VGroup(T("prove it", size=26, color=ACCENT, weight=BOLD),
                   T("riscv-arch-test (RISCOF): the official compliance tests", size=20),
                   T("riscv-formal: a solver searches for any input that breaks the ISA", size=20))
            .arrange(DOWN, aligned_edge=LEFT, buff=0.2),
            VGroup(T("then, maybe, silicon", size=26, color=ACCENT, weight=BOLD),
                   T("open PDKs: SkyWater SKY130, IHP SG13G2", size=20),
                   T("open flows: Yosys, OpenROAD; shared shuttles such as Tiny Tapeout", size=20))
            .arrange(DOWN, aligned_edge=LEFT, buff=0.2)).arrange(DOWN, aligned_edge=LEFT, buff=0.7)
        self.say("Before anyone else trusts your microcontroller, prove it. The official RISC-V "
                 "architecture tests check every instruction against the specification, and riscv-formal "
                 "lets a solver hunt for any sequence of inputs that breaks it.", FadeIn(pr[0]))
        self.say("And then, perhaps, silicon. There are open process design kits, from SkyWater and "
                 "from IHP, open tools that turn Verilog into a chip layout, and shared shuttles where a "
                 "small design gets a few square millimetres on a real wafer. A core of your size fits.",
                 FadeIn(pr[1]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Road 2: two cores")
        self.badge("TWO CORES")
        c0 = box("core 0\nmhartid = 0", 2.5, 1.3, size=18).move_to(LEFT * 2.2 + UP * 1.6)
        c1 = box("core 1\nmhartid = 1", 2.5, 1.3, size=18).move_to(LEFT * 2.2 + DOWN * 0.9)
        im = box("instruction\nmemory\n2 read ports", 2.3, 2.0, size=16, color=NEXT).move_to(LEFT * 5.6 + UP * 0.35)
        arb = box("arbiter\none access\nper cycle", 2.1, 1.6, size=16, color=NEXT).move_to(RIGHT * 1.6 + UP * 0.35)
        sh = VGroup(box("data memory", 2.6, 0.6, size=16), box("UART", 2.6, 0.6, size=16),
                    box("CLINT: msip, mtimecmp\nper core", 2.6, 0.9, size=14, color=NEXT)) \
            .arrange(DOWN, buff=0.15).move_to(RIGHT * 5.3 + UP * 0.35)
        a_ = VGroup(arrow(im.get_right() + UP * 0.4, c0.get_left(), color=SC["IF"]),
                    arrow(im.get_right() + DOWN * 0.4, c1.get_left(), color=SC["IF"]),
                    arrow(c0.get_right(), arb.get_left() + UP * 0.3, color=SC["MEM"]),
                    arrow(c1.get_right(), arb.get_left() + DOWN * 0.3, color=SC["MEM"]),
                    *[arrow(arb.get_right(), s.get_left(), color=SC["MEM"], tip=0.25) for s in sh])
        self.say("Road two: two cores. The first decision is what to copy and what to share. Each core "
                 "gets its own pipeline, register file and CSRs: simply instantiate riscv twice. Each "
                 "one needs an identity, so software can tell them apart: the read-only CSR mhartid, at "
                 "0xF14, reads zero on one core and one on the other.",
                 FadeIn(c0), FadeIn(c1), run_time=1.5)
        self.say("Both cores fetch an instruction every cycle, so instruction memory needs two read ports. "
                 "Block RAM on the FPGA has exactly two.", FadeIn(im), FadeIn(a_[0]), FadeIn(a_[1]))
        self.say("Data memory and the devices are shared. When both cores want the bus in the same cycle, "
                 "an arbiter picks one, taking turns, and the other core stalls for a cycle, just as your "
                 "pipeline already stalls for the divider.",
                 FadeIn(arb), FadeIn(sh[:2]), FadeIn(a_[2:]), run_time=1.5)
        self.say("Each core also needs its own timer compare register and its own software-interrupt "
                 "bit, msip. Writing the other core's msip is how one core taps the other on the "
                 "shoulder. RISC-V calls this block the CLINT.", FadeIn(sh[2]))
        self.clear_all(keep_title=True)

        race = self.table(["cycle", "core 0", "core 1", "counter"],
                          [["1", "lw  t0, counter   (5)", "", "5"],
                           ["2", "", "lw  t0, counter   (5)", "5"],
                           ["3", "addi t0, t0, 1   (6)", "addi t0, t0, 1   (6)", "5"],
                           ["4", "sw  t0, counter", "", "6"],
                           ["5", "", "sw  t0, counter", "6  (one add lost)"]],
                          [1.2, 4.2, 4.2, 3.0], size=18, row_h=0.5, mono_cols=(1, 2),
                          colors=[[None, None, None, None]] * 4 + [[None, None, None, BAD]]).shift(UP * 1.0)
        self.badge("SOFTWARE")
        self.say("Two cores bring a new kind of bug. Both add one to a shared counter. Each loads five, "
                 "each adds one, each stores six. Two additions, but the counter only went up by one.",
                 FadeIn(race.header), FadeIn(race.rule),
                 LaggedStart(*[FadeIn(r) for r in race.body], lag_ratio=0.35), run_time=3)
        spin = self.code("lock:  li   t0, 1\n1:     amoswap.w t1, t0, (a0)   # t1 = old value, lock = 1\n"
                         "       bnez t1, 1b              # it was taken: try again\n"
                         "       ...                      # the critical section\n"
                         "       amoswap.w zero, zero, (a0)  # unlock",
                         lang="asm", size=18, max_w=9.6).to_edge(DOWN, buff=0.4)
        self.say("The cure is the A extension: atomic instructions. amoadd reads, adds and writes back "
                 "in one step that the other core cannot split, because the arbiter keeps the bus for "
                 "both halves. amoswap builds a lock in three instructions. And the load-reserved, "
                 "store-conditional pair builds everything else.", FadeIn(spin))
        self.clear_all(keep_title=True)

        boot = self.code("_start:\n    csrr  t0, mhartid\n    bnez  t0, secondary      # core 1 goes to sleep\n"
                         "    ...                      # core 0: stack, .bss, main()\n"
                         "secondary:\n    la    sp, __stack_top\n    slli  t1, t0, 12\n"
                         "    sub   sp, sp, t1         # its own 4 KB stack\n"
                         "1:  wfi                      # sleep until core 0 sends msip\n"
                         "    lw    t2, start_addr\n    beqz  t2, 1b\n    jalr  t2                 # run the job core 0 gave it",
                         lang="asm", size=17, max_w=7.6).to_edge(LEFT, buff=0.5)
        self.say("Booting changes too. After reset, both cores start at address zero, in the same crt "
                 "zero. The first instruction reads mhartid. Core zero sets up memory and runs main. "
                 "Core one takes its own stack and goes to sleep with wait-for-interrupt, until core zero "
                 "writes a start address and taps its msip.", FadeIn(boot))
        steps = self.table(["", "step"],
                           [["10a", "mhartid; two cores in soc.v"], ["10b", "instruction memory, 2 ports"],
                            ["10c", "bus arbiter + stall"], ["10d", "A: lr/sc, amoswap, amoadd"],
                            ["10e", "CLINT: msip, mtimecmp per core"], ["10f", "test: 2 x 1000 adds = 2000"]],
                           [1.0, 4.8], size=18, row_h=0.5, colors=[[NEXT, None]] * 6) \
            .next_to(boot, RIGHT, buff=0.5).align_to(boot, UP)
        self.say("As steps, in the style you know: mhartid and two cores, two instruction ports, the "
                 "arbiter, the atomics, the per-core interrupts. And the test that proves it: each core "
                 "adds one to a shared counter a thousand times. With amoadd you must get exactly two "
                 "thousand. With plain loads and stores you will not.", FadeIn(steps))
        self.say("Caches come later, and with them the hardest problem in multicore design: keeping two "
                 "caches coherent. Without caches, your two cores always see the same memory, which is "
                 "why this is the right place to start.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Road 3: firmware, bootloader and an OS")
        self.badge("OS")
        layers = [("applications", "U-mode", SW), ("operating system kernel", "S-mode", CSR),
                  ("firmware (SBI, e.g. OpenSBI)", "M-mode", IRQ), ("bootloader (boot.c today)", "M-mode", SW),
                  ("your hardware", "", HW)]
        st = VGroup()
        for name, mode, col in layers:
            r = Rectangle(width=6.6, height=0.8, stroke_color=col, stroke_width=2.5, fill_color=BOX,
                          fill_opacity=1)
            t = T(name, size=20, color=col).move_to(r).shift(LEFT * 0.7)
            g = VGroup(r, t)
            if mode:
                g.add(M(mode, size=17, color=DIM).move_to(r).align_to(r, RIGHT).shift(LEFT * 0.25))
            st.add(g)
        st.arrange(DOWN, buff=0.1).to_edge(LEFT, buff=0.6).shift(DOWN * 0.2)
        today = Brace(VGroup(st[3], st[4]), RIGHT, color=DONE)
        tl = T("today: everything\nruns in M-mode", size=18, color=DONE).next_to(today, RIGHT, buff=0.1)
        self.say("Road three is software, but it asks for hardware too. A full system is built in layers. "
                 "At the bottom, your hardware, and a bootloader in machine mode. Today, that is where "
                 "everything lives: your programs run in machine mode, with full power over the machine.",
                 FadeIn(st[3]), FadeIn(st[4]), GrowFromCenter(today), FadeIn(tl))
        self.say("Above it sit the firmware, which handles the machine-specific parts, then the kernel, "
                 "in supervisor mode, and the applications, in user mode, which cannot touch the hardware "
                 "directly. They ask, with ecall: the same instruction your traps already handle.",
                 LaggedStart(*[FadeIn(s_, shift=DOWN * 0.2) for s_ in reversed(st[:3])], lag_ratio=0.3),
                 run_time=2.5)
        ch = VGroup(*[box(n, 2.6, 0.62, color=c, size=15) for n, c in
                      [("reset", HW), ("ROM boot: stage 0", SW), ("stage 1 from flash / SD", NEXT),
                       ("firmware", IRQ), ("kernel", CSR)]]).arrange(DOWN, buff=0.28)
        ch.to_edge(RIGHT, buff=0.7).shift(DOWN * 0.2)
        ca = VGroup(*[arrow(ch[i].get_bottom(), ch[i + 1].get_top(), tip=0.3) for i in range(4)])
        self.play(FadeOut(today), FadeOut(tl), run_time=0.4)
        self.say("And the boot becomes a chain. A tiny stage zero in ROM, like your boot dot c, loads a "
                 "bigger stage one from flash or an SD card. Stage one loads the firmware and the kernel, "
                 "and the kernel starts the first program.",
                 LaggedStart(*[FadeIn(c_) for c_ in ch], lag_ratio=0.25), FadeIn(ca), run_time=2.5)
        self.clear_all(keep_title=True)

        lad = self.table(["rung", "needs from the hardware", "you"],
                         [["1  your own scheduler", "timer interrupt, a trap handler", "have it"],
                          ["2  FreeRTOS", "RV32IM, M-mode, mtime and mtimecmp", "have it"],
                          ["3  Zephyr", "+ more memory, drivers, a device tree", "mostly"],
                          ["4  Linux", "S and U modes, Sv32 MMU, atomics, DDR, OpenSBI", "not yet"]],
                         [3.8, 6.8, 1.8], size=19, row_h=0.6,
                         colors=[[None, None, DONE], [None, None, DONE], [None, None, NEXT],
                                 [None, None, BAD]]).shift(UP * 1.3)
        self.say("Which operating system? Climb a ladder. Rung one is your own scheduler. Rung two is "
                 "FreeRTOS, a small real-time kernel. Its RISC-V port runs in machine mode and needs "
                 "exactly what you built in course five: Zicsr, ecall, and a timer with mtime and "
                 "mtimecmp.",
                 FadeIn(lad.header), FadeIn(lad.rule), FadeIn(lad.body[0]), FadeIn(lad.body[1]))
        self.say("Zephyr asks for more memory and drivers. Linux asks for much more: supervisor and user "
                 "modes, a memory management unit with page tables, Sv32 on a 32-bit core, atomic "
                 "instructions, tens of megabytes of memory, and firmware such as OpenSBI underneath. "
                 "It has been done on FPGA soft cores, the VexRiscv core with LiteX for example, so the "
                 "road is real. It is just long.", FadeIn(lad.body[2]), FadeIn(lad.body[3]))
        sw_ = VGroup(box("task A\nregisters + mepc\non its stack", 2.8, 1.3, kind="sw", color=SW, size=15),
                     box("timer\ntrap", 1.5, 1.0, color=IRQ, size=16),
                     box("task B\nregisters + mepc\non its stack", 2.8, 1.3, kind="sw", color=SW, size=15)) \
            .arrange(RIGHT, buff=0.6).to_edge(DOWN, buff=0.5)
        sa = VGroup(arrow(sw_[0].get_right(), sw_[1].get_left(), color=IRQ),
                    arrow(sw_[1].get_right(), sw_[2].get_left(), color=IRQ))
        self.say("Rung one is the best next step. Your timer interrupt already stops one program. Save all "
                 "thirty-one registers and mepc on that task's stack, switch the stack pointer to the "
                 "other task, restore its registers, and mret. That is a context switch, and two tasks "
                 "now share one CPU. Every operating system is built on that trick.",
                 FadeIn(sw_), FadeIn(sa), run_time=2)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Research directions")
        self.badge("RESEARCH")
        rs = self.table(["direction", "the question", "measured with"],
                        [["branch prediction", f"how much of CPI {CPI} is taken-branch flushes?", "mcycle, minstret"],
                         ["caches", "what does a miss to DDR cost, and how often?", "hit rate, cycles"],
                         ["custom instructions", "custom-0 opcode: speedup of a dot product, CRC, AES?", "cycles per kernel"],
                         ["formal verification", "can a solver find a bug your tests missed?", "riscv-formal"],
                         ["reliability", "two cores in lockstep: catch a flipped bit?", "fault injection"],
                         ["security", "memory protection (PMP), timing side channels", "attack programs"],
                         ["low power", "wfi and clock gating: how much current is saved?", "board current"]],
                        [3.4, 6.6, 2.7], size=18, row_h=0.56, colors=[[IDEA, None, DIM]] * 7).shift(UP * 0.2)
        self.say("A design you know down to every wire is a research instrument. Each of these directions "
                 "starts with a question you can measure on your own CPU, with the counters you built in "
                 "step nine A.", FadeIn(rs.header), FadeIn(rs.rule))
        self.say(f"Branch prediction: how much of your CPI of {CPI} is taken branches? Caches: what does a "
                 f"miss cost once memory is DDR? Custom instructions: RISC-V reserves opcodes for you, so "
                 f"a dot product or a checksum can become one instruction. How much faster is the kernel?",
                 LaggedStart(*[FadeIn(r) for r in rs.body[:3]], lag_ratio=0.4), run_time=2.5)
        self.say("Formal verification: can a solver find a bug your tests missed? Reliability: run the "
                 "two cores in lockstep, on the same program, and compare them every cycle, as safety "
                 "chips in cars do. Security, and low power. Each one is a project, a thesis, or a paper.",
                 LaggedStart(*[FadeIn(r) for r in rs.body[3:]], lag_ratio=0.3), run_time=2.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Useful applications")
        self.badge("APPLICATIONS")
        apps = [("robot controller", "PWM for motors, encoder interrupts,\nI2C for the IMU, a timer tick", NEXT),
                ("sensor node", "SPI / I2C sensors, low power,\nwakes up on a timer", IRQ),
                ("teaching platform", "every signal visible, from gates\nto the operating system", DONE),
                ("soft core in an FPGA", "controls a custom accelerator,\nnext to the Zynq's ARM cores", CSR)]
        cards = VGroup()
        for t_, d_, c_ in apps:
            r = RoundedRectangle(corner_radius=0.12, width=6.0, height=2.0, stroke_color=c_,
                                 stroke_width=2.5, fill_color=BOX, fill_opacity=1)
            tt = T(t_, size=24, color=c_, weight=BOLD)
            dd = T(d_, size=18, color=FG)
            VGroup(tt, dd).arrange(DOWN, buff=0.2).move_to(r)
            cards.add(VGroup(r, tt, dd))
        cards.arrange_in_grid(2, 2, buff=0.35).shift(DOWN * 0.2)
        self.say("And it is useful. A robot controller is a perfect fit: PWM for the motors, interrupts "
                 "from wheel encoders, I2C for an inertial sensor, and a timer tick for the control loop.",
                 FadeIn(cards[0]))
        self.say("A sensor node that sleeps and wakes on its timer. A teaching platform where students "
                 "can see every signal, from a gate to an operating system. And a small controller inside "
                 "a bigger FPGA design, managing a custom accelerator next to the Zynq's ARM cores.",
                 LaggedStart(*[FadeIn(c_) for c_ in cards[1:]], lag_ratio=0.4), run_time=2.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("A suggested order")
        self.badge("THE ROAD AHEAD")
        order = [("9e on the board", NEXT), ("arch tests", NEXT), ("GPIO, PWM, BRAM", NEXT),
                 ("scheduler", CSR), ("FreeRTOS", CSR), ("two cores", IRQ), ("flash boot", NEXT),
                 ("S/U modes, MMU", CSR), ("Linux", CSR)]
        rd = self.road(order, y=0.6, size=17)
        self.say("Here is one order that keeps every step small and testable. First, finish 9e: the demo "
                 "on the board. Then the official architecture tests. Then your microcontroller: GPIO, "
                 "PWM, and memories in block RAM.",
                 Create(rd.line), LaggedStart(*[AnimationGroup(FadeIn(d), FadeIn(l))
                                                for d, l in zip(rd.dots[:3], rd.labels[:3])], lag_ratio=0.3),
                 run_time=2.5)
        self.say("Then a scheduler and FreeRTOS, using the traps you just built. Then two cores. Then flash "
                 "boot, privilege modes and an MMU, and at the end of the road, Linux.",
                 LaggedStart(*[AnimationGroup(FadeIn(d), FadeIn(l))
                               for d, l in zip(rd.dots[3:], rd.labels[3:])], lag_ratio=0.25), run_time=3)
        th = T("research threads, any time: branch prediction, custom instructions, formal checks",
               size=20, color=IDEA).to_edge(DOWN, buff=0.9)
        self.say("And the research threads can start at any point, because every one of them only needs "
                 "the counters and the tests you already have.", FadeIn(th))
        self.clear_all()

        self.outro([
            "You have the core of a microcontroller; it grows with the same recipe as the UART.",
            "Microcontroller: GPIO, PWM, SPI, I2C, an interrupt controller, block RAM, JTAG.",
            "Two cores: mhartid, two fetch ports, an arbiter, atomics, a CLINT.",
            "OS ladder: your scheduler, FreeRTOS, Zephyr, then Linux with an MMU.",
            "Research: prediction, caches, custom instructions, formal, lockstep.",
        ])
        end = T("Thank you for building it.", size=34, color=ACCENT, weight=BOLD).to_edge(DOWN, buff=0.8)
        self.say("You started with one long clock cycle. You have a computer. Where it goes next is up to "
                 "you. Thank you for building it.", FadeIn(end))
        self.wait(1.5)
