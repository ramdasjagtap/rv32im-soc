"""Course 2, lesson 6 - Bigger C programs, and what comes next."""
from c_common import *

RESULTS = [  # from .test/run_c.sh on the pipelined CPU
    ("sum10_exit", "57", "85", "1.49"),
    ("sum10", "321", "474", "1.48"),
    ("strings", "958", "1,439", "1.50"),
    ("sort", "3,902", "5,576", "1.43"),
    ("factorial", "7,708", "11,298", "1.47"),
    ("primes", "18,391", "26,558", "1.44"),
]


def body(name):
    return read(f"sw/examples/{name}.c").split("*/", 1)[1].strip("\n")


def console(name):
    return read(f".test/out/{name}.c_dut.txt").rstrip("\n").split("\n")


class C6_BiggerPrograms(CLesson):
    lesson_id = "06"
    lesson_title = "Bigger C programs"
    video_name = "c6_bigger_programs"

    def show(self, name, size=16, max_h=5.6, term_size=17, func=None):
        src = body(name)
        if func:
            src = func(src)
        c = self.code(src, size=size, max_w=7.6, max_h=max_h).to_edge(LEFT, buff=0.35)
        t = self.terminal([f"$ .test/run_c.sh {name}"] + console(name), size=term_size)
        avail = 6.95 - (c.get_right()[0] + 0.4)
        if t.width > avail:
            t.scale_to_fit_width(avail)
        t.next_to(c, RIGHT, buff=0.4).align_to(c, UP)
        self.note(f"`sw/examples/{name}.c`, output on the pipelined CPU:\n\n```\n" +
                  "\n".join(console(name)) + "\n```")
        return c, t

    def construct(self):
        self.intro()
        self.say("You can now run any C program that fits the rules from this course. Let's look "
                 "at four bigger ones. Each one shows a new part of C, and how it maps onto your "
                 "CPU. All of them are in sw slash examples, and all of them really ran on your "
                 "pipelined CPU to make this video.")

        # ------------------------------------------------------------------
        self.chapter("Arrays and pointers: bubble sort")
        c, t = self.show("sort", size=16, func=lambda s: s.split("static void show")[0].strip()
                         .replace("int data[12] = {", "int data[12] =\n    {") +
                         "\n\nint main(void) { ... bubble_sort(data, 12); ... }")
        self.say("First, sorting. bubble_sort gets a pointer to the array and its length. In "
                 "assembly a pointer is simply an address in a register, and a of j is a load from "
                 "that address plus four times j.", FadeIn(c))
        self.say("The two nested loops compare neighbours and swap them, with loads and stores to "
                 "RAM. Twelve numbers, including a negative one, come out in order.", FadeIn(t, shift=LEFT * 0.2))
        self.say("Three thousand nine hundred instructions, CPI one point four three. Sorting has "
                 "plenty of branches, and every taken one costs your pipeline two cycles.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Recursion and multiplication: factorial")
        c, t = self.show("factorial", size=16, term_size=16)
        self.say("Next, factorial. It calls itself, so this is the stack from lesson four in action: "
                 "ten frames deep for ten factorial.", FadeIn(c))
        self.say("Every n times factorial of n minus one is a call to underscore underscore mulsi3. "
                 "The results grow fast: ten factorial is three million six hundred twenty-eight "
                 "thousand eight hundred, still fits in a 32-bit int.", FadeIn(t, shift=LEFT * 0.2))
        note = T("noinline: at -O2 GCC would turn the recursion into a loop", size=17, color=DIM) \
            .to_edge(DOWN, buff=0.35)
        self.say("One detail: the function is marked noinline. Without it, gcc is clever enough to "
                 "turn the recursion into a plain loop, which is faster but hides the stack. "
                 "Compilers often rewrite your code like that.", FadeIn(note))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Text: strings")
        c, t = self.show("strings", size=14, term_size=17,
                         func=lambda s: s.replace("static void reverse", "/* ... */\nstatic void reverse")
                         .split("/* ... */")[0].strip() + "\n/* reverse() and main() ... */")
        self.say("Third, text. A C string is just bytes in memory, ending with a zero byte.", FadeIn(c))
        self.say("message is a global char array, so it lives in dot data, in RAM, and we are "
                 "allowed to change it. to_upper subtracts thirty-two from each lower-case letter in "
                 "place, using byte loads and byte stores: lbu and sb. That is the byte access you "
                 "built into data memory in your very first CPU.", FadeIn(t, shift=LEFT * 0.2))
        self.say("The labels in quotes, like text and length, are constants in dot rodata. Both "
                 "sections are in RAM, loaded from data dot hex before the program starts.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Division: prime numbers")
        c, t = self.show("primes", size=17, term_size=16,
                         func=lambda s: s.split("int main")[0].strip() +
                         "\n\nint main(void)\n{\n    for (int n = 2; n < 100; n++)\n"
                         "        if (is_prime(n))\n            print_int(n);   /* ... */\n}")
        self.say("Last, the primes below one hundred, by trial division. n percent d is the "
                 "remainder of a division, so every test calls underscore underscore modsi3.", FadeIn(c))
        self.say("Twenty-five primes. This program executes eighteen thousand instructions, and "
                 "most of them are inside libgcc doing division one bit at a time. This is where a "
                 "hardware divider, the M extension, would pay off the most.",
                 FadeIn(t, shift=LEFT * 0.2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("All results")
        rows = VGroup()
        hdr = VGroup(*[T(h, size=20, color=DIM) for h in ["program", "instructions", "cycles", "CPI", "result"]])
        xs = [-5.2, -1.6, 1.2, 3.4, 5.0]
        for x, h in zip(xs, hdr):
            h.move_to([x, 2.4, 0], aligned_edge=LEFT)
        rows.add(hdr)
        for i, (n, ins, cyc, cpi) in enumerate(RESULTS):
            r = VGroup(M(n, size=20, color=ACCENT), M(ins, size=20), M(cyc, size=20), M(cpi, size=20),
                       T("PASS", size=20, color=GOOD))
            for x, m in zip(xs, r):
                m.move_to([x, 1.75 - i * 0.55, 0], aligned_edge=LEFT)
            rows.add(r)
        self.say("Here are all six programs, measured on your pipelined CPU, each one checked "
                 "against the single-cycle CPU.", LaggedStart(*[FadeIn(r) for r in rows], lag_ratio=0.15),
                 run_time=2)
        self.say("Notice the CPI. Between one point four three and one point five, very close to "
                 "the one point five four of the benchmarks in course one. Real C code behaves just "
                 "like the benchmarks did: most lost cycles are flushes after branches, calls and "
                 "returns.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Writing your own")
        rules = bullet_list([
            "put  mine.c  in  sw/examples/  and  #include \"runtime.h\"",
            "print with  print(), print_int(), print_hex(), put_char()",
            "no printf, malloc or float: there is no C library",
            "* and / work, through libgcc (slowly)",
            "16 KB of code, 16 KB for data and stack",
            "return a value from main: it becomes the exit code",
        ], size=23).shift(UP * 0.3)
        run = M("$ .test/run_c.sh mine", size=22, color=GOOD).to_edge(DOWN, buff=0.7)
        self.say("Writing your own program is easy. Here are the rules of this little world.",
                 LaggedStart(*[FadeIn(r, shift=RIGHT * 0.2) for r in rules], lag_ratio=0.3), run_time=2.5)
        self.say("Then run it with run_c dot sh. If the two CPUs ever disagree, it says FAIL, and "
                 "you have found either a CPU bug or a program that reads uninitialised memory.",
                 FadeIn(run))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What comes next")
        im = self.image("roadmap.png", 12.8).shift(DOWN * 0.4)
        self.say("This completes step one of your roadmap: C runs on your CPU. But be honest about "
                 "one thing: the memory map, the bigger memories and the console all live in the "
                 "testbench. On an FPGA board there is no testbench.", FadeIn(im))
        self.say("So the next step is yours to build in Verilog: the SoC. A real address decoder, "
                 "real 16 kilobyte memories, and a UART instead of the console address, so your "
                 "programs can print to a terminal on your laptop. Then interrupts, then a boot "
                 "loader, and finally branch prediction, measured with the C programs you can now "
                 "write.")
        self.clear_all()

        self.outro([
            "Pointers are addresses in registers; a[j] is a load from base + 4j.",
            "Recursion uses one stack frame per call.",
            "Strings are bytes ending in 0; .data can change, .rodata cannot.",
            "% and / go through libgcc and dominate programs like primes.",
            "Real C code runs at CPI 1.43 to 1.50 on your pipeline.",
        ])
        self.say("Well done. You started with a single-cycle CPU, made it a pipeline, and now it "
                 "runs real C programs. See you in the SoC course.")
