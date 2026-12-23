"""Course 7, lesson 3 - PWM."""
from u_common import *
from skel import SK


class U3_Pwm(ULesson):
    lesson_id = "03"
    lesson_title = "PWM: a counter and a compare"
    video_name = "u3_pwm"

    # saw-tooth and output for a given duty (0..1), three periods
    def saw(self, y0=0.6, h=1.6, x0=-5.0, w=10.0, n=3):
        pts = []
        for k in range(n):
            pts += [[x0 + k * w / n, y0, 0], [x0 + (k + 1) * w / n, y0 + h, 0]]
        pts.append([x0 + w, y0, 0])
        return VMobject(stroke_color=HW, stroke_width=3).set_points_as_corners([np.array(p, float) for p in pts])

    def pulse(self, d, y0=-1.5, h=0.9, x0=-5.0, w=10.0, n=3):
        pts = []
        u = w / n
        d = min(max(d, 0.0), 1.0)
        for k in range(n):
            a = x0 + k * u
            pts += [[a, y0 + h, 0], [a + d * u, y0 + h, 0], [a + d * u, y0, 0], [a + u, y0, 0]]
        return VMobject(stroke_color=NEW, stroke_width=4).set_points_as_corners([np.array(p, float) for p in pts])

    def construct(self):
        self.intro()

        self.chapter("On, off, and something in between")
        self.badge("THE IDEA")
        d = ValueTracker(0.25)
        led = always_redraw(lambda: Circle(0.55, stroke_color=ACCENT, stroke_width=3, fill_color=ACCENT,
                                           fill_opacity=0.05 + 0.95 * d.get_value()).move_to([0, 1.5, 0]))
        pul = always_redraw(lambda: self.pulse(d.get_value()))
        txt = always_redraw(lambda: M(f"duty {100 * d.get_value():3.0f} %", size=28, color=NEW).move_to([0, -2.4, 0]))
        self.say("A digital pin knows two things: on and off. So how do you dim an LED, or run a motor at half speed?")
        self.say("Switch it, fast. This pin is on for a quarter of the time. Your eye cannot follow, and sees an LED at a "
                 "quarter of its light.", FadeIn(pul), FadeIn(txt), FadeIn(led))
        self.say("Make the on time longer, and the light grows. This is pulse width modulation, PWM. The share of the on "
                 "time is called the duty.", d.animate.set_value(0.85), run_time=4)
        self.say("A motor does the same with its coil, which smooths the current. It feels a part of the voltage.",
                 d.animate.set_value(0.5), run_time=2)
        self.clear_all()

        self.chapter("A counter and a compare")
        self.badge("THE IDEA")
        d = ValueTracker(0.25)
        saw = self.saw()
        thr = always_redraw(lambda: Line([-5.0, 0.6 + 1.6 * d.get_value(), 0], [5.0, 0.6 + 1.6 * d.get_value(), 0],
                                         color=ACCENT, stroke_width=3))
        tl = always_redraw(lambda: M("DUTY", size=18, color=ACCENT).move_to([5.6, 0.6 + 1.6 * d.get_value(), 0]))
        pul = always_redraw(lambda: self.pulse(d.get_value()))
        cl = M("counter", size=18, color=HW).move_to([-6.1, 1.4, 0])
        pl = M("pin", size=18, color=NEW).move_to([-6.1, -1.05, 0])
        pr = M("PERIOD", size=16, color=DIM).move_to([-3.3, 2.5, 0])
        self.say("How do you build it? You need two things that you have built many times. First, a counter. It counts up to "
                 "the period, and starts again.", Create(saw), FadeIn(cl), FadeIn(pr), run_time=2.5)
        self.say("Second, a comparator. The pin is one while the counter is below duty.", FadeIn(thr), FadeIn(tl), Create(pul), FadeIn(pl))
        eq = M("pin = (cnt < DUTY)", size=28, color=ACCENT).move_to([0, -2.5, 0])
        self.say("That is all. One line of logic.", FadeIn(eq))
        self.say("Raise duty, and the pulse gets wider. Lower it, and the pulse shrinks. The period never changes.",
                 Succession(d.animate.set_value(0.8), d.animate.set_value(0.15), d.animate.set_value(0.5)), run_time=5)
        self.clear_all()

        self.chapter("Choosing the numbers")
        eq = M("frequency = 50,000,000 / PERIOD", size=30, color=ACCENT).move_to([0, 2.3, 0])
        t = self.table(["use", "frequency", "PERIOD", "DUTY", "steps"],
                       [["LED", "1 kHz", "50,000", "0 to 50,000", "about 15.6 bits"],
                        ["hobby servo", "50 Hz", "1,000,000", "50,000 to 100,000", "50,000"],
                        ["DC motor", "20 kHz", "2,500", "0 to 2,500", "about 11.3 bits"]],
                       [2.4, 2.0, 2.4, 3.6, 2.6], size=20, row_h=0.8, colors=[[NEW, None, None, None, None]] * 3)
        self.body(t, dy=0.3)
        self.say("The counter runs at fifty megahertz. So the frequency is fifty million divided by period.", FadeIn(eq))
        self.say("For an LED, one kilohertz is far too fast to see. The period is fifty thousand clocks, so you have fifty "
                 "thousand steps of brightness.", FadeIn(t.header), FadeIn(t.rule), FadeIn(t.body[0]))
        self.say("A hobby servo wants fifty hertz, and a pulse between one and two milliseconds. That pulse is not a power, it "
                 "is a message: the angle.", FadeIn(t.body[1]))
        self.say("A motor hums if you switch it at a frequency you can hear, so people use twenty kilohertz. Now there are only "
                 "twenty-five hundred steps. Speed and resolution pull against each other.", FadeIn(t.body[2]))
        self.think("A servo wants 1.5 ms for the middle position. Which DUTY is that?",
                   "Your turn. One point five milliseconds is the middle of the servo. Which duty is that, at fifty megahertz?")
        ans = M("1.5 ms x 50,000 clocks per ms = 75,000", size=24, color=GOOD).move_to([0, -1.75, 0])
        self.say("Seventy-five thousand. Halfway between fifty and one hundred thousand.", FadeIn(ans))
        self.clear_all()

        self.chapter("The glitch, and the shadow register")
        self.badge("THE IDEA")
        w = self.wave([("no shadow", "11000111100001111111110", BAD), ("with shadow", "11000000000001111111110", GOOD)],
                      labels=[(2, "200"), (5, "write 900"), (13, "next period")], row_h=1.2, amp=0.6)
        w.move_to([0, 1.1, 0])
        self.say("There is one trap in this design. What if the program changes duty in the middle of a period?")
        self.say("Say the counter is at five hundred, and duty was two hundred. The pin already went low. Now the program writes "
                 "nine hundred.", FadeIn(w.labels), FadeIn(w.rows[0][0]))
        self.say("Five hundred is below nine hundred, so the pin goes high again. This one period has two pulses. A servo "
                 "twitches, and a motor bridge may do worse.", Create(w.rows[0][1]), run_time=2)
        self.say("The cure is a shadow register. The program writes duty. The comparator uses a copy, and the copy is loaded only "
                 "when a period ends.", FadeIn(w.rows[1][0]), Create(w.rows[1][1]), run_time=2)
        b1 = box("duty\n(program writes)", 3.0, 1.0, kind="sw", color=SW, size=17).move_to([-4.4, -2.0, 0])
        b2 = box("duty_s\n(shadow)", 3.0, 1.0, color=NEW, size=17).move_to([0, -2.0, 0])
        b3 = box("cnt < duty_s", 3.0, 1.0, size=18).move_to([4.4, -2.0, 0])
        a1, a2 = arrow(b1.get_right(), b2.get_left()), arrow(b2.get_right(), b3.get_left())
        l1 = T("period\nends", size=15, color=ACCENT).next_to(a1, UP, buff=0.1)
        self.say("The same goes for period itself. If you make it smaller than the counter already is, the counter misses the end and runs "
                 "through all thirty-two bits. That takes eighty-six seconds.",
                 FadeIn(b1), GrowArrow(a1), FadeIn(l1), FadeIn(b2), GrowArrow(a2), FadeIn(b3))
        self.clear_all()

        self.chapter("The design")
        self.badge("YOU WRITE THIS")
        t = self.regs([["0x00", "PERIOD", "clocks in one period, shared by the four channels"],
                       ["0x04", "ENABLE", "bits 3:0, one per channel.  all 0 stops the counter"],
                       ["0x10 - 0x1C", "DUTY0 - DUTY3", "clocks with the pin at 1"]], w=(2.2, 2.6, 7.4), size=21, row_h=0.8)
        self.body(t, dy=0.6)
        self.say("The block sits at address one, zero zero zero, seven, zero zero zero. One period for all, one enable bit per "
                 "channel, and four duties. Four channels share one counter, and each has its own comparator.", FadeIn(t))
        self.clear_all(keep_title=True)
        src = SK["pwm"][0]
        s1 = "assign last = (cnt == ___A___);\n\n" + skel_part(src, "if (last | (en == 0))", "end else cnt") + "\n\n" + \
            skel_part(src, "for (g = 0;", "assign pwm_out") + "\nend"
        c = self.code(s1, lang="verilog", size=19, max_h=5.4)
        self.say("And here are the lines that matter, with their blanks.", FadeIn(c))
        m = self.mark(c, "assign last")
        self.say("Last is the final clock of a period. The counter starts at zero. So a period of ten clocks ends at which "
                 "number? And which period do you compare with, the written one or the shadow?", Create(m))
        self.pause(2)
        m2 = self.mark_range(c, "if (last", "duty_s[i]", color=GOOD)
        self.say("At the end of a period, or while everything is off, three things happen together: the counter restarts, and "
                 "both shadows take their new values.", ReplacementTransform(m, m2))
        m3 = self.mark(c, "assign pwm_out", color=NEW)
        self.say("And the output: enabled, and the counter below duty. Again, choose carefully which duty.", ReplacementTransform(m2, m3))
        self.say("Check the two ends yourself. Duty zero is never true, so the pin is always off. Duty equal to period is always "
                 "true, with no gap. That is why the compare is less than, and not less or equal.")
        self.clear_all()

        self.chapter("Getting it to a pin")
        self.badge("YOU WRITE THIS")
        g_ = box("gpio_led4", 2.4, 0.9, size=18).move_to([-4.6, 1.8, 0])
        p_ = box("pwm_out[2:0]", 2.4, 0.9, size=18, color=NEW).move_to([-4.6, 0.2, 0])
        mx = mux_shape(2.6, 0.7, color=ACCENT).move_to([-0.6, 1.0, 0])
        ld = box("LD4\nred green blue", 2.6, 1.1, size=17, color=ACCENT).move_to([3.8, 1.0, 0])
        en = M("pwm_en", size=17, color=NEW).move_to([-0.6, -0.9, 0])
        ws = VGroup(arrow(g_.get_right(), [-0.95, 1.8, 0]), arrow(p_.get_right(), [-0.95, 0.2, 0]), arrow([-0.25, 1.0, 0], ld.get_left()),
                    arrow(en.get_top(), [-0.6, -0.2, 0], color=NEW))
        self.say("The RGB LED already belongs to the GPIO. Two blocks cannot drive one pin. So a channel takes the pin only while "
                 "it is enabled, and gives it back afterwards.", FadeIn(g_), FadeIn(p_), FadeIn(mx), FadeIn(ld), FadeIn(ws), FadeIn(en))
        cc = M("assign led4 = (gpio_led4 & ~pwm_en[2:0]) | pwm_out[2:0];", size=21).move_to([0, -1.9, 0])
        self.say("Real chips call this the alternate function of a pin. Here, it is one line in the FPGA top.", FadeIn(cc))
        sv = T("Servo: its own 5 V supply and a common ground. Never power it from a Pmod pin.", size=22, color=BAD).move_to([0, -2.9, 0])
        self.say("If you connect a servo, give it its own five volt supply, and join the grounds. It draws far more current than a "
                 "board pin may give.", FadeIn(sv))
        self.clear_all()

        self.chapter("A fade that looks even")
        self.badge("C SIDE")
        c = self.code("""PWM_PERIOD = 50000;                 /* 1 kHz */
PWM_ENABLE = 1;                     /* channel 0: red */
for (int i = 0; i <= 223; i++) {    /* fade in */
  PWM_DUTY(0) = i * i;              /* 223 * 223 = 49729 */
  wait_ms(5);
}""", size=21, max_h=3.4)
        self.say("Now use it. This loop fades the red LED in, in about one second.", FadeIn(c))
        self.say("Why i times i, and not simply i? Your eye does not see light in proportion. In the dark it notices tiny steps. "
                 "In bright light it hardly notices big ones.", Create(self.mark(c, "i * i")))
        ax = Axes(x_range=[0, 1, 1], y_range=[0, 1, 1], x_length=4.2, y_length=2.1, axis_config={"color": DIM, "include_ticks": False}).move_to([0, -2.2, 0])
        l1 = ax.plot(lambda x: x, color=BAD, stroke_width=3)
        l2 = ax.plot(lambda x: x * x, color=GOOD, stroke_width=4)
        a_ = T("straight: jumps up, then seems to stop", size=17, color=BAD).next_to(ax, LEFT, buff=0.3)
        b_ = T("square: looks even", size=17, color=GOOD).next_to(ax, RIGHT, buff=0.3)
        self.say("A straight ramp seems to jump up and then stop. Squaring the number is a cheap correction, and you have a hardware "
                 "multiplier for it.", Create(ax), Create(l1), Create(l2), FadeIn(a_), FadeIn(b_), run_time=2)
        self.clear_all()

        self.tests([("PERIOD 1000, DUTY 250: exactly 250 clocks high of every 1000", "Period one thousand, duty two hundred and fifty: the pin is high for exactly two hundred and fifty clocks. In the reference that is five microseconds out of twenty."),
                    ("DUTY 0 and DUTY = PERIOD: no pulse, and no gap", "Both ends: no pulse at duty zero, and no gap at full duty."),
                    ("a change in the middle shows only in the next period", "A change in the middle of a period shows only in the next one."),
                    ("ENABLE bit 0 off: the GPIO drives the LED as before", "And with the enable off, the GPIO drives the LED as before. Your RGB program must not notice anything.")],
                   "What must the test show?")
        self.outro(["PWM is a counter, and one comparator per channel.",
                    "Frequency is 50,000,000 / PERIOD, and a longer period gives finer steps.",
                    "A shadow register makes a change wait for the end of the period.",
                    "With a less-than compare, duty 0 is always off, and duty PERIOD always on.",
                    "A pin has one driver: the enable bit chooses between GPIO and PWM."],
                   next_title="block RAM, 64 kilobytes and no extra stall")
