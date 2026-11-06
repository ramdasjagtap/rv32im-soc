"""Course 2, lesson 2 - From C to instructions: the compiler."""
from c_common import *

GCC = """riscv64-unknown-elf-gcc
    -march=rv32i -mabi=ilp32
    -O2
    -ffreestanding -nostdlib -nostartfiles
    -T sw/link.ld
    sw/crt0.S sw/runtime.c sum10.c
    -lgcc
    -o prog.elf"""

SUM_C = """int numbers[10] =
    {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};

int main(void)
{
    int sum = 0;
    for (int i = 0; i < 10; i++)
        sum += numbers[i];
    return sum;
}"""

ABI = [("x0", "zero", "always 0"), ("x1", "ra", "return address"), ("x2", "sp", "stack pointer"),
       ("x3", "gp", "global pointer (unused here)"), ("x4", "tp", "thread pointer (unused)"),
       ("x5-x7", "t0-t2", "temporaries"), ("x8-x9", "s0-s1", "saved registers"),
       ("x10-x11", "a0-a1", "arguments / return value"), ("x12-x17", "a2-a7", "arguments"),
       ("x18-x27", "s2-s11", "saved registers"), ("x28-x31", "t3-t6", "temporaries")]


class C2_Compiler(CLesson):
    lesson_id = "02"
    lesson_title = "From C to instructions: the compiler"
    video_name = "c2_compiler"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("Talking to the compiler")
        cmd = self.code(GCC, lang="bash", size=20, max_h=4.6)
        self.say("Everything starts with one command. This is gcc, the GNU C compiler, built for "
                 "RISC-V. The long name says what it makes: code for a RISC-V machine with no "
                 "operating system, an elf file.", FadeIn(cmd))
        notes = [
            ("-march=rv32i", "march means machine architecture. rv32i is exactly what your CPU "
                             "has: 32-bit RISC-V, base integer instructions only. No multiply, no "
                             "divide, no floating point. The compiler must not use anything else."),
            ("-O2", "O2 asks for well optimised code, like a real program would use."),
            ("-ffreestanding", "These three say: there is no operating system. No standard "
                               "library, so no printf and no malloc, and no default start-up "
                               "code. We bring our own, in lessons three and four."),
            ("-T sw/link.ld", "T names the linker script: the memory map. Lesson three."),
            ("sw/crt0.S", "These are the files that are compiled and linked together: the "
                          "start-up code, a tiny print library, and your program."),
            ("-lgcc", "And l gcc adds libgcc, a library of helper functions. We will see why "
                      "your CPU needs it at the end of this lesson."),
        ]
        box = None
        for key, line in notes:
            nb = self.mark(cmd, key)
            self.say(line, ReplacementTransform(box, nb) if box else Create(nb), run_time=0.6)
            box = nb
        self.note("```bash\n" + GCC + "\n```")
        self.play(FadeOut(box), FadeOut(cmd))
        tip = self.terminal(["$ sw/build.sh sw/examples/sum10_exit.c",
                             "build/sw/sum10_exit/prog.elf: .text 100 bytes, .rodata 0 bytes, "
                             ".data 40 bytes, .bss 0 bytes"], size=17)
        self.say("You will not type all that. The script sw slash build dot sh runs it for you, plus "
                 "the steps after it, and prints how big each part of the program came out.",
                 FadeIn(tip))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("C becomes assembly")
        c = self.code(SUM_C, size=19, max_w=6.6, max_h=5.4).to_edge(LEFT, buff=0.4)
        asm_src = "\n".join(dis_function("main", "sum10_exit"))
        a = self.code(asm_src, lang="asm", size=19, max_w=6.2, max_h=5.4)
        a.next_to(c, RIGHT, buff=0.5).align_to(c, UP)
        self.note("```c\n" + SUM_C + "\n```\n\ncompiles to (`build/sw/sum10_exit/prog.dis`):\n\n```\n"
                  + asm_src + "\n```")
        self.say("Let's take the smallest program in the course: add ten numbers and return the "
                 "sum. On the left the C code, on the right exactly what gcc made of main. Nine "
                 "instructions.", FadeIn(c), FadeIn(a))
        pairs = [
            ("int numbers", ["lui a5", "addi a5,a5,0"],
             "The array lives in memory at address hex one zero zero zero zero. lui and addi "
             "put that address into register a5."),
            ("int sum = 0", ["addi a0,zero,0"],
             "sum starts at zero. gcc keeps it in register a0, because a0 is also where the "
             "return value has to go."),
            ("sum += numbers[i]", ["lw a4", "add a0,a0,a4"],
             "The loop body: lw loads one number into a4, and add adds it to the sum."),
            ("for (int i = 0", ["addi a3,a5,40", "addi a5,a5,4", "bne a5,a3"],
             "And the loop itself. Clever: gcc does not count i from 0 to 10. It moves a pointer "
             "four bytes at a time and stops when it reaches the end of the array, forty bytes "
             "further. Same result, fewer instructions."),
            ("return sum", ["jalr zero,0(ra)"],
             "return sum: the sum is already in a0, so all that is left is to jump back to "
             "whoever called main. That is jalr with the return address register, ra."),
        ]
        boxes = None
        for ckey, akeys, line in pairs:
            nb = VGroup(self.mark(c, ckey), self.mark(a, *akeys, color=GOOD))
            self.say(line, ReplacementTransform(boxes, nb) if boxes else Create(nb), run_time=0.6)
            boxes = nb
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Registers get names")
        rows = VGroup()
        for i, (x, n, use) in enumerate(ABI):
            r = VGroup(M(x, size=20, color=DIM), M(n, size=20, color=ACCENT), T(use, size=19))
            r[0].move_to([-5.0, 0, 0], aligned_edge=LEFT)
            r[1].move_to([-2.6, 0, 0], aligned_edge=LEFT)
            r[2].move_to([-0.4, 0, 0], aligned_edge=LEFT)
            r.shift(UP * (2.6 - i * 0.48))
            rows.add(r)
        self.say("Did you notice the names a5, a0, ra? Those are your registers x1 to x31, with "
                 "nicknames. The hardware does not care, they are just numbers. The nicknames come "
                 "from a rulebook called the ABI, which every compiler follows.",
                 LaggedStart(*[FadeIn(r) for r in rows], lag_ratio=0.08), run_time=2)
        rules = [
            ("a0-a1", "Arguments go into a0 to a7. A function's first argument is in a0, the second "
                      "in a1, and so on. The return value comes back in a0."),
            ("ra", "ra holds the return address: where to continue when the function is done."),
            ("sp", "sp, the stack pointer, points at the stack: the memory where functions keep "
                   "their local data. Lesson four."),
            ("s0-s1", "s registers are saved: a function that uses them must restore them before "
                      "returning. t registers are temporaries that anyone may overwrite."),
        ]
        box = None
        for key, line in rules:
            r = next(r for r in rows if r[1].text == key)
            nb = SurroundingRectangle(r, color=GOOD, buff=0.06)
            self.say(line, ReplacementTransform(box, nb) if box else Create(nb), run_time=0.6)
            box = nb
        self.say("Because every compiled function follows these rules, your code, the start-up "
                 "code and library functions can all call each other without knowing anything else "
                 "about each other.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Missing instructions: libgcc")
        f = self.code("return n * factorial(n - 1);", size=22, max_h=1.0)
        f.shift(UP * 0.2 + LEFT * 3)
        call = self.code("jalr ra, ...  <__mulsi3>", lang="asm", size=22, max_h=1.0)
        call.next_to(f, RIGHT, buff=1.2)
        arr = Arrow(f.get_right(), call.get_left(), buff=0.1, color=ACCENT)
        self.say("Now a problem. In C you can write a times b, or a divided by b. But rv32i has no "
                 "multiply and no divide instruction. Your ALU cannot do them.")
        self.say("So when gcc sees a multiplication, it calls a function instead: underscore "
                 "underscore mulsi3, multiply single integers. It comes from libgcc, the helper "
                 "library we linked with l gcc.", FadeIn(f), GrowArrow(arr), FadeIn(call))
        self.play(FadeOut(VGroup(f, call, arr)))
        mul = "\n".join(dis_function("__mulsi3", "factorial"))
        mc = self.code(mul, lang="asm", size=20, max_w=7.2, max_h=4.6).to_edge(LEFT, buff=0.5)
        how = VGroup(T("the school method, in binary:", size=22, color=ACCENT),
                     T("for every bit of b:", size=20),
                     T("  if the bit is 1, add a to the result", size=20),
                     T("  shift a left, shift b right", size=20),
                     T("about 6 instructions per bit of b", size=20, color=DIM)).arrange(DOWN, aligned_edge=LEFT, buff=0.15)
        how.next_to(mc, RIGHT, buff=0.5)
        if how.get_right()[0] > 6.9:
            how.scale_to_fit_width(6.9 - mc.get_right()[0] - 0.5).next_to(mc, RIGHT, buff=0.5)
        self.note("```\n" + mul + "\n```")
        self.say("Here is that helper, from the real program. It is long multiplication like you "
                 "learned in school, but in binary. For every bit of the second number, add the "
                 "first one if the bit is set, then shift. Built only from instructions your CPU "
                 "has.", FadeIn(mc), FadeIn(how, shift=LEFT * 0.2), run_time=1.5)
        self.say("It works, but it costs time: a few instructions for every bit instead of one "
                 "instruction. Division is the same story with underscore underscore divsi3 and "
                 "modsi3. Printing a number needs divide by ten, so even our print function uses "
                 "libgcc. Adding the M extension to the CPU would fix this one day.")
        self.clear_all()

        self.outro([
            "gcc -march=rv32i: only the instructions your CPU has.",
            "-ffreestanding -nostdlib: no OS, no printf; we bring start-up code and print.",
            "a0..a7 arguments, a0 return value, ra return address, sp stack pointer.",
            "No mul/div instructions: libgcc's __mulsi3, __divsi3 do it in software.",
        ], next_title="Memory: where everything lives")
