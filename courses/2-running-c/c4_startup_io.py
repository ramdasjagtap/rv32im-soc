"""Course 2, lesson 4 - Start-up code, the stack, and talking to the outside world."""
from c_common import *

CRT0 = """_start:
    la   sp, __stack_top     # 1. stack pointer
    la   t0, __bss_start     # 2. clear .bss
    la   t1, __bss_end
1:  bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b
2:  call main                # 3. run the program
    li   t0, 0x10000004      # 4. EXIT register
    sw   a0, 0(t0)
3:  j    3b"""

RUNTIME = """#define CONSOLE (*(volatile unsigned int *)0x10000000)
#define EXIT    (*(volatile unsigned int *)0x10000004)
#define CYCLES  (*(volatile unsigned int *)0x10000008)

static inline void put_char(char c) { CONSOLE = (unsigned char)c; }

void print(const char *s)
{
    while (*s)
        put_char(*s++);
}"""


class C4_StartupIO(CLesson):
    lesson_id = "04"
    lesson_title = "Start-up code, the stack, and printing"
    video_name = "c4_startup_io"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Before main(): crt0.S")
        c = self.code(CRT0, lang="asm", size=19, max_h=5.6)
        self.note("```asm\n" + CRT0 + "\n```\n\n(the full file is `sw/crt0.S`)")
        self.say("A C program believes the world is ready when main starts. The stack pointer "
                 "points somewhere sensible, and global variables have their values. Somebody has "
                 "to make that true. That somebody is crt0, the C run-time zero: about a dozen "
                 "instructions that run first.", FadeIn(c))
        steps = [
            (["_start:"], "After reset your PC is zero, and the linker script put underscore start "
                          "exactly there. So this is the very first instruction your CPU executes."),
            (["la   sp"], "Step one: point the stack pointer at the top of RAM, address hex one four "
                          "zero zero zero. la, load address, becomes auipc plus addi."),
            (["la   t0", "j    1b"], "Step two: a small loop writes zero into every word of bss, "
                                      "from bss start to bss end. The linker script told us those "
                                      "two addresses."),
            (["call main"], "Step three: call main. call is jal, it saves the return address in ra."),
            (["li   t0", "sw   a0"], "Step four: when main returns, its return value is in a0. We "
                                      "store it to the EXIT address, and the testbench stops and "
                                      "prints it as the exit code."),
            (["3:  j    3b"], "Just in case nothing is listening, the CPU then jumps to itself "
                              "forever."),
        ]
        box = None
        for keys, line in steps:
            nb = self.mark_range(c, keys[0], keys[-1]) if len(keys) == 2 else self.mark(c, *keys)
            self.say(line, ReplacementTransform(box, nb) if box else Create(nb), run_time=0.6)
            box = nb
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The stack in action")
        fasm = "\n".join(dis_function("factorial", "factorial"))
        fc = self.code(fasm, lang="asm", size=17, max_w=6.6, max_h=5.8).to_edge(LEFT, buff=0.4)
        self.note("```\n" + fasm + "\n```")
        self.say("Why do we need a stack at all? Look at a recursive function, factorial, compiled. "
                 "factorial calls factorial, which calls factorial again. Every call needs its own "
                 "n and its own return address, and there is only one register called ra.",
                 FadeIn(fc))
        # stack drawing
        sx = 3.8
        base = Line([sx - 1.3, 2.7, 0], [sx + 1.3, 2.7, 0], color=DIM)
        top_lbl = M("0x0001_4000", size=15, color=DIM).next_to(base, UP, buff=0.08)
        self.play(Create(base), FadeIn(top_lbl))
        frames = VGroup()
        sp_arrow = Arrow([sx + 2.4, 2.7, 0], [sx + 1.4, 2.7, 0], buff=0, color=ACCENT)
        sp_lbl = M("sp", size=20, color=ACCENT).next_to(sp_arrow, RIGHT, buff=0.1)
        self.play(GrowArrow(sp_arrow), FadeIn(sp_lbl))
        mk = self.mark_range(fc, "addi sp,sp,-16", "sw ra,12(sp)")
        self.say("On entry, the function moves sp down by sixteen bytes. That reserves a frame. It "
                 "saves ra and s0 in it, the two values it must not lose.", Create(mk))
        for i, n in enumerate([5, 4, 3]):
            fr = VGroup(Rectangle(width=2.6, height=0.62, stroke_color=SC["WB"], fill_color=BOX,
                                  fill_opacity=1),
                        M(f"factorial({n}): ra, s0={n}", size=14))
            fr[1].move_to(fr[0])
            fr.move_to([sx, 2.7 - 0.31 - i * 0.62, 0])
            frames.add(fr)
            self.play(FadeIn(fr, shift=DOWN * 0.2),
                      VGroup(sp_arrow, sp_lbl).animate.shift(DOWN * 0.62), run_time=0.6)
        self.say("Each new call stacks a new frame below the last one. factorial of five calls "
                 "factorial of four, then three, and so on. For factorial of ten that is ten frames, "
                 "one hundred and sixty bytes of stack.")
        mk2 = self.mark_range(fc, "lw ra,12(sp)", "jalr zero,0(ra)")
        self.say("On the way back each call multiplies, restores ra and s0 from its frame, moves "
                 "sp up again and returns. The frames disappear in reverse order: last in, first "
                 "out. That is why it is called a stack.", ReplacementTransform(mk, mk2),
                 LaggedStart(*[FadeOut(f) for f in reversed(frames)], lag_ratio=0.4),
                 VGroup(sp_arrow, sp_lbl).animate.shift(UP * 0.62 * 3), run_time=2)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("No screen, no printf: memory-mapped I/O")
        self.say("Now the big question. How does a program with no operating system print "
                 "anything? There is no screen driver and no printf. The answer is a trick used by "
                 "almost every computer: memory-mapped I/O.")
        core = block("CPU core", 2.2, 1.8, color=ACCENT, size=22).move_to([-5.4, 0, 0])
        dec = block("address\ndecoder", 2.0, 1.4, color=WIRE, size=19).move_to([-1.9, 0, 0])
        ram = block("RAM   0x0001_xxxx", 4.6, 0.8, color=SC["MEM"], size=19).move_to([3.4, 1.6, 0])
        io = VGroup(*[block(t, 4.6, 0.8, color=BAD, size=17) for t in
                      ["CONSOLE  0x1000_0000\nwrite: print a character",
                       "EXIT  0x1000_0004\nwrite: stop, value = exit code",
                       "CYCLES  0x1000_0008\nread: clock cycles"]]).arrange(DOWN, buff=0.18).move_to([3.4, -0.85, 0])
        ar = VGroup(Arrow(core.get_right(), dec.get_left(), buff=0.08, color=WIRE),
                    Arrow(dec.get_right(), ram.get_left(), buff=0.08, color=SC["MEM"]),
                    Arrow(dec.get_right(), io.get_left(), buff=0.08, color=BAD))
        lbl = M("address", size=16, color=DIM).next_to(ar[0], UP, buff=0.12)
        self.say("Every store your CPU makes carries an address. The address decoder looks at its "
                 "top bits. Addresses starting with hex one zero zero zero zero go to RAM.",
                 FadeIn(core), FadeIn(dec), FadeIn(ram), GrowArrow(ar[0]), GrowArrow(ar[1]), FadeIn(lbl))
        self.say("But addresses starting with hex one zero zero zero zero zero zero zero do not go "
                 "to memory. They go to devices. A store to CONSOLE prints one character. A store "
                 "to EXIT stops the program. A load from CYCLES reads a clock counter.",
                 GrowArrow(ar[2]), LaggedStart(*[FadeIn(x) for x in io], lag_ratio=0.3), run_time=1.5)
        self.say("For the CPU it is an ordinary sw instruction. It has no idea it just printed "
                 "something. All the magic is in the decoder, which lives in the testbench today "
                 "and in your SoC tomorrow.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Printing from C")
        rc = self.code(RUNTIME, size=19, max_h=5.4)
        self.note("```c\n" + RUNTIME + "\n```\n\n(the full files are `sw/runtime.h` and `sw/runtime.c`)")
        self.say("In C it looks like this, from sw slash runtime dot h.", FadeIn(rc))
        talk = [
            (["#define CONSOLE"], "CONSOLE is the number hex one zero zero zero zero zero zero zero, "
                                  "turned into a pointer and read through it. Writing to CONSOLE "
                                  "becomes a store to that address."),
            (["#define CONSOLE"], "The word volatile is important. It tells the compiler: this is not "
                                  "normal memory, every single write matters. Without it, gcc could "
                                  "decide that writing to the same place many times is pointless "
                                  "and keep only the last character."),
            (["while (*s)", "put_char(*s++)"], "print just walks through the string and sends one "
                                              "character at a time. print_int turns a number into "
                                              "digits, using divide by ten, so libgcc again."),
        ]
        box = None
        for keys, line in talk:
            nb = self.mark(rc, *keys)
            self.say(line, ReplacementTransform(box, nb) if box else Create(nb), run_time=0.6)
            box = nb
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Why your pipeline prints each character once")
        ch = PipeChart(["bne  x5, x6, L", "sw   a0, 0(t0)  (CONSOLE)", "addi ...", "L: ..."], 7,
                       cell_w=0.95, cell_h=0.62, label_w=4.4, size=16, label_size=17)
        ch.place(UP * 0.6)
        cl = VGroup(ch.stage_cells(1, 1), ch.cell(2, 2, "IF", SC["IF"]), ch.cell(2, 3, "ID", SC["ID"]),
                    ch.cell(3, 3, "IF", SC["IF"]),
                    *[ch.bubble(2, c, "flush") for c in (4, 5, 6)], *[ch.bubble(3, c, "flush") for c in (4, 5)],
                    ch.stage_cells(4, 4)[:4])
        self.say("One last worry. Your pipeline fetches instructions it later throws away. What if a "
                 "store to CONSOLE sits on the wrong path behind a taken branch? Would it print a "
                 "wrong character?", FadeIn(ch), FadeIn(cl))
        mem = SurroundingRectangle(VGroup(*[c for c in cl if abs(c.get_center()[1] - ch.pos(2, 1)[1]) < 0.01
                                            and c.get_center()[0] > ch.pos(2, 3)[0] + 0.01]),
                                   color=ACCENT, buff=0.05)
        self.say("No. A store does its write in the MEM stage. Flushes only clear IF slash ID and "
                 "ID slash EX, so a wrong-path store is always thrown away before it reaches MEM. "
                 "And a stall never repeats the MEM stage. So every store, and every character, "
                 "happens exactly once. Your hazard design already made I/O safe.", Create(mem))
        self.clear_all()

        self.outro([
            "crt0.S: set sp, clear .bss, call main, write the result to EXIT.",
            "Each function call gets a stack frame for ra and saved registers.",
            "MMIO: some addresses are devices, not memory (CONSOLE, EXIT, CYCLES).",
            "volatile makes the compiler keep every device access.",
            "Stores happen in MEM, and the pipeline never repeats or misses one.",
        ], next_title="Example: the sum of 10 numbers")
