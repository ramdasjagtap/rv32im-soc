"""Course 7, the whole story - your microcontroller, from step 0 to the finished chip.

A map of the chip stays on the left and fills up, step by step. The numbers come from
CHANGELOG.md, docs/DATASHEET.md and the git tags (README.md, "Where the numbers come from").
"""
from u_common import *

RX = 2.45           # centre of the right-hand area
RW = 8.5            # its width


class StoryMap(VGroup):
    """The chip as a map: empty places that are filled as the story goes on."""
    CELLS = [("CPU", 0, 0, 2), ("mul / div", 0, 2, 1), ("traps", 0, 3, 1),
             ("program memory", 1, 0, 2), ("data memory", 1, 2, 2),
             ("bus + decoder", 2, 0, 3), ("INTC", 2, 3, 1),
             ("UART", 3, 0, 1), ("timer", 3, 1, 1), ("GPIO", 3, 2, 1), ("SPI", 3, 3, 1),
             ("I2C", 4, 0, 1), ("PWM", 4, 1, 1), ("ADC", 4, 2, 1), ("DMA", 4, 3, 1)]

    def __init__(self, cw=1.02, ch=0.74, gap=0.08):
        super().__init__()
        self.by = {}
        for name, r, c, span in self.CELLS:
            w = span * cw + (span - 1) * gap
            b_ = Rectangle(width=w, height=ch, stroke_color="#3a4353", stroke_width=1.5,
                           fill_color=BOX, fill_opacity=1)
            t = T(name, size=16, color=DIM, weight=BOLD)
            if t.width > w - 0.12:
                t.scale_to_fit_width(w - 0.12)
            cell = VGroup(b_, t.move_to(b_)).move_to([c * (cw + gap) + w / 2, -r * (ch + gap), 0])
            self.by[name] = cell
            self.add(cell)
        self.frame_ = SurroundingRectangle(self, color=DIM, buff=0.16, stroke_width=2, corner_radius=0.1)
        self.add(self.frame_)

    def light(self, *names):
        """Animations: these blocks are new now."""
        out = []
        for n in names:
            b_, t = self.by[n]
            out += [b_.animate.set_fill(NEW, 0.95).set_stroke(NEW, 2.5), t.animate.set_color(INK)]
        return out

    def settle(self, *names):
        """Animations: they are part of the chip from now on."""
        out = []
        for n in names:
            b_, t = self.by[n]
            out += [b_.animate.set_fill(HW, 0.85).set_stroke(HW, 2), t.animate.set_color(INK)]
        return out


