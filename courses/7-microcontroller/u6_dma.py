"""Course 7, lesson 6 - DMA."""
from u_common import *
from skel import SK

# measured on the reference design: 256 bytes from the SPI flash (clocks, CPU free %)
RUNS = {24: [("polling", 105736, 0), ("interrupt per byte", 119590, 80), ("DMA", 103269, 100)],
        1: [("polling", 12040, 0), ("interrupt per byte", 25510, 8), ("DMA", 9059, 99)]}


class U6_Dma(ULesson):
    lesson_id = "06"
    lesson_title = "DMA: copying without the CPU"
    video_name = "u6_dma"

    def bars(self, div, title, y):
        rows = RUNS[div]
        mx = max(r[1] for r in rows)
        g = VGroup(T(title, size=20, color=ACCENT, weight=BOLD).move_to([-6.3, y + 0.62, 0], aligned_edge=LEFT))
        out = []
        for i, (n, clk, free) in enumerate(rows):
            yy = y - i * 0.62
            w = 6.6 * clk / mx
            busy = max(w * (100 - free) / 100, 0.03)
            b_ = Rectangle(width=busy, height=0.42, stroke_width=0, fill_color=BAD, fill_opacity=0.9)
            b_.move_to([-3.2 + busy / 2, yy, 0])
            f_ = Rectangle(width=max(w - busy, 0.001), height=0.42, stroke_width=0, fill_color=GOOD, fill_opacity=0.75)
            f_.move_to([-3.2 + busy + (w - busy) / 2, yy, 0])
            nm = T(n, size=18).move_to([-3.4, yy, 0], aligned_edge=RIGHT)
            fr = "about 100" if free == 100 else str(free)
            lb = T(f"{clk:,} clocks, CPU {fr} % free", size=16, color=DIM).next_to(VGroup(b_, f_), RIGHT, buff=0.15)
            r = VGroup(nm, b_, f_, lb)
            out.append(r)
            g.add(r)
        g.r = out
        return g

    def construct(self):
        self.intro()

        self.chapter("Why interrupts are not enough")
        self.badge("MEASURED")
        b1 = self.bars(24, "SPI at 1 MHz", 1.9)
        b2 = self.bars(1, "SPI at 12.5 MHz", -0.9)
        key = VGroup(Square(0.22, stroke_width=0, fill_color=BAD, fill_opacity=0.9), T("CPU busy", size=16, color=DIM),
                     Square(0.22, stroke_width=0, fill_color=GOOD, fill_opacity=0.75), T("CPU free for other work", size=16, color=DIM)).arrange(RIGHT, buff=0.15).move_to([0, -3.1, 0])
        self.say("In lesson one, interrupts freed the processor. Is that always so? I measured one job on the reference design: read two hundred "
                 "and fifty-six bytes from the flash.", FadeIn(key))
        self.say("First with a slow SPI, at one megahertz. Polling keeps the processor busy all the time.", FadeIn(b1[0]), FadeIn(b1.r[0]))
        self.say("With an interrupt for every byte, it is free for eighty percent of the time. Good.", FadeIn(b1.r[1]))
        self.say("Now the fast SPI, twelve times faster. Polling needs twelve thousand clocks.", FadeIn(b2[0]), FadeIn(b2.r[0]))
        self.say("And interrupts? Twenty-five thousand. More than twice as slow as simply waiting.", FadeIn(b2.r[1]))
        self.say("Why? One interrupt costs about ninety-two clocks, whatever it does. At this speed a byte takes only about thirty. The overhead is larger "
                 "than the work.", Indicate(b2.r[1], color=ACCENT, scale_factor=1.03))
        self.say("The third row is the subject of this lesson. A small machine copies the bytes, and calls the processor once, at the end. It is the "
                 "fastest at both speeds, and the processor is almost completely free.", FadeIn(b1.r[2]), FadeIn(b2.r[2]))
        self.clear_all()

        self.chapter("Two masters, one bus")
        self.badge("THE IDEA")
        cpu = box("CPU\nmaster 1", 2.4, 1.1, size=19).move_to([-5.0, 1.7, 0])
        dma = box("DMA\nmaster 2", 2.4, 1.1, size=19, color=NEW).move_to([-5.0, -1.3, 0])
        gn = box("who drives?\nCPU goes first", 2.6, 1.1, size=17, color=ACCENT).move_to([-0.6, 0.2, 0])
        dev = box("device bus\nSPI, UART, ADC", 2.9, 1.1, size=18).move_to([4.6, 1.7, 0])
        mem = box("", 2.9, 1.9).move_to([4.6, -1.3, 0])
        mt = T("dmem", size=20).move_to([4.9, -1.3, 0])
        pa, pb = M("port A", size=15, color=HW).move_to([3.75, -0.75, 0]), M("port B", size=15, color=NEW).move_to([3.75, -1.85, 0])
        self.say("Until now, only the processor could drive an address. It was the only master of the bus. DMA, direct memory access, is a second master.",
                 FadeIn(cpu), FadeIn(dma), FadeIn(dev), FadeIn(mem), FadeIn(mt))
        w1 = wire((-3.8, 2.0), (3.15, 2.0), color=HW)
        w2 = wire((-3.8, 1.35), (1.7, 1.35), (1.7, -0.75), (3.15, -0.75), color=HW)
        w3 = wire((-3.8, -1.85), (3.15, -1.85), color=NEW)
        w4 = wire((-3.8, -1.0), (-2.7, -1.0), (-2.7, 0.2), (-1.9, 0.2), color=NEW)
        w5 = wire((0.7, 0.2), (2.4, 0.2), (2.4, 1.4), (3.15, 1.4), color=NEW)
        self.say("Two masters could fight. Your design makes it easy, for two reasons. First, the RAM has a second port since lesson four. DMA reads and writes "
                 "memory there, and never touches the processor's side.", FadeIn(w2), FadeIn(pa), FadeIn(w3), FadeIn(pb))
        self.say("Second, the device bus is mostly unused. The processor needs it only when a load or a store to a device is in the memory stage.", FadeIn(w1))
        self.say("So the rule is short. If the processor needs the bus in this clock, it gets it. Otherwise DMA may have it. The processor never waits, so your "
                 "pipeline does not change.", FadeIn(gn), FadeIn(w4), FadeIn(w5))
        self.clear_all(keep_title=True)
        c = self.code("""// soc.v: the whole arbiter
wire cpu_dev = (MemWrite | MemRead) & (ALUResult[31:28] == 4'h1);
wire gnt     = dma_req & ~cpu_dev;

wire [31:0] bus_addr  = gnt ? dma_addr  : ALUResult;
wire [31:0] bus_wdata = gnt ? dma_wdata : WriteData;
wire        bus_we    = gnt ? dma_we    : MemWrite;""", lang="verilog", size=20, max_h=3.6)
        self.say("And this is all of it. An arbiter of one line, and three selectors.", FadeIn(c), Create(self.mark(c, "wire gnt")))
        self.think("Could DMA wait forever, because the CPU always goes first?",
                   "Is that fair? Could DMA wait forever, because the processor always goes first?")
        self.say("Only if the processor used a device in every single clock. But even the tightest polling loop is a load, a test, and a branch. There are always "
                 "gaps.")
        self.say("One trap to avoid: the select wires of the two memories must come from the processor's own address, not from the shared one. The processor may use its RAM in the very "
                 "clock in which DMA uses a device.")
        self.clear_all()

        self.chapter("One byte at a time")
        self.badge("THE IDEA")
        spi = box("", 2.6, 1.5).move_to([-4.6, 1.5, 0])
        st_ = T("SPI", size=20).move_to([-4.6, 1.95, 0])
        dm = box("", 2.6, 1.5, color=NEW).move_to([0, 1.5, 0])
        dt = T("DMA: data", size=20).move_to([0, 1.95, 0])
        cells = VGroup(*[VGroup(Rectangle(width=1.5, height=0.52, stroke_color=HW, stroke_width=2, fill_color=BOX, fill_opacity=1), M("--", size=18, color=DIM),
                                M(f"0x1004{k}", size=14, color=DIM)) for k in range(3)])
        for k, c_ in enumerate(cells):
            c_[0].move_to([5.2, 2.0 - k * 0.55, 0]); c_[1].move_to(c_[0]); c_[2].next_to(c_[0], LEFT, buff=0.15)
        a1, a2 = arrow(spi.get_right(), dm.get_left()), arrow(dm.get_right(), [3.4, 1.5, 0])
        names = ["kick", "dev_read", "ram_write"]
        sts = VGroup(*[box(n, 2.6, 0.75, size=18, color=NEW) for n in names]).arrange(RIGHT, buff=0.9).move_to([0, -1.2, 0])
        sa = VGroup(arrow(sts[0].get_right(), sts[1].get_left(), tip=0.3), arrow(sts[1].get_right(), sts[2].get_left(), tip=0.3))
        lp = VGroup(wire(sts[2].get_bottom()[:2], (sts[2].get_x(), -2.2), (sts[0].get_x(), -2.2), sts[0].get_bottom()[:2]))
        lt = M("until COUNT is 0", size=16, color=DIM).move_to([0, -2.5, 0])
        self.say("Inside, DMA is a state machine, like the ones you have written before. Let us read three bytes from the flash into memory.",
                 FadeIn(spi), FadeIn(st_), FadeIn(dm), FadeIn(dt), FadeIn(cells), FadeIn(a1), FadeIn(a2))
        self.say("SPI has a peculiar habit. To receive a byte, you must send one. So the first state writes a dummy byte, hex FF, to start the transfer. I call it "
                 "the kick.", FadeIn(sts[0]))
        self.say("The next state waits until the SPI is ready, and until the bus is free. Then it takes the byte.", FadeIn(sa[0]), FadeIn(sts[1]))
        self.say("The last state writes the byte into RAM, through port B. Address up by one, count down by one, and again, until count is zero.",
                 FadeIn(sa[1]), FadeIn(sts[2]), FadeIn(lp), FadeIn(lt))
        hl = SurroundingRectangle(sts[0], color=ACCENT, buff=0.06, stroke_width=5)
        cnt = M("COUNT 3", size=24, color=ACCENT).move_to([0, 0.35, 0])
        self.play(Create(hl), FadeIn(cnt), run_time=0.5)
        vals = ["A1", "7E", "05"]

        def one(k, rt):
            ff = M("FF", size=26, color=ACCENT).move_to([0, 1.25, 0])
            self.play(hl.animate.move_to(sts[0]), FadeIn(ff), run_time=rt)
            self.play(ff.animate.move_to([-4.6, 1.25, 0]), run_time=rt)
            v = M(vals[k], size=26, color=GOOD).move_to([-4.6, 1.25, 0])
            self.play(FadeOut(ff), FadeIn(v), hl.animate.move_to(sts[1]), run_time=rt)
            self.play(v.animate.move_to([0, 1.25, 0]), run_time=rt)
            nc = M(f"COUNT {2 - k}", size=24, color=ACCENT).move_to(cnt)
            self.play(hl.animate.move_to(sts[2]), v.animate.move_to(cells[k][0]).scale(0.7), FadeOut(cells[k][1]), Transform(cnt, nc), run_time=rt)
        self.say("Watch it run. The kick goes out, a byte comes back, and it lands in memory.")
        one(0, 0.5)
        self.say("Count is two. Kick, read, write.")
        one(1, 0.4)
        self.say("Count is one, so this is the last byte.")
        one(2, 0.4)
        dn = M("DONE = 1  ->  one interrupt", size=24, color=IRQ).move_to([0, -3.1, 0])
        self.say("Three bytes, and then done is one, and the processor gets one interrupt. Not three. And for two hundred and fifty-six bytes, still one.", FadeIn(dn))
        self.clear_all(keep_title=True)
        wv = self.wave([("SPI ready", "00001111100000", FG), ("CPU on the bus", "00001110000000", BAD), ("req", "00001111000000", NEW), ("gnt", "00000001000000", GOOD)],
                       labels=[(4, "byte is there"), (7, "bus is free")], row_h=0.85, amp=0.45)
        wv.move_to([0, 0.6, 0])
        self.say("And if the processor uses a device at that moment? DMA asks, and waits. Here for three clocks. In the first free clock it gets the grant, and goes on.",
                 FadeIn(wv.labels), *[Create(r) for r in wv.rows], run_time=2.5)
        self.say("This is called cycle stealing. Although here nothing is stolen: DMA only takes what nobody uses.")
        self.clear_all()

        self.chapter("Registers, at 0x1000_9000")
        self.badge("YOU WRITE THIS")
        t = self.regs([["0x00", "RAM", "address in data memory, counts up"],
                       ["0x04", "DEV", "address of the device's data register, stays"],
                       ["0x08", "COUNT", "how many bytes are left"],
                       ["0x0C", "CTRL", "START, DIR, KICK, IE, and which ready wire to watch"],
                       ["0x10", "STATUS", "bit 0 BUSY.  bit 1 DONE, write 1 to clear"]], size=21, row_h=0.72)
        self.body(t, dy=1.05)
        self.say("To start it, the program says from where, to where, and how many. The control register holds the direction, the kick, the interrupt enable, and "
                 "which ready wire to watch.", FadeIn(t))
        rd = self.table(["ready select", "go on when"], [["0", "always"], ["1", "the UART transmitter is free"], ["2", "the SPI is not busy"]], [2.4, 5.0], size=18, row_h=0.45).move_to([0, -2.55, 0])
        self.say("That last field makes the block general. The same machine can send a text to the UART, with no processor in between.", FadeIn(rd))
        self.clear_all()

        self.chapter("The design")
        self.badge("YOU WRITE THIS")
        src = SK["dma"][0]
        s1 = skel_part(src, "assign last", "assign irq") + "\n\n" + skel_part(src, "assign bus_we", "assign bus_wdata") + "\n" + skel_part(src, "assign ram_we", "assign ram_we") + \
            "\n\n" + skel_part(src, "kick: if (gnt)", "end else present <= kick_en")
        c = self.code(s1, lang="verilog", size=17, max_h=5.8)
        self.say("This is the longest block of the course, so take it in two halves. First from RAM to a device, tested with the UART. Then from a device to RAM, tested "
                 "with the SPI. Here is the second half.", FadeIn(c))
        m = self.mark_range(c, "assign bus_we", "assign ram_we", color=ACCENT)
        self.say("In which states does it write to a device? One is obvious. The other is the dummy byte. And in which single state does it write to the RAM?", Create(m))
        self.pause(1.5)
        m2 = self.mark_range(c, "kick: if", "present <= ram_write", color=GOOD)
        self.say("Notice that kick and dev read move on only when the grant is one. Forget that, and it works in every test, until the processor touches a device at the wrong "
                 "moment. That is why one of the tests does exactly this.", ReplacementTransform(m, m2))
        m3 = self.mark(c, "assign last", color=SW)
        self.say("And last. When this byte is the last one, what does count still say? The count goes down in the same clock.", ReplacementTransform(m2, m3))
        self.pause(1.5)
        self.clear_all()

        self.chapter("Who owns the buffer?")
        self.badge("C SIDE")
        c = self.code("""void flash_read_dma(unsigned int addr, unsigned char *buf, int n) {
  SPI_CS = 0;
  spi_xfer(0x03);                          /* the command, by hand */
  spi_xfer(addr >> 16);  spi_xfer(addr >> 8);  spi_xfer(addr);
  dma_done  = 0;
  DMA_RAM   = (unsigned int)buf;
  DMA_DEV   = 0x10004000;                  /* SPI DATA */
  DMA_COUNT = n;
  DMA_CTRL  = DMA_START | DMA_TO_RAM | DMA_KICK | DMA_IE | DMA_WAIT_SPI;
}                                          /* returns at once */""", size=18, max_h=3.9)
        self.say("In C, reading the flash looks like this. The command and the address go by hand, because they are only four bytes. Then you fill in the form, and start.",
                 FadeIn(c))
        self.say("Look at the last line. The function returns at once. The data is not there yet.", Create(self.mark(c, "returns at once", color=BAD)))
        rl = bullet_list(["from START to DONE the buffer belongs to DMA: do not read it, do not write it",
                          "never use a local array and then return: DMA would write into somebody else's stack",
                          "look at the data only after dma_done, and make dma_done volatile"], size=21, buff=0.22).move_to([0, -2.5, 0])
        self.say("So there is a new rule. From start to done, the buffer belongs to DMA.", FadeIn(rl[0]))
        self.say("Never give it a local array, and then return from the function. DMA would write into a stack that belongs to somebody else by then. Those bugs are very hard "
                 "to find.", FadeIn(rl[1]))
        self.say("Look at the data only after done. On a processor with a cache there would be one more problem: old data in the cache. You have no cache, so you are safe, for now.",
                 FadeIn(rl[2]))
        self.clear_all()

        self.tests([("a text to the UART arrives complete and in order", "A text sent to the UART arrives complete, and in order."),
                    ("256 known bytes from the flash, at an address not a multiple of 4", "Two hundred and fifty-six known bytes from the flash model, into an address that is not a multiple of four."),
                    ("the same while the CPU hammers a GPIO register", "The same again, while the processor hammers a GPIO register. Both the data and the processor's own accesses must be right."),
                    ("COUNT = 1, and COUNT = 0 does nothing", "A count of one. And a count of zero, which must do nothing at all."),
                    ("exactly one interrupt per block", "And exactly one interrupt per block.")],
                   "Five tests, and the third is the one that finds the real bugs.")
        self.outro(["One interrupt costs about 92 clocks: too much for every byte of a fast device.",
                    "DMA is a second master. It copies, and calls the CPU once at the end.",
                    "The CPU goes first; DMA uses the free clocks and the second RAM port.",
                    "DMA moves on only when the grant is 1.",
                    "From START to DONE, the buffer belongs to DMA."],
                   next_title="put it together, and say it with proof")
