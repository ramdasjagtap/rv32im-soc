"""Course 3, lesson 3 - Shift-and-add and array multipliers."""
from m_common import *

A, B, N = 0b1011, 0b1101, 4      # 11 x 13 = 143, used all through the lesson


def simple_trace():
    """Textbook version: 2n-bit multiplicand shifts left, multiplier shifts right."""
    P, Mc, Q = 0, A, B
    rows = [("start", "", b(P, 8), b(Mc, 8), b(Q, 4))]
    for c in range(1, N + 1):
        add = Q & 1
        if add:
            P = (P + Mc) & 0xFF
        Mc, Q = (Mc << 1) & 0xFF, Q >> 1
        rows.append((str(c), "add" if add else "no add", b(P, 8), b(Mc, 8), b(Q, 4)))
    return rows


def smart_trace():
    """Refined version: product register = {hi, lo}, lo starts as the multiplier."""
    hi, lo = 0, B
    rows = [("start", "", b(hi, 4), b(lo, 4))]
    for c in range(1, N + 1):
        add = lo & 1
        s = hi + (A if add else 0)          # n+1 bits: carry out of the adder
        carry, hi = s >> N, s & 0xF
        both = (carry << (2 * N)) | (hi << N) | lo
        both >>= 1
        hi, lo = both >> N, both & 0xF
        rows.append((str(c), "add" if add else "no add", b(hi, 4), b(lo, 4)))
    return rows


