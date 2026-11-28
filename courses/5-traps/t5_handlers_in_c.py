"""Course 5, lesson 5 - The software side: handlers in C."""
from t_common import *


def c_func(src_name, func):
    """The C source of one function from data/<src_name> (from its first line to the closing brace)."""
    lines = data(src_name).rstrip("\n").split("\n")
    a = next(i for i, l in enumerate(lines) if func in l and "(" in l and not l.strip().startswith("asm"))
    z = next(i for i in range(a, len(lines)) if lines[i].startswith("}"))
    return "\n".join(lines[a:z + 1])


def show(src):
    """Display form of real C source: the attribute on its own line, trailing comments dropped,
    the long MMIO expression wrapped (the code itself is unchanged)."""
    src = src.replace('void __attribute__((interrupt("machine"))) ', 'void __attribute__((interrupt("machine")))\n')
    src = src.replace("on_key(*(volatile unsigned int *)0x10001008 & 0xff);",
                      "on_key(*(volatile unsigned int *)0x10001008\n           & 0xff);")
    out = []
    for l in src.split("\n"):
        if "/*" in l and l.split("/*")[0].strip():
            l = l.split("/*")[0].rstrip()
        lead = len(l) - len(l.lstrip())
        out.append(l[:lead] + re.sub(r"  +", " ", l[lead:]).rstrip())
    return "\n".join(out)


def asm(rows):
    """'54: addi sp,sp,-16' rows -> one string for code()."""
    return "\n".join(rows)


