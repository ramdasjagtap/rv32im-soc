"""Course 7, lesson 4 - Block RAM."""
from u_common import *
from skel import SK

NAMES = ["Fetch", "Decode", "Execute", "Memory", "Write back"]


class U4_BlockRam(ULesson):
    lesson_id = "04"
    lesson_title = "Block RAM: 64 KB, and no extra stall"
    video_name = "u4_block_ram"

    def pipe(self, y=0.4):
        """Five stages, four pipeline registers, the two memories. Returns the group."""
        g = VGroup()
        xs = [-5.2, -2.6, 0.0, 2.6, 5.2]
        st = VGroup(*[T(n, size=22, color=SC[s], weight=BOLD).move_to([x, y + 1.9, 0]) for n, s, x in zip(NAMES, STAGES, xs)])
        regs = VGroup(*[Rectangle(width=0.26, height=2.6, stroke_color=ACCENT, stroke_width=2.5, fill_color="#3a3320", fill_opacity=1)
                        .move_to([x, y, 0]) for x in (-3.9, -1.3, 1.3, 3.9)])
        rn = VGroup(*[M(n, size=15, color=ACCENT).next_to(r, DOWN, buff=0.12) for n, r in
                      zip(("InstrD", "", "", "ReadDataW"), regs) if n])
        im = box("imem\nLUTs", 1.6, 1.3, size=18).move_to([-5.2, y, 0])
        dm = box("dmem\nLUTs", 1.6, 1.3, size=18).move_to([2.6, y, 0])
        ar = VGroup(arrow(im.get_right(), regs[0].get_left(), tip=0.4, buff=0.03), arrow(dm.get_right(), regs[3].get_left(), tip=0.4, buff=0.03))
        g.add(st, regs, rn, im, dm, ar)
        g.st, g.regs, g.rn, g.im, g.dm, g.ar = st, regs, rn, im, dm, ar
        return g

    def construct(self):
        self.intro()

        self.chapter("Two kinds of memory in the FPGA")
        self.badge("TODAY")
        t = self.table(["", "distributed RAM (today)", "block RAM"],
                       [["made of", "LUTs, the same that build your logic", "140 separate blocks of 36 Kbit"],
                        ["read", "at once: address in, data out", "at the clock edge: data one clock later"],
                        ["ports", "one write, a few reads", "two, completely independent"],
                        ["good for", "register files, small buffers", "program and data memory"],
                        ["you use", "2,444 LUTs for 18 KB", "0 of 140"]],
                       [1.9, 5.4, 5.6], size=20, row_h=0.75, colors=[[DIM, HW, NEW]] * 5)
        self.body(t, dy=0.4)
        self.say("Your FPGA has two ways to store data. Today, your memories are built from lookup tables, the same ones that "
                 "build your logic.", FadeIn(t.header), FadeIn(t.rule), *[FadeIn(VGroup(r[0], r[1])) for r in t.body])
        self.say("But there are also one hundred and forty real memory blocks on the chip. Each holds thirty-six kilobits, and has "
                 "two independent ports. You use none of them.", *[FadeIn(r[2]) for r in t.body])
        self.clear_all(keep_title=True)
        l1 = M("assign instr = instr_ram[instr_addr[31:2]];", size=24, color=BAD).move_to([0, 1.6, 0])
        l1t = T("a read without a clock: block RAM cannot do that, so it becomes LUTs", size=21, color=DIM).next_to(l1, DOWN, buff=0.2)
        l2 = M("always @(posedge clk) instr <= instr_ram[...];", size=24, color=GOOD).move_to([0, -0.2, 0])
        l2t = T("a read at the clock edge: block RAM", size=21, color=DIM).next_to(l2, DOWN, buff=0.2)
        self.say("Why did Vivado not use them? Because of one line of yours. This reads without a clock, and a block RAM cannot "
                 "do that.", FadeIn(l1), FadeIn(l1t))
        self.say("Write the read at the clock edge, and the tool chooses a block RAM. The way you write the read decides which memory "
                 "you get.", FadeIn(l2), FadeIn(l2t))
        sp = T("imu.c uses 1,236 of the 1,536 bytes the bootloader leaves for a program", size=22, color=ACCENT).move_to([0, -2.2, 0])
        self.say("And you need the space. Your sensor program already uses twelve hundred of the fifteen hundred bytes that the "
                 "bootloader leaves.", FadeIn(sp))
        self.clear_all()

        self.chapter("Does it slow the processor down?")
        self.badge("THE IDEA")
        self.think("Block RAM answers one clock later. Does every load now need an extra stall?",
                   "Block RAM answers one clock later than you are used to. So here is the big question. Does every fetch, and every load, "
                   "now cost an extra clock?")
        self.say("It sounds like it. An earlier plan for this project even called this the hardest step, because the pipeline would have "
                 "to wait. Your own design shows that this was wrong. Look.",
                 FadeIn(T("a slower answer, but not a slower processor", size=32, color=GOOD, weight=BOLD).move_to([0, 0.8, 0])))
        self.clear_all()

        self.chapter("Move a register, do not add one")
        self.badge("THE IDEA")
        p = self.pipe()
        self.say("Here is your pipeline today. The instruction memory answers at once, and then a pipeline register catches the "
                 "instruction. You call it InstrD.", FadeIn(p.st), FadeIn(p.regs), FadeIn(p.rn), FadeIn(p.im), FadeIn(p.ar[0]))
        self.say("The data memory answers at once too, and another pipeline register catches the data: ReadDataW.",
                 FadeIn(p.dm), FadeIn(p.ar[1]))
        self.say("Now, what is a block RAM? A memory with a register at its output. And right after each of your memories, there already "
                 "is a register.", Indicate(p.regs[0], color=ACCENT, scale_factor=1.15), Indicate(p.regs[3], color=ACCENT, scale_factor=1.15))
        y = 0.4
        nb = VGroup()
        for x0, reg in ((-5.2, p.regs[0]), (2.6, p.regs[3])):
            x1 = reg.get_right()[0]
            xl = x0 - 0.8
            r = Rectangle(width=x1 - xl, height=1.3, stroke_color=NEW, stroke_width=3, fill_color=BOX, fill_opacity=1).move_to([(xl + x1) / 2, y, 0])
            s_ = Rectangle(width=0.26, height=1.3, stroke_width=0, fill_color=NEW, fill_opacity=0.9).move_to([reg.get_x(), y, 0])
            nm = T("imem\nblock RAM" if x0 < 0 else "dmem\nblock RAM", size=17).move_to([(xl + reg.get_left()[0]) / 2, y, 0])
            nb.add(VGroup(r, s_, nm))
        self.say("So take that register out of the pipeline, and let the one inside the memory do its job.",
                 ReplacementTransform(VGroup(p.im, p.ar[0]), VGroup(nb[0][0], nb[0][2])), ReplacementTransform(p.regs[0].copy(), nb[0][1]),
                 ReplacementTransform(VGroup(p.dm, p.ar[1]), VGroup(nb[1][0], nb[1][2])), ReplacementTransform(p.regs[3].copy(), nb[1][1]), run_time=3)
        res = VGroup(T("same number of clocks", size=26, color=GOOD, weight=BOLD), T("hazard unit unchanged", size=26, color=GOOD, weight=BOLD)) \
            .arrange(RIGHT, buff=1.2).move_to([0, -2.2, 0])
        self.say("The number of clocks is the same. In the reference design, every board program still passes, and the hazard unit did "
                 "not change by one line.", FadeIn(res))
        self.say("You only have to wait for a memory that is slower than one clock, like the DDR chips on your board. That is a different "
                 "project.")
        self.clear_all()

        self.chapter("A load, clock by clock")
        ch = PipeChart(["lw  x5, 0(x1)", "add x6, x5, x5"], 7, cell_w=1.25, cell_h=0.8, label_w=3.4, size=20, label_size=20)
        ch.place([0, 1.2, 0])
        self.say("Let us check the most delicate case. A load, and an add that needs its result at once.", FadeIn(ch))
        r1 = ch.stage_cells(1, 1)
        r2 = VGroup(ch.cell(2, 2, "IF", SC["IF"]), ch.cell(2, 3, "ID", SC["ID"]), ch.cell(2, 4, "ID", SC["ID"]), ch.cell(2, 5, "EX", SC["EX"]),
                    ch.cell(2, 6, "MEM", SC["MEM"]), ch.cell(2, 7, "WB", SC["WB"]))
        self.say("In clock three, the ALU computes the address. In clock four, the address is at the RAM. The add waits in decode: this is "
                 "the load-use stall you already have.", LaggedStart(*[FadeIn(x) for x in r1[:4]], lag_ratio=0.2),
                 LaggedStart(*[FadeIn(x) for x in r2[:3]], lag_ratio=0.2), run_time=2)
        ed = Line(ch.pos(1, 5) + LEFT * 0.625 + UP * 0.55, ch.pos(2, 5) + LEFT * 0.625 + DOWN * 0.55, color=ACCENT, stroke_width=4)
        self.say("At the edge between four and five, the RAM takes the address. During clock five the data is at its output, in the "
                 "write back stage.", Create(ed), FadeIn(r1[4]))
        ring = SurroundingRectangle(VGroup(r1[4], r2[3]), color=GOOD, buff=0.03, stroke_width=5)
        ft = T("x5 is forwarded from write back to execute", size=22, color=GOOD).move_to([ring.get_x(), -0.9, 0])
        fw = VGroup(ring, ft, Arrow(ft.get_top(), ring.get_bottom(), buff=0.08, color=GOOD, stroke_width=4))
        self.say("And in clock five the add is in execute, and receives x5 through the same forwarding path as before. Exactly as today.",
                 FadeIn(r2[3:]), FadeIn(fw))
        self.clear_all()

        self.chapter("Fetch: hold, and become a bubble")
        self.badge("YOU WRITE THIS")
        two = VGroup(self.head("hold", T("while decode is stalled", size=22)),
                     self.head("become a bubble", T("after a taken branch or a trap", size=22))).arrange(RIGHT, buff=2.0, aligned_edge=UP).move_to([0, 2.2, 0])
        self.say("There is some work. The old pipeline register could do two things that the memory must now copy. It could hold its value, "
                 "and it could be cleared.", FadeIn(two))
        c1 = self.code(SK["imem"][0].replace("    (*", "(*").replace("\n    ", "\n"), lang="verilog", size=18, max_h=3.6)
        c1.move_to([0, -0.7, 0])
        self.say("Holding is easy. A block RAM has an enable. Which signal of your hazard unit belongs there?", FadeIn(c1),
                 Create(self.mark(c1, "___A___")))
        self.pause(1.5)
        self.clear_all(keep_title=True)
        c2 = self.code("// datapath.v: Instr now comes from the RAM's register, so it already belongs to decode\n"
                       "assign InstrD = ValidD ? Instr : 32'b0;", lang="verilog", size=20)
        c2.move_to([0, 1.0, 0])
        vd = VGroup(M("ValidD = 1   decode holds a real instruction", size=24, color=GOOD),
                    M("ValidD = 0   a bubble: it was flushed", size=24, color=BAD)).arrange(DOWN, aligned_edge=LEFT, buff=0.35).move_to([0, -1.2, 0])
        self.say("Clearing is harder, because the RAM output cannot simply be set to zero. But you already have a bit that says whether "
                 "decode holds a real instruction. You built it for the traps: ValidD.", FadeIn(vd))
        self.say("So one line does it. If the instruction is not valid, decode sees zero, and your decoder treats it as a bubble.", FadeIn(c2))
        self.clear_all()

        self.chapter("Data: the byte selection moves too")
        self.badge("YOU WRITE THIS")
        wb = VGroup(*[VGroup(Rectangle(width=1.7, height=0.9, stroke_color=HW, stroke_width=2.5, fill_color=BOX, fill_opacity=1), M(b_, size=26)) for b_ in ("12", "84", "56", "78")]).arrange(RIGHT, buff=0.05).move_to([-2.6, 1.0, 0])
        ob = VGroup(*[VGroup(Rectangle(width=1.7, height=0.9, stroke_color=NEW, stroke_width=2.5, fill_color=BOX, fill_opacity=1), M(b_, size=26, color=c_)) for b_, c_ in (("FF", DIM), ("FF", DIM), ("FF", DIM), ("84", ACCENT))]).arrange(RIGHT, buff=0.05).move_to([2.6, -1.0, 0])
        for g_ in (*wb, *ob):
            g_[1].move_to(g_[0])
        wa = Arrow(wb[1].get_bottom(), ob[3].get_top(), buff=0.1, color=ACCENT, stroke_width=4, max_tip_length_to_length_ratio=0.08)
        wl_ = M("lb x5, 2(x1)", size=22, color=DIM).next_to(wb, UP, buff=0.3)
        self.say("One more thing moves. Think of a load byte. Your data memory picks one byte of the word and extends its sign.",
                 FadeIn(wl_), FadeIn(wb), GrowArrow(wa), FadeIn(ob))
        self.clear_all(keep_title=True)
        f1 = VGroup(box("RAM", 1.8, 1.0, size=18, color=NEW), box("word\n(register)", 1.9, 1.0, size=17, color=ACCENT),
                    box("pick byte,\nextend sign", 2.4, 1.0, size=17), box("ReadDataW", 2.2, 1.0, size=18, color=SC["WB"])).arrange(RIGHT, buff=0.6).move_to([0, 1.4, 0])
        fa = VGroup(*[arrow(f1[i].get_right(), f1[i + 1].get_left(), tip=0.35) for i in range(3)])
        ml = T("memory stage", size=17, color=SC["MEM"]).next_to(f1[0], UP, buff=0.25)
        wl = T("write back stage", size=17, color=SC["WB"]).next_to(f1[2], UP, buff=0.25)
        self.say("That logic works on the data. And the data now appears one stage later, in write back. So the logic moves there as well.",
                 FadeIn(f1), FadeIn(fa), FadeIn(ml), FadeIn(wl))
        q = self.think("In write back, whose funct3 and byte offset must you use? The memory stage already holds the next instruction.",
                       "Now be careful. While the load is in write back, another instruction is already in the memory stage. Whose funct 3, and "
                       "whose byte offset, do you need?", size=21)
        cc = M("funct3_w <= ___A___;     offset_w <= ___B___;", size=22, color=NEW).move_to([0, -0.6, 0])
        self.say("Those of the load. So two small registers carry them along, from the memory stage into write back. That is pipelining in "
                 "miniature: data and its control travel together.", FadeIn(cc))
        self.clear_all(keep_title=True)
        c3 = self.code("""// soc.v
always @(posedge clk) begin
    dev_q <= dev_rdata;      // the mux of today, without the RAM
    ram_q <= is_ram;         // who was asked?
end
assign ReadData = ram_q ? ram_data : dev_q;""", lang="verilog", size=20, max_h=3.6)
        c3.move_to([0, 0.6, 0])
        self.say("And the devices? They still answer in the same clock. An ordinary register delays their answer by one clock, so it arrives "
                 "together with the RAM's. One more bit remembers which of the two was asked.", FadeIn(c3))
        self.clear_all()

        self.chapter("How big, and what the second port is for")
        st = self.stats([("64 KB", "instructions"), ("64 KB", "data"), ("32 / 140", "block RAMs, 23 %")], size=54, buff=1.2)
        self.body(st, dy=1.6)
        self.say("How much? Your address map has room for sixty-four kilobytes of each. That takes thirty-two of the one hundred and forty "
                 "blocks.", FadeIn(st))
        pb = VGroup(box("fetch", 2.0, 0.8, size=18), box("imem", 2.0, 1.1, size=20, color=NEW), box("bootloader", 2.0, 0.8, size=18)).arrange(RIGHT, buff=1.0).scale(0.76).move_to([-3.35, -1.2, 0])
        pd = VGroup(box("CPU", 2.0, 0.8, size=18), box("dmem", 2.0, 1.1, size=20, color=NEW), box("DMA (lesson 6)", 2.0, 0.8, size=18, color=NEW)).arrange(RIGHT, buff=1.0).scale(0.76).move_to([3.35, -1.2, 0])
        ar = VGroup()
        for g_ in (pb, pd):
            ar.add(arrow(g_[0].get_right(), g_[1].get_left(), tip=0.35), arrow(g_[2].get_left(), g_[1].get_right(), tip=0.35))
            ar.add(M("A", size=16, color=DIM).next_to(ar[-2], UP, buff=0.05), M("B", size=16, color=DIM).next_to(ar[-1], UP, buff=0.05))
        self.say("Each memory has two full ports. The instruction memory uses one for fetch, and one for the bootloader. The data memory "
                 "uses one for the processor. The other waits for DMA.", FadeIn(pb), FadeIn(pd), FadeIn(ar))
        wn = T("one port writes a word while the other reads the same word: the read value is not defined", size=20, color=BAD).move_to([0, -2.9, 0])
        self.say("One warning. If one port writes a word while the other reads the same word in the same clock, the read value is not defined. "
                 "Remember this when DMA fills a buffer.", FadeIn(wn))
        self.clear_all()

        self.tests([("CPI of every test program is unchanged", "The cycles per instruction of every test program are unchanged. If the number goes up, a stall crept in."),
                    ("load then use, for lb lbu lh lhu lw, at every offset", "A load followed by its use, for all five kinds of load, and every byte offset."),
                    ("a taken branch right after a stall; a trap right after a load", "A taken branch right after a stall, and a trap right after a load. These test the bubble."),
                    ("Vivado: 32 block RAM tiles, few LUTs used as memory", "In Vivado's report: thirty-two block RAMs, and almost no lookup tables used as memory."),
                    ("timing: look at WNS, you have 2.695 ns to spare today", "And look at the timing. A block RAM's output is slower than a flip-flop, and your forwarding path starts there. You have two point seven nanoseconds to spare.")],
                   "This change touches the heart of the processor, so the tests are strict.")
        hn = self.table(["checked", "how"], [["behaviour", "simulation, all board programs"], ["maps to 32 block RAMs", "Yosys, an open source tool"], ["timing and Vivado", "not yet: your first build"]],
                        [4.2, 5.4], size=23, row_h=0.8, colors=[[None, GOOD], [None, GOOD], [None, ACCENT]]).move_to([0, 0, 0])
        self.say("One honest note. I checked the mapping to block RAM with an open source tool, and the behaviour in simulation. It has not been "
                 "built in Vivado. That first build is yours.", FadeIn(hn))
        self.clear_all()
        self.outro(["A read at the clock edge becomes a block RAM; a read without one becomes LUTs.",
                    "The register inside the RAM replaces InstrD and ReadDataW: no extra stall.",
                    "When ValidD is 0, decode sees zero: that makes the bubbles.",
                    "funct3 and the byte offset travel with the load into write back.",
                    "The second port of the data memory is reserved for DMA."],
                   next_title="the ADC, reading a voltage")
