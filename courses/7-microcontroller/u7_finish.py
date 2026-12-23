"""Course 7, lesson 7 - Put it together."""
from u_common import *


class U7_Finish(ULesson):
    lesson_id = "07"
    lesson_title = "Put it together, and say it with proof"
    video_name = "u7_finish"

    def construct(self):
        self.intro()

        self.chapter("One program that uses everything")
        self.badge("C SIDE")
        ch = self.chip(done=False)
        self.body(ch, dy=-0.2, h=5.6)
        self.say("All blocks are in place. Each has its own test. But a chip is more than its blocks. The last proof is one program in which everything works at the same time.",
                 FadeIn(ch))
        self.clear_all(keep_title=True)
        t = self.table(["block", "its job in the final program"],
                       [["timer", "every 10 ms: start one round"],
                        ["I2C + interrupt", "read the motion sensor in 20 small steps"],
                        ["ADC", "read the knob on A0, and the chip temperature"],
                        ["PWM", "red LED follows the knob, a servo follows the tilt"],
                        ["UART + DMA", "send one line of text per round, without waiting"],
                        ["GPIO", "a button switches between two displays"],
                        ["INTC", "one handler for all, and no missed character"]],
                       [3.2, 8.0], size=21, row_h=0.65, colors=[[NEW, None]] * 7)
        self.body(t, dy=-0.1)
        self.say("Here is a plan. The timer starts a round, every ten milliseconds.", FadeIn(t.header), FadeIn(t.rule), FadeIn(t.body[0]))
        self.say("The I2C reads the motion sensor, step by step, in its interrupts. The ADC reads a knob.", FadeIn(t.body[1]), FadeIn(t.body[2]))
        self.say("The PWM shows both. The LED follows the knob, and a servo follows the tilt of the board.", FadeIn(t.body[3]))
        self.say("DMA sends a line of text to the PC. A button switches the display. And the interrupt controller keeps all of them in order.",
                 LaggedStart(*[FadeIn(r) for r in t.body[4:]], lag_ratio=0.4), run_time=2)
        self.clear_all()

        self.chapter("One round, in time")
        rows = [("I2C", [(k * 0.078, 0.008) for k in range(20)], NEW, "20 short steps"), ("ADC, PWM", [(1.7, 0.05)], ACCENT, "knob to LED, tilt to servo"),
                ("text", [(1.85, 0.35)], SW, "format one line"), ("DMA done", [(6.4, 0.03)], IRQ, "one interrupt")]
        x0, wd = -4.4, 10.6
        ax = Line([x0, -1.9, 0], [x0 + wd, -1.9, 0], color=DIM, stroke_width=2)
        tk = VGroup(*[VGroup(Line([x0 + wd * k / 10, -1.98, 0], [x0 + wd * k / 10, -1.82, 0], color=DIM, stroke_width=2),
                             T(f"{k} ms", size=15, color=DIM).move_to([x0 + wd * k / 10, -2.25, 0])) for k in (0, 2, 4, 6, 8, 10)])
        g = VGroup()
        for i, (n, segs, col, note) in enumerate(rows):
            y = 1.7 - i * 0.9
            lane = Line([x0, y - 0.25, 0], [x0 + wd, y - 0.25, 0], color="#2a3140", stroke_width=1.5)
            sg = VGroup(*[Rectangle(width=max(wd * b_ / 10, 0.035), height=0.45, stroke_width=0, fill_color=col, fill_opacity=0.95)
                          .move_to([x0 + wd * a / 10 + max(wd * b_ / 10, 0.035) / 2, y, 0]) for a, b_ in segs])
            g.add(VGroup(lane, T(n, size=19, color=col).move_to([x0 - 0.3, y, 0], aligned_edge=RIGHT), sg, T(note, size=16, color=DIM).next_to(sg, RIGHT, buff=0.25)))
        sk = T("a sketch, not a measurement: your program will tell you the real numbers", size=17, color=DIM).move_to([0, -3.0, 0])
        self.say("What does the processor do in those ten milliseconds? Here is a sketch. The coloured marks are the moments in which it works.", Create(ax), FadeIn(tk), FadeIn(sk))
        self.say("Twenty short steps for the sensor. A moment for the knob and the servo. A little longer to format a line of text. Then, much later, one interrupt that says: the "
                 "text is sent.", LaggedStart(*[FadeIn(r) for r in g], lag_ratio=0.5), run_time=4)
        self.say("Almost everything else is empty. So how do you prove it? Let main count its loops, and compare with the count when nothing else runs. The difference is what your "
                 "interrupts cost. Print it as free time, in percent.")
        self.clear_all()

        self.chapter("The definition of done")
        self.badge("TESTS")
        a = self.checklist([("mpu and imu print correct values from the real sensor", "next"), ("flash and flash_rw work with a real W25Q64", "next"),
                            ("SPI and I2C: one interrupt per byte, none when idle", "next"), ("INTC: priority and enable tested", "next"),
                            ("PWM: a smooth fade, a servo reaches both ends", "next"), ("block RAM: 32 tiles, CPI unchanged, timing met", "next")], size=19, buff=0.34)
        b_ = self.checklist([("ADC: temperature, 0 V and 3.3 V read correctly", "next"), ("DMA: 256 bytes, correct, one interrupt", "next"),
                             ("the full test suite passes", "next"), ("the final program runs for an hour", "next"),
                             ("riscv-arch-test passes for RV32IM", "next"), ("a datasheet page: diagram, memory map, registers", "next")], size=19, buff=0.34)
        self.cols(a, b_, buff=0.7, dy=0.2)
        self.say("When may you say that it is done? Not when the code is written. Write the list before you need it.")
        self.say("First the open points of today: the motion sensor and the flash chip, on the real board. Then each new block, with its own proof.",
                 LaggedStart(*[FadeIn(r) for r in a], lag_ratio=0.3), run_time=3)
        self.say("Then the whole. The full test suite passes. The final program runs for an hour without an error. And you have written one page of datasheet, because a chip nobody can "
                 "use is not finished.", LaggedStart(*[FadeIn(r) for r in b_], lag_ratio=0.3), run_time=3)
        self.say("One item deserves a word: the RISC-V architecture tests. So far your processor is checked against tests that Claude wrote. The official suite checks it against the "
                 "standard. That is a much stronger sentence.", Indicate(b_[4], color=ACCENT, scale_factor=1.05))
        self.clear_all()

        self.chapter("What you can say")
        q = VGroup(T("I designed a 32-bit RISC-V microcontroller in Verilog:", size=29, weight=BOLD),
                   T("a five-stage RV32IM pipeline with precise traps,", size=27),
                   T("a prioritised interrupt controller, 128 KB of on-chip memory,", size=27),
                   T("and UART, SPI, I2C, GPIO, timer, PWM, ADC and DMA.", size=27),
                   T("It runs at 50 MHz on a Zynq-7020 FPGA,", size=27),
                   T("with a bootloader and C drivers that I also wrote.", size=27)).arrange(DOWN, aligned_edge=LEFT, buff=0.24)
        fr = SurroundingRectangle(q, color=NEW, buff=0.4, stroke_width=3, corner_radius=0.12)
        VGroup(q, fr).move_to([0, 0.7, 0])
        self.say("When every box is ticked, this is a true sentence, and you can show every word of it.", FadeIn(fr), run_time=1)
        self.say("I designed a 32-bit RISC-V microcontroller in Verilog. A five-stage pipeline with precise traps. An interrupt controller. One hundred and twenty-eight kilobytes of memory, "
                 "and eight kinds of devices. It runs at 50 MHz on an FPGA, with a bootloader and drivers that I also wrote.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in q], lag_ratio=0.9), run_time=9)
        ex = bullet_list(["the analog converter is a block of the FPGA; you designed its interface", "the testbenches and part of the tooling were written by Claude"], size=20, color=DIM, buff=0.18).move_to([0, -2.7, 0])
        self.say("Be exact about two points, if somebody asks. The analog converter itself is part of the FPGA. You designed the interface. And the testbenches, and part of the tooling, were "
                 "written by Claude. Saying so makes the rest more believable, not less.", FadeIn(ex))
        self.clear_all()

        self.chapter("What it still does not have")
        t = self.table(["missing", "do you need it?"],
                       [["a program that survives power-off", "yes, the best next step: boot from SPI flash"],
                        ["watchdog", "optional: a counter that resets a program that hangs"],
                        ["low-power modes", "no, on an FPGA there is little to gain"],
                        ["debug port (JTAG)", "no, it is a project of its own"],
                        ["Linux", "a second project: DDR, caches, atomics, an MMU"]],
                       [5.0, 7.8], size=21, row_h=0.78, colors=[[ACCENT, None]] + [[DIM, None]] * 4)
        self.body(t, dy=0)
        self.say("And what is still missing, compared with a chip from the shop? One thing matters: the program that survives when the power goes off.",
                 FadeIn(t.header), FadeIn(t.rule), FadeIn(t.body[0]))
        self.say("You will have all the parts for it. The bootloader copies a program from the SPI flash into memory, with DMA, and jumps to it. The FPGA itself can load its bitstream "
                 "from an SD card on your board.")
        self.say("A watchdog is an easy exercise after the PWM. Low power and a debug port are not worth it here. And Linux is a second project, with external memory, caches, and an MMU.",
                 LaggedStart(*[FadeIn(r) for r in t.body[1:]], lag_ratio=0.4), run_time=3)
        self.clear_all()

        self.chapter("Questions you should be able to answer")
        qs = bullet_list(["What happens from the end of an I2C byte until the next command starts?",
                          "Why did block RAM not slow down your pipeline?",
                          "When do you choose polling, interrupts, or DMA?",
                          "What limits your clock frequency?",
                          "What was the hardest bug, and how did you find it?"], size=25, buff=0.45, bullet="?")
        self.body(qs, dy=0.2)
        self.say("Finally, somebody will ask you about it: a teacher, a colleague, an interviewer. Here are five questions. Pause the video, and answer each one aloud.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in qs], lag_ratio=0.5), run_time=4)
        self.pause(4)
        self.say("Four of them have answers on the page. The fifth has not. Only you know it, and it is the one people remember. So write your bugs down while you work.",
                 Indicate(qs[4], color=ACCENT, scale_factor=1.03))
        self.clear_all()

        self.chapter("Your next step")
        ch = self.chip(done=True)
        self.body(ch, dy=-0.2, h=5.4)
        self.say("This is where you are going. A complete chip, and you know every wire in it.", FadeIn(ch), run_time=2)
        self.clear_all(keep_title=True)
        nx = VGroup(T("1.  test mpu and imu on the board", size=30), T("2.  open i2c.v and fill in six blanks", size=30, color=NEW, weight=BOLD),
                    T("3.  say \"check\"", size=30)).arrange(DOWN, aligned_edge=LEFT, buff=0.5).move_to([0, 0.3, 0])
        self.say("And it starts small. Test the sensor on your board. Then open i2c dot v, and fill in six blanks. Good luck.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in nx], lag_ratio=0.6), run_time=3)
        self.clear_all()
        self.outro(["Done means proven: every block has a test, and one program uses them all.",
                    "Say exactly what you built, and what you did not.",
                    "The best next step after this course: boot from SPI flash."])