class M3_SimpleMultipliers(MLesson):
    lesson_id = "03"
    lesson_title = "Shift-and-add and array multipliers"
    video_name = "m3_simple_multipliers"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Idea 1: one partial product per clock")
        mc = block("multiplicand\n(shifts left)", 3.0, 1.0, color=MCAND, size=19).move_to([-4.0, 1.6, 0])
        mq = block("multiplier\n(shifts right)", 3.0, 1.0, color=MPLIER, size=19).move_to([4.0, 1.6, 0])
        add = alu_shape(1.5, 0.9, "+", size=26).move_to([-1.2, -0.1, 0])
        pr = block("product", 3.0, 1.0, color=PROD, size=21).move_to([2.2, -0.1, 0])
        ctl = block("control:\ncounter + FSM", 2.6, 1.0, color=ACCENT, size=18).move_to([4.0, -2.2, 0])
        ws = VGroup(
            wire((-4.0, 1.1), (-4.0, 0.3), (-1.65, 0.3)),                         # multiplicand -> adder
            wire((2.2, -0.6), (2.2, -1.3), (-2.3, -1.3), (-2.3, -0.5), (-1.65, -0.5)),  # product -> adder
            wire((-0.75, -0.1), (0.7, -0.1)),                                     # adder -> product
            wire((4.0, 1.1), (4.0, -1.7)),                                        # multiplier LSB -> control
        )
        lsb = T("lowest bit", size=16, color=MPLIER).next_to(ws[3], RIGHT, buff=0.1).shift(UP * 0.4)
        en = DashedLine(ctl.get_left(), [2.2, -1.75, 0], color=ACCENT).add_tip(tip_length=0.15)
        enl = T("add or not", size=16, color=ACCENT).next_to(en, DOWN, buff=0.08)
        self.say("Adding all the partial products at once needs a lot of hardware. The cheapest "
                 "multiplier does the opposite: it handles one partial product per clock cycle, with "
                 "a single adder.", FadeIn(add), FadeIn(pr), Create(ws[1]), Create(ws[2]), run_time=1.5)
        self.say("A register holds the multiplicand. Every cycle it shifts one place to the left, so it "
                 "is always lined up with the next partial product.", FadeIn(mc), Create(ws[0]))
        self.say("Another register holds the multiplier and shifts right. Its lowest bit decides: add "
                 "the multiplicand to the product this cycle, or not.", FadeIn(mq), Create(ws[3]), FadeIn(lsb))
        self.say("A small control unit counts the cycles and stops after n of them. That is the whole "
                 "machine.", FadeIn(ctl), Create(en), FadeIn(enl))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step by step: 1011 × 1101")
        tr = simple_trace()
        hdr = ["cycle", "multiplier bit", "product", "multiplicand", "multiplier"]
        colors = [[None, GOOD if r[1] == "add" else DIM, PROD, MCAND, MPLIER] for r in tr]
        tbl = self.table(hdr, [list(r) for r in tr], [1.3, 2.4, 2.6, 2.6, 2.0], size=23, colors=colors,
                         mono_cols=(2, 3, 4), row_h=0.68).next_to(self._title_mob, DOWN, buff=0.6)
        self.note("| cycle | action | product | multiplicand | multiplier |\n|---|---|---|---|---|\n"
                  + "\n".join("| " + " | ".join(r) + " |" for r in tr))
        self.say("Let's run eleven times thirteen through it. At the start the product is zero, the "
                 "multiplicand is 1011, and the multiplier is 1101.", FadeIn(tbl.header), Create(tbl.rule),
                 FadeIn(tbl.body[0]))
        lines = ["Cycle one. The lowest multiplier bit is one, so we add: the product becomes 1011. "
                 "Then the multiplicand shifts left and the multiplier shifts right.",
                 "Cycle two. The lowest bit is now zero: no add. Only the shifts happen.",
                 "Cycle three. A one again: we add the shifted multiplicand, 101100, and the product "
                 "becomes 110111.",
                 "Cycle four. One more add, and the product is 10001111. One hundred forty three, the "
                 "same answer as on paper."]
        for i, line in enumerate(lines, start=1):
            self.say(line, FadeIn(tbl.body[i], shift=DOWN * 0.1), run_time=0.8)
        cnt = T("n-bit multiply  =  n cycles   (32 cycles for your CPU)", size=24, color=ACCENT).to_edge(DOWN, buff=0.6)
        self.say("Four bits took four cycles. Thirty two bits would take thirty two cycles, plus one or "
                 "two to start and finish.", FadeIn(cnt))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Idea 2: a smarter layout")
        reg = VGroup(block("high half", 2.6, 0.9, color=PROD, size=20),
                     block("low half = multiplier", 3.4, 0.9, color=MPLIER, size=20)).arrange(RIGHT, buff=0)
        reg.move_to([0.6, -0.6, 0])
        rl = T("product register, 2n bits, shifts right", size=18, color=DIM).next_to(reg, DOWN, buff=0.15)
        mcb = block("multiplicand (fixed)", 3.0, 0.8, color=MCAND, size=18).move_to([-4.6, 1.9, 0])
        add = alu_shape(1.3, 0.8, "+", size=24).move_to([-0.7, 1.4, 0])
        ws = VGroup(wire((-3.1, 1.9), (-1.1, 1.9)),
                    wire((-0.7, -0.15), (-0.7, 0.4), (-1.8, 0.4), (-1.8, 0.9), (-1.1, 0.9)),
                    wire((-0.3, 1.4), (0.2, 1.4), (0.2, -0.15)),
                    wire((3.9, -0.15), (3.9, 1.0), (2.6, 1.0)))
        bit = T("lowest bit:\nadd or not", size=16, color=MPLIER).move_to([1.7, 1.0, 0])
        self.say("The textbook machine wastes hardware. Its adder and its multiplicand register are two "
                 "n bits wide, but half of each is always zero.", FadeIn(reg), FadeIn(rl))
        self.say("Real designs use a better layout. The multiplicand never moves. The product register "
                 "is two n bits wide, and its low half starts out holding the multiplier itself.",
                 FadeIn(mcb), Create(ws[0]))
        self.say("Each cycle, an n-bit adder adds the multiplicand into the high half, if the lowest bit "
                 "is one. Then the whole register shifts right by one. The used-up multiplier bit falls "
                 "out on the right, and a finished product bit moves in.",
                 FadeIn(add), Create(ws[1]), Create(ws[2]), Create(ws[3]), FadeIn(bit), run_time=1.5)
        self.clear_all(keep_title=True)
        tr = smart_trace()
        hdr = ["cycle", "action", "high half", "low half"]
        colors = [[None, GOOD if r[1] == "add" else DIM, PROD, MPLIER] for r in tr]
        tbl = self.table(hdr, [list(r) for r in tr], [1.5, 2.2, 2.4, 2.4], size=24, colors=colors,
                         mono_cols=(2, 3), row_h=0.7).next_to(self._title_mob, DOWN, buff=0.6)
        self.note("Refined shift-and-add, 1011 × 1101:\n\n| cycle | action | high | low |\n|---|---|---|---|\n"
                  + "\n".join("| " + " | ".join(r) + " |" for r in tr))
        self.say("Here is the same multiplication in the smarter machine. Watch the low half: the "
                 "multiplier bits are pushed out one by one, while the product grows in from the left.",
                 FadeIn(tbl.header), Create(tbl.rule), LaggedStart(*[FadeIn(r) for r in tbl.body],
                                                                   lag_ratio=0.5), run_time=3)
        fin = SurroundingRectangle(VGroup(tbl.body[-1][2], tbl.body[-1][3]), color=ACCENT, buff=0.08)
        self.say("After four cycles the register holds 1000 1111, one hundred forty three, again. Half "
                 "the adder, one register less, same answer.", Create(fin))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The control FSM")
        st = {k: Circle(0.75, color=c, stroke_width=3).set_fill(BOX, 1).move_to(p)
              for k, c, p in [("IDLE", WIRE, [-4.5, 0.3, 0]), ("BUSY", ACCENT, [0, 0.3, 0]),
                              ("DONE", GOOD, [4.5, 0.3, 0])]}
        labels = VGroup(*[T(k, size=22, weight=BOLD).move_to(c) for k, c in st.items()])
        a1 = Arrow(st["IDLE"].get_right(), st["BUSY"].get_left(), buff=0.05, color=WIRE)
        a2 = Arrow(st["BUSY"].get_right(), st["DONE"].get_left(), buff=0.05, color=WIRE)
        a3 = CurvedArrow(st["DONE"].get_bottom(), st["IDLE"].get_bottom(), angle=-TAU / 6, color=WIRE)
        loop = CurvedArrow(st["BUSY"].get_top() + LEFT * 0.35, st["BUSY"].get_top() + RIGHT * 0.35,
                           angle=-PI * 1.4, color=ACCENT)
        t1 = T("start", size=18, color=FG).next_to(a1, UP, buff=0.1)
        t2 = T("count = n - 1", size=18).next_to(a2, UP, buff=0.1)
        t3 = T("next cycle", size=18, color=DIM).next_to(a3, DOWN, buff=0.1)
        tl = T("one step per cycle,\ncount + 1", size=17, color=ACCENT).next_to(loop, UP, buff=0.1)
        self.say("Who decides when to stop? A tiny state machine with three states.",
                 *[FadeIn(c) for c in st.values()], FadeIn(labels))
        self.say("In IDLE it waits for a start signal. Then it moves to BUSY, where it does one add and "
                 "shift step per cycle and counts.", GrowArrow(a1), FadeIn(t1), Create(loop), FadeIn(tl))
        self.say("When the counter reaches n minus one, it goes to DONE for one cycle: the result is "
                 "ready. Then back to IDLE.", GrowArrow(a2), FadeIn(t2), Create(a3), FadeIn(t3))
        sig = T("outputs:  busy  (stall the pipeline!)   done  (result valid)", size=22, color=BAD).to_edge(DOWN, buff=0.5)
        self.say("Two outputs matter for a CPU: busy, and done. Remember them. In lesson seven, busy is "
                 "exactly what tells the pipeline to wait.", FadeIn(sig))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The full adder")
        fa = block("full\nadder", 1.8, 1.8, color=CARRY, size=24)
        ins = VGroup(*[wire((-3.2, y), (-0.9, y)) for y in (0.5, 0, -0.5)])
        il = VGroup(*[M(n, size=24).next_to(w_, LEFT, buff=0.15) for n, w_ in zip(["a", "b", "cin"], ins)])
        outs = VGroup(wire((0.9, 0.3), (3.0, 0.3)), wire((0.9, -0.3), (3.0, -0.3)))
        ol = VGroup(M("sum  = a ^ b ^ cin", size=22, color=PROD).next_to(outs[0], RIGHT, buff=0.15),
                    M("cout = majority(a, b, cin)", size=22, color=CARRY).next_to(outs[1], RIGHT, buff=0.15))
        VGroup(fa, ins, il, outs, ol).move_to(ORIGIN).shift(UP * 0.8)
        self.say("Before the next idea we need one building block: the full adder. It adds three bits, "
                 "a, b and a carry in, and produces a sum bit and a carry out.",
                 FadeIn(fa), *[Create(w_) for w_ in ins], FadeIn(il), *[Create(w_) for w_ in outs], FadeIn(ol))
        chain = VGroup(*[block("FA", 0.9, 0.7, color=CARRY, size=18) for _ in range(6)]).arrange(LEFT, buff=0.5)
        chain.to_edge(DOWN, buff=1.0)
        carr = VGroup(*[Arrow(chain[i].get_left(), chain[i + 1].get_right(), buff=0.05, color=CARRY,
                              stroke_width=3) for i in range(5)])
        cl = T("ripple-carry adder: each carry waits for the one before", size=20, color=DIM).next_to(chain, UP, buff=0.25)
        self.say("Put n of them in a row, each carry feeding the next, and you have an n-bit adder. The "
                 "catch: the last sum bit is only ready when the carry has rippled through every stage.",
                 FadeIn(chain), *[GrowArrow(c) for c in carr], FadeIn(cl))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Idea 3: unroll it, the array multiplier")
        cell = 0.62
        dots = VGroup()
        rowsq = []
        for j in range(4):
            row = VGroup()
            for i in range(4):
                x = (3 - i - j) * cell
                y = -j * cell * 1.75
                d = VGroup(Square(cell * 0.9, stroke_color=PROD, stroke_width=1.5).set_fill(BOX, 1),
                           M(f"{i}{j}", size=14, color=DIM)).move_to([x, y, 0])
                row.add(d)
            rowsq.append(row)
            dots.add(*row)
        allg = VGroup(dots)
        shift = np.array([-1.6, 0.85, 0]) - dots.get_center()
        dots.shift(shift)
        rowlab = VGroup(*[T(f"row {j}: a AND b[{j}]", size=17, color=MPLIER)
                          .next_to(rowsq[j], RIGHT, buff=0.3) for j in range(4)])
        self.say("The shift-and-add machine uses one adder four times. Now do the opposite: build four "
                 "copies of it, one under the other, and let the data flow straight through. No clock, "
                 "no counter.", FadeIn(dots))
        self.say("Each square is one AND gate making one partial-product bit, with its bit numbers i "
                 "and j. Every row is shifted one place left, just like on paper.", FadeIn(rowlab))
        adders = VGroup()
        for j in range(1, 4):
            left = rowsq[j][-1].get_left()[0] - 0.05
            right = rowsq[j - 1][0].get_right()[0] + 0.05
            y = rowsq[j].get_bottom()[1] - 0.2
            adders.add(Rectangle(width=right - left, height=0.22, stroke_width=0, fill_color=CARRY,
                                 fill_opacity=0.7).move_to([(left + right) / 2, y, 0]))
        al = T("a row of full adders under each row:\nadd it to the sum so far", size=20, color=CARRY) \
            .to_edge(RIGHT, buff=0.5).shift(DOWN * 0.6)
        self.say("Under every row sits a row of full adders. It adds that row to the sum of all the rows "
                 "above. Out of the bottom comes the product, in one go.", FadeIn(adders), FadeIn(al))
        cost = VGroup(T("4 × 4:  16 AND gates, 12 full adders", size=22),
                      T("32 × 32:  1,024 AND gates, about 1,000 full adders", size=22, color=ACCENT),
                      T("delay: down every row and along the last one, about 2n adder delays", size=22,
                        color=BAD)).arrange(DOWN, buff=0.2, aligned_edge=LEFT).to_edge(DOWN, buff=0.4)
        self.say("This is the array multiplier. It is fast in the sense that it needs only one clock "
                 "cycle. But look at the cost: for thirty two bits, about a thousand full adders.",
                 FadeIn(cost[0]), FadeIn(cost[1]))
        self.say("And the signal still has to pass through every row, and then along the bottom: about "
                 "two n adder delays. For thirty two bits that is a very long path, and the clock of the "
                 "whole CPU would have to wait for it.", FadeIn(cost[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Small and slow, or big and fast")
        hdr = ["", "shift-and-add", "array multiplier"]
        rows = [["adders", "one n-bit adder", "n rows of n adders"],
                ["registers", "3, plus a counter", "none"],
                ["cycles for 32 bits", "about 32", "1"],
                ["clock period", "short", "long: about 2n adder delays"],
                ["used in", "tiny microcontrollers", "teaching, small widths"]]
        colors = [[ACCENT, GOOD, BAD], [ACCENT, None, GOOD], [ACCENT, BAD, GOOD], [ACCENT, GOOD, BAD], [ACCENT, DIM, DIM]]
        tbl = self.table(hdr, rows, [3.0, 3.8, 4.6], size=23, colors=colors, row_h=0.72) \
            .next_to(self._title_mob, DOWN, buff=0.6)
        self.say("So we have two extremes. Shift and add is tiny but needs thirty two cycles. The array "
                 "is one cycle, but huge and slow to settle.", FadeIn(tbl.header), Create(tbl.rule),
                 LaggedStart(*[FadeIn(r) for r in tbl.body], lag_ratio=0.25), run_time=2.5)
        self.say("Small cores do use shift and add. The PicoRV32 core, for example, offers a small "
                 "multi-cycle multiplier like this as an option. But for a CPU like yours we want something better than both.")
        nxt = T("The trick: fewer partial products, and add them in a tree", size=24, color=ACCENT).to_edge(DOWN, buff=0.6)
        self.say("Fast multipliers use two tricks: make fewer partial products, and add them in a tree "
                 "instead of a chain. That is the next lesson.", FadeIn(nxt))
        self.clear_all()

        self.outro([
            "Shift-and-add: one adder, one partial product per cycle, n cycles.",
            "Smarter layout: n-bit adder, multiplier in the low half of the product register.",
            "A 3-state FSM (IDLE, BUSY, DONE) runs it; busy will stall the pipeline.",
            "Array multiplier: n rows of ANDs and adders, one cycle, about 2n adder delays.",
            "Neither is great for a CPU: next, fewer partial products and adder trees.",
        ], next_title="Fast multipliers: Booth, Wallace trees, DSP blocks")