class U8_TheWholeStory(ULesson):
    lesson_id = "08"
    lesson_title = "Your microcontroller, from step 0 to the finished chip"
    course_subtitle = "The whole story in one video"
    video_name = "u8_the_whole_story"

    def intro(self):
        ttl = VGroup(T("Your microcontroller", size=54, weight=BOLD), T("from step 0 to the finished chip", size=36, color=NEW)) \
            .arrange(DOWN, buff=0.3)
        bars = VGroup(*[Rectangle(width=0.62, height=0.12, fill_color=NEW if i else HW, fill_opacity=1, stroke_width=0)
                        for i in range(16)]).arrange(RIGHT, buff=0.08).next_to(ttl, DOWN, buff=0.7)
        self.play(FadeIn(ttl, shift=UP * 0.2), run_time=1.2)
        self.play(LaggedStart(*[GrowFromEdge(b_, LEFT) for b_ in bars], lag_ratio=0.1), run_time=1.5)
        self.wait(0.8)
        self.play(FadeOut(VGroup(ttl, bars)))

    # ---- one step of the story ----------------------------------------------
    def wipe(self):
        keep = set(map(id, self.map.get_family())) | set(map(id, self._title_mob.get_family()))
        gone = [m for m in self.mobjects if id(m) not in keep and not any(id(f) in keep for f in m.get_family())]
        if gone:
            self.play(*[FadeOut(m) for m in gone], run_time=0.5)

    def step(self, n, title, when, new):
        """Heading, date, and the map: the last step's blocks settle, the new ones light up."""
        self.chapter(f"Step {n}: {title}")
        d = T(when, size=17, color=DIM).move_to([-4.55, -3.05, 0])
        self.play(FadeIn(d), *self.map.settle(*self._new), *self.map.light(*new), run_time=0.8)
        self._new = new

    def facts(self, why, built, now):
        rows = VGroup()
        for k, txt, col in (("problem", why, BAD), ("you built", built, NEW), ("now", now, ACCENT)):
            a = T(k, size=19, color=col, weight=BOLD)
            b_ = T(txt, size=20)
            if b_.width > RW - 1.75:
                b_.scale_to_fit_width(RW - 1.75)
            rows.add(VGroup(a, b_))
        for i, r in enumerate(rows):
            y = -1.95 - i * 0.55
            r[0].move_to([RX - RW / 2, y, 0], aligned_edge=LEFT)
            r[1].move_to([RX - RW / 2 + 1.7, y, 0], aligned_edge=LEFT)
        return rows

    def pic(self, mob, w=RW - 0.2, h=3.7, y=0.85):
        s = min(1, w / mob.width, h / mob.height)
        return mob.scale(s).move_to([RX, y, 0])

    def end(self):
        self.wait(0.3)
        self.wipe()

    # -------------------------------------------------------------------------
    def construct(self):
        self.intro()
        self.part_start()
        self.part_cpu()
        self.part_computer()
        self.part_devices()
        self.part_micro()
        self.part_together()
        self.part_end()

    def part_start(self):
        self.chapter("What you are going to see")
        st = self.stats([("60 days", "28 October to 26 December 2026"), ("173", "commits"), ("16", "steps, 0 to 15"), ("~3,000", "lines of Verilog")],
                        size=46, buff=0.8)
        self.body(st, dy=1.0)
        self.say("This is the story of your microcontroller. It took sixty days, one hundred and seventy-three commits, and sixteen steps.",
                 LaggedStart(*[FadeIn(s, shift=UP * 0.2) for s in st], lag_ratio=0.3), run_time=2.5)
        q = VGroup(T("What was the problem?", size=28, color=BAD), T("What did you build?", size=28, color=NEW), T("What can the chip do now?", size=28, color=ACCENT)) \
            .arrange(DOWN, buff=0.3).move_to([0, -1.5, 0])
        self.say("For every step we ask three questions. What was the problem? What did you build? And what can the chip do now that it could not do before?",
                 LaggedStart(*[FadeIn(x, shift=RIGHT * 0.2) for x in q], lag_ratio=0.8), run_time=5)
        self.clear_all(keep_title=True)
        self.map, self._new = StoryMap(), []
        self.map.scale(1.35).move_to([0, -0.2, 0])
        self.say("And this map shows the chip. At the beginning it is empty. Watch how it fills up.", FadeIn(self.map))
        self.play(self.map.animate.scale(1 / 1.35).move_to([-4.55, -0.55, 0]), run_time=1)

    # ---- steps 0 to 3 ---------------------------------------------------------
    def part_cpu(self):
        self.step(0, "a single-cycle CPU", "28 October", ["CPU", "program memory", "data memory"])
        ch = VGroup(*[box(n, 1.45, 1.0, color=SC[s], size=17) for n, s in zip(["fetch", "decode", "execute", "memory", "write\nback"], STAGES)]) \
            .arrange(RIGHT, buff=0.22)
        br = Brace(ch, DOWN, color=BAD)
        bt = T("all of it in one long clock: 26.4 ns, 37.9 MHz", size=20, color=BAD).next_to(br, DOWN, buff=0.12)
        self.pic(VGroup(ch, br, bt))
        f = self.facts("nothing runs yet", "a CPU that finishes one instruction in every clock", "it runs small assembly programs in simulation")
        self.say("Step zero. A processor that does everything in one clock. It fetches an instruction, decodes it, calculates, uses the memory, and writes the result back.",
                 LaggedStart(*[FadeIn(x) for x in ch], lag_ratio=0.3), FadeIn(f[0]), FadeIn(f[1]), run_time=3)
        self.say("It is simple and correct, but slow. The clock must wait for the longest path. On a Cyclone four FPGA that was 37.9 megahertz.", GrowFromCenter(br), FadeIn(bt), FadeIn(f[2]))
        self.say("You never threw it away. Even today it is the reference. Your fast processor must give exactly the same results as this slow one.")
        self.end()

        self.step(1, "the pipeline", "1 November, tag v1-pipeline", ["CPU"])
        pc = PipeChart(["add x5, x1, x2", "sub x6, x5, x3", "lw  x7, 0(x6)"], 7, cell_w=0.85, cell_h=0.6, label_w=2.6, label_size=17)
        pc.place([RX, 1.35, 0])
        rows = VGroup(*[pc.stage_cells(i, i) for i in (1, 2, 3)])
        note = T("five instructions at the same time, each in another stage", size=20, color=DIM).next_to(pc, DOWN, buff=0.35)
        f = self.facts("the clock waits for the slowest instruction", "five stages, forwarding, stalls and flushes", "a short stage per clock: 1.53 clocks per instruction")
        self.say("Step one cuts this long path into five short stages. While one instruction calculates, the next is decoded, and another is fetched. Like cars on an assembly line.",
                 FadeIn(pc), LaggedStart(*[FadeIn(r) for r in rows], lag_ratio=0.5), FadeIn(f[0]), run_time=3)
        a = arrow(rows[0][2].get_bottom(), rows[1][2].get_top() + RIGHT * 0.05, color=ACCENT, width=5)
        self.say("But the second instruction needs the result of the first, which is not written back yet. So you built forwarding: the result takes a short cut to where it is needed.",
                 Create(a), FadeIn(f[1]), FadeIn(note))
        self.say("Some cases still cost time. A load can cost one clock, and a taken branch costs two. On your test programs, one instruction takes 1.53 clocks on average.", FadeIn(f[2]))
        self.end()

        self.step(2, "a system on a chip, and C", "2 November, tag v2-soc", ["bus + decoder"])
        cpu = box("CPU", 1.5, 1.1, size=20)
        dec = box("address\ndecoder", 1.7, 1.1, color=NEW, size=18)
        devs = VGroup(*[box(n, 2.7, 0.62, size=17) for n in ("0x0001_... data memory", "0x1000_0... board I/O", "0x1000_1... next device")]).arrange(DOWN, buff=0.22)
        g = VGroup(cpu, dec, devs).arrange(RIGHT, buff=0.75)
        ar = VGroup(arrow(cpu.get_right(), dec.get_left()), *[arrow(dec.get_right(), d.get_left(), tip=0.12) for d in devs])
        self.pic(VGroup(g, ar))
        f = self.facts("a CPU alone cannot talk to anything", "an address decoder and a bus; start-up code for C", "programs written in C, and a place for every device")
        self.say("A processor alone is not a computer. So in step two you built the system around it. The address of a load or store now decides who answers.",
                 FadeIn(cpu), FadeIn(dec), FadeIn(ar[0]), FadeIn(f[0]))
        self.say("One range is memory. Another range is for devices. Every device you built later got its own page in this map, and nothing else had to change.",
                 LaggedStart(*[AnimationGroup(FadeIn(d), FadeIn(x)) for d, x in zip(devs, ar[1:])], lag_ratio=0.5), FadeIn(f[1]), run_time=2.5)
        self.say("At the same time the chip learned C. A few lines of start-up code set the stack pointer, clear the variables, and call main.", FadeIn(f[2]))
        self.end()

        self.step(3, "multiply and divide", "4 November, tag v3-rv32im", ["mul / div"])
        t = self.table(["design", "clock"], [["without multiply and divide", "81.9 MHz"], ["divide in one clock", "10.5 MHz"], ["divide in 32 small steps", "fast again"]],
                       [4.6, 2.6], size=22, row_h=0.62, colors=[[None, None], [None, BAD], [None, GOOD]])
        self.pic(t)
        f = self.facts("C uses * and / , and the software versions are slow", "a multiplier, and a divider that makes one bit per clock", "RV32IM: a matrix multiply runs 3.4 times faster")
        self.say("C programs multiply and divide. Without hardware for it, the compiler calls slow functions. Step three added both to the processor.", FadeIn(t.header), FadeIn(t.rule), FadeIn(t.body[0]), FadeIn(f[0]))
        self.say("Multiplying fits into one clock, because the FPGA has multiplier blocks. Dividing does not. A divider that finishes in one clock would pull the whole chip down to ten megahertz.",
                 FadeIn(t.body[1]))
        self.say("Your divider makes one bit per clock instead, and the pipeline waits for it. One slow instruction, and a fast clock for all the others.", FadeIn(t.body[2]), FadeIn(f[1]), FadeIn(f[2]))
        self.end()

    # ---- steps 4 to 7 -----------------------------------------------------------
    def part_computer(self):
        self.step(4, "the UART", "5 November, tag v4-uart", ["UART"])
        w = self.wave([("tx", "11" + "0" + "10000010" + "111", ACCENT)], width=8.2, name_w=0.7, row_h=1.0, amp=0.9, size=20)
        u = (8.2 - 0.7) / 14
        lb = VGroup(*[T(s, size=17, color=DIM).move_to([-4.1 + 0.7 + (i + 0.5) * u, 0.75, 0]) for i, s in
                      enumerate(["", "", "start", "1", "0", "0", "0", "0", "0", "1", "0", "stop", "", ""]) if s])
        cap = T("the letter A on one wire, lowest bit first, 434 clocks per bit", size=20, color=DIM).move_to([0, -1.0, 0])
        self.pic(VGroup(w, lb, cap))
        f = self.facts("the chip can calculate, but it cannot speak", "a transmitter, a receiver, and three registers", "text in both directions at 115200 baud")
        self.say("Step four gave the chip a voice. A UART sends a letter over a single wire, one bit after the other. First a start bit, then eight data bits, then a stop bit.",
                 Create(w.rows[0]), FadeIn(lb), FadeIn(f[0]), run_time=2.5)
        self.say("Each bit lasts four hundred and thirty-four clocks. The receiver looks at the middle of each bit, where the level is safe.", FadeIn(cap), FadeIn(f[1]))
        self.say("From now on, print in a C program means real signals on a real wire.", FadeIn(f[2]))
        self.end()

        self.step(5, "on the real board", "6 November, tag v5-fpga", [])
        fl = VGroup(box("125 MHz\nclock", 1.5, 1.0, size=17), box("clock\nmanager", 1.5, 1.0, size=17), box("your chip\n50 MHz", 1.7, 1.0, size=18, color=NEW),
                    box("USB serial\nadapter", 1.6, 1.0, size=17), box("PC", 0.9, 1.0, size=18, kind="tool", color=TOOL)).arrange(RIGHT, buff=0.3)
        fa = VGroup(*[arrow(fl[i].get_right(), fl[i + 1].get_left(), tip=0.5, buff=0.02) for i in range(4)])
        term = self.terminal(["$ make fpga-program PROG=fib", "... 89 144 233 377"], size=18, width=6.2).next_to(fl, DOWN, buff=0.4)
        self.pic(VGroup(fl, fa, term))
        lab = T("PYNQ-Z2", size=20, color=ACCENT, weight=BOLD).next_to(self.map.frame_, UP, buff=0.12)
        f = self.facts("everything so far was only simulated", "a top level with clock, reset and pins", "your chip exists: Fibonacci numbers on a real wire")
        self.say("Until now all of this lived in a simulator. In step five it became real, on a PYNQ-Z2 board.", FadeIn(fl), FadeIn(fa), FadeIn(f[0]),
                 self.map.frame_.animate.set_stroke(ACCENT, 4))
        self.say("The board gives a clock of 125 megahertz. A clock manager in the FPGA makes fifty from it. The UART pins go to a small USB adapter, and from there to your PC.", FadeIn(f[1]))
        self.say("On the sixth of November the Fibonacci numbers came out of real hardware. Your own processor ran a C program.", FadeIn(term), FadeIn(f[2]))
        self.end()

        self.step(6, "the bootloader", "6 November, tag v6-bootloader", ["program memory"])
        mem = VGroup(Rectangle(width=2.6, height=0.7, stroke_color=NEW, fill_color=NEW, fill_opacity=0.9), Rectangle(width=2.6, height=2.3, stroke_color=HW, fill_color=BOX, fill_opacity=1)).arrange(DOWN, buff=0.05)
        m1 = T("bootloader", size=18, color=INK, weight=BOLD).move_to(mem[0]); m2 = T("your program", size=18).move_to(mem[1])
        a0, a2 = M("0x000", size=16, color=DIM).next_to(mem[0], RIGHT, buff=0.15), M("0x200", size=16, color=DIM).next_to(mem[1].get_corner(UR), DR, buff=0.12)
        pcx = box("PC\nmake load", 1.9, 1.1, kind="tool", color=TOOL, size=18).move_to(mem.get_left() + LEFT * 3.2)
        wr = arrow(pcx.get_right(), mem[1].get_left(), color=SW, width=5, tip=0.12)
        wl = T("over the UART", size=17, color=SW).next_to(wr, UP, buff=0.12)
        self.pic(VGroup(mem, m1, m2, a0, a2, pcx, wr, wl))
        f = self.facts("a new program needs a new bitstream: minutes", "a small loader in C, and stores into program memory", "a new program in seconds, with make load")
        self.say("There was one annoying thing. Every change in a C program needed a new bitstream, and that takes minutes.", FadeIn(mem), FadeIn(m2), FadeIn(a0), FadeIn(a2), FadeIn(f[0]))
        self.say("So you wrote a bootloader. It is a very small program that always starts first. It receives your program over the UART, writes it into the program memory, checks it, and jumps to it.",
                 FadeIn(m1), FadeIn(pcx), GrowArrow(wr), FadeIn(wl), FadeIn(f[1]))
        self.say("For this, the processor had to learn to write its own program memory. Since then, a new program takes seconds.", FadeIn(f[2]))
        self.end()

        self.step(7, "traps and interrupts", "14 December, tag v7-interrupts", ["traps", "timer"])
        y1, y2 = 0.9, -0.9
        ml = VGroup(Line([-4, y1, 0], [-1.2, y1, 0], color=HW, stroke_width=7), Line([1.2, y1, 0], [4, y1, 0], color=HW, stroke_width=7))
        hd = Line([-0.9, y2, 0], [0.9, y2, 0], color=IRQ, stroke_width=7)
        go = arrow([-1.2, y1, 0], [-0.9, y2, 0], color=IRQ, width=4); bk = arrow([0.9, y2, 0], [1.2, y1, 0], color=IRQ, width=4)
        lm = T("main counts prime numbers", size=19, color=HW).move_to([-2.6, y1 + 0.35, 0]); lc = T("main goes on", size=19, color=HW).move_to([2.6, y1 + 0.35, 0])
        lh = T("handler", size=19, color=IRQ).move_to([0, y2 - 0.35, 0])
        ev = T("the timer calls", size=19, color=ACCENT).move_to([-2.4, -0.1, 0]); rt = M("mret", size=18, color=IRQ).move_to([1.8, -0.1, 0])
        self.pic(VGroup(ml, hd, go, bk, lm, lc, lh, ev, rt))
        f = self.facts("the CPU has to ask every device: anything new?", "control registers, precise traps, a 64-bit timer", "echo, blink and prime numbers at the same time")
        self.say("Step seven was the hardest one in the processor. Until now it had to ask every device again and again: is there anything new? With interrupts, the device calls.",
                 FadeIn(ml[0]), FadeIn(lm), FadeIn(f[0]))
        self.say("The timer calls. The processor remembers where it was, jumps to a handler, does a little work, and returns. Main never notices.",
                 LaggedStart(FadeIn(ev), GrowArrow(go), Create(hd), FadeIn(lh), GrowArrow(bk), FadeIn(rt), Create(ml[1]), FadeIn(lc), lag_ratio=0.6), FadeIn(f[1]), run_time=5)
        self.say("In a pipeline this is difficult, because five instructions are half finished at that moment. Yours are precise: everything before that point is done, and nothing after it has happened.")
        self.say("The proof was one program that echoed your keys, blinked an LED, and searched for primes, all at once.", FadeIn(f[2]))
        self.end()

    # ---- steps 8 to 12 ------------------------------------------------------------
    def part_devices(self):
        self.step(8, "GPIO: pins, buttons, lights", "16 December, tag v8-gpio", ["GPIO"])
        w = self.wave([("button", "0000" + "1010110" + "1" * 13 + "0" * 4, HW), ("debounced", "0" * 17 + "1" * 11, NEW)], width=8.2, name_w=1.7, row_h=1.15, amp=0.7, size=19)
        cap = T("three equal samples, 1 ms apart, then it counts", size=20, color=DIM).next_to(w, DOWN, buff=0.35)
        self.pic(VGroup(w, cap))
        f = self.facts("the chip has no hands: no buttons, no lights", "32 pins, edge interrupts, and a debouncer", "one press counts exactly once, on the board")
        self.say("Now the chip got its hands. GPIO means pins that a program can read and write. Thirty-two of them, and thirteen are connected to buttons, switches and coloured LEDs.",
                 Create(w.rows[0]), FadeIn(f[0]), run_time=2.5)
        self.say("A real button is not clean. It bounces, and one press looks like four. So you built a debouncer in hardware. It waits until three samples agree.",
                 Create(w.rows[1]), FadeIn(cap), FadeIn(f[1]), run_time=2.5)
        self.say("On the board, one press now counts exactly once.", FadeIn(f[2]))
        self.end()

        self.step(9, "SPI: the fast bus", "16 December, tag v9-spi", ["SPI"])
        sd = "10011111"
        w = self.wave([("cs", "1" + "0" * 18 + "1", DIM), ("sclk", "00" + "01" * 8 + "00", HW), ("mosi", "0" + "".join(b_ * 2 for b_ in sd) + "000", NEW)],
                      width=8.2, name_w=1.0, row_h=0.95, amp=0.6, size=19)
        cap = T("the byte 0x9F: \"flash chip, who are you?\"", size=20, color=DIM).next_to(w, DOWN, buff=0.35)
        self.pic(VGroup(w, cap))
        f = self.facts("no way to connect other chips", "a master with four modes, up to 25 MHz", "in simulation it reads and writes a flash memory")
        self.say("The next steps connect your chip to other chips. First SPI. Four wires, and fast. One wire selects the partner, one is the clock, and two carry data, one in each direction.",
                 LaggedStart(*[Create(r) for r in w.rows], lag_ratio=0.5), FadeIn(f[0]), run_time=3)
        self.say("Here your chip sends hex 9F. For a flash memory this is the question: who are you?", FadeIn(cap), FadeIn(f[1]))
        self.say("In simulation, your programs identify the flash, erase it, write it, and read it back. The test with a real flash chip is still open.", FadeIn(f[2]))
        self.end()

        self.step(10, "I2C: two wires, many chips", "23 December, tag v10-i2c", ["I2C"])
        l1 = Line([-3.9, 0.9, 0], [3.9, 0.9, 0], color=HW, stroke_width=4); l2 = Line([-3.9, 0.45, 0], [3.9, 0.45, 0], color=NEW, stroke_width=4)
        n1, n2 = M("SCL", size=17, color=HW).next_to(l1, LEFT, buff=0.12), M("SDA", size=17, color=NEW).next_to(l2, LEFT, buff=0.12)
        bx = VGroup(box("your chip", 1.9, 0.8, size=18, color=NEW).move_to([-2.4, -0.7, 0]), box("MPU6050\nmotion sensor", 2.1, 0.8, size=16).move_to([0.4, -0.7, 0]), box("the next\nchip", 1.6, 0.8, size=16, color=DIM).move_to([3.0, -0.7, 0]))
        dr = VGroup(*[VGroup(Line([b_.get_x() - 0.3, -0.3, 0], [b_.get_x() - 0.3, 0.9, 0], color=HW, stroke_width=3), Line([b_.get_x() + 0.3, -0.3, 0], [b_.get_x() + 0.3, 0.45, 0], color=NEW, stroke_width=3),
                             Dot([b_.get_x() - 0.3, 0.9, 0], radius=0.06, color=HW), Dot([b_.get_x() + 0.3, 0.45, 0], radius=0.06, color=NEW)) for b_ in bx])
        ru = VGroup(*[VGroup(Rectangle(width=0.22, height=0.55, stroke_color=ACCENT, stroke_width=2.5), T("3.3 V", size=14, color=ACCENT)) for _ in range(2)])
        for k, (x, y) in enumerate(((2.0, 0.9), (3.5, 0.45))):
            ru[k][0].move_to([x, 1.62, 0]); ru[k][1].move_to([x, 2.08, 0])
            ru[k].add(Line([x, 1.345, 0], [x, y, 0], color=ACCENT, stroke_width=2.5))
        self.pic(VGroup(l1, l2, n1, n2, bx, dr, ru))
        f = self.facts("SPI needs one more wire for every chip", "a master: start, stop, write a byte, read a byte", "it reads acceleration and rotation, on the board")
        self.say("I2C does the same with only two wires, for many chips. Each chip has an address. It is slower, but sensors love it.",
                 FadeIn(l1), FadeIn(l2), FadeIn(n1), FadeIn(n2), FadeIn(bx), FadeIn(dr), FadeIn(f[0]))
        self.say("The trick is called open drain. Nobody ever drives a wire high. A chip can only pull it low, and a resistor pulls it up again. So two chips can never fight.",
                 LaggedStart(*[FadeIn(r) for r in ru], lag_ratio=0.4), FadeIn(f[1]))
        self.say("On your board it reads a real motion sensor: acceleration, rotation and temperature.", FadeIn(f[2]))
        self.end()

        self.step(11, "the interrupt controller", "23 December, tag v11-intc", ["INTC"])
        src = VGroup(*[box(f"{i}  {n}", 1.7, 0.5, size=17, color=HW) for i, n in enumerate(("UART", "GPIO", "SPI", "I2C", "DMA", "ADC"), start=1)]).arrange(DOWN, buff=0.12).move_to([-3, 0, 0])
        ic = box("INTC\nlowest\nnumber\nfirst", 1.7, 2.4, size=18, color=NEW).move_to([0.1, 0, 0])
        cp = box("CPU", 1.4, 1.1, size=20).move_to([3.3, 0, 0])
        sa = VGroup(*[wire((s.get_right()[0], s.get_y()), (ic.get_left()[0], s.get_y() * 0.72)) for s in src])
        ca = arrow(ic.get_right(), cp.get_left(), color=IRQ, width=5, tip=0.25); cl = M("CLAIM = 2", size=17, color=ACCENT).next_to(ca, UP, buff=0.15)
        self.pic(VGroup(src, ic, cp, sa, ca, cl))
        f = self.facts("many devices, but only one wire into the CPU", "a controller with 6 sources: enable, and claim", "the handler asks once and gets a number")
        self.say("Now several devices want to call, but the processor has only one input for them. So who was it?", FadeIn(src), FadeIn(cp), FadeIn(f[0]))
        self.say("The interrupt controller sits in between. Every device has a number. The handler reads one register, and gets the most urgent one.",
                 FadeIn(ic), FadeIn(sa), GrowArrow(ca), FadeIn(f[1]))
        self.say("Here a button and the I2C call at the same time. The lowest number wins, so the answer is two: the button. After that, it will be four.",
                 src[1][0].animate.set_fill(ACCENT, 0.45), src[3][0].animate.set_fill(ACCENT, 0.45), FadeIn(cl), FadeIn(f[2]))
        self.end()

        self.step(12, "PWM: more than on and off", "24 December, tag v12-pwm", ["PWM"])
        def pw(d): return ("1" * d + "0" * (8 - d)) * 3
        w = self.wave([("25 %", pw(2), ACCENT), ("50 %", pw(4), ACCENT), ("75 %", pw(6), ACCENT)], width=7.0, name_w=1.1, row_h=0.95, amp=0.55, size=19)
        gl = VGroup(*[Circle(radius=0.28, stroke_color=BAD, stroke_width=2, fill_color=BAD, fill_opacity=o).move_to([4.1, -i * 0.95, 0]) for i, o in enumerate((0.25, 0.5, 0.95))])
        self.pic(VGroup(w, gl))
        f = self.facts("a pin is only on or off", "4 channels: one counter, four comparators", "tilt the sensor, and the LED gets brighter")
        self.say("How do you dim a light, when a pin is only on or off? You switch it very fast. If it is on for a quarter of the time, it looks dark. On for three quarters, it looks bright.",
                 LaggedStart(*[AnimationGroup(Create(r), FadeIn(c)) for r, c in zip(w.rows, gl)], lag_ratio=0.6), FadeIn(f[0]), run_time=5)
        self.say("Inside there is one counter and a comparator for each channel. The same signal also moves a servo motor.", FadeIn(f[1]))
        self.say("Your program tilt joins three steps. The motion sensor is read with interrupts, the processor calculates the brightness, and the light follows your hand.", FadeIn(f[2]))
        self.end()

    # ---- steps 13 to 15 ------------------------------------------------------------
    def part_micro(self):
        self.step(13, "real memory", "24 December, tag v13-bram", ["program memory", "data memory"])
        def bars(vals, unit, title, mx, cols):
            g = VGroup(T(title, size=19, color=DIM).move_to([0, 1.45, 0]))
            for i, (v, l) in enumerate(vals):
                h = max(2.2 * v / mx, 0.05)
                r = Rectangle(width=1.0, height=h, stroke_width=0, fill_color=cols[i], fill_opacity=0.9).move_to([(-0.75, 0.75)[i], -1.35 + h / 2, 0])
                g.add(VGroup(r, T(l, size=18, weight=BOLD).next_to(r, UP, buff=0.08), T(("before", "after")[i], size=16, color=DIM).move_to([(-0.75, 0.75)[i], -1.6, 0])))
            return g
        b1 = bars([(18, "18 KB"), (128, "128 KB")], "KB", "memory on the chip", 128, [DIM, NEW]); b2 = bars([(5037, "5,037"), (2691, "2,691")], "", "lookup tables used", 5037, [DIM, NEW])
        self.pic(VGroup(b1, b2).arrange(RIGHT, buff=1.6))
        f = self.facts("the memory was built from logic: small and expensive", "64 + 64 KB in the block RAM of the FPGA", "7 times the memory, half the logic, no lost clock")
        self.say("Your memory was made of ordinary logic. It was small, and it used up half of your design. But the FPGA has real memory blocks, and they were all empty.",
                 FadeIn(b1[0]), FadeIn(b1[1]), FadeIn(b2[0]), FadeIn(b2[1]), FadeIn(f[0]))
        self.say("There was one difficulty. Block RAM answers one clock later. You solved it well. The memory's own register took the place of a pipeline register, so nothing has to wait.",
                 FadeIn(f[1]))
        self.say("The result: seven times the memory, about half the logic, and still 1.53 clocks per instruction.", FadeIn(b1[2]), FadeIn(b2[2]), FadeIn(f[2]))
        self.end()

        self.step(14, "ADC: read a voltage", "25 December, tag v14-adc", ["ADC"])
        ax = VGroup(Line([-3.4, -1.3, 0], [3.4, -1.3, 0], color=DIM), Line([-3.4, -1.3, 0], [-3.4, 1.4, 0], color=DIM))
        fn = lambda x: 0.95 * np.sin(1.1 * x) + 0.05
        cv = FunctionGraph(fn, x_range=[-3.3, 3.3], color=HW, stroke_width=4)
        xs = np.arange(-3.0, 3.3, 0.5)
        sm = VGroup(*[VGroup(Line([x, -1.3, 0], [x, fn(x), 0], color=NEW, stroke_width=2), Dot([x, fn(x), 0], radius=0.07, color=NEW)) for x in xs])
        yl = VGroup(M("4095  3.3 V", size=16, color=DIM).move_to([-3.55, 1.3, 0], aligned_edge=RIGHT), M("0  0 V", size=16, color=DIM).move_to([-3.55, -1.3, 0], aligned_edge=RIGHT))
        self.pic(VGroup(ax, cv, sm, yl))
        f = self.facts("the world is not only 0 and 1", "registers and an interrupt around the FPGA's converter", "6 analog pins and the chip temperature, 12 bits")
        self.say("The real world is not only zero and one. A knob gives a voltage that is somewhere in between.", FadeIn(ax), FadeIn(yl), Create(cv), FadeIn(f[0]))
        self.say("A converter measures this voltage many times per second, and gives a number from zero to 4095. The converter itself is a part of the FPGA. You built everything around it.",
                 LaggedStart(*[FadeIn(s) for s in sm], lag_ratio=0.15), FadeIn(f[1]), run_time=3)
        self.say("So a program can read six analog pins, and even the temperature of the chip.", FadeIn(f[2]))
        self.end()

        self.step(15, "DMA: copy without the CPU", "26 December, tag v15-dma", ["DMA"])
        mem = box("data\nmemory", 1.6, 1.2, size=18).move_to([-3.3, -0.9, 0]); dm = box("DMA", 1.6, 1.2, size=20, color=NEW).move_to([0, -0.9, 0]); ut = box("UART", 1.6, 1.2, size=18).move_to([3.3, -0.9, 0])
        cp = box("CPU: counting, 99.9 % free", 4.6, 0.8, size=19).move_to([0, 0.95, 0])
        a1, a2 = arrow(mem.get_right(), dm.get_left(), color=NEW, width=5, tip=0.3), arrow(dm.get_right(), ut.get_left(), color=NEW, width=5, tip=0.3)
        self.pic(VGroup(mem, dm, ut, cp, a1, a2))
        f = self.facts("the CPU carries every single byte itself", "a second master that copies whole blocks", "43 letters printed, 1 interrupt, the CPU stays free")
        self.say("One thing was left. To print a line, the processor carried every letter to the UART, and waited for it.", FadeIn(mem), FadeIn(ut), FadeIn(f[0]))
        self.say("DMA is a small machine for this job. The processor gives it an address and a count, and then forgets about it. DMA takes a byte, waits until the UART is ready, and gives it over.",
                 FadeIn(dm), GrowArrow(a1), GrowArrow(a2), FadeIn(f[1]))
        dots = [Square(0.2, stroke_width=0, fill_color=ACCENT, fill_opacity=1).move_to(mem) for _ in range(4)]
        self.play(FadeIn(cp), LaggedStart(*[Succession(d.animate.move_to(dm), d.animate.move_to(ut), FadeOut(d)) for d in dots], lag_ratio=0.35), run_time=4)
        self.say("Two masters now share one bus. The rule is short: the processor always goes first. In the simulation, forty-three letters went out while the processor was more than ninety-nine point nine percent free.",
                 FadeIn(f[2]))
        self.end()

    # ---- everything together ----------------------------------------------------------
    def part_together(self):
        self.chapter("Everything together")
        self.play(*self.map.settle(*self._new), run_time=0.5)
        self.say("The map is full. Now let us follow one real event through the whole chip. This is the program tilt, and it works on your board.")
        S_ = [("timer", "1", "main looks at the timer: time for a new reading"), ("I2C", "2", "the I2C asks the motion sensor, byte by byte"),
              ("INTC", "3", "after each byte: number 4 calls"), ("traps", "4", "main is interrupted, the handler sends the next step"),
              ("CPU", "5", "the CPU calculates the brightness from the tilt"), ("PWM", "6", "the PWM gets a new duty, the LED changes")]
        rows = VGroup(*[VGroup(T(n, size=26, color=ACCENT, weight=BOLD), T(t, size=23)).arrange(RIGHT, buff=0.35) for _, n, t in S_]).arrange(DOWN, aligned_edge=LEFT, buff=0.42)
        rows.scale(min(1, RW / rows.width)).move_to([RX, 0.1, 0])
        spoken = ["Main looks at the timer. It is time for a new reading.", "It starts the I2C, which asks the motion sensor, one byte after the other.",
                  "After each byte, the interrupt controller says: number four, the I2C, is done.",
                  "The processor leaves main for a moment. The handler takes the byte, starts the next step, and returns.",
                  "When all bytes are here, main calculates the brightness from the tilt, with your multiplier.",
                  "It writes one number into the PWM, and the light changes."]
        for (cell, _, _), r, s in zip(S_, rows, spoken):
            fr = SurroundingRectangle(self.map.by[cell], color=ACCENT, buff=0.02, stroke_width=6)
            self.say(s, FadeIn(r, shift=RIGHT * 0.2), Create(fr))
            self.play(FadeOut(fr), run_time=0.2)
        self.say("Six blocks, and thousands of clocks. For you it is only a hand that moves, and a light that follows. And you know every wire on the way.")
        self.clear_all()

    def part_end(self):
        self.chapter("Your chip in numbers")
        st = VGroup(self.stats([("50 MHz", "clock"), ("RV32IM", "5 stages, 1.53 clocks per instruction"), ("128 KB", "memory on the chip")], size=50, buff=1.0),
                    self.stats([("9", "devices, each with its own page"), ("2,722", "lookup tables, 5 % of the FPGA"), ("1.6 ns", "time to spare in every clock")], size=50, buff=1.0)).arrange(DOWN, buff=0.9)
        self.body(st, dy=0.3)
        self.say("Here is what you have. A thirty-two bit RISC-V processor at fifty megahertz. One hundred and twenty-eight kilobytes of memory.", LaggedStart(*[FadeIn(s, shift=UP * 0.2) for s in st[0]], lag_ratio=0.4), run_time=2.5)
        nt = T("the build of 25 December, before the DMA was added", size=18, color=DIM).to_edge(DOWN, buff=0.5)
        self.say("Nine devices, each with its own page in the memory map. And all of it uses about five percent of the FPGA. The last two numbers here are from the build before DMA.",
                 LaggedStart(*[FadeIn(s, shift=UP * 0.2) for s in st[1]], lag_ratio=0.4), FadeIn(nt), run_time=2.5)
        self.clear_all()

        self.chapter("What is proven, and what is not")
        a = self.checklist([("CPU, traps, timer", "done"), ("UART and bootloader", "done"), ("GPIO: buttons and lights", "done"), ("I2C with a real motion sensor", "done"), ("interrupt controller", "done"), ("PWM: fade and tilt", "done")], size=23, buff=0.3)
        b_ = self.checklist([("block RAM, 64 + 64 KB", "next"), ("ADC with a knob", "next"), ("DMA", "next"), ("SPI with a real flash chip", "next")], size=23, buff=0.3)
        g = VGroup(self.head("works on the board", a, color=GOOD, size=26), self.head("simulated, board test open", b_, color=ACCENT, size=26)).arrange(RIGHT, buff=1.4, aligned_edge=UP)
        self.body(g, dy=0.2)
        self.say("Let us be honest about the state on the twenty-sixth of December. Everything on the left has run on the real board.", FadeIn(g[0]))
        self.say("Everything on the right passes its tests in simulation, but the board test is still open. The block RAM, the ADC and the DMA come first.", FadeIn(g[1]))
        cr = T("testbenches, and part of the tooling: written by Claude", size=19, color=DIM).to_edge(DOWN, buff=0.6)
        self.say("And when you tell others about this project, say also that the testbenches were written by Claude. Then everything you say is true.", FadeIn(cr))
        self.clear_all()

        self.chapter("What comes next")
        rd = VGroup(*[box(n, 2.7, 1.3, size=19, color=c) for n, c in (("board test\nof the new blocks", ACCENT), ("one final program\nthat uses everything", NEW), ("start from flash,\nwithout a PC", NEW))]).arrange(RIGHT, buff=0.9)
        ra = VGroup(*[arrow(rd[i].get_right(), rd[i + 1].get_left(), tip=0.3) for i in range(2)])
        self.body(VGroup(rd, ra), dy=0.5)
        self.say("What comes next? First the board test. Then one final program that uses all blocks at the same time.", FadeIn(rd[0]), FadeIn(ra[0]), FadeIn(rd[1]))
        self.say("And after that, the best next step is to start from a flash chip. Then your microcontroller works without a PC, as soon as it gets power.", FadeIn(ra[1]), FadeIn(rd[2]))
        self.clear_all()

        self.chapter("The whole way")
        big = StoryMap().scale(1.3).move_to([0, 0.2, 0])
        self.play(FadeIn(big), run_time=0.6)
        order = [["CPU", "program memory", "data memory"], ["bus + decoder"], ["mul / div"], ["UART"], ["traps", "timer"], ["GPIO"], ["SPI"], ["I2C"], ["INTC"], ["PWM"], ["ADC"], ["DMA"]]
        self.say("Sixty days ago, this map was empty. Then came a processor, a bus, a voice, and hands. It learned to be called, to feel movement, and to let others carry the load.",
                 LaggedStart(*[AnimationGroup(*big.settle(*o)) for o in order], lag_ratio=0.55), run_time=9)
        en = T("a microcontroller, and you know every wire in it", size=28, color=NEW, weight=BOLD).to_edge(DOWN, buff=0.7)
        self.say("This is a microcontroller. And you did not only use it. You built it, and you know every wire in it.", FadeIn(en), *big.light(*big.by))
        self.wait(2)
        self.clear_all()
