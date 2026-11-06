"""Course 3, lesson 8 - Verilog patterns, testing, and your steps."""
from m_common import *

MASK = 0xFFFFFFFF
MIN = 0x80000000


def s32(x):
    x &= MASK
    return x - (1 << 32) if x & MIN else x


def ref(op, a, b_):
    """RISC-V M semantics, used to compute the corner-case table shown on screen."""
    sa, sb = s32(a), s32(b_)
    if op == "mul":
        return (sa * sb) & MASK
    if op == "mulh":
        return ((sa * sb) >> 32) & MASK
    if op == "mulhsu":
        return ((sa * (b_ & MASK)) >> 32) & MASK
    if op == "mulhu":
        return (((a & MASK) * (b_ & MASK)) >> 32) & MASK
    if op in ("div", "rem"):
        if sb == 0:
            return MASK if op == "div" else a & MASK
        if sa == -(1 << 31) and sb == -1:
            return MIN if op == "div" else 0
        q = abs(sa) // abs(sb)
        q = -q if (sa < 0) != (sb < 0) else q
        return (q if op == "div" else sa - q * sb) & MASK
    if op in ("divu", "remu"):
        if b_ == 0:
            return MASK if op == "divu" else a & MASK
        return (a // b_) if op == "divu" else (a % b_)


CASES = [("div", 7, -2 & MASK, "rounds toward zero"), ("rem", -7 & MASK, 2, "sign of the dividend"),
         ("div", 5, 0, "divide by zero"), ("divu", 5, 0, "divide by zero"), ("rem", -5 & MASK, 0, "divide by zero"),
         ("div", MIN, MASK, "overflow"), ("rem", MIN, MASK, "overflow"),
         ("mulh", MIN, MIN, "most negative squared"), ("mulhu", MASK, MASK, "largest unsigned squared"),
         ("mulhsu", MASK, MASK, "-1 × 4,294,967,295")]


class M8_VerilogTesting(MLesson):
    lesson_id = "08"
    lesson_title = "Verilog patterns, testing, and your steps"
    video_name = "m8_verilog_testing"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("What you will write")
        files = [("muldiv.v", "the multiplier and the result select", MCAND),
                 ("divider.v", "the iterative divider with start / busy / done", MPLIER),
                 ("controller.v", "funct7 in, MulDiv out", SC["ID"]),
                 ("riscv.v", "regE_ctrl + 1 bit, hazard unit wiring", SC["EX"]),
                 ("datapath.v", "the units in EX, the result mux, new register ports", SC["EX"]),
                 ("hazard.v", "divStall, StallE, FlushM", BAD)]
        rows = VGroup()
        for f, what, c in files:
            rows.add(VGroup(M(f, size=24, color=c).move_to([-5.4, 0, 0], aligned_edge=LEFT),
                            T(what, size=22).move_to([-2.2, 0, 0], aligned_edge=LEFT)))
        rows.arrange(DOWN, buff=0.32, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("This last lesson is practical. Two new files, four small edits to files you already have. "
                 "As before, you write the RTL, and I write the testbenches.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in rows], lag_ratio=0.2), run_time=2.5)
        self.say("This lesson shows the Verilog patterns you will need, and skeletons with gaps for you to "
                 "fill. Not finished modules.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Pattern 1: signed multiply in Verilog")
        src = self.code("""// one extra bit on the left: the sign bit, or a zero
wire signed [32:0] a33 = { sign_a & a[31], a };
wire signed [32:0] b33 = { sign_b & b[31], b };

// one signed 33 x 33 multiply covers all four instructions
wire signed [65:0] p = a33 * b33;

// mul: p[31:0]     mulh, mulhsu, mulhu: p[63:32]
// sign_a, sign_b come from funct3 (lesson 2 table)""", lang="verilog", size=19, max_h=4.2)
        self.say("Pattern one is the thirty three bit trick from lesson two, written in Verilog. Extend each "
                 "operand by one bit, either its sign bit or a zero.", FadeIn(src))
        self.say("Declare both as signed, multiply once, and pick the half you need. Working out sign a and "
                 "sign b from funct3 is your job: look at the table in lesson two.",
                 Create(self.mark(src, "a33 * b33", color=ACCENT)))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The signedness trap")
        bad = self.code("""wire [31:0] a, b;
wire [63:0] p1 = $signed(a) * $signed(b);   // signed: OK
wire [63:0] p2 = $signed(a) * b;            // UNSIGNED! one unsigned operand
wire [63:0] p3 = a * b;                      // unsigned (fine for mulhu)""", lang="verilog", size=20, max_h=2.4)
        self.say("Verilog has one rule that catches everyone. An expression is signed only if all of its "
                 "operands are signed. Mix one unsigned operand in, and the whole multiply becomes unsigned, "
                 "silently.", FadeIn(bad))
        self.say("So the second line here is wrong for mulhsu, even though it looks right. That is exactly why "
                 "the thirty three bit version is easier: both operands are signed, always, and the extra bit "
                 "carries the meaning.", Create(self.mark(bad, "p2", color=BAD)))
        width = T("and: make the result wire wide enough; Verilog sizes the multiply by its context", size=22,
                  color=ACCENT).to_edge(DOWN, buff=0.8)
        self.say("A second trap: the width. Verilog computes a product only as wide as the place it goes to. "
                 "Assign a sixty four bit product to a thirty two bit wire, and the high half is simply gone.",
                 FadeIn(width))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Pattern 2: the divider skeleton")
        sk = self.code("""always @(posedge clk or posedge reset)
  if (reset) begin
    busy <= 0;  done <= 0;
  end else if (start) begin           // first cycle of a divide in EX
    // copy |a| and |b|, remember the signs, r <= 0, count <= 0
    busy <= 1;  done <= 0;
  end else if (busy) begin
    // one restoring step on {r, q}: shift left, compare r with d,
    // subtract and set the new quotient bit if it fits
    if (count == ____) begin  busy <= 0;  done <= 1;  end
    count <= count + 1;
  end else
    done <= 0;                          // done is a one-cycle pulse""", lang="verilog", size=18, max_h=5.4)
        self.note("Divider skeleton (fill in the gaps):\n\n```verilog\n" + "\n".join(sk.src_lines) + "\n```")
        self.say("Pattern two is the divider. It is the three-state machine from lesson three. Here is the "
                 "skeleton: reset, start, busy, and back to idle.", FadeIn(sk))
        self.say("On start, copy the operands and their signs. You learned in lesson seven why: the forwarded "
                 "values will be gone in the next cycle.", Create(self.mark(sk, "copy |a|", color=ACCENT)))
        self.say("While busy, do one restoring step per cycle. When the count reaches the end, set done for "
                 "exactly one cycle, and put the sign fix-up of lesson five in that last step.",
                 Create(self.mark_range(sk, "one restoring step", "count <= count", color=MPLIER)))
        self.say("And done must drop again in the next cycle. Otherwise a second divide right behind the first "
                 "would think it is already finished.", Create(self.mark(sk, "one-cycle pulse", color=BAD)))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Pattern 3: wiring it into the pipeline")
        wi = self.code("""// EX stage: pick the result
assign ExResultE = MulDivE ? (funct3E[2] ? DivResE : MulResE) : ALUResultE;

// the divider is in use
assign DivE     = MulDivE & funct3E[2];
assign DivStart = DivE & ~DivBusy & ~DivDone;

// hazard unit
assign divStall = DivE & ~DivDone;

// ID/EX can now hold:  floprc  ->  flopenrc
flopenrc #(175) regE(.clk(clk), .reset(reset), .en(~StallE), .clear(FlushE), ...);""",
                       lang="verilog", size=18, max_h=5.4)
        self.say("Pattern three is the glue, straight from the signal table of lesson seven. The result mux, "
                 "the DivE signal, the start condition, and the stall.", FadeIn(wi))
        self.say("Look at DivStart: a divide in execute, the divider not busy, and not just done. That makes "
                 "start a single pulse, even though DivE stays high for thirty four cycles.",
                 Create(self.mark(wi, "assign DivStart", color=ACCENT)))
        self.say("And the ID/EX registers change from floprc to flopenrc, with the enable driven by not "
                 "StallE. The EX/MEM registers change the same way, from flopr to floprc, with FlushM.",
                 Create(self.mark(wi, "flopenrc #(175)", color=MPLIER)))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Bugs to avoid")
        bugs = bullet_list([
            "one unsigned operand makes the whole multiply unsigned",
            "operands not copied at start: the divide uses stale values",
            "done stays high: the next divide never starts",
            "start every cycle while busy: the divide restarts forever",
            "funct7 check too loose: sub and sra (0100000) become M",
            "busy not reset: the CPU stalls forever after reset",
        ], size=24).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Here are the bugs that almost everyone hits once. Read them now, and you will recognise them "
                 "in the waveform later.", LaggedStart(*[FadeIn(b_, shift=RIGHT * 0.2) for b_ in bugs],
                                                     lag_ratio=0.3), run_time=3)
        self.say("The funct7 one is sneaky. If you only test bit zero, a sub or an sra still works. If you test "
                 "the wrong bit, your old programs break, so the old tests must keep passing.",
                 Indicate(bugs[4], color=ACCENT, scale_factor=1.02))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The corner cases the tests will check")
        data, cols = [], []
        for op, a, b_, why in CASES:
            data.append([op, grouped(a), grouped(b_), grouped(ref(op, a, b_)), why])
            cols.append([MPLIER if op[0] in "dr" else MCAND, None, None, GOOD, DIM])
        tbl = self.table(["op", "rs1", "rs2", "rd", "why"], data, [1.4, 2.6, 2.6, 2.6, 3.6], size=19,
                         colors=cols, mono_cols=(0, 1, 2, 3), row_h=0.47).next_to(self._title_mob, DOWN, buff=0.4)
        self.note("| op | rs1 | rs2 | rd | why |\n|---|---|---|---|---|\n"
                  + "\n".join("| " + " | ".join(r) + " |" for r in data))
        self.say("These are the corner cases from lessons two and five, with the exact answers. The unit test "
                 "checks all of them, plus a hundred thousand random operands against a reference model.",
                 FadeIn(tbl.header), Create(tbl.rule), LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.12),
                 run_time=3)
        self.say("Look at the divide by zero rows: all ones for the quotient, the dividend for the remainder, "
                 "whatever the sign. And minus two to the thirty one divided by minus one gives back minus two "
                 "to the thirty one.", *[Indicate(tbl.body[i], color=ACCENT, scale_factor=1.02) for i in (2, 3, 4, 5)])
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Four levels of testing")
        lv = [("1", "unit test: muldiv.v", "corner cases + 100,000 random values vs a reference model", MCAND),
              ("2", "unit test: divider.v", "start / busy / done timing, back-to-back divides", MPLIER),
              ("3", "assembly test in the pipeline", "every op, hazards around divides, self-checking", SC["EX"]),
              ("4", "your C programs, rv32im", "same output as the rv32i build on the single-cycle CPU", GOOD)]
        g = VGroup()
        for n, t, d, c in lv:
            g.add(VGroup(T(n, size=34, color=c, weight=BOLD),
                         VGroup(T(t, size=24, color=c), T(d, size=20, color=DIM)).arrange(DOWN, buff=0.1, aligned_edge=LEFT))
                  .arrange(RIGHT, buff=0.4))
        g.arrange(DOWN, buff=0.35, aligned_edge=LEFT).next_to(self._title_mob, DOWN, buff=0.5)
        self.say("Testing comes in four levels, from small to big, like in course one.", FadeIn(g[0]))
        self.say("First each new module on its own. Then a self-checking assembly program in the pipeline, "
                 "with divides next to loads, branches and dependent instructions.", FadeIn(g[1]), FadeIn(g[2]))
        self.say("And finally your C programs. The frozen single-cycle CPU has no M extension, so it cannot be "
                 "the reference directly. Instead, each program is built twice. The rv32i build runs on the "
                 "reference, the rv32im build runs on your CPU, and the console output and exit code must "
                 "match.", FadeIn(g[3]))
        term = self.terminal(["$ MARCH=rv32im sw/build.sh", "build/sw-rv32im/primes/prog.elf: .text 440 bytes, .rodata 38 bytes, ..."],
                             size=18).to_edge(DOWN, buff=0.4)
        self.say("The build script already knows how. MARCH equals RV32IM puts the M versions in their own "
                 "folder.", FadeIn(term))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Your steps")
        steps = [("7a", "muldiv.v, all 8 operations, combinational", "tb_muldiv passes"),
                 ("7b", "decode, regE_ctrl, result mux in EX", "C programs, rv32im, match"),
                 ("7c", "make syn-vivado", "see the 10.5 MHz yourself"),
                 ("7d", "divider.v + StallE / FlushM", "all tests pass, Fmax back up")]
        hdr = ["step", "you write", "done when"]
        tbl = self.table(hdr, [list(s_) for s_ in steps], [1.2, 6.9, 4.5], size=22,
                         colors=[[ACCENT, None, GOOD]] * 4, mono_cols=(0,), row_h=0.72).next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Here is the plan, in four steps. Step 7a: write muldiv dot v with all eight operations, "
                 "combinational for now, using Verilog's own divide. My testbench tells you when it is right.",
                 FadeIn(tbl.header), Create(tbl.rule), FadeIn(tbl.body[0]))
        self.say("Step 7b: connect it to the pipeline. When it works, your C programs built for RV32IM give the "
                 "same output as before, only much faster.", FadeIn(tbl.body[1]))
        self.say("Step 7c: synthesize it, and see the ten megahertz with your own eyes. Then step 7d: replace "
                 "the divide with the iterative divider and the stall. The clock comes back up, and every test "
                 "still passes.", FadeIn(tbl.body[2]), FadeIn(tbl.body[3]))
        why = T("correct first, fast second: each step is tested before the next", size=22, color=ACCENT) \
            .to_edge(DOWN, buff=0.6)
        self.say("Correct first, then fast. Each step is tested before the next one starts, exactly like the "
                 "pipeline in course one.", FadeIn(why))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The road from here")
        road = [("RV32IM", "this course", ACCENT), ("UART", "print over a real wire", SC["IF"]),
                ("interrupts", "timer and UART", SC["ID"]), ("boot", "load programs over UART", SC["MEM"]),
                ("branch prediction", "fewer flushes", SC["WB"])]
        boxes = VGroup(*[VGroup(block(a, 2.3, 0.85, color=c, size=19), T(s_, size=15, color=DIM)).arrange(DOWN, buff=0.12)
                         for a, s_, c in road]).arrange(RIGHT, buff=0.32)
        arrows = VGroup(*[Arrow(boxes[i][0].get_right(), boxes[i + 1][0].get_left(), buff=0.05, color=WIRE,
                                stroke_width=3, max_tip_length_to_length_ratio=0.35) for i in range(len(road) - 1)])
        self.say("And after that, the road continues. Your CPU will be a complete RV32IM core. Next comes the "
                 "UART, so that it can print over a real wire. Then interrupts, a boot loader, and finally "
                 "branch prediction.", LaggedStart(*[FadeIn(b_) for b_ in boxes], lag_ratio=0.25),
                 LaggedStart(*[GrowArrow(a_) for a_ in arrows], lag_ratio=0.25), run_time=3)
        self.say("That is the end of this course. Go back to any lesson whenever you need it. The reading "
                 "scripts have every table and every number. Good luck with step 7a.")
        self.clear_all()

        self.outro([
            "Multiply: one signed 33 × 33 product; beware mixed signedness and widths.",
            "Divider: IDLE / BUSY / DONE, copy operands on start, done is a one-cycle pulse.",
            "Glue: ExResultE mux, DivStart, divStall; flopenrc for ID/EX, floprc for EX/MEM.",
            "Tests: unit, divider timing, assembly in the pipeline, C rv32im vs rv32i.",
            "Steps 7a to 7d: correct first, then fast.",
        ])
