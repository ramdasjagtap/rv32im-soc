"""Course 7, lesson 2 - The interrupt controller."""
from u_common import *
from skel import SK


class U2_InterruptController(ULesson):
    lesson_id = "02"
    lesson_title = "One register that says who called"
    video_name = "u2_interrupt_controller"

    def panel(self):
        """Six sources with 'raised' and 'enabled' lamps, and the CLAIM result on the right."""
        g, rows = VGroup(), []
        for i, n in enumerate(["UART", "GPIO", "SPI", "I2C", "DMA", "ADC"], start=1):
            y = 2.0 - (i - 1) * 0.72
            num = T(str(i), size=22, color=DIM, weight=BOLD).move_to([-5.8, y, 0])
            nm = T(n, size=22).move_to([-5.2, y, 0], aligned_edge=LEFT)
            src = Circle(0.17, stroke_color=IRQ, stroke_width=2.5, fill_color=IRQ, fill_opacity=0).move_to([-3.1, y, 0])
            en = Square(0.32, stroke_color=NEW, stroke_width=2.5, fill_color=NEW, fill_opacity=0).move_to([-1.7, y, 0])
            act = Circle(0.17, stroke_color=ACCENT, stroke_width=2.5, fill_color=ACCENT, fill_opacity=0).move_to([-0.3, y, 0])
            r = VGroup(num, nm, src, en, act)
            r.src, r.en, r.act = src, en, act
            rows.append(r)
            g.add(r)
        heads = VGroup(M("PENDING", size=15, color=IRQ).move_to([-3.1, 2.6, 0]), M("ENABLE", size=15, color=NEW).move_to([-1.7, 2.6, 0]),
                       M("both", size=15, color=ACCENT).move_to([-0.3, 2.6, 0]))
        enc = box("priority\nencoder", 2.0, 2.4, size=18, color=NEW).move_to([2.2, 0.2, 0])
        lines = VGroup(*[Line(r.act.get_right(), [1.2, 0.2 + (3.5 - i) * 0.32, 0], color=DIM, stroke_width=1.5)
                         for i, r in enumerate(rows, start=1)])
        out = arrow(enc.get_right(), enc.get_right() + RIGHT * 1.1, color=NEW)
        cl = M("CLAIM", size=20, color=NEW).move_to([5.3, 1.0, 0])
        g.add(heads, enc, lines, out, cl)
        g.r, g.enc = rows, enc
        return g

    def num(self, n):
        return T(str(n), size=80, weight=BOLD, color=NEW if n else DIM).move_to([5.3, 0.15, 0])

    def construct(self):
        self.intro()

        self.chapter("The problem")
        self.badge("TODAY")
        c = self.code("""void on_trap(void) {
  if (UART_STATUS & RX_VALID)  { ... }   /* load, test, branch */
  if (GPIO_IRQ_PEND)           { ... }   /* load, test, branch */
  if (SPI_STATUS & SPI_DONE)   { ... }   /* load, test, branch */
  if (I2C_IRQ & I2C_DONE)      { ... }   /* load, test, branch */
}""", size=20, max_h=3.4)
        self.say("After lesson one, four devices share one wire into the processor. So your handler looks like "
                 "this. It asks every device in turn: was it you?", FadeIn(c))
        pts = bullet_list(["each question is a load from a different address, with a different bit",
                           "the order of the if lines silently decides the priority",
                           "a device without its own enable, like the UART, can never be silenced"], size=22, buff=0.3)
        pts.move_to([0, -2.0, 0])
        self.say("It works, and it has three problems. Every question costs time.", FadeIn(pts[0]))
        self.say("The order of the lines decides who is served first, and nobody will remember that in a year.", FadeIn(pts[1]))
        self.say("And a device without its own enable bit, like your UART, can never be told to be quiet.", FadeIn(pts[2]))
        self.clear_all()

        self.chapter("The idea: ask once")
        self.badge("THE IDEA")
        p = self.panel()
        n0 = self.num(0)
        self.say("An interrupt controller moves this work into hardware. Every device gets a number, and its own wire "
                 "into the block.", *[FadeIn(VGroup(r[0], r[1])) for r in p.r])
        self.say("The first column is pending: who is asking right now. The second is enable: who is allowed to ask.",
                 FadeIn(p[6][0]), FadeIn(p[6][1]), *[FadeIn(VGroup(r.src, r.en)) for r in p.r])
        self.play(*[r.en.animate.set_fill(opacity=0.9) for r in p.r[:4]], run_time=0.5)
        self.say("Only a device with both reaches the priority encoder, and the encoder gives you one number. "
                 "That is the claim register. Zero means nobody.",
                 FadeIn(p[6][2]), *[FadeIn(r.act) for r in p.r], FadeIn(p.enc), FadeIn(p[8]), FadeIn(p[9]), FadeIn(p[10]), FadeIn(n0))

        def raise_(i, on=True):
            r = p.r[i - 1]
            return [r.src.animate.set_fill(opacity=0.95 if on else 0), r.act.animate.set_fill(opacity=0.95 if on else 0)]
        n4 = self.num(4)
        self.say("Watch. The I2C finishes a byte. Claim reads four.", *raise_(4), FadeOut(n0), FadeIn(n4))
        n2 = self.num(2)
        self.say("Before the handler starts, a button is pressed. Now two devices are asking. The lowest number wins, "
                 "so claim reads two.", *raise_(2), FadeOut(n4), FadeIn(n2))
        n4b = self.num(4)
        self.say("The handler serves the button and clears it in the GPIO. That request disappears, and claim "
                 "changes to four by itself.", *raise_(2, False), FadeOut(n2), FadeIn(n4b))
        n0b = self.num(0)
        self.say("It serves the I2C, clears done, and claim reads zero. Nobody is left, so the handler returns.",
                 *raise_(4, False), FadeOut(n4b), FadeIn(n0b))
        self.say("And if the ADC raises its wire while its enable is off, pending shows it, but nothing else happens.",
                 p.r[5].src.animate.set_fill(opacity=0.95))
        self.clear_all()

        self.chapter("Who gets number one?")
        self.badge("THE IDEA")
        t = self.table(["", "how long can it wait?", "what is lost if it waits longer"],
                       [["UART", "87 us, until the next character ends", "a character, for good"],
                        ["GPIO", "until the same pin has a second edge", "one of two button presses"],
                        ["SPI, I2C", "as long as you like", "only time: your side starts every byte"]],
                       [2.0, 5.6, 5.2], size=20, row_h=0.8, colors=[[NEW, None, BAD], [NEW, None, ACCENT], [NEW, None, GOOD]])
        self.body(t, dy=0.8)
        self.think("Your UART holds one received byte. Should it have the highest or the lowest priority?",
                   "The lowest number wins, so who should get number one? Think about it: your UART holds just one "
                   "received byte.")
        self.say("Priority should follow the deadline, not the importance. At this baud rate, the next character is "
                 "complete after eighty-seven microseconds, and overwrites the old one. If you are late, a character is "
                 "lost for good.", FadeIn(t.header), FadeIn(t.rule), FadeIn(t.body[0]))
        self.say("An I2C or SPI master that waits loses nothing but time, because it is your side that starts every "
                 "byte. So the UART is number one, and the buses come later.", FadeIn(t.body[1]), FadeIn(t.body[2]))
        self.clear_all()

        self.chapter("Registers, at 0x1000_6000")
        self.badge("YOU WRITE THIS")
        t = self.regs([["0x0", "PENDING", "read: the raw request wires, one bit per number"],
                       ["0x4", "ENABLE", "read, write: 1 = may interrupt.  after reset 0x6"],
                       ["0x8", "CLAIM", "read: the number of the winner, or 0"]], size=21, row_h=0.75)
        self.body(t, dy=1.2)
        self.say("Three registers are enough. Pending, enable, and claim.", FadeIn(t))
        r6 = M("0x6 = 0000 0110   ->  UART (1) and GPIO (2) are on", size=22, color=ACCENT).move_to([0, -0.9, 0])
        self.say("Look at the reset value of enable: six. Bits one and two are on, the UART and the GPIO. Why? "
                 "Because your old programs know nothing about this block. With this value they still work, "
                 "unchanged.", FadeIn(r6))
        ls = T("The controller stores no events. Each device already remembers its own.", size=23).move_to([0, -2.1, 0])
        self.say("And notice what is missing: a memory for the events. Pending is only the wires themselves. Every "
                 "device already remembers its own event, so a second copy here would have to be cleared too, and the "
                 "two could disagree. One event, one memory.", FadeIn(ls))
        self.clear_all()

        self.chapter("The design")
        self.badge("YOU WRITE THIS")
        src = SK["intc"][0]
        s1 = skel_part(src, "assign active", "assign irq") + "\n\n" + skel_part(src, "// priority encoder", "    end") + \
            "\n\n" + skel_part(src, "case (addr)", "endcase")
        c = self.code(s1, lang="verilog", size=18, max_h=5.7)
        self.say("Here is the heart of the block, with its blanks. The full skeleton is on the page.", FadeIn(c))
        m = self.mark(c, "assign active")
        self.say("Active means: asking, and allowed to ask. The interrupt wire is one if any of the thirty-two bits is "
                 "one. Verilog has a one-character way to write that.", Create(m))
        self.pause(1.5)
        m2 = self.mark_range(c, "id = 0", "if (active[i])", color=ACCENT)
        self.say("Now the priority encoder. Thirty-two wires go in, one number comes out. The for loop is not a loop in "
                 "time. It is unrolled into hardware, thirty-one small selectors in a chain.", ReplacementTransform(m, m2))
        self.clear_all(keep_title=True)
        self.badge("YOU WRITE THIS")
        ch = VGroup(*[box(f"active[{k}]\n? {k} :" if k != "..." else "...", 1.75, 1.0, size=16, color=NEW) for k in ("31", "...", "3", "2", "1")]) \
            .arrange(RIGHT, buff=0.5).move_to([0, 1.0, 0])
        z = M("0", size=24, color=DIM).next_to(ch, LEFT, buff=0.5)
        idd = M("id", size=24, color=NEW).next_to(ch, RIGHT, buff=0.5)
        aw = VGroup(arrow(z.get_right(), ch[0].get_left(), tip=0.35), *[arrow(ch[i].get_right(), ch[i + 1].get_left(), tip=0.35) for i in range(4)],
                    arrow(ch[4].get_right(), idd.get_left(), tip=0.35))
        self.say("In an always block, the last assignment wins. In hardware, that is the last selector in the chain, the one "
                 "next to the output.", FadeIn(ch), FadeIn(aw), FadeIn(z), FadeIn(idd))
        q = self.think("The lowest number must win. Should i count up from 1 to 31, or down from 31 to 1?",
                       "You want the lowest number to win. So should the loop count up from one, or down from thirty-one?")
        self.say("Down. The loop ends at one, so number one is assigned last, and nothing can overwrite it.",
                 Indicate(ch[4], color=ACCENT, scale_factor=1.08))
        self.clear_all(keep_title=True)
        s2 = self.code("// soc.v: sources that do not exist yet are 0\n"
                       "intc ic (\n    ...\n"
                       "    .src({26'b0, dma_irq, i2c_irq, spi_irq, gpio_irq, uart_irq, 1'b0}),\n"
                       "    .irq(irq_ext)\n);", lang="verilog", size=20)
        s2.move_to([0, 0.5, 0])
        self.say("In soc dot v, the OR of four wires disappears. The wires go into the controller, each at its number. "
                 "Bit zero stays zero, so that number zero can mean nobody.", FadeIn(s2))
        self.clear_all()

        self.chapter("The handler becomes short")
        self.badge("C SIDE")
        c = self.code("""void on_trap(void) {
  unsigned int id;
  if (read_csr(mcause) == MCAUSE_TIMER) { tick(); return; }
  while ((id = INTC_CLAIM) != 0)        /* until nobody is left */
    switch (id) {
    case 1: uart_isr(); break;
    case 2: gpio_isr(); break;
    case 3: spi_isr();  break;
    case 4: i2c_step(); break;
    default: INTC_ENABLE &= ~(1u << id);  /* no handler: silence it */
    }
}""", size=19, max_h=5.4)
        self.say("And this is the handler now. One load, and a switch.", FadeIn(c))
        m = self.mark(c, "while (")
        self.say("The while loop saves time when two devices call close together. The second one is served without leaving "
                 "the trap and entering it again.", Create(m))
        m2 = self.mark(c, "default:", color=BAD)
        self.say("The default line saves you from a classic hang. If somebody enables a source and forgets the handler, "
                 "the request never goes away, and the processor would stay in the trap forever. This line switches that "
                 "source off.", ReplacementTransform(m, m2))
        self.think("What happens if the handler reads CLAIM = 4 but forgets to clear DONE in the I2C?",
                   "A question. Claim says four, the handler does its work, but forgets to clear done in the I2C. What happens?")
        self.say("Claim still says four. The loop never ends. The controller only passes on what the device says, so the "
                 "event must be cleared in the device.")
        self.clear_all()

        self.chapter("How the big ones do it")
        t = self.table(["", "yours", "RISC-V PLIC", "ARM NVIC"],
                       [["find the source", "read CLAIM", "read claim", "hardware jumps to a separate handler"],
                        ["priority", "fixed by number", "programmable", "programmable"],
                        ["finish", "clear the device", "clear it, then write complete", "clear it, then return"],
                        ["interrupt a handler", "no", "possible, with a threshold", "yes, by a higher priority"]],
                       [2.6, 2.4, 3.8, 4.6], size=18, row_h=0.8, colors=[[DIM, NEW, None, None]] * 4)
        self.body(t, dy=0.3)
        self.say("Is this a toy? No. The standard RISC-V interrupt controller, the PLIC, works in the same way. You read a "
                 "claim register and get a number.", FadeIn(t.header), FadeIn(t.rule), *[FadeIn(VGroup(*r[:3])) for r in t.body])
        self.say("It adds programmable priorities, and a complete step, which matters when several processors share one "
                 "controller. With one processor, you do not need it.", Indicate(VGroup(*[r[2] for r in t.body]), scale_factor=1.03, color=ACCENT))
        self.say("ARM's NVIC goes one step further. The hardware itself jumps to a separate handler for each device.",
                 *[FadeIn(r[3]) for r in t.body])
        self.clear_all()

        self.chapter("Extra: let the sensor call you")
        f, fa = self.flow(["MPU6050\nINT pin", "Pmod JB pin 7\nV16", "gpio_in[5]\nedge detector", "INTC\nnumber 2", "gpio_isr calls\nimu_start()"],
                          colors=[TOOL, TOOL, HW, NEW, SW], w=2.25, h=1.15, size=16, buff=0.35)
        VGroup(f, fa).move_to([0, 1.2, 0])
        self.say("Now a gift that costs no new hardware block. Your motion sensor has an interrupt pin. It pulses when a new "
                 "sample is ready.", FadeIn(f[0]))
        self.say("Wire it to a free pin, bring it into a free GPIO bit, and your edge detector does the rest. The handler "
                 "starts the I2C conversation of lesson one, and the whole reading runs by itself.",
                 LaggedStart(*[FadeIn(x) for x in (fa[0], f[1], fa[1], f[2], fa[2], f[3], fa[3], f[4])], lag_ratio=0.3), run_time=3)
        warn = T("leave the debouncer off for this pin: the pulse is 50 us, the debouncer ignores anything under 2 ms",
                 size=20, color=ACCENT).move_to([0, -0.9, 0])
        self.say("One trap for you: leave the debouncer off for this pin. The pulse lasts about fifty microseconds, and your "
                 "debouncer throws away everything shorter than two milliseconds.", FadeIn(warn))
        self.clear_all()

        self.tests([("one source: CLAIM gives its number, then 0", "One source: claim gives its number, and zero after the device is cleared."),
                    ("two in the same clock: the lower number first", "Two sources in the same clock: the lower number first, then the other."),
                    ("raised but disabled: PENDING shows it, irq stays 0", "Raised but disabled: pending shows it, and the interrupt wire stays zero."),
                    ("enable it while it is raised: irq rises at once", "Enable it while it is raised, and the wire rises at once."),
                    ("echo_irq, buttons and demo pass unchanged", "And your old interrupt programs still pass, without changing a line.")],
                   "Again, five things to prove.")
        self.outro(["An interrupt controller answers \"who called?\" with one read.",
                    "Active means pending and enabled; the lowest active number wins.",
                    "Priority follows the deadline: the UART loses data after 87 microseconds.",
                    "The controller stores no events. Clear the event in the device.",
                    "The reset value keeps your old programs alive."],
                   next_title="PWM, a counter and a compare")
