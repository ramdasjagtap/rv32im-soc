"""Course 7, lesson 5 - The ADC."""
from u_common import *
from skel import SK

V = 1.7
CODE = int(V / 3.3 * 4096)


class U5_Adc(ULesson):
    lesson_id = "05"
    lesson_title = "ADC: read a voltage"
    video_name = "u5_adc"

    def construct(self):
        self.intro()

        self.chapter("From a voltage to a number")
        self.badge("THE IDEA")
        ax = Axes(x_range=[0, 10, 1], y_range=[0, 1.05, 1], x_length=10.5, y_length=3.6, axis_config={"color": DIM, "include_ticks": False}).move_to([0, 0.5, 0])
        f = lambda x: 0.5 + 0.38 * np.sin(x * 0.75) * np.cos(x * 0.21)
        cur = ax.plot(f, x_range=[0, 10], color=HW, stroke_width=4)
        self.say("Everything so far was digital: one or zero. The world is not. A knob, a battery, a light sensor give a voltage that can be "
                 "anything in between.", Create(ax), Create(cur), run_time=2.5)
        dots = VGroup(*[Dot(ax.c2p(x, f(x)), color=ACCENT, radius=0.08) for x in np.arange(0.5, 10, 1)])
        sticks = VGroup(*[Line(ax.c2p(x, 0), ax.c2p(x, f(x)), color=ACCENT, stroke_width=2) for x in np.arange(0.5, 10, 1)])
        self.say("An analog to digital converter does two things. It samples: it looks at the voltage at one moment.", FadeIn(sticks), FadeIn(dots))
        lv = VGroup(*[Line(ax.c2p(0, k / 8), ax.c2p(10, k / 8), color=NEW, stroke_width=1, stroke_opacity=0.6) for k in range(1, 9)])
        self.say("And it quantises: it picks the nearest of a fixed number of levels. Eight are drawn here. Twelve bits give four "
                 "thousand and ninety-six.", FadeIn(lv))
        self.clear_all(keep_title=True)
        fl = VGroup(box("pin A0\n0 to 3.3 V", 2.6, 1.1, size=18, color=ACCENT), box("two resistors\non the board", 2.6, 1.1, size=18, color=TOOL),
                    box("XADC\n0 to 1 V", 2.6, 1.1, size=18, color=NEW), box("code\n0 to 4095", 2.6, 1.1, size=18)).arrange(RIGHT, buff=0.55).move_to([0, 1.5, 0])
        fa = VGroup(*[arrow(fl[i].get_right(), fl[i + 1].get_left(), tip=0.4) for i in range(3)])
        self.say("Good news: your FPGA has such a converter inside, called the XADC. You do not build the converter. You build the block that "
                 "reads it.", FadeIn(fl[2]), FadeIn(fl[3]), FadeIn(fa[2]))
        self.say("It measures zero to one volt. The board has a resistor divider on the pins A zero to A five that turns three point three volts "
                 "into one.", FadeIn(fl[0]), FadeIn(fl[1]), FadeIn(fa[0]), FadeIn(fa[1]))
        eq = M("code = V / 3.3 x 4096        one step is about 0.8 mV", size=24, color=ACCENT).move_to([0, -0.5, 0])
        self.say("So, seen from the pin, the code is the voltage divided by three point three, times four thousand and ninety-six. One step is "
                 "less than a millivolt.", FadeIn(eq))
        wn = T("Never put more than 3.3 V on A0 to A5.", size=24, color=BAD, weight=BOLD).move_to([0, -2.0, 0])
        self.say("And a rule for your hardware: never put more than three point three volts on these pins.", FadeIn(wn))
        self.clear_all()

        self.chapter("Twelve yes-or-no questions")
        self.badge("THE IDEA")
        self.say(f"How does it find the number? It plays a guessing game. Let us put {V} volts on the pin, and watch.")
        x0, w, y0, h = -5.4, 10.8, -1.7, 4.0
        cw = w / 12
        yy = lambda v: y0 + h * v / 3.3
        frame = VGroup(Line([x0, y0, 0], [x0 + w, y0, 0], color=DIM), Line([x0, y0, 0], [x0, y0 + h, 0], color=DIM),
                       M("0 V", size=15, color=DIM).move_to([x0 - 0.45, y0, 0]), M("3.3 V", size=15, color=DIM).move_to([x0 - 0.55, y0 + h, 0]))
        vin = DashedLine([x0, yy(V), 0], [x0 + w, yy(V), 0], color=HW, stroke_width=3)
        vl = M("1.700 V", size=17, color=HW).move_to([x0 + w + 0.65, yy(V), 0])
        lo, step, bars_, bits = 0, 2048, VGroup(), VGroup()
        for k in range(12):
            t_ = lo + step
            yes = CODE >= t_
            x = x0 + k * cw
            tv = t_ / 4096 * 3.3
            r = Rectangle(width=cw - 0.08, height=max(2 * step / 4096 * h, 0.02), stroke_width=0, fill_color=ACCENT, fill_opacity=0.16)
            r.move_to([x + cw / 2, yy(tv), 0])
            ln = Line([x + 0.04, yy(tv), 0], [x + cw - 0.04, yy(tv), 0], color=ACCENT, stroke_width=4)
            bars_.add(VGroup(r, ln))
            bits.add(M("1" if yes else "0", size=26, color=GOOD if yes else DIM).move_to([x + cw / 2, y0 - 0.4, 0]))
            lo = t_ if yes else lo
            step //= 2
        assert lo == CODE
        self.say("The first question: is it more than half? Half is one point six five volts. Yes. So the largest bit is one.",
                 FadeIn(frame), FadeIn(vin), FadeIn(vl), FadeIn(bars_[0]), FadeIn(bits[0]))
        self.say("Now only the upper half is left. Is it more than the middle of that? No. The next bit is zero.", FadeIn(bars_[1]), FadeIn(bits[1]))
        self.say("Each question cuts what is left in half. After twelve questions, all twelve bits are known.",
                 LaggedStart(*[FadeIn(VGroup(a, b_)) for a, b_ in zip(bars_[2:], bits[2:])], lag_ratio=0.6), run_time=5)
        rs = M(f"{CODE:012b} = {CODE}     {CODE} x 3300 / 4096 = {CODE * 3300 // 4096} mV", size=22, color=GOOD).move_to([0, -3.0, 0])
        self.say("The code is two thousand one hundred and ten. Turn it back into millivolts, and you are within one step of the truth. The method "
                 "is called successive approximation.", FadeIn(rs))
        self.clear_all()

        self.chapter("How fast must you sample?")
        self.badge("THE IDEA")
        ax = Axes(x_range=[0, 10, 1], y_range=[-1.2, 1.2, 1], x_length=11.5, y_length=3.0, axis_config={"color": DIM, "include_ticks": False}).move_to([0, 0.7, 0])
        fast = ax.plot(lambda x: np.sin(2 * np.pi * x), x_range=[0, 10, 0.02], color=HW, stroke_width=2.5)
        ts = np.arange(0, 10.01, 10 / 12 * 1.0)
        d_ = VGroup(*[Dot(ax.c2p(x, np.sin(2 * np.pi * x)), color=ACCENT, radius=0.09) for x in ts])
        slow = ax.plot(lambda x: np.sin(2 * np.pi * (1 - 1.2) * x), x_range=[0, 10], color=BAD, stroke_width=4)
        self.say("One more idea before we build. Here is a fast signal, fifty hertz from the mains.", Create(ax), Create(fast), run_time=2)
        self.say("Now sample it sixty times a second, a little faster than the signal itself. Look only at the yellow points.", FadeIn(d_))
        self.say("They describe a slow wave of ten hertz, that does not exist. This is aliasing. No software can repair it afterwards, because the "
                 "false signal and a real one look the same.", Create(slow), run_time=3)
        ru = T("sample faster than 2 x the highest frequency in the signal", size=26, color=ACCENT, weight=BOLD).move_to([0, -2.1, 0])
        self.say("The rule: sample at more than twice the highest frequency in your signal. A knob is happy with a hundred samples a second. Sound needs "
                 "forty thousand.", FadeIn(ru))
        self.clear_all()

        self.chapter("How your logic talks to the XADC")
        self.badge("YOU WRITE THIS")
        w = self.wave([("eoc", "0010000000000100", FG), ("den", "0001000000000010", NEW), ("drdy", "0000000010000000", FG), ("result", "0000000001000000", ACCENT)],
                      labels=[(2, "conversion ends"), (8, "data valid")], row_h=0.85, amp=0.45)
        w.move_to([0, 0.9, 0])
        self.say("The XADC goes round its channels by itself. When one conversion ends, it pulses a wire called eoc, end of conversion, and tells "
                 "you the channel number.", FadeIn(w.labels[0]), Create(w.rows[0]))
        self.say("The result now sits in a register inside the XADC. To read it, you give an address and pulse den, for one clock.", Create(w.rows[1]))
        self.say("A few clocks later, data ready is one. Only then is the value on the wires, and you store it.", FadeIn(w.labels[1]), Create(w.rows[2]), Create(w.rows[3]))
        self.think("When drdy comes, can you use the channel wires to know which input it was?",
                   "When data ready comes, a few clocks have passed. Can you still trust the channel number on the wires?")
        self.say("No. The converter may have moved on to the next channel. So you remember which one you asked for, in a small register. It is the "
                 "same lesson as the load in block RAM: a question and its answer must travel together.")
        self.clear_all(keep_title=True)
        src = SK["adc"][0]
        s1 = skel_part(src, "den <= ___A___", "if (cur == 0)") + "\nend"
        s1 = "\n".join(l for l in s1.split("\n") if "sel & we" not in l)
        s1 = s1.replace("               // ask", "   // ask").replace("                      // remember", "   // remember").replace("      // 12 bits", "   // 12 bits").replace("          // a new", "   // a new")
        c = self.code(s1, lang="verilog", size=19, max_h=4.4)
        self.say("Here are the lines that do it, with four blanks.", FadeIn(c))
        self.say("Ask when a conversion ends. The address is simple, because the result registers have the same numbers as the channels.",
                 Create(self.mark_range(c, "den <=", "cur   <= idx")))
        m = self.mark_range(c, "___C___", "cur == 0", color=GOOD)
        self.say("Then wait for the answer. The converter gives twelve bits, pushed to the left side of a sixteen bit word. Which bits do you keep?", Create(m))
        self.pause(1.5)
        self.clear_all()

        self.chapter("Registers, at 0x1000_8000")
        self.badge("YOU WRITE THIS")
        t = self.regs([["0x00", "STATUS", "bit 0 NEW: a fresh A0 sample.  write 1 to clear"],
                       ["0x04", "IRQ_EN", "bit 0: NEW raises interrupt number 6"],
                       ["0x10 - 0x24", "A0 - A5", "the newest 12-bit value of each pin"],
                       ["0x28", "TEMP", "the temperature of the chip itself"]], w=(2.3, 2.0, 7.6), size=21, row_h=0.75)
        self.body(t, dy=0.9)
        self.say("To the program, all this is hidden. The block always keeps the newest value of every input, and a load returns it at once. Our third "
                 "rule again: an answer never waits.", FadeIn(t))
        rate = M("one conversion: 26 ADC clocks at 12.5 MHz -> about 480,000 a second in total", size=20, color=DIM).move_to([0, -1.6, 0])
        r2 = M("shared by 7 inputs and the calibration -> about 60,000 for each", size=20, color=DIM).next_to(rate, DOWN, buff=0.2)
        self.say("The converter makes about four hundred and eighty thousand conversions a second. Shared by seven inputs and the calibration, each gets a new "
                 "value about sixty thousand times a second.", FadeIn(rate), FadeIn(r2))
        self.clear_all(keep_title=True)
        top = VGroup(Rectangle(width=11.6, height=4.2, stroke_color=TOOL, stroke_width=2), M("fpga_top.v", size=17, color=TOOL))
        top[1].next_to(top[0], UP, buff=0.08).align_to(top[0], LEFT)
        so = VGroup(Rectangle(width=5.2, height=3.0, stroke_color=HW, stroke_width=2.5), M("soc.v", size=17, color=HW))
        so[0].move_to(top[0]).align_to(top[0], LEFT).shift(RIGHT * 0.4)
        so[1].next_to(so[0].get_corner(UL), DR, buff=0.12)
        ad = box("adc.v", 2.2, 1.2, size=20, color=NEW).move_to(so[0]).shift(RIGHT * 1.0)
        xa = box("XADC\n(part of the FPGA)", 3.0, 1.2, size=18, color=ACCENT).move_to(top[0]).align_to(top[0], RIGHT).shift(LEFT * 0.5).match_y(ad)
        a1 = arrow(xa.get_left() + UP * 0.3, ad.get_right() + UP * 0.3)
        a2 = arrow(ad.get_right() + DOWN * 0.3, xa.get_left() + DOWN * 0.3, color=NEW)
        VGroup(top, so, ad, xa, a1, a2).move_to([0, 0.1, 0])
        self.say("Where does the XADC itself go? It is a part of the chip, like your clock generator. So it belongs in the FPGA top, and only its wires "
                 "enter the SoC.", FadeIn(top), FadeIn(so), FadeIn(ad), FadeIn(xa), GrowArrow(a1), GrowArrow(a2))
        self.say("That keeps your own code free of vendor parts, and in simulation a small stand-in takes its place. The real XADC has not been tried in "
                 "Vivado yet, so read its messages carefully the first time.", Indicate(xa, color=ACCENT, scale_factor=1.05))
        self.clear_all()

        self.chapter("From raw numbers to units")
        self.badge("C SIDE")
        c = self.code("""unsigned int mv = ADC_A(0) * 3300 / 4096;       /* millivolts at the pin */

int t = (int)(ADC_TEMP * 50398 / 4096) - 27315; /* 0.01 degrees C */

PWM_DUTY(0) = ADC_A(0) * PWM_PERIOD / 4096;     /* knob -> brightness */""", size=20, max_h=3.0)
        self.say("In C it is as in your sensor program. Multiply first, divide last, and check that the product fits into thirty-two bits.", FadeIn(c),
                 Create(self.mark(c, "mv =")))
        self.say("Start with the temperature. It needs no wiring at all, and a running chip should read somewhat above room temperature. If it does, your whole "
                 "path works.", Create(self.mark(c, "ADC_TEMP", color=GOOD)))
        self.say("And then the nicest line of this lesson. A knob on A zero, and the brightness of the LED follows it. The ADC feeds the PWM.",
                 Create(self.mark(c, "PWM_DUTY", color=SW)))
        n = T("the last bit or two always jump: average 16 samples, or let the XADC do it", size=21, color=DIM).move_to([0, -1.6, 0])
        self.say("Do not trust the last bit or two. Noise makes them jump. The average of sixteen samples is a simple cure.", FadeIn(n))
        self.clear_all()

        self.tests([("each channel shows its own number, not its neighbour's", "In simulation, the stand-in gives each channel its own number. Every register must show its own, and not its neighbour's."),
                    ("NEW sets after each A0 sample, and clears on a write", "New is set after each sample of A zero, and cleared by a write."),
                    ("board: the temperature is believable", "On the board, the temperature is believable."),
                    ("board: A0 to GND reads about 0, to 3.3 V about 4095", "And A zero connected to ground reads about zero, and connected to three point three volts, about four thousand and ninety-five.")],
                   "Two tests in simulation, and two on the board.")
        self.outro(["An ADC samples at one moment and picks one of 4096 levels.",
                    "Successive approximation: twelve questions, each halves what is left.",
                    "Sample at more than twice the highest frequency, or you see false signals.",
                    "Remember which channel you asked for: the answer comes later.",
                    "The program never waits: a load returns the newest value."],
                   next_title="DMA, copying without the CPU")
