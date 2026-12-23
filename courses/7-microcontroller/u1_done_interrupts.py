"""Course 7, lesson 1 - Done interrupts for SPI and I2C."""
from u_common import *
from skel import SK


class U1_DoneInterrupts(ULesson):
    lesson_id = "01"
    lesson_title = "Let SPI and I2C say \"I am done\""
    video_name = "u1_done_interrupts"

    def construct(self):
        self.intro()

        self.chapter("What waiting costs")
        self.badge("TODAY")
        eq = VGroup(M("9 bits  x  4 quarters  x  125 clocks", size=26), M("= 4500 clocks = 90 us", size=34, color=ACCENT)) \
            .arrange(DOWN, buff=0.35).move_to([0, 1.7, 0])
        self.say("How long does one I2C byte take? Eight data bits and one acknowledge make nine bits. You "
                 "divided each bit into four quarters of one hundred and twenty-five clocks.", FadeIn(eq[0]))
        self.say("That is forty-five hundred clocks, or ninety microseconds. Your processor could run a few "
                 "thousand instructions in that time.", FadeIn(eq[1], shift=UP * 0.2))
        loop = self.terminal(["while (I2C_STATUS & I2C_BUSY);"], size=24).move_to([0, -0.3, 0])
        self.say("Instead, it runs this loop, and asks again and again.", FadeIn(loop))
        seq = VGroup(*[VGroup(Rectangle(width=0.56, height=0.6, stroke_width=1, stroke_color=BG,
                                        fill_color=c, fill_opacity=0.9), M(t, size=13, color=BG))
                       for t, c in [("S", ACCENT), ("D0", HW), ("3B", HW), ("S", ACCENT), ("D1", HW)] +
                       [(f"r{i}", GOOD) for i in range(1, 15)] + [("P", BAD)]]).arrange(RIGHT, buff=0.04)
        for s_ in seq:
            s_[1].move_to(s_[0])
        seq.move_to([0, -1.9, 0])
        cap = T("one reading of the MPU6050: 20 commands, 78,000 clocks, 1.6 ms", size=20, color=DIM).next_to(seq, DOWN, buff=0.25)
        self.say("One full reading of the motion sensor needs twenty commands: start, the address, the register, "
                 "start again, the address, fourteen bytes, and stop.",
                 LaggedStart(*[FadeIn(s_, scale=0.8) for s_ in seq], lag_ratio=0.1), run_time=3)
        self.say("Together, about seventy-eight thousand clocks. One point six milliseconds of doing nothing. "
                 "We want the device to call us instead.", FadeIn(cap))
        self.clear_all()

        self.chapter("Why not simply irq = ~busy?")
        self.badge("THE IDEA")
        try_ = M("assign irq = ~busy;", size=34, color=BAD).move_to([0, 2.0, 0])
        self.say("The first idea is tempting. When the device is not busy, request an interrupt.", FadeIn(try_))
        w0 = self.wave([("busy", "0000111111110000", FG), ("irq = ~busy", "1111000000001111", BAD)],
                       labels=[(0, "reset"), (4, "command"), (12, "byte ends")], width=11, name_w=2.6)
        w0.move_to([0, 0.2, 0])
        self.think("What is irq right after reset, before the program has sent anything?",
                   "Pause here for a moment. What is this wire right after reset, before the program has sent "
                   "a single byte?")
        self.say("It is one. An idle device is also not busy. The processor enters the handler, returns, and "
                 "enters it again, forever.", FadeIn(w0))
        self.clear_all(keep_title=True)
        ev = VGroup(T("a level:", size=26, color=BAD, weight=BOLD), T("\"I am not busy\"", size=26),
                    T("an event:", size=26, color=GOOD, weight=BOLD), T("\"busy just went from 1 to 0\"", size=26))
        ev.arrange_in_grid(2, 2, buff=(0.5, 0.45), cell_alignment=LEFT).move_to([0, 0.8, 0])
        self.say("Not busy is a state. What you want to report is an event: busy just went from one to zero.",
                 FadeIn(ev[0]), FadeIn(ev[1]), FadeIn(ev[2]), FadeIn(ev[3]))
        rem = T("an event lasts one clock, so the hardware must remember it", size=26, color=ACCENT).move_to([0, -1.2, 0])
        self.say("But an event lasts a single clock, and the processor may not be able to take it at that "
                 "moment. So the hardware must remember it, until the program says: seen.", FadeIn(rem))
        self.clear_all()

        self.chapter("The pending bit")
        self.badge("THE IDEA")
        w = self.wave([("start", "0100000000000000", FG), ("busy", "0011111111000000", FG),
                       ("finished", "0000000000100000", HW), ("done", "0000000000011110", NEW),
                       ("irq (ie = 1)", "0000000000011110", IRQ), ("clear", "0000000000000010", SW)],
                      labels=[(1, "command"), (10, "byte ends"), (14, "handler")])
        self.body(w, dy=-0.1)
        self.say("Here is the whole mechanism in one picture. A command starts, and busy goes up.",
                 FadeIn(w.labels[0]), Create(w.rows[0]), Create(w.rows[1]))
        self.say("When busy falls, a wire called finished is one for exactly one clock.", FadeIn(w.labels[1]), Create(w.rows[2]))
        self.say("That sets a flip-flop called done, and done stays. If the program has set the interrupt enable, "
                 "done also raises the interrupt.", Create(w.rows[3]), Create(w.rows[4]))
        self.say("Later the handler runs. It writes a one to clear done, and the request goes away.",
                 FadeIn(w.labels[2]), Create(w.rows[5]))
        self.say("You have built this once already. The pending register in your GPIO catches a rising edge and is "
                 "cleared by writing a one. Here you catch a falling edge of busy.")
        self.clear_all(keep_title=True)
        r1 = VGroup(T("1.  Set wins over clear", size=30, color=GOOD, weight=BOLD),
                    M("done <= (done & ~clear) | event;", size=26)).arrange(DOWN, aligned_edge=LEFT, buff=0.25)
        r2 = VGroup(T("2.  A new command clears the old done", size=30, color=GOOD, weight=BOLD),
                    T("otherwise a stale 1 fires the moment you switch the interrupt on", size=22, color=DIM)) \
            .arrange(DOWN, aligned_edge=LEFT, buff=0.25)
        VGroup(r1, r2).arrange(DOWN, aligned_edge=LEFT, buff=0.8).move_to([0, 0, 0])
        self.say("Two rules make it reliable. First: set wins over clear. If a new event arrives in the very clock "
                 "in which the program clears the bit, the bit must stay one. Otherwise that event is lost, and the "
                 "program waits forever.", FadeIn(r1))
        self.say("In Verilog, the event comes last in the expression.", Indicate(r1[1], color=ACCENT, scale_factor=1.04))
        self.say("Second: a new command clears the old done. Code that polls never clears the bit. If you later "
                 "switch the interrupt on, a stale one would fire at once.", FadeIn(r2))
        self.clear_all()

        self.chapter("The registers")
        self.badge("YOU WRITE THIS")
        t = self.table(["device", "register", "bits"],
                       [["I2C", "0x0C  IRQ (new)", "bit 0 IE, read and write.  bit 1 DONE, write 1 to clear"],
                        ["SPI", "0x04  STATUS", "bit 0 BUSY as before.  bit 1 DONE, write 1 to clear"],
                        ["SPI", "0x08  CTRL", "bit 2 IE (new).  the other bits as before"]],
                       [1.3, 3.4, 7.8], size=20, row_h=0.85, mono_cols=(1,), colors=[[HW, NEW, None]] * 3)
        self.body(t, dy=1.0)
        self.say("Where do the two bits live? For I2C, in a new register at offset C. For SPI, in free bits of "
                 "the registers you have.", FadeIn(t))
        nt = T("First try in the reference design: I2C DONE as STATUS bit 2. Two old tests failed.", size=21, color=ACCENT)
        nt2 = T("They expect STATUS to read 2, and it read 6. A new register leaves old software alone.", size=21, color=DIM)
        VGroup(nt, nt2).arrange(DOWN, buff=0.2).move_to([0, -2.1, 0])
        self.say("Why the difference? In the first try of the reference design, the I2C bit went into the status "
                 "register. Two of the old tests failed, because status read six where they expected two.", FadeIn(nt))
        self.say("That is a real lesson about hardware. Once software exists, a register is a promise. A new "
                 "register keeps the promise.", FadeIn(nt2))
        self.clear_all()

        self.chapter("The I2C part")
        self.badge("YOU WRITE THIS")
        src = SK["i2c"][0]
        c = self.code("\n".join(l[4:] for l in src.rstrip("\n").split("\n")), lang="verilog", size=17, max_h=5.6)
        self.say("Now the code, with blanks for you. It goes into i2c dot v, above the line that makes start.", FadeIn(c))
        m = self.mark(c, "assign finished")
        self.say("Finished must be one when busy goes from one to zero. You have busy, and busy D, which is busy "
                 "one clock ago. Which two values make a falling edge?", Create(m))
        self.pause(2)
        m2 = self.mark(c, "assign clr", color=SW)
        self.say("Clear is a store to offset C, with the done bit set in the written word. Which bit was done?",
                 ReplacementTransform(m, m2))
        self.pause(1.5)
        m3 = self.mark(c, "assign irq", color=IRQ)
        self.say("The interrupt needs two things: something happened, and the program wants to know.",
                 ReplacementTransform(m2, m3))
        m4 = self.mark(c, "done   <= (done", color=GOOD)
        self.say("And here is the pending bit, with both rules in it. The last blank is the event that must never "
                 "get lost.", ReplacementTransform(m3, m4))
        self.say("Fill these in yourself. The answers are on the page, under the listing.")
        self.clear_all(keep_title=True)
        s2 = self.code("// spi.v: the byte ends in the clock where this line runs today\n"
                       "//     if (edge_cnt == 15) busy <= 0;\n"
                       "wire finished = busy & (div == div_cnt) & (edge_cnt == 15);\n\n"
                       "// soc.v, for now: everybody on one wire\n"
                       "assign irq_ext = uart_irq | gpio_irq | spi_irq | i2c_irq;", lang="verilog", size=20)
        s2.move_to([0, 0.5, 0])
        self.say("SPI is even simpler. You do not need the old value of busy, because you know the exact clock in "
                 "which the last edge happens. Make a wire of that condition. The rest is the same pattern.", FadeIn(s2))
        self.say("In soc dot v, both new wires join the shared one, for now. The next lesson replaces that line.",
                 Create(self.mark(s2, "assign irq_ext", color=IRQ)))
        self.clear_all()

        self.chapter("The C side: a conversation in steps")
        self.badge("C SIDE")
        csrc = """void imu_start(void) {
  step = 0;  n = 0;  busy = 1;
  I2C_IRQ = I2C_IE | I2C_DONE;    /* on, and forget an old DONE */
  I2C_CMD = I2C_START;
}

static void i2c_step(void) {      /* a command has ended */
  I2C_IRQ = I2C_IE | I2C_DONE;    /* seen */
  switch (step++) {
  case 0: send(0xD0); break;
  case 1: send(0x3B); break;
  case 2: I2C_CMD = I2C_START; break;
  case 3: send(0xD1); break;
  case 4: I2C_CMD = I2C_READ | I2C_ACK; break;
  case 5: buf[n++] = I2C_DATA;    /* a byte has arrived */
          /* ... ask for the next one, or STOP */
  }
}"""
        c = self.code(csrc, size=17, max_h=5.6)
        self.say("Now the software, and here the way of thinking changes. With polling, your program walked through "
                 "the conversation from top to bottom.", FadeIn(c))
        self.say("With interrupts, each command ends in a separate call of the handler. Between two calls, the "
                 "program is somewhere else. So it must remember where it was in the conversation.",
                 Create(self.mark(c, "switch (step++)")))
        self.say("One variable for the step, one case for each step. It is a state machine, like your I2C master, "
                 "only written in C.", Create(self.mark_range(c, "case 0", "case 5", color=SW)))
        self.say("Main calls imu start, and goes on with its own work. The twenty steps run by themselves.",
                 Create(self.mark_range(c, "void imu_start", "I2C_CMD = I2C_START;", color=GOOD)))
        self.clear_all(keep_title=True)
        nums = self.stats([("92", "clocks for one interrupt"), ("x 20", "commands"), ("1,900", "clocks of CPU time"),
                           ("2 %", "of the 78,000")], size=48, buff=0.8)
        self.body(nums, dy=0.8)
        self.say("What does it cost? In the reference design, one interrupt takes about ninety-two clocks: save "
                 "the registers, do the step, restore. Twenty of them make about nineteen hundred.", FadeIn(nums[0]), FadeIn(nums[1]), FadeIn(nums[2]))
        self.say("Two percent of the time, instead of all of it.", FadeIn(nums[3]))
        warn = bullet_list(["volatile forgotten: main waits forever on a copy in a register",
                            "main and the handler both use the device: the conversation breaks",
                            "buf read too early: it belongs to the handler until busy is 0"], size=22)
        warn.move_to([0, -1.6, 0])
        self.say("Three classic mistakes. Forget volatile, and main waits forever on an old copy. Let main use the "
                 "device while a conversation runs, and it breaks. Read the buffer too early, and you get half a "
                 "reading.", LaggedStart(*[FadeIn(x) for x in warn], lag_ratio=0.5), run_time=3)
        self.clear_all()

        self.tests([("IE = 0: no interrupt, and DONE reads 1", "With the enable off, a byte ends without an interrupt, but done still reads one."),
                    ("IE = 1: exactly one interrupt per byte", "With the enable on, you get exactly one interrupt. Not zero, and not two."),
                    ("after the clear, irq stays 0 while idle", "After the clear, the wire stays zero while the device is idle. This catches the not busy mistake."),
                    ("clear in the same clock as finished: DONE stays 1", "A clear in the same clock as finished leaves done at one. Set wins."),
                    ("all old SPI and I2C tests still pass", "And every old SPI and I2C test still passes.")],
                   "Before you call it finished, five things must hold. I will write the testbench. You should know "
                   "what it asks.")
        self.outro(["Report an event, busy fell, and not a state, not busy.",
                    "An event lasts one clock, so a pending bit remembers it.",
                    "Set wins over clear, and a new command clears the old done.",
                    "In C, a conversation becomes a state machine inside the handler.",
                    "The CPU's share falls from everything to about 2 percent."],
                   next_title="one register that says who called")
