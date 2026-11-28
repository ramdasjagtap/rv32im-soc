"""Course 5, lesson 3 - Zicsr: six instructions for a second register file."""
from t_common import *


def field_row(fields, cell=0.34, size=17, gap=0.12, label_size=15):
    """An instruction word split into fields.

    fields: list of (bits, label, color). Returns a VGroup with .boxes[i] (the bit cells of
    field i) and .labels[i] (the name under it)."""
    boxes, labels = VGroup(), VGroup()
    for bits_, lbl, col in fields:
        row = VGroup()
        for ch in bits_:
            sq = Square(cell, stroke_color=col, stroke_width=1.6, fill_color=BOX, fill_opacity=1)
            t = M(ch, size=size, color=FG).move_to(sq)
            row.add(VGroup(sq, t))
        row.arrange(RIGHT, buff=0)
        boxes.add(row)
    boxes.arrange(RIGHT, buff=gap)
    for row, (bits_, lbl, col) in zip(boxes, fields):
        t = T(lbl, size=label_size, color=col)
        if t.width > max(row.width, 0.9):
            t.scale_to_fit_width(max(row.width, 0.9))
        t.next_to(row, DOWN, buff=0.12)
        labels.add(t)
    g = VGroup(boxes, labels)
    g.boxes, g.labels = boxes, labels
    return g


def binstr(n, w):
    return format(n, f"0{w}b")