class T5_HandlersInC(TLesson):
    lesson_id = "05"
    lesson_title = "The software side: handlers in C"
    video_name = "t5_handlers_in_c"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("A handler is not a function call")
        self.badge("SOFTWARE")
        main_rows = dis_file("irq_echo.dis", "main")[-4:]
        loop = self.code(asm(main_rows), lang="asm", size=22, max_w=5.6, max_h=2.6)
        loop.move_to([-3.6, 0.9, 0])
        lt = T("main, interrupted", size=20, color=SW).next_to(loop, UP, buff=0.2)
        h_rows = dis_file("irq_echo.dis", "on_uart")
        han = self.code(asm(h_rows[:5] + ["  ..."]), lang="asm", size=22, max_w=5.6, max_h=2.9)
        han.move_to([3.4, 0.9, 0])
        ht = T("the handler", size=20, color=SW).next_to(han, UP, buff=0.2)
        self.say("The hardware saves the program counter in mepc and jumps to mtvec. Everything else is "
                 "software, and software is where most interrupt bugs live.",
                 FadeIn(VGroup(loop, lt)))
        hit = SurroundingRectangle(loop.code_lines[1], color=IRQ, buff=0.05, stroke_width=3)
        arr = Arrow(loop.get_right() + UP * 0.1, han.get_left() + UP * 0.1, color=IRQ, buff=0.15,
                    stroke_width=4, max_tip_length_to_length_ratio=0.12)
        irq_lbl = T("interrupt", size=18, color=IRQ).next_to(arr, UP, buff=0.08)
        self.say("Here is the main loop of the interrupt driven echo, real compiler output. The load has just "
                 "put a value into a5. Now, between two instructions, the interrupt arrives.",
                 Create(hit))
        self.say("The handler starts running. Notice that it also uses a5, and a4. "
                 "If it simply overwrote them, then after mret, main would continue with a garbage value in a5.",
                 GrowArrow(arr), FadeIn(irq_lbl), FadeIn(VGroup(han, ht)))
        rules = VGroup(
            T("A normal call: the caller knows, and saves t0 to t6 and a0 to a7 itself", size=22),
            T("An interrupt: nobody called it, so the handler saves every register it touches", size=22, color=ACCENT),
            T("and it returns with mret, not ret", size=22, color=ACCENT),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.22).to_edge(DOWN, buff=0.6)
        self.say("With a normal function call, this is not a problem. The calling convention says the caller "
                 "must save the temporary and argument registers, because it knows it is making a call.",
                 FadeIn(rules[0]))
        self.say("An interrupt is different. The interrupted code did not call anybody. It had no chance to save "
                 "anything. So the handler must save every register it touches, temporaries included.",
                 FadeIn(rules[1]))
        self.say("And it must return with mret, which restores the interrupt enable and jumps to mepc. A plain "
                 "return would jump to whatever happens to be in ra.", FadeIn(rules[2]))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Let the compiler do it")
        csrc = self.code(show(c_func("csr_demo.c", "trap_handler")), lang="c", size=20, max_w=6.2, max_h=2.2)
        csrc.move_to([-3.4, 1.6, 0])
        rows = dis_file("csr_demo.dis", "trap_handler")
        cdis = self.code(asm(rows), lang="asm", size=19, max_w=5.8, max_h=5.0)
        cdis.move_to([3.6, -0.2, 0])
        self.note("Source (`data/csr_demo.c`):\n\n```c\n" + "\n".join(csrc.src_lines) + "\n```\n\n"
                  "gcc 13.2, `-O2` (`data/csr_demo.dis`):\n\n```\n" + asm(rows) + "\n```")
        self.say("Writing this save and restore code by hand, in assembly, is tedious and easy to get wrong. "
                 "Fortunately, gcc can do it. You mark the function with the attribute interrupt, machine.",
                 FadeIn(csrc))
        self.say("Here is a tiny handler that only counts ticks, and next to it, what gcc made of it. "
                 "It reserves sixteen bytes of stack, saves a4 and a5, the two registers it needs, and does its work.",
                 FadeIn(cdis), Create(self.mark_range(cdis, "addi sp,sp,-16", "sw a5,8(sp)", color=SW)))
        self.say("Then it restores both registers, gives the stack back, and ends with mret instead of ret. "
                 "Eleven instructions in all. Only the registers it really uses are saved.",
                 Create(self.mark_range(cdis, "lw a4,12(sp)", "mret", color=GOOD)))
        tip = T("the attribute: save what you touch, return with mret", size=22, color=ACCENT)
        tip.move_to([-3.4, -1.3, 0])
        if tip.width > 6.2:
            tip.scale_to_fit_width(6.2)
        self.play(FadeIn(tip))
        self.wait(1.5)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The expensive version: calling a function")
        usrc = self.code(show(data("uart_handler_call.c")), lang="c", size=19, max_w=6.4, max_h=2.6)
        usrc.move_to([-3.3, 1.45, 0])
        urows = dis_file("uart_handler_call.dis", "uart_handler")
        n_sw = sum(1 for r in urows if ": sw " in r and "(sp)" in r)
        n_lw = sum(1 for r in urows if ": lw " in r and "(sp)" in r)
        half = (len(urows) + 1) // 2
        col1 = self.code(asm(urows[:half]), lang="asm", size=15, max_w=3.4, max_h=5.4)
        col2 = self.code(asm(urows[half:]), lang="asm", size=15, max_w=3.4, max_h=5.4)
        VGroup(col1, col2).arrange(RIGHT, buff=0.2, aligned_edge=UP).move_to([3.5, -0.35, 0])
        self.note("A handler that calls a function (`data/uart_handler_call.c`, gcc 13.2 `-O2`):\n\n```\n"
                  + asm(urows) + "\n```")
        self.say("Now a small change. The handler reads the received byte and passes it to another function, "
                 "on key. Look what that does to the compiled code.", FadeIn(usrc))
        self.say(f"Forty three instructions. Sixteen stores at the start, sixteen loads at the end.",
                 FadeIn(col1), FadeIn(col2))
        why = VGroup(
            T("on_key may use any caller-saved register", size=21),
            T("ra, t0 to t6, a0 to a7: 16 registers", size=21, color=SW),
            T(f"{n_sw} stores + {n_lw} loads + the work + mret", size=21, color=SW),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.22).move_to([-3.3, -1.25, 0])
        self.say("Why? The compiler cannot see inside on key. That function is allowed to use any caller saved "
                 "register: ra, the seven temporaries and the eight argument registers. Sixteen registers.",
                 FadeIn(why[0]), FadeIn(why[1]))
        self.say("As far as the compiler knows, the interrupted code needs all of them. So all sixteen are saved "
                 "and restored, every time.",
                 FadeIn(why[2]))
        rule = T("Keep handlers short. Do not call functions from them.", size=26, color=ACCENT, weight=BOLD)
        rule.to_edge(DOWN, buff=0.35)
        bg = BackgroundRectangle(rule, color=BG, fill_opacity=1, buff=0.15)
        self.say("The rule that follows is one every embedded programmer learns. Keep handlers short. "
                 "Do the urgent part, set a flag or put the byte in a buffer, and let main do the rest.",
                 FadeIn(bg), Write(rule))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Switching interrupts on")
        msrc = self.code(show(c_func("irq_echo.c", "int main")), lang="c", size=19, max_w=7.6, max_h=3.6)
        msrc.move_to([-2.75, 0.6, 0])
        mrows = dis_file("irq_echo.dis", "main")
        mdis = self.code(asm(mrows), lang="asm", size=18, max_w=4.6, max_h=4.6)
        mdis.move_to([4.25, 0.3, 0])
        self.note("`data/irq_echo.c`:\n\n```c\n" + data("irq_echo.c").rstrip() + "\n```\n\n"
                  "Its main, compiled (`data/irq_echo.dis`):\n\n```\n" + asm(mrows) + "\n```")
        self.say("Here is the main function of the interrupt driven echo, and its real compiled code. "
                 "Setting up takes three CSR instructions.", FadeIn(msrc), FadeIn(mdis))
        steps = [("csrw mtvec", "csrrw zero,mtvec,a5", "1. where to go: the handler's address into mtvec"),
                 ("csrs mie", "csrrs zero,mie,a5", "2. which source: bit 11 of mie, the external line"),
                 ("csrsi mstatus", "csrrsi zero,mstatus,8", "3. the master switch: MIE, bit 3 of mstatus")]
        expl = VGroup()
        for i, (ck, ak, text) in enumerate(steps):
            e = T(text, size=21, color=CSR)
            expl.add(e)
        expl.arrange(DOWN, aligned_edge=LEFT, buff=0.18).to_edge(DOWN, buff=0.45)
        narr = ["First, write the handler's address into mtvec. Where to go.",
                "Second, set bit eleven of mie: the machine external interrupt, which in our design is the "
                "UART's receive line. The compiler built the value 0x800 with lui and addi.",
                "Third, set MIE, bit three of mstatus. That is the master switch. From this instruction on, "
                "the byte can interrupt."]
        prev = []
        for (ck, ak, text), e, n in zip(steps, expl, narr):
            for m in prev:
                m.set_stroke(opacity=0.35)
            r1 = self.mark(msrc, ck, color=CSR)
            r2 = self.mark(mdis, ak, color=CSR)
            prev = [r1, r2]
            self.say(n, Create(r1), Create(r2), FadeIn(e))
        self.say("The order matters. Enable last, after mtvec points somewhere sensible. "
                 "Otherwise an early interrupt would jump to address zero, which is the start of the program.")
        self.say("After that, main simply increments a counter, forever. That counter is our measure of how much "
                 "real work main gets done.", Create(self.mark(msrc, "work++", color=GOOD)))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The interrupt-driven echo, measured")
        self.badge("MEASURED")
        hsrc = self.code(show(c_func("irq_echo.c", "on_uart")), lang="c", size=19, max_w=6.4, max_h=3.0)
        hsrc.move_to([-3.0, 1.35, 0])
        nh = len(dis_file("irq_echo.dis", "on_uart"))
        self.say("And the handler. Read the byte, clear rx valid so the interrupt line drops, turn a lower case "
                 f"letter into upper case, and send it back. gcc made {nh} instructions of it.", FadeIn(hsrc))
        # timeline of one byte
        W = 11.5
        x0 = -W / 2
        total = 4940.0
        def xs(c):
            return x0 + W * c / total
        y = -1.25
        base = Line([x0, y, 0], [x0 + W, y, 0], color=DIM, stroke_width=2)
        main_bar = Rectangle(width=W, height=0.45, fill_color=GOOD, fill_opacity=0.55, stroke_width=0)
        main_bar.move_to([0, y + 0.35, 0])
        t_rx = 4328 - 200   # rx_valid, relative to the start of the window (see measurements)
        h_bar = Rectangle(width=max(xs(t_rx + 25) - xs(t_rx), 0.06), height=0.45, fill_color=IRQ,
                          fill_opacity=1, stroke_width=0).move_to([xs(t_rx), y + 0.35, 0], aligned_edge=LEFT)
        ml = T("main: work++ ran 702 times", size=20, color=GOOD).next_to(main_bar, UP, buff=0.12).align_to(main_bar, LEFT)
        hl = T("handler: 25 cycles", size=20, color=IRQ).next_to(h_bar, DOWN, buff=0.5)
        hl.align_to(h_bar, RIGHT)
        harr = Arrow(hl.get_top(), h_bar.get_bottom(), buff=0.05, color=IRQ, stroke_width=3,
                     max_tip_length_to_length_ratio=0.3)
        win = T("one byte at 115200 baud: a 4940-cycle window", size=18, color=DIM).next_to(base, DOWN, buff=0.15).align_to(base, LEFT)
        self.say("We ran this program on the reference design, at the board's real speed: fifty megahertz, "
                 "115,200 baud, and sent one byte.", Create(base), FadeIn(win))
        self.say("The trap is taken in the very cycle that rx valid rises. The handler's first instruction "
                 "reaches the execute stage three cycles later, and mret leaves it twenty five cycles after the trap.",
                 FadeIn(h_bar), GrowArrow(harr), FadeIn(hl))
        self.say("And main? In the same window, its loop ran seven hundred and two times. It barely noticed "
                 "the byte arriving.", FadeIn(main_bar), FadeIn(ml))
        cmp_ = T("polling, same byte: the loop ran 692 times and did nothing else", size=21, color=EXC)
        cmp_.to_edge(DOWN, buff=0.35)
        self.say("Compare that with lesson one. With polling, the loop ran six hundred and ninety two times "
                 "and did no useful work at all. Here, the useful work is what ran seven hundred times.",
                 FadeIn(cmp_))
        self.badge(None)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The timer: mtime and mtimecmp")
        self.badge("HARDWARE")
        cnt = hw_box("mtime\n64-bit counter, +1 every clock", 4.4, 1.1, size=19, color=NEW).move_to([-3.6, 1.5, 0])
        cmpb = hw_box("mtimecmp\n64-bit alarm, written by software", 4.4, 1.1, size=19, color=NEW).move_to([-3.6, -0.3, 0])
        ge = hw_box(">=", 1.0, 1.0, size=26, color=NEW).move_to([0.3, 0.6, 0])
        a1 = Arrow(cnt.get_right(), ge.get_left() + UP * 0.25, buff=0.08, color=NEW, stroke_width=3)
        a2 = Arrow(cmpb.get_right(), ge.get_left() + DOWN * 0.25, buff=0.08, color=NEW, stroke_width=3)
        out = Arrow(ge.get_right(), ge.get_right() + RIGHT * 1.6, buff=0.05, color=IRQ, stroke_width=4)
        ol = M("MTIP\n(mip bit 7)", size=18, color=IRQ).next_to(out, RIGHT, buff=0.15)
        self.say("Interrupts from the UART answer the outside world. The second source answers a different "
                 "question: what time is it? For that, RISC-V defines two registers, mtime and mtimecmp.",
                 FadeIn(cnt), FadeIn(cmpb))
        self.say("mtime is a sixty four bit counter that goes up by one every clock. mtimecmp is an alarm "
                 "that software writes. Whenever mtime is greater than or equal to mtimecmp, the timer "
                 "interrupt is pending: that is the MTIP bit, bit seven of mip.",
                 GrowArrow(a1), GrowArrow(a2), FadeIn(ge), GrowArrow(out), FadeIn(ol))
        mm = self.table(["address", "register"],
                        [["0x1000_2000", "mtime, low 32 bits"], ["0x1000_2004", "mtime, high 32 bits"],
                         ["0x1000_2008", "mtimecmp, low 32 bits"], ["0x1000_200C", "mtimecmp, high 32 bits"]],
                        [2.6, 3.6], size=19, mono_cols=(0,), row_h=0.45)
        mm.move_to([3.7, -2.0, 0])
        self.say("They are not CSRs. They sit on the bus like the UART. In our design, the timer is a new "
                 "device at 0x1000_2000, right next to the UART's page: mtime at offsets zero and four, "
                 "mtimecmp at eight and twelve.", FadeIn(mm))
        note = T("many chips (the CLINT) use 0x0200_0000:\nthe address is ours to choose", size=19, color=DIM)
        note.next_to(cmpb, DOWN, buff=0.5).align_to(cmpb, LEFT)
        self.say("Many chips put this block, the CLINT, at 0x0200_0000. The address is the designer's choice, "
                 "so we keep our devices together.", FadeIn(note))
        self.clear_all()

        self.chapter("A periodic tick")
        self.badge("SOFTWARE")
        tick = self.code("""#define MTIMECMP_LO (*(volatile unsigned int *)0x10002008)
#define MTIMECMP_HI (*(volatile unsigned int *)0x1000200C)

/* sketch for the planned timer: one tick every PERIOD cycles */
void __attribute__((interrupt("machine"))) on_timer(void)
{
    next = next + PERIOD;              /* 64-bit, kept in a global */
    MTIMECMP_HI = 0xFFFFFFFF;          /* 1. no alarm while we write */
    MTIMECMP_LO = (unsigned int)next;  /* 2. low half              */
    MTIMECMP_HI = next >> 32;          /* 3. high half             */
    ticks++;
}""", lang="c", size=18, max_h=4.6)
        self.note("A periodic tick for the planned timer (a sketch):\n\n```c\n" + "\n".join(tick.src_lines) + "\n```")
        self.say("A periodic tick is simple. Each time the timer interrupt fires, the handler moves the alarm "
                 "one period further. Writing mtimecmp is what clears the interrupt: mtime is now below "
                 "the alarm again.", FadeIn(tick))
        self.say("There is one subtle point. mtimecmp is sixty four bits, but our stores are thirty two. "
                 "Between the two stores, the register holds half the old value and half the new one.",
                 Create(self.mark_range(tick, "MTIMECMP_HI = 0xFFFFFFFF", "MTIMECMP_HI = next", color=ACCENT)))
        self.say("If that mixed value happens to be smaller than mtime, a false interrupt fires. So first write "
                 "all ones into the high half: the alarm is now far in the future. Then the low half. Then the "
                 "real high half. At no moment is the alarm earlier than intended.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Four classic bugs")
        self.badge(None)
        bugs = self.table(["bug", "what you see"],
                          [["the source is not cleared (rx_valid, mtimecmp)", "the handler runs again at once, forever"],
                           ["ecall handler forgets mepc + 4", "the ecall traps again and again"],
                           ["shared variable without volatile", "main never sees the handler's update"],
                           ["handler too long", "the next byte arrives before it is done: lost"]],
                          [6.0, 6.0], size=20, row_h=0.62)
        bugs.next_to(self._title_mob, DOWN, buff=0.6)
        self.say("Let us finish with four bugs that almost everyone writes once. I show them now so that you "
                 "recognise them when they happen to you.", FadeIn(bugs.header), FadeIn(bugs.rule))
        texts = ["One. The handler does not clear the source. Our interrupts are level triggered: while rx valid "
                 "is one, the interrupt stays pending, and right after mret the handler is entered again. "
                 "A silent hang.",
                 "Two. An ecall handler that forgets to add four to mepc. mret returns to the ecall itself, "
                 "which traps again. Another silent hang.",
                 "Three. A shared variable without volatile. Main may keep it in a register and never see the "
                 "handler's update.",
                 "Four. A handler that takes too long. One byte takes about four thousand cycles at this "
                 "baud rate. Our UART holds one received byte. Spend longer than that, and the next byte is lost."]
        for row, t in zip(bugs.body, texts):
            self.say(t, FadeIn(row, shift=RIGHT * 0.2))
        q = self.question("Why is saving the caller-saved registers enough? Why not s0 to s11 too?", size=24)
        self.say("Before the recap, one question for you. The handler that called on key saved sixteen "
                 "registers, but none of s zero to s eleven. Why is that enough? Pause and think.", FadeIn(q))
        self.pause(2.0)
        ans = T("s0-s11 are callee-saved: on_key, like every function, restores any it uses", size=21, color=GOOD)
        ans.next_to(q, UP, buff=0.35)
        self.say("Because s zero to s eleven are callee saved. Every function, on key included, already promises "
                 "to restore any of them that it uses. And the handler's own code saves the ones it uses itself. "
                 "So they come back intact anyway.", FadeIn(ans))
        self.clear_all()

        # ------------------------------------------------------------------
        self.outro([
            "A handler interrupts code that did not call it: save every register you touch",
            "interrupt(\"machine\") makes gcc save them and end with mret",
            "Calling a function from a handler costs 16 saves and 16 restores",
            "Set up: mtvec, then mie, then MIE in mstatus, in that order",
            "Measured: 25 cycles per byte in the handler, main kept working",
            "The timer: mtime counts, mtimecmp is the alarm, write it high-low-high",
        ], next_title="Precise traps in a pipeline")
