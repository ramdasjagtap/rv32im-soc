"""Course 5, lesson 7 - The hardware plan: modules and signals."""
from t_common import *


def code_lines(path, first, last):
    """Lines of a real file from the first line containing `first` to the next containing `last`."""
    ls = read(path).splitlines()
    a = next(i for i, l in enumerate(ls) if first in l)
    z = next(i for i, l in enumerate(ls) if last in l and i >= a)
    out = ls[a:z + 1]
    ind = min(len(l) - len(l.lstrip()) for l in out if l.strip())
    return "\n".join(l[ind:] for l in out)


def port_column(names, color, size=15, buff=0.13):
    return VGroup(*[M(n, size=size, color=color) for n in names]).arrange(DOWN, buff=buff, aligned_edge=LEFT)


class T7_HardwarePlan(TLesson):
    lesson_id = "07"
    lesson_title = "The hardware plan: modules and signals"
    video_name = "t7_hardware_plan"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("The new picture")
        self.badge("YOUR DESIGN")
        soc = Soc(scale=0.82, timer=True, irq=True)
        soc.all.shift(DOWN * 0.15)
        others = [m for m in soc.all if m is not soc.timer and m is not soc.irq_wires]
        self.say("Now we turn six lessons of ideas into a plan for your Verilog. This is your system on chip "
                 "at the end of step nine.", FadeIn(VGroup(*others)), run_time=1.5)
        self.say("One new device sits on the bus: a timer at address 0x1000_2000, right after the UART's page. "
                 "It holds mtime, which counts every clock, and mtimecmp, the alarm.",
                 FadeIn(soc.timer, scale=1.08))
        self.say("And two new wires run into the core. irq_timer comes from the timer. irq_ext comes from the "
                 "UART: it is simply rx_valid, the bit that says a byte has arrived. These two wires are the "
                 "interrupt pending bits. The core sees them in mip.",
                 LaggedStart(*[Create(w[0]) for w in soc.irq_wires], lag_ratio=0.4),
                 *[FadeIn(VGroup(w[1], w[2])) for w in soc.irq_wires], run_time=2)
        self.say("Everything else you have already built. The real work is inside the core.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Inside the core: what goes where")
        stg = VGroup(*[block(f"{s}\n{STAGE_NAME[s]}", 2.2, 1.0, color=SC[s], size=18) for s in STAGES]) \
            .arrange(RIGHT, buff=0.35).shift(UP * 1.75)
        notes = {
            "IF": ["PCNext: one more", "mux, last in line", "(mtvec or mepc)"],
            "ID": ["SYSTEM row in", "maindec, illegal", "instruction check"],
            "EX": ["csr.v", "the trap decision", "TrapE, MretGoE"],
            "MEM": ["FlushM also", "on TrapE"],
            "WB": ["ValidW counts", "minstret"],
        }
        cols = VGroup()
        for s, box in zip(STAGES, stg):
            c = VGroup(*[T(t, size=17, color=FG) for t in notes[s]]).arrange(DOWN, buff=0.1)
            c.next_to(box, DOWN, buff=0.35)
            cols.add(c)
        valid = T("a valid bit in every pipeline register:  ValidD, ValidE, ValidM, ValidW",
                  size=20, color=NEW).next_to(cols, DOWN, buff=0.9)
        regs = T("six new control bits through regE_ctrl:  CsrD, EcallD, EbreakD, MretD, IllegalD, ValidD",
                 size=20, color=NEW).next_to(valid, DOWN, buff=0.3)
        self.say("Here are your five stages, and what each one gains. Fetch gains nothing but one more input "
                 "on the next-PC mux: the handler address or the return address.",
                 FadeIn(stg), FadeIn(cols[0]))
        self.say("Decode learns to recognise the SYSTEM instructions, and to say: this word is not an "
                 "instruction at all.", FadeIn(cols[1]))
        self.say("Execute is where almost everything happens. The CSR file lives here, and here the decision "
                 "is made: take a trap, return from one, or carry on.", FadeIn(cols[2]),
                 Indicate(stg[2], color=SC["EX"], scale_factor=1.06))
        self.say("Memory and write back change very little.", FadeIn(cols[3]), FadeIn(cols[4]))
        self.say("Two things run through all of it: a valid bit in every pipeline register, and six new control "
                 "bits that carry what decode found to execute.",
                 FadeIn(valid), FadeIn(regs))
        self.note("| stage | what changes |\n|---|---|\n| IF | PCNext gets one more mux, last in line (mtvec or mepc) |\n"
                  "| ID | SYSTEM row in maindec, illegal-instruction check |\n| EX | csr.v, the trap decision (TrapE, MretGoE) |\n"
                  "| MEM | FlushM also on TrapE |\n| WB | ValidW counts minstret |")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Decode: the SYSTEM row")
        self.badge("HARDWARE")
        src = self.code(code_lines("code/maindec.v", "default: begin", "end"), lang="verilog", size=19, max_h=1.6)
        cap = T("code/maindec.v today: opcode 1110011 lands here", size=18, color=DIM).next_to(src, DOWN, buff=0.15)
        self.say("Start where the instruction first becomes meaningful: decode. This is the default row of your "
                 "main decoder. Any opcode it does not know lands here, and that includes 1110011, the SYSTEM "
                 "opcode. Every control signal is zero, so today a CSR instruction does nothing at all.",
                 FadeIn(src), FadeIn(cap))
        tbl = self.table(["new signal", "is 1 when the word in ID is", "why EX needs it"],
                         [["CsrD", "opcode 1110011, funct3 not 000", "read and write a CSR"],
                          ["EcallD", "exactly 0x00000073", "trap, mcause 11"],
                          ["EbreakD", "exactly 0x00100073", "trap, mcause 3"],
                          ["MretD", "exactly 0x30200073", "return: PC gets mepc"],
                          ["IllegalD", "not a legal encoding", "trap, mcause 2"]],
                         [2.0, 5.0, 4.4], size=18, mono_cols=(0,), row_h=0.48)
        tbl.next_to(cap, DOWN, buff=0.4)
        self.say("Decode produces five new signals. CsrD for the six CSR instructions. EcallD, EbreakD and MretD, "
                 "each a single exact 32-bit pattern. And IllegalD, for any word that is not a legal instruction.",
                 FadeIn(tbl.header), FadeIn(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.3), run_time=2)
        rw = T("a CSR instruction writes rd:  RegWrite = 1, result taken from ExResultE",
               size=19, color=ACCENT).to_edge(DOWN, buff=0.4)
        self.say("One detail for the main decoder row itself. A CSR instruction writes its old value into rd, so "
                 "RegWrite must be one. The value will come out of execute like an ALU result, so the result "
                 "source stays the ALU path.", FadeIn(rw))
        self.say("Whether this is a new row in maindec or a small module beside it is your choice. Either way: "
                 "five bits, ready for the ID to EX register.")
        self.note("New decode outputs: `CsrD` (SYSTEM opcode, funct3 != 000), `EcallD` (0x00000073), "
                  "`EbreakD` (0x00100073), `MretD` (0x30200073), `IllegalD` (not a legal encoding). "
                  "A CSR instruction sets RegWrite; its value comes from ExResultE.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Valid bits through the pipeline")
        regs = VGroup()
        names = ["regD", "regE", "regM", "regW"]
        vn = ["ValidD", "ValidE", "ValidM", "ValidW"]
        for i, n in enumerate(names):
            r = Rectangle(width=0.32, height=3.0, stroke_color=ACCENT, stroke_width=2.5,
                          fill_color="#3a3320", fill_opacity=1)
            r.move_to([-4.5 + i * 3.0, 0.2, 0])
            lab = M(n, size=17, color=ACCENT).next_to(r, UP, buff=0.12)
            bit = Square(0.32, stroke_color=NEW, stroke_width=2.5, fill_color=NEW, fill_opacity=0.35) \
                .move_to(r.get_bottom() + UP * 0.35)
            bl = M(vn[i], size=15, color=NEW).next_to(bit, DOWN, buff=0.12)
            regs.add(VGroup(r, lab, bit, bl))
        arrows = VGroup(*[Arrow(regs[i][2].get_right(), regs[i + 1][2].get_left(), buff=0.08, stroke_width=3,
                                color=NEW, max_tip_length_to_length_ratio=0.08) for i in range(3)])
        one = M("1", size=22, color=NEW).next_to(regs[0][2], LEFT, buff=0.7)
        oarr = Arrow(one.get_right(), regs[0][2].get_left(), buff=0.08, stroke_width=3, color=NEW,
                     max_tip_length_to_length_ratio=0.2)
        self.say("Lesson six showed why every stage needs a valid bit. A bubble has no program counter, so an "
                 "interrupt must never pick a bubble as its victim.", FadeIn(regs))
        self.say("The bit enters at the IF to ID register as a constant one. It travels with the instruction, "
                 "and every flush clears it, exactly like the other control bits. A stall holds it, exactly "
                 "like the other control bits.", FadeIn(one), Create(oarr), LaggedStart(*[Create(a) for a in arrows],
                                                                                        lag_ratio=0.3), run_time=2)
        uses = VGroup(T("ValidE: may an interrupt take this instruction? Does a trap count?", size=19),
                      T("ValidW: did a real instruction just complete? Count it in minstret.", size=19)) \
            .arrange(DOWN, buff=0.2, aligned_edge=LEFT).to_edge(DOWN, buff=0.5)
        self.say("Two of them are used. ValidE gates every trap decision in execute. ValidW tells minstret that a "
                 "real instruction has just completed. The other two simply carry the bit along.", FadeIn(uses),
                 Indicate(regs[1][2], color=NEW), Indicate(regs[3][2], color=NEW))
        self.play(FadeOut(uses), run_time=0.4)
        self.say("A question to keep in mind for later. Your IF to ID register is a flopenrc. What happens when "
                 "stall and flush arrive in the same cycle? Look at the code, it matters in a moment.",
                 FadeIn(self.question("Your regD is a flopenrc. What does it do when StallD and FlushD are both 1?")),
                 extra=1.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("csr.v: the ports")
        self.badge("YOUR DESIGN")
        box = Rectangle(width=2.6, height=5.4, stroke_color=CSR, stroke_width=3, fill_color=BOX,
                        fill_opacity=1).move_to([0.4, -0.35, 0])
        bt = M("csr.v", size=24, color=CSR).move_to(box.get_top() + DOWN * 0.4)
        bs = T("in EX", size=17, color=DIM).next_to(bt, DOWN, buff=0.1)
        groups = [
            ("from decode (regE_ctrl)", ["ValidE", "CsrE", "EcallE", "EbreakE", "MretE", "IllegalE", "funct3E"]),
            ("operands", ["ImmExtE[11:0]  address", "Rs1E      uimm", "SrcA      rs1, forwarded", "PCE"]),
            ("status", ["DivE", "irq_timer", "irq_ext", "ValidW"]),
        ]
        left = VGroup()
        for hdr, ps in groups:
            h = T(hdr, size=15, color=DIM)
            c = port_column(ps, FG, size=15, buff=0.09)
            left.add(VGroup(h, c).arrange(DOWN, buff=0.08, aligned_edge=LEFT))
        left.arrange(DOWN, buff=0.2, aligned_edge=LEFT).next_to(box, LEFT, buff=1.1)
        left.align_to(box, UP).shift(DOWN * 0.1)
        larr = VGroup()
        for g in left:
            for p in g[1]:
                larr.add(Arrow([left.get_right()[0] + 0.05, p.get_y(), 0], [box.get_left()[0], p.get_y(), 0],
                               buff=0.02, stroke_width=1.8, color=WIRE, max_tip_length_to_length_ratio=0.15))
        outs = [("rdata", "to the ExResultE mux"), ("TrapE", "to hazard and the PC mux"),
                ("MretGoE", "to hazard and the PC mux"), ("mtvec", "to the PC mux"), ("mepc", "to the PC mux")]
        right = VGroup(*[VGroup(M(n, size=17, color=ACCENT), T(w, size=15, color=DIM)).arrange(RIGHT, buff=0.2)
                         for n, w in outs]).arrange(DOWN, buff=0.45, aligned_edge=LEFT)
        right.next_to(box, RIGHT, buff=1.0)
        rarr = VGroup(*[Arrow([box.get_right()[0], r.get_y(), 0], [r.get_left()[0] - 0.05, r.get_y(), 0],
                              buff=0.02, stroke_width=2.2, color=ACCENT, max_tip_length_to_length_ratio=0.15)
                        for r in right])
        self.say("Now the new module. I suggest one file, csr.v, placed in execute. Here are its ports. Not its "
                 "insides: those are yours.", FadeIn(box), FadeIn(bt), FadeIn(bs))
        self.say("First, what decode found. The valid bit, the five instruction flags, and funct3, which picks "
                 "between read-write, set and clear, and between a register and an immediate.",
                 FadeIn(left[0]), *[Create(a) for a in larr[:7]], run_time=1.5)
        self.say("Then the operands. The CSR address is the immediate field, which your extend unit already "
                 "produces as an I-type immediate: take the low twelve bits of ImmExtE. "
                 "Rs1E doubles as the five-bit immediate. SrcA is rs1 after the forwarding mux, so a value "
                 "computed one instruction earlier is the right one. And PCE, which becomes mepc.",
                 FadeIn(left[1]), *[Create(a) for a in larr[7:11]], run_time=1.5)
        self.say("Last, the status inputs. DivE, because we do not interrupt a divide. The two interrupt lines. "
                 "And ValidW, to count completed instructions.",
                 FadeIn(left[2]), *[Create(a) for a in larr[11:]], run_time=1.5)
        self.say("Out come five signals. The value read, which goes into the result mux. TrapE and MretGoE, "
                 "which tell the hazard unit and the PC what to do. And mtvec and mepc, the two addresses the PC "
                 "may need.", LaggedStart(*[FadeIn(r) for r in right], lag_ratio=0.2),
                 LaggedStart(*[Create(a) for a in rarr], lag_ratio=0.2), run_time=2)
        self.note("**csr.v ports** (in EX). Inputs: `clk, reset`; from regE_ctrl `ValidE, CsrE, EcallE, EbreakE, "
                  "MretE, IllegalE, funct3E`; operands `ImmExtE[11:0]` (CSR address), `Rs1E` (uimm), `SrcA` "
                  "(rs1 after forwarding), `PCE`; status `DivE, irq_timer, irq_ext, ValidW`. "
                  "Outputs: `rdata` (to the ExResultE mux), `TrapE`, `MretGoE` (to hazard and the PC mux), "
                  "`mtvec`, `mepc` (to the PC mux).")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The equations")
        self.badge("YOUR DESIGN")
        eqs = [
            ("exception", "= ValidE & (IllegalE | EcallE | EbreakE | BadCsrE)", EXC),
            ("interrupt", "= ValidE & MIE & ((mie & mip) != 0) & ~DivE", IRQ),
            ("TrapE    ", "= exception | interrupt", ACCENT),
            ("MretGoE  ", "= ValidE & MretE & ~TrapE", ACCENT),
            ("csr_we   ", "= ValidE & CsrE & ~TrapE & (csrrw | rs1 field != 0)", CSR),
        ]
        rows = VGroup(*[VGroup(M(a, size=20, color=c), M(b, size=20, color=FG)).arrange(RIGHT, buff=0.2)
                        for a, b, c in eqs]).arrange(DOWN, buff=0.32, aligned_edge=LEFT)
        rows.next_to(self._title_mob, DOWN, buff=0.55)
        if rows.width > 13:
            rows.scale_to_fit_width(13)
        self.say("Inside csr.v, five equations decide everything. Each one is a sentence you already know.",
                 FadeIn(rows[0][0]), FadeIn(rows[1][0]), FadeIn(rows[2][0]), FadeIn(rows[3][0]), FadeIn(rows[4][0]))
        self.say("An exception: a valid instruction in execute that is illegal, an ecall, an ebreak, or a CSR "
                 "instruction with a bad address. Bad means: no such CSR, or a write to a read-only one, whose "
                 "address starts with two ones.", FadeIn(rows[0][1]))
        self.say("An interrupt: a valid instruction to take as the victim, the global enable MIE, at least one "
                 "line that is both pending and enabled, and no divide in execute.", FadeIn(rows[1][1]))
        self.say("A trap is either of the two. Return from a trap happens when mret is valid in execute, and "
                 "no trap wins over it.", FadeIn(rows[2][1]), FadeIn(rows[3][1]))
        self.say("And a CSR is written only by a valid CSR instruction that is not being trapped, and that really "
                 "writes: csrrw always, set and clear only when the rs1 field is not zero.", FadeIn(rows[4][1]))
        nv = self.table(["funct3[1:0]", "instruction", "new CSR value"],
                        [["01", "csrrw, csrrwi", "src"], ["10", "csrrs, csrrsi", "old | src"],
                         ["11", "csrrc, csrrci", "old & ~src"]],
                        [2.4, 3.2, 3.0], size=18, mono_cols=(0, 1, 2), row_h=0.45)
        srcl = M("src = funct3E[2] ? {27'b0, Rs1E} : SrcA", size=18, color=FG)
        pri = T("one register, one edge: trap entry first, else mret, else the CSR write", size=18, color=ACCENT)
        VGroup(nv, srcl, pri).arrange(DOWN, buff=0.3).next_to(rows, DOWN, buff=0.45)
        self.say("The value written depends on funct3. Bit two chooses the source: the forwarded register, or the "
                 "five-bit immediate. The low two bits choose: write it, set those bits, or clear those bits.",
                 FadeIn(nv), FadeIn(srcl))
        self.say("When several updates meet on one clock edge, use a fixed order: trap entry, otherwise mret, "
                 "otherwise the CSR write.", FadeIn(pri))
        self.note("```\nexception = ValidE & (IllegalE | EcallE | EbreakE | BadCsrE)\n"
                  "interrupt = ValidE & MIE & ((mie & mip) != 0) & ~DivE\nTrapE     = exception | interrupt\n"
                  "MretGoE   = ValidE & MretE & ~TrapE\ncsr_we    = ValidE & CsrE & ~TrapE & (csrrw | rs1 field != 0)\n"
                  "src       = funct3E[2] ? {27'b0, Rs1E} : SrcA\n"
                  "new value: 01 -> src, 10 -> old | src, 11 -> old & ~src\n```\n"
                  "BadCsrE: unknown address, or a write to a read-only CSR (address bits 11:10 = 11). "
                  "Priority on one clock edge: trap entry, else mret, else the CSR write.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Datapath: two muxes")
        self.badge("HARDWARE")
        today = self.code(code_lines("code/datapath.v", "assign PCNext", "assign PCNext") + "\n" +
                          code_lines("code/datapath.v", "assign ExResultE", "assign ExResultE"),
                          lang="verilog", size=18, max_h=1.2)
        tl = T("code/datapath.v today", size=17, color=DIM).next_to(today, DOWN, buff=0.12)
        self.say("Only two lines of your datapath change. Here they are as they are today: the next-PC choice, "
                 "and the result of execute.", FadeIn(today), FadeIn(tl))
        new = self.code("assign PCNext    = Redirect ? RedirectPC :\n"
                        "                   Jalr ? {ALUResultE[31:1],1'b0} : PCBranch;\n"
                        "// RedirectPC = TrapE ? mtvec : mepc,   Redirect = TrapE | MretGoE\n\n"
                        "assign ExResultE = CsrE ? CsrRdataE :\n"
                        "                   MulDivE ? (funct3E[2] ? DivResE : MdResultE) : ALUResultE;",
                        lang="verilog", size=18, max_h=2.6)
        new.next_to(tl, DOWN, buff=0.45)
        nl = T("new: one input more on each", size=17, color=NEW).next_to(new, DOWN, buff=0.12)
        self.say("The next PC gets one more choice, and it must be the last one in line, the one that wins. A "
                 "trap sends the PC to mtvec, a return sends it to mepc. Whatever a branch or jalr in execute "
                 "wanted is overruled.", FadeIn(new), FadeIn(nl), run_time=1.5)
        self.say("And the execute result gets the CSR value as one more input. From there it travels exactly "
                 "like an ALU result: into the EX to MEM register, through the forwarding path, and into rd at "
                 "write back. No new forwarding wires at all.", Create(self.mark_range(new, "assign ExResultE", "MulDivE ?", color=CSR)))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Hazard unit: redirect wins")
        old = self.code(code_lines("code/hazard.v", "assign FlushE", "assign FlushM"), lang="verilog", size=18,
                        max_h=2.4, max_w=5.6)
        old.to_edge(LEFT, buff=0.5).shift(DOWN * 0.1)
        ol = T("code/hazard.v today", size=16, color=DIM).next_to(old, DOWN, buff=0.12)
        new = self.code("assign Redirect = TrapE | MretGoE;\n\nassign FlushD = PCSrcE | Redirect;\n"
                        "assign FlushE = lwStall | PCSrcE | Redirect;\n\n"
                        "assign StallF = (lwStall | divStall) & ~Redirect;\n"
                        "assign StallD = (lwStall | divStall) & ~Redirect;\n\nassign StallE = divStall;\n\n"
                        "assign FlushM = divStall | TrapE;", lang="verilog", size=18, max_h=4.2, max_w=6.9)
        new.next_to(old, RIGHT, buff=0.5).align_to(old, UP)
        nl = T("new", size=16, color=NEW).next_to(new, DOWN, buff=0.12)
        self.say("The hazard unit. On the left, your assignments today. On the right, the new ones. Call a trap "
                 "or a return a redirect.", FadeIn(old), FadeIn(ol), FadeIn(new), FadeIn(nl))
        self.say("A redirect flushes decode and execute, the younger instructions, exactly like a taken branch.",
                 Create(self.mark_range(new, "FlushD", "FlushE", color=ACCENT)))
        self.say("A redirect also beats a stall. Remember the flopenrc question: when enable is zero, clear does "
                 "nothing. If a load-use stall froze the PC and regD while a trap arrived, the PC would not load "
                 "mtvec and the wrong instruction would stay in decode. So stalls only act when there is no "
                 "redirect.", Create(self.mark_range(new, "StallF", "StallD", color=ACCENT)))
        self.say("And a trap clears the EX to MEM register. The victim of an interrupt may be a store: it must not "
                 "reach memory. An mret does not need this. It travels on harmlessly and counts as completed.",
                 Create(self.mark(new, "FlushM", color=EXC)))
        self.note("```\nRedirect = TrapE | MretGoE\nFlushD = PCSrcE | Redirect\nFlushE = lwStall | PCSrcE | Redirect\n"
                  "StallF = (lwStall | divStall) & ~Redirect\nStallD = (lwStall | divStall) & ~Redirect\n"
                  "StallE = divStall\nFlushM = divStall | TrapE\n```")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Which words are illegal?")
        self.badge("EXCEPTION")
        tbl = self.table(["opcode", "what", "legal when"],
                         [["0000011", "load", "always"], ["0100011", "store", "always"],
                          ["1100011", "branch", "always"], ["0010011", "ALU immediate", "always"],
                          ["1101111, 1100111", "jal, jalr", "always"], ["0110111, 0010111", "lui, auipc", "always"],
                          ["0001111", "fence", "always (acts as a nop)"],
                          ["0110011", "R-type, M", "funct7 is 0000000, 0100000 or 0000001"],
                          ["1110011", "SYSTEM", "a CSR funct3, or ecall, ebreak, mret, wfi"],
                          ["anything else", "", "illegal"]],
                         [3.2, 2.6, 6.4], size=18, mono_cols=(0,), row_h=0.44)
        tbl.next_to(self._title_mob, DOWN, buff=0.45)
        self.say("Now IllegalD. The rule is a whitelist: an encoding is legal only if your CPU implements it. "
                 "Here is the list, opcode by opcode.", FadeIn(tbl.header), FadeIn(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body[:7]], lag_ratio=0.15), run_time=2)
        self.say("Register-register instructions also check funct7: base, subtract and shift-arithmetic, or the "
                 "M extension. SYSTEM is legal only for what we implement. wfi, wait for interrupt, may simply "
                 "act as a nop, which the specification allows.", FadeIn(tbl.body[7]), FadeIn(tbl.body[8]))
        ex = T("0x00000000 and 0xFFFFFFFF: both trap with mcause 2", size=20, color=EXC).to_edge(DOWN, buff=0.35)
        self.say("Everything else traps. In particular the two words you meet most when something goes wrong: all "
                 "zeros, which is erased or uninitialised memory, and all ones. Gap two from lesson one is now "
                 "closed.", FadeIn(tbl.body[9]), FadeIn(ex))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The timer and the decoder")
        self.badge("YOUR DESIGN")
        mm = self.table(["address", "register", "access"],
                        [["0x1000_2000", "mtime, low half", "read"], ["0x1000_2004", "mtime, high half", "read"],
                         ["0x1000_2008", "mtimecmp, low half", "read, write"],
                         ["0x1000_200C", "mtimecmp, high half", "read, write"]],
                        [2.6, 3.4, 2.0], size=18, mono_cols=(0,), row_h=0.44)
        mm.next_to(self._title_mob, DOWN, buff=0.45).to_edge(LEFT, buff=0.6)
        tp = VGroup(T("timer.v ports", size=18, color=NEW),
                    port_column(["clk, reset", "sel = is_timer", "we = MemWrite", "addr[3:0], wdata",
                                 "rdata  -> ReadData mux", "irq    -> irq_timer"], FG, size=16, buff=0.1)) \
            .arrange(DOWN, buff=0.15, aligned_edge=LEFT)
        tp.next_to(mm, RIGHT, buff=0.8).align_to(mm, UP)
        rule = VGroup(M("irq = (mtime >= mtimecmp)", size=18, color=IRQ),
                      T("mtimecmp resets to all ones: no interrupt until software sets it", size=17, color=FG)) \
            .arrange(DOWN, buff=0.12, aligned_edge=LEFT).next_to(mm, DOWN, buff=0.35).align_to(mm, LEFT)
        self.say("The timer is the simplest of the new pieces. Four words on the bus: the two halves of mtime, "
                 "and the two halves of mtimecmp.", FadeIn(mm))
        self.say("Its ports look just like your UART's. Select, write enable, a small address, data in and out. "
                 "Plus one output, the interrupt line.", FadeIn(tp))
        self.say("The interrupt is a single comparison: mtime greater than or equal to mtimecmp. Reset mtimecmp "
                 "to all ones, so nothing fires before the software has set an alarm.", FadeIn(rule))
        dec = self.code(code_lines("code/addr_decoder.v", "assign is_io", "assign is_uart") +
                        "\n// new:\nassign is_timer = (addr[31:12] == 20'h10002);   // and is_io must exclude it",
                        lang="verilog", size=16, max_h=1.5)
        dec.next_to(rule, DOWN, buff=0.55).set_x(0)
        self.say("Finally the address decoder. Today is_io takes everything in the 0x1000 range except the UART. "
                 "Add is_timer for the next page, take it out of is_io, and give the read-data mux in soc.v one "
                 "more input.", FadeIn(dec))
        self.say("One warning: the existing decoder test still expects 0x1000_2000 to be plain input output. "
                 "It will be updated with the timer step.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Think")
        self.badge(None)
        q = self.question("Why must the CSR write be blocked when TrapE is 1?", size=28)
        q.move_to(UP * 0.8)
        ex = self.code("    csrrw t0, mscratch, t1      # an interrupt picks this one as its victim",
                       lang="asm", size=19, max_h=0.8)
        ex.next_to(q, DOWN, buff=0.6)
        self.say("Before we finish, one question. Why must the CSR write be blocked when TrapE is one? Picture an "
                 "interrupt that picks a csrrw as its victim. Pause the video and think.", FadeIn(q), FadeIn(ex),
                 extra=2.5)
        ans = T("The victim runs again after mret. Had it written, rd would read the new value, not the old one,\n"
                "and the trap entry and the CSR write would fight over the same registers on one edge.",
                size=19, color=GOOD).next_to(ex, DOWN, buff=0.6)
        self.say("The victim did not run. After mret it runs again, from the start. If the first attempt had "
                 "already written the CSR, the second attempt would read the new value into rd, not the old one. "
                 "An instruction that did not run must leave no trace.", FadeIn(ans))
        self.clear_all()

        self.outro([
            "New outside the core: timer.v at 0x1000_2000 and two interrupt lines",
            "Decode: CsrD, EcallD, EbreakD, MretD, IllegalD, and a valid bit",
            "csr.v in EX: five equations decide trap, return and CSR write",
            "Datapath: one more input on PCNext (last in line) and on ExResultE",
            "Hazard: redirect flushes D and E, beats stalls; a trap also flushes M",
        ], next_title="Testing, the board demo, and your steps")
