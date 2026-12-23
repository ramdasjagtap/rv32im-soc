"""Course 7, lesson 0 - Where you are now."""
from u_common import *


class U0_WhereYouAre(ULesson):
    lesson_id = "00"
    lesson_title = "Where you are now"
    video_name = "u0_where_you_are"

    def construct(self):
        self.intro()

        self.chapter("What is finished")
        self.badge("TODAY")
        tab = self.table(["part", "what it does", "proven"],
                         [["CPU", "RV32IM, 5-stage pipeline, forwarding, iterative divider", "on the board"],
                          ["Traps", "ecall, ebreak, illegal; timer and external interrupts", "on the board"],
                          ["UART, bootloader", "115200 baud, loads programs into instruction memory", "on the board"],
                          ["Timer, GPIO", "64-bit mtime; 32 pins, edge interrupts, debouncer", "on the board"],
                          ["SPI", "4 modes; reads, erases and programs a W25Q64", "in simulation"],
                          ["I2C", "100 kHz, open drain; reads an MPU6050", "in simulation"]],
                         [2.8, 7.4, 2.2], size=19, row_h=0.68,
                         colors=[[HW, None, GOOD]] * 4 + [[HW, None, ACCENT]] * 2)
        self.body(tab, dy=-0.1)
        self.say("Welcome to the last part of the microcontroller. Before we add anything, let us write "
                 "down honestly what you have.", FadeIn(tab.header), FadeIn(tab.rule))
        self.say("A pipelined RV32IM processor with precise traps. A UART with a bootloader. A timer, "
                 "and GPIO with edge interrupts and a debouncer. All of this has run on your board.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in tab.body[:4]], lag_ratio=0.4), run_time=3)
        self.say("SPI and I2C are finished too, but so far only in simulation. The flash chip is still "
                 "missing, and the motion sensor waits for its board test. Until then we say simulated, "
                 "not proven.", LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in tab.body[4:]], lag_ratio=0.4))
        self.clear_all(keep_title=True)
        st = self.stats([("50 MHz", "clock"), ("5,037", "LUTs, 9.5 % of the chip"), ("2,444", "of them used as memory"),
                         ("0 / 140", "block RAMs used")], size=46, buff=0.8)
        self.body(st, dy=0.6)
        self.say("Your last bitstream uses about five thousand lookup tables, under ten percent of the "
                 "chip. There is plenty of room.", FadeIn(st[0]), FadeIn(st[1]))
        self.say("But look at the two numbers on the right. Almost half of those lookup tables are used as "
                 "memory, while one hundred and forty real memory blocks sit idle. Lesson four fixes that.",
                 FadeIn(st[2]), FadeIn(st[3]))
        self.clear_all()

        self.chapter("What makes it a microcontroller")
        cmp_ = self.table(["", "ATmega328P (Uno)", "STM32F103C8", "yours, after this course"],
                          [["CPU", "8-bit AVR", "32-bit Cortex-M3", "32-bit RV32IM, your own"],
                           ["program memory", "32 KB flash", "64 KB flash", "64 KB RAM"],
                           ["data memory", "2 KB", "20 KB", "64 KB"],
                           ["interrupts", "fixed vectors", "NVIC, 16 levels", "fixed priority, CLAIM"],
                           ["PWM", "6 channels", "4 timers", "4 channels, 32-bit"],
                           ["ADC", "10 bits", "12 bits", "12 bits, 6 pins"],
                           ["DMA", "none", "7 channels", "1 channel"]],
                          [2.6, 3.1, 3.1, 3.8], size=19, row_h=0.62,
                          colors=[[DIM, None, None, NEW]] * 7)
        self.body(cmp_, dy=-0.1)
        dfn = VGroup(box("CPU", 2.6, 1.3, size=24), T("+", size=40), box("memory", 2.6, 1.3, size=24), T("+", size=40),
                     box("devices", 2.6, 1.3, size=24, color=NEW)).arrange(RIGHT, buff=0.35).move_to([0, 0.8, 0])
        dft = T("on one chip, running one program that reacts to the outside world", size=24, color=DIM) \
            .next_to(dfn, DOWN, buff=0.5)
        self.say("What is a microcontroller? A processor, memory, and input and output devices on one chip, "
                 "built to run one program that reacts to the outside world. The devices matter as much as "
                 "the processor.", FadeIn(dfn), FadeIn(dft))
        self.clear_all(keep_title=True)
        self.say("So compare with two chips you can buy. On the left, the one on an Arduino Uno. Next to it, "
                 "a popular thirty-two bit chip, the STM32.", FadeIn(cmp_.header), FadeIn(cmp_.rule),
                 *[FadeIn(VGroup(*r[:3])) for r in cmp_.body])
        self.say("And on the right, yours, when this course is finished. It stands comfortably between them.",
                 LaggedStart(*[FadeIn(r[3], shift=LEFT * 0.2) for r in cmp_.body], lag_ratio=0.2))
        self.say("One difference remains. Those chips keep their program in flash when the power goes off. "
                 "Yours keeps it in RAM, and forgets. We come back to that in the last lesson.",
                 Indicate(cmp_.body[1], color=ACCENT, scale_factor=1.03))
        self.clear_all()

        self.chapter("The missing blocks")
        ch = self.chip()
        self.body(ch, dy=-0.2, h=5.6)
        have = [ch.by[k] for k in ("CPU", "Traps", "Timer", "UART", "GPIO")]
        self.say("Here is your chip as a map. In blue, what exists.", FadeIn(ch.frame), *[FadeIn(c) for c in have])
        self.say("SPI and I2C exist, but they cannot call the processor yet. Each gets a done interrupt.",
                 FadeIn(ch.by["SPI"]), FadeIn(ch.by["I2C"]))
        self.say("In green, five new blocks. An interrupt controller, that tells the handler who called. PWM, "
                 "for lights and motors. Block RAM, for real memory.",
                 LaggedStart(*[FadeIn(ch.by[k], scale=0.9) for k in ("INTC", "PWM", "Block RAM")], lag_ratio=0.5),
                 run_time=3)
        self.say("An analog to digital converter, to read a voltage. And DMA, a small machine that moves data "
                 "without the processor.",
                 LaggedStart(*[FadeIn(ch.by[k], scale=0.9) for k in ("ADC", "DMA")], lag_ratio=0.5), run_time=2)
        self.clear_all()

        self.chapter("One pattern for every device")
        cpu = box("CPU", 2.2, 1.5, size=22).move_to([-5.2, 0.7, 0])
        dec = box("address\ndecoder", 2.2, 1.5, size=19).move_to([-1.6, 0.7, 0])
        d1 = box("UART, GPIO, timer", 4.0, 0.85, size=18).move_to([4.0, 2.0, 0])
        d2 = box("SPI, I2C", 4.0, 0.85, size=18).move_to([4.0, 0.7, 0])
        d3 = box("INTC, PWM, ADC, DMA", 4.0, 0.85, size=18, color=NEW).move_to([4.0, -0.6, 0])
        a1 = arrow(cpu.get_right(), dec.get_left())
        al = M("addr, we", size=15, color=DIM).next_to(a1, UP, buff=0.08)
        aw = VGroup(*[wire(dec.get_right()[:2], (0.7, 0.7), (0.7, d.get_y()), d.get_left()[:2]) if d is not d2 else
                      wire(dec.get_right()[:2], d2.get_left()[:2]) for d in (d1, d2, d3)])
        sl = M("sel", size=15, color=DIM).move_to([1.35, 2.2, 0])
        back = wire((4.0, -1.03), (4.0, -1.55), (-5.2, -1.55), (-5.2, -0.05), color=SC["MEM"])
        bl = M("rdata", size=16, color=SC["MEM"]).move_to([-0.6, -1.3, 0])
        self.say("The good news is that you already know how to add a device. The processor puts out an "
                 "address. The decoder looks at the upper bits and selects one page.",
                 FadeIn(cpu), FadeIn(dec), GrowArrow(a1), FadeIn(al))
        self.say("The selected device answers on R data, in the same clock cycle. Every new block hangs on "
                 "this same bus.", *[FadeIn(d) for d in (d1, d2, d3)], FadeIn(aw), FadeIn(sl), FadeIn(back), FadeIn(bl))
        rules = bullet_list(["a write happens at the clock edge, when sel & we is 1",
                             "a read has no side effect: flags are cleared by a write",
                             "an answer never waits: a slow device says so in a BUSY bit"], size=22, buff=0.2)
        rules.move_to([0, -2.75, 0])
        self.say("Three rules hold for all of them. A write happens at the clock edge.", FadeIn(rules[0]))
        self.say("A read has no side effect. Read a register twice and you get the same answer. A flag is "
                 "cleared only by a write.", FadeIn(rules[1]))
        self.say("And an answer never waits. If a device is slow, it says so in a busy bit. Remember these "
                 "three. Block RAM and DMA will both lean on them.", FadeIn(rules[2]))
        self.clear_all()

        self.chapter("The path of an interrupt today")
        self.badge("INTERRUPT")
        f, fa = self.flow(["device raises\nits wire", "soc.v ORs them:\nirq_ext", "csr.v: enabled?\nMEIE and MIE",
                           "save PC in mepc,\nMIE = 0", "jump to mtvec"], colors=[HW, HW, CSR, CSR, SW],
                          w=2.25, h=1.15, size=16, buff=0.35)
        VGroup(f, fa).move_to([0, 1.2, 0])
        self.say("One more thing to refresh: how an interrupt travels. A device raises its wire. The SoC ORs "
                 "the wires together into one, called I R Q external.",
                 FadeIn(f[0]), FadeIn(fa[0]), FadeIn(f[1]))
        self.say("The CSR block takes the trap only if the request, the external enable, and the global enable "
                 "are all one. The hardware saves the PC, switches further interrupts off, and jumps to your "
                 "handler.", *[FadeIn(x) for x in (fa[1], f[2], fa[2], f[3], fa[3], f[4])])
        who = T("But which device was it?", size=34, color=ACCENT, weight=BOLD).move_to([0, -1.0, 0])
        self.say("And then the handler has to find out which device called. With one wire for everybody, it "
                 "must ask them all. That is the problem lesson two solves.", FadeIn(who, scale=0.9))
        self.clear_all()

        self.chapter("The order of the work")
        order = self.table(["lesson", "you add", "address", "why now"],
                           [["1", "done interrupts for SPI and I2C", "same pages", "small changes to blocks you know"],
                            ["2", "interrupt controller", "0x1000_6000", "four devices share one wire"],
                            ["3", "PWM", "0x1000_7000", "independent, and visible on the LEDs"],
                            ["4", "block RAM", "memory pages", "more space, and a port for DMA"],
                            ["5", "ADC", "0x1000_8000", "its result can drive the PWM"],
                            ["6", "DMA", "0x1000_9000", "needs lessons 1, 2 and 4"]],
                           [1.2, 4.6, 2.4, 4.8], size=19, row_h=0.68, mono_cols=(2,),
                           colors=[[DIM, NEW, HW, None]] * 6)
        self.body(order, dy=0)
        self.say("The order is not random. First the small change: done interrupts, in two blocks you know well.",
                 FadeIn(order.header), FadeIn(order.rule), FadeIn(order.body[0]))
        self.say("Now four devices share a wire, so the interrupt controller comes next. Then PWM, a quick "
                 "one that you can see on the board.", FadeIn(order.body[1]), FadeIn(order.body[2]))
        self.say("Then block RAM. It gives you space, and a second port that DMA needs. Then the converter. "
                 "And DMA comes last, because it uses almost everything before it.",
                 LaggedStart(*[FadeIn(r) for r in order.body[3:]], lag_ratio=0.5), run_time=2.5)
        self.clear_all()

        self.outro(["You have a working computer: CPU, traps, UART, timer, GPIO, SPI, I2C.",
                    "A microcontroller needs the devices around the CPU as much as the CPU.",
                    "Every device follows one pattern: sel, we, addr, wdata in; rdata out.",
                    "Reads have no side effect, and answers never wait.",
                    "Six steps are left, each one with its own test."],
                   next_title="let SPI and I2C say \"I am done\"")