class T3_Zicsr(TLesson):
    lesson_id = "03"
    lesson_title = "Zicsr: six instructions for a second register file"
    video_name = "t3_zicsr"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("A second register file")
        self.badge("CSR")
        need = VGroup(*[M(n, size=24, color=CSR) for n in
                        ("mtvec", "mepc", "mcause", "mstatus", "mie", "mip")]) \
            .arrange(RIGHT, buff=0.55).next_to(self._title_mob, DOWN, buff=0.7)
        self.say("At the end of the last lesson we wrote a list. To take a trap, the hardware needs a place "
                 "to jump to, a place to remember where it was, a reason, and switches to turn interrupts on "
                 "and off.", LaggedStart(*[FadeIn(n, shift=DOWN * 0.2) for n in need], lag_ratio=0.15))
        why = bullet_list([
            "they control the CPU itself, not a device",
            "they must work even when memory is wrong",
            "read and change them in one instruction",
            "some may only be touched in machine mode",
        ], size=24).next_to(need, DOWN, buff=0.7)
        self.say("Why not simply put these at some memory address, like the UART? Four reasons. They "
                 "control the processor itself, so they belong inside the core, next to the program counter.",
                 FadeIn(why[0]))
        self.say("A trap handler must still find them when the program has broken its memory. They must "
                 "be read and changed in a single instruction, as we will see. And later, when there are "
                 "several privilege levels, the hardware must be able to forbid access.",
                 LaggedStart(*[FadeIn(w) for w in why[1:]], lag_ratio=0.3), run_time=2)
        name = T("control and status registers: CSRs", size=30, color=CSR, weight=BOLD) \
            .to_edge(DOWN, buff=0.7)
        self.say("RISC-V calls them control and status registers, CSRs. They form a second register file "
                 "next to x0 to x31, with its own addresses and its own six instructions. That small "
                 "extension is called Zicsr.", FadeIn(name, shift=UP * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The CSR address space")
        self.badge("CSR")
        intro = T("12-bit address: up to 4096 CSRs", size=28).next_to(self._title_mob, DOWN, buff=0.5)
        self.say("A CSR has a twelve bit address, room for four thousand and ninety six of them. The top "
                 "four bits of the address tell you two things about the register.", FadeIn(intro))

        def addr_row(value, y):
            b12 = binstr(value, 12)
            row = field_row([(b12[0:2], "bits 11-10\naccess", ACCENT), (b12[2:4], "bits 9-8\nprivilege", IRQ),
                             (b12[4:], "bits 7-0\nnumber", WIRE)], cell=0.62, size=26, label_size=17, gap=0.2)
            hexl = M(f"0x{value:03X}", size=30, color=CSR)
            g = VGroup(hexl, row).arrange(RIGHT, buff=0.6)
            g.move_to([0, y, 0])
            g.row = row
            return g

        a1 = addr_row(0x305, 1.1)
        m1 = T("mtvec:  00 = read/write,  11 = machine mode", size=22, color=FG).next_to(a1, DOWN, buff=0.25)
        self.say("Take 0x305, the address of mtvec. In binary: 00, 11, then 0000 0101.",
                 FadeIn(a1), extra=1.5)
        self.say("Bits eleven and ten are zero zero, so the register can be written. Any pattern except one "
                 "one means read and write. Bits nine and eight are one one: only machine mode, the "
                 "most privileged level, may touch it.",
                 Indicate(a1.row.boxes[0], color=ACCENT), Indicate(a1.row.boxes[1], color=IRQ), FadeIn(m1))
        a2 = addr_row(0xC00, -1.5)
        m2 = T("cycle:  11 = read-only,  00 = user mode may read it", size=22, color=FG) \
            .next_to(a2, DOWN, buff=0.25)
        self.say("Now 0xC00, the address of the cycle counter. Bits eleven and ten are one one: read-only. "
                 "Writing it is an error, an illegal instruction. Bits nine and eight are zero zero: even "
                 "user programs may read it.", FadeIn(a2), FadeIn(m2))
        self.say("So the hardware can check a CSR access from the address alone, without a table of "
                 "permissions. Keep that in mind for your own CSR unit: a write to an address that starts "
                 "with one one must trap.", Indicate(a2.row.boxes[0], color=EXC))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The encoding")
        self.badge("CSR")
        lay = field_row([("c" * 12, "csr address  [31:20]", CSR), ("s" * 5, "rs1 / uimm", ACCENT),
                         ("f" * 3, "funct3", GOOD), ("d" * 5, "rd", SC["WB"]),
                         ("1110011", "opcode SYSTEM", WIRE)], cell=0.34, size=15)
        # show the layout with plain cells: replace letters by blanks except the opcode
        for k in range(4):
            for cell in lay.boxes[k]:
                cell[1].set_opacity(0)
        lay.next_to(self._title_mob, DOWN, buff=0.55)
        self.say("All six CSR instructions share one format, the I-type format you already decode. The "
                 "opcode is 1110011, called SYSTEM. Where an add immediate keeps its constant, a CSR "
                 "instruction keeps the twelve bit CSR address.", FadeIn(lay))
        rows = [["001", "csrrw", "src", "register rs1"],
                ["010", "csrrs", "old  |  src", "register rs1"],
                ["011", "csrrc", "old  &  ~src", "register rs1"],
                ["101", "csrrwi", "src", "uimm, zero-extended"],
                ["110", "csrrsi", "old  |  src", "uimm, zero-extended"],
                ["111", "csrrci", "old  &  ~src", "uimm, zero-extended"]]
        tbl = self.table(["funct3", "instruction", "new CSR value", "src comes from"], rows,
                         [1.6, 2.2, 2.9, 3.6], size=21, mono_cols=(0, 1, 2), row_h=0.46)
        tbl.next_to(lay, DOWN, buff=0.45)
        self.note("| funct3 | instruction | new CSR value | src |\n|---|---|---|---|\n" +
                  "\n".join("| " + " | ".join(r) + " |" for r in rows))
        self.say("funct3 picks the operation. Read and write, read and set bits, read and clear bits.",
                 FadeIn(tbl.header), Create(tbl.rule), FadeIn(tbl.body[:3]))
        self.say("Then the same three again, with bit two of funct3 set. In these the rs1 field is not a "
                 "register number but a small constant from zero to thirty one, zero-extended. It is "
                 "called uimm.", FadeIn(tbl.body[3:]))
        f0 = T("funct3 = 000:  ecall, ebreak, mret  (lesson 4)", size=20, color=DIM).to_edge(DOWN, buff=0.35)
        self.say("And funct3 zero zero zero is not a CSR instruction at all: that is where ecall, ebreak "
                 "and mret live. We meet them in the next lesson.", FadeIn(f0))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("One atomic step")
        self.badge("CSR")
        st = VGroup(M("rd   <-  old value of the CSR", size=28, color=SC["WB"]),
                    M("CSR  <-  new value", size=28, color=CSR)).arrange(DOWN, buff=0.3, aligned_edge=LEFT)
        st.next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Every CSR instruction does two things in the same instruction. It copies the old value of "
                 "the CSR into rd, and it writes the new value into the CSR. Both happen, or neither.",
                 FadeIn(st[0]), FadeIn(st[1]))
        bad = self.code("csrr  t0, mie        # 1. read\n"
                        "ori   t0, t0, 0x80   # 2. set bit 7\n"
                        "csrw  mie, t0        # 3. write back", lang="asm", size=20, max_w=7.0, max_h=2.2)
        bad.next_to(st, DOWN, buff=0.5).to_edge(LEFT, buff=0.8)
        irq = VGroup(T("interrupt here:", size=20, color=IRQ),
                     T("the handler changes mie", size=20, color=IRQ)).arrange(DOWN, aligned_edge=LEFT, buff=0.08)
        irq.next_to(bad, RIGHT, buff=0.6)
        arr = Arrow(irq.get_left(), bad.get_right() + UP * 0.05, buff=0.1, color=IRQ, stroke_width=3)
        self.say("Why insist on one step? Set a single bit with three ordinary steps: read, OR, write back. "
                 "Now let an interrupt arrive in between, and let the handler change the same register. Step "
                 "three writes back the old copy, and the handler's change is lost.",
                 FadeIn(bad), FadeIn(irq), GrowArrow(arr))
        good = self.code("csrs  mie, t1        # one instruction: read, OR, write", lang="asm", size=20,
                         max_w=9.0, max_h=1.0)
        good.to_edge(DOWN, buff=0.5)
        self.say("With csrrs the read, the OR and the write are one instruction. An interrupt can come before "
                 "it or after it, never in the middle. This is the main reason the CSR instructions look the "
                 "way they do.", FadeIn(good))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The x0 rules")
        self.badge("CSR")
        rows = [["csrrs / csrrc,  rs1 = x0", "no CSR write", "a pure read"],
                ["csrrsi / csrrci,  uimm = 0", "no CSR write", "a pure read"],
                ["csrrw / csrrwi,  rd = x0", "no CSR read needed", "a pure write"]]
        tbl = self.table(["case", "rule", "used for"], rows, [5.2, 3.2, 2.6], size=22, row_h=0.6,
                         colors=[[None, ACCENT, DIM]] * 3)
        tbl.next_to(self._title_mob, DOWN, buff=0.7)
        self.say("Two rules involve the zero register, and they matter for your hardware.",
                 FadeIn(tbl.header), Create(tbl.rule))
        self.say("First: a csrrs or csrrc whose rs1 is x0 sets or clears no bits, and the specification says "
                 "it must not write the CSR at all. The same holds for the immediate forms when uimm is "
                 "zero. That is how a pure read is written.", FadeIn(tbl.body[0]), FadeIn(tbl.body[1]))
        self.say("Second: a csrrw whose rd is x0 does not need to read the CSR. For our registers reading has "
                 "no side effects, so this one costs you nothing.", FadeIn(tbl.body[2]))
        why = T("csrrs a0, cycle, x0  reads a read-only CSR:  no write, so no trap",
                size=22, color=ACCENT).next_to(tbl, DOWN, buff=0.7)
        self.say("Here is why the first rule is important. The cycle counter is read-only. Reading it uses "
                 "csrrs with rs1 equal to x0. If your hardware counted that as a write, every read of the "
                 "cycle counter would trap as an illegal instruction.", FadeIn(why))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Pseudo-instructions, and what gcc really makes")
        self.badge("PC TOOLS")
        ps = [["csrr  rd, csr", "csrrs  rd, csr, x0"],
              ["csrw  csr, rs", "csrrw  x0, csr, rs"],
              ["csrs  csr, rs", "csrrs  x0, csr, rs"],
              ["csrc  csr, rs", "csrrc  x0, csr, rs"],
              ["csrsi csr, 8", "csrrsi x0, csr, 8"],
              ["rdcycle rd", "csrrs  rd, cycle, x0"]]
        tbl = self.table(["you write", "the assembler makes"], ps, [4.2, 4.6], size=21, mono_cols=(0, 1),
                         row_h=0.46, colors=[[SW, FG]] * 6)
        tbl.next_to(self._title_mob, DOWN, buff=0.4)
        self.say("Nobody writes csrrs with x0 by hand. The assembler gives you short names. csrr reads, "
                 "csrw writes, csrs and csrc set and clear bits, rdcycle reads the cycle counter. Each one "
                 "is just one of the six instructions with x0 in the right place.",
                 FadeIn(tbl.header), Create(tbl.rule), LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.2),
                 run_time=2.5)
        self.clear_all(keep_title=True)
        self._badge = None
        self.badge("PC TOOLS")
        demo = dis_file("csr_demo.dis", "demo", words=True)
        lines = [f"{a:>2}: {w}  {i}" for a, w, i in demo]
        cd = self.code("\n".join(lines), lang="asm", size=19, max_w=9.5, max_h=3.8)
        cd.next_to(self._title_mob, DOWN, buff=0.35)
        self.note("From `data/csr_demo.dis` (gcc 13.2, -O2, -march=rv32im_zicsr), function `demo`:\n\n```\n" +
                  "\n".join(lines) + "\n```")
        self.say("Here is real output. This small C function, from the data folder of this course, sets "
                 "mtvec, enables the timer interrupt and global interrupts, executes an ecall, and reads the "
                 "cycle counter. gcc compiled it, and objdump shows every word.", FadeIn(cd))
        self.say("Look at the instruction at 0x34: csrrw zero, mtvec, a5. That is csrw. Its machine word is "
                 "0x30579073. Let us take it apart.", Create(self.mark(cd, "30579073")), extra=2.0)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Decoding 0x30579073")
        self.badge("CSR")
        w = 0x30579073
        b32 = binstr(w, 32)
        fr = field_row([(b32[0:12], "csr = 0x305  mtvec", CSR), (b32[12:17], "rs1 = 15  a5", ACCENT),
                        (b32[17:20], "001  csrrw", GOOD), (b32[20:25], "rd = 0  zero", SC["WB"]),
                        (b32[25:], "1110011  SYSTEM", WIRE)], cell=0.36, size=17, label_size=16)
        hexl = M("0x30579073", size=30, color=FG).next_to(self._title_mob, DOWN, buff=0.5)
        fr.next_to(hexl, DOWN, buff=0.5)
        self.say("Write the word in binary and cut it at the field borders.", FadeIn(hexl), FadeIn(fr.boxes))
        self.say("The lowest seven bits are 1110011: SYSTEM. funct3 is 001: csrrw. rd is zero, so nothing is "
                 "written to the register file.",
                 FadeIn(fr.labels[4]), FadeIn(fr.labels[2]), FadeIn(fr.labels[3]), extra=1.5)
        self.say("The rs1 field is 01111, fifteen, which is register a5. And the top twelve bits are 0011 0000 "
                 "0101: 0x305, mtvec. So: mtvec gets a5.", FadeIn(fr.labels[1]), FadeIn(fr.labels[0]), extra=2.0)
        w2 = 0xB0002573
        b2 = binstr(w2, 32)
        fr2 = field_row([(b2[0:12], "csr = 0xB00  mcycle", CSR), (b2[12:17], "rs1 = 0  x0", ACCENT),
                         (b2[17:20], "010  csrrs", GOOD), (b2[20:25], "rd = 10  a0", SC["WB"]),
                         (b2[25:], "1110011  SYSTEM", WIRE)], cell=0.36, size=17, label_size=16)
        hex2 = M("0xb0002573   csrrs a0, mcycle, zero", size=24, color=FG)
        VGroup(hex2, fr2).arrange(DOWN, buff=0.35).next_to(fr, DOWN, buff=0.55)
        self.say("One more, the last CSR instruction of the function: 0xb0002573. funct3 010, csrrs. rs1 is "
                 "x0, so by the rule we just learned there is no write. rd is a0, and the address is 0xB00, "
                 "mcycle. A pure read of the cycle counter into a0.", FadeIn(hex2), FadeIn(fr2), extra=5.0)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Telling the toolchain")
        self.badge("PC TOOLS")
        err = [l for l in data("rv32im_error.txt").splitlines() if l.strip()]
        t1 = self.terminal(["$ riscv64-unknown-elf-gcc -march=rv32im ... -c csr_demo.c"] + err, size=17)
        t1.next_to(self._title_mob, DOWN, buff=0.6)
        self.note("Compiling `data/csr_demo.c` with `-march=rv32im` (from `data/rv32im_error.txt`):\n\n```\n" +
                  "\n".join(err) + "\n```")
        self.say("One practical detail. Compile the same file with the architecture string we used so far, "
                 "R V 32 I M, and the assembler refuses.", FadeIn(t1))
        self.say("The CSR instructions are a separate extension, and recent versions of gcc want you to say "
                 "that you have it: extension Zicsr required.",
                 Create(SurroundingRectangle(t1.rows[-1], color=EXC, buff=0.06)))
        t2 = self.terminal(["$ MARCH=rv32im_zicsr sw/build.sh sw/examples/irq_echo.c"], size=18)
        t2.next_to(t1, DOWN, buff=0.6)
        self.say("So programs that use CSRs are built with the architecture string rv32im_zicsr. The build "
                 "script already takes it as the MARCH variable. Only the assembler's knowledge changes; "
                 "ordinary C code compiles exactly as before.", FadeIn(t2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Counters: mcycle and minstret")
        self.badge("CSR")
        rows = [["mcycle", "0xB00", "mcycleh", "0xB80", "clock cycles"],
                ["minstret", "0xB02", "minstreth", "0xB82", "completed instructions"],
                ["cycle", "0xC00", "cycleh", "0xC80", "read-only copy"],
                ["instret", "0xC02", "instreth", "0xC82", "read-only copy"]]
        tbl = self.table(["low half", "", "high half", "", "counts"], rows, [2.1, 1.3, 2.3, 1.3, 3.6],
                         size=21, mono_cols=(0, 1, 2, 3), row_h=0.5,
                         colors=[[CSR, DIM, CSR, DIM, FG]] * 4)
        tbl.next_to(self._title_mob, DOWN, buff=0.45)
        self.say("Two counters come with every RISC-V core. mcycle counts clock cycles, minstret counts "
                 "instructions that complete. Both are sixty four bits wide, so on a thirty two bit machine "
                 "each has a low half and a high half.", FadeIn(tbl.header), Create(tbl.rule),
                 FadeIn(tbl.body[:2]))
        self.say("Their read-only copies, cycle and instret, sit at the 0xC00 addresses. That is what "
                 "rdcycle reads. With them, a program on the board can finally measure itself.",
                 FadeIn(tbl.body[2:]))
        torn = self.code("again:\n"
                         "    csrr  a1, mcycleh    # high\n"
                         "    csrr  a0, mcycle     # low\n"
                         "    csrr  a2, mcycleh    # high again\n"
                         "    bne   a1, a2, again  # the low half wrapped: retry",
                         lang="asm", size=19, max_w=8.2, max_h=2.6)
        torn.next_to(tbl, DOWN, buff=0.4).to_edge(LEFT, buff=0.8)
        tnote = T("two reads, one\nmoving counter", size=20, color=ACCENT).next_to(torn, RIGHT, buff=0.6)
        self.note("Reading a 64-bit counter on RV32:\n\n```asm\nagain:\n    csrr  a1, mcycleh\n    csrr  a0, mcycle\n"
                  "    csrr  a2, mcycleh\n    bne   a1, a2, again\n```")
        self.say("Reading sixty four bits in two steps has a trap of its own. If the low half rolls over "
                 "between the two reads, you get a value that is wrong by four billion. The fix is to read the "
                 "high half, the low half, and the high half again, and to retry if the two high halves differ.",
                 FadeIn(torn), FadeIn(tnote))
        self.say("And one word in the definition of minstret deserves attention: completed. In your pipeline "
                 "a bubble, or an instruction flushed after a taken branch, has not completed. Lesson six "
                 "shows how the hardware tells the difference.", Indicate(tbl.body[1], color=ACCENT))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("A question for you")
        self.badge("YOUR DESIGN")
        ins = M("csrrs  t0, mscratch, x0", size=34, color=CSR).shift(UP * 1.2)
        opts = bullet_list(["Is the register file written? Which register, with what?",
                            "Is mscratch written?",
                            "Which bits of the instruction tell your decoder that?"], size=26) \
            .next_to(ins, DOWN, buff=0.7)
        self.say("A question for your own design. Your pipeline decodes csrrs t0, mscratch, x0.", FadeIn(ins))
        q = self.question("csrrs t0, mscratch, x0:  which register-file write and which CSR write happen?")
        self.say("Which register-file write happens, and which CSR write? And which bits of the instruction "
                 "does your decoder look at to know? Pause the video and answer it on paper.",
                 FadeIn(opts), FadeIn(q))
        self.pause(2.0)
        self.say("t0 gets the value of mscratch. mscratch is not written, because rs1 is x0. Your decoder "
                 "sees funct3 equal to 010 and an rs1 field of zero.",
                 Indicate(ins, color=ACCENT))
        self.clear_all()

        self.outro([
            "CSRs: a second register file with 12-bit addresses",
            "the top address bits say read-only or not, and the privilege level",
            "six instructions: write, set bits, clear bits, from a register or uimm",
            "rd gets the old value, the CSR the new one, in one atomic step",
            "csrrs and csrrc with rs1 equal to x0 do not write",
            "gcc needs the Zicsr extension in the architecture string",
            "mcycle and minstret: 64-bit counters, read in two halves",
        ], next_title="Machine mode and the trap CSRs")
