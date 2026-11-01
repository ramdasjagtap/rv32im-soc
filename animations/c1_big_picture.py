"""Course 2, lesson 1 - Where we are, and the road from C to your CPU."""
from c_common import *


class C1_BigPicture(CLesson):
    lesson_id = "01"
    lesson_title = "Where we are, and the road to C"
    video_name = "c1_big_picture"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("What you built in course 1")
        im = self.image("pipeline_datapath.png", 12.6).shift(DOWN * 0.35)
        self.say("Welcome back. In the first course you turned your single-cycle RISC-V CPU into a "
                 "five-stage pipeline. Fetch, decode, execute, memory and write back, with a "
                 "pipeline register between every two stages.", FadeIn(im), run_time=1.5)
        self.say("You also built a hazard unit. It forwards results that are needed right away, it "
                 "stalls for one cycle after a load, and it flushes the wrong instructions behind a "
                 "taken branch.")
        self.play(FadeOut(im))
        facts = bullet_list([
            "11 test programs: registers and memory identical to the single-cycle CPU",
            "5 benchmark programs: CPI 1.54",
            "Fmax up on all three targets (Artix-7, Cyclone IV, sky130)",
        ], size=26).shift(UP * 0.4)
        self.say("And you proved that it works. Eleven test programs end with exactly the same "
                 "registers and memory as the single-cycle CPU, and the benchmarks run with a CPI "
                 "of 1.54.", LaggedStart(*[FadeIn(f, shift=RIGHT * 0.2) for f in facts], lag_ratio=0.4),
                 run_time=2)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Every program so far was assembly")
        asm = self.code(read(".test/programs/forward.S").split(".globl _start")[1].split("# ---- distance 2")[0]
                        .replace("\n_start:", "_start:").strip("\n"), lang="asm", size=18, max_h=5.2)
        self.say("But look at how those programs were written. By hand, in assembly language, one "
                 "instruction per line. That is fine for testing a CPU, but nobody writes real "
                 "software like this.", FadeIn(asm))
        self.say("Real programs are written in a language like C, and a compiler turns them into "
                 "instructions. In this course you will run C programs on the CPU you built.")
        self.play(FadeOut(asm))

        # ------------------------------------------------------------------
        self.chapter("The goal of this course")
        src = self.code(pretty(read("sw/examples/sum10.c").split("*/", 1)[1].strip("\n")), size=18,
                        max_w=6.8, max_h=5.2)
        src.to_edge(LEFT, buff=0.5)
        term = self.terminal(["$ .test/run_c.sh sum10", "=== sum10", "sum of 1..10 = 55"], size=22)
        term.next_to(src, RIGHT, buff=0.5).shift(DOWN * 0.6)
        self.say("Here is where we are going. This is a small C program. It adds the numbers one to "
                 "ten and prints the answer.", FadeIn(src))
        self.say("And this is your pipelined CPU running it. It really prints: sum of one to ten "
                 "equals fifty-five. By the end of lesson five you will understand every single step "
                 "that makes this happen.", FadeIn(term, shift=LEFT * 0.2))
        self.clear_all(keep_title=True)

        # ------------------------------------------------------------------
        self.chapter("The CPU only understands numbers")
        words = VGroup(*[M(w, size=24, color=SC["IF"]) for w in
                         read("build/sw/sum10_exit/text.hex").split()[16:25]]).arrange(DOWN, buff=0.12)
        words.shift(LEFT * 3)
        brace = Brace(words, RIGHT, color=DIM)
        what = T("this is all the CPU ever sees:\n32-bit instruction words in\ninstruction memory", size=24) \
            .next_to(brace, RIGHT, buff=0.3)
        self.say("Remember what your CPU actually does. Every cycle it reads one 32-bit word from "
                 "instruction memory and executes it. It has no idea what C is.",
                 LaggedStart(*[FadeIn(w) for w in words], lag_ratio=0.1), run_time=1.5)
        self.say("These nine words are the main function of our sum program, compiled. So somebody "
                 "has to turn C text into words like these. That somebody is a chain of programs "
                 "called the toolchain.", GrowFromCenter(brace), FadeIn(what))
        self.clear_all(keep_title=False)

        # ------------------------------------------------------------------
        self.chapter("From C to your CPU: the journey")
        steps = [("sum10.c", "your C code", SC["IF"]), ("compiler", "gcc", SC["ID"]),
                 ("assembler", "as", SC["ID"]), ("linker", "ld", SC["EX"]),
                 ("elf2hex", "two memory images", SC["MEM"]), ("your CPU", "in the testbench", SC["WB"])]
        boxes = VGroup(*[VGroup(block(a, 1.85, 0.85, color=c, size=17),
                                T(b, size=14, color=DIM)).arrange(DOWN, buff=0.12)
                         for a, b, c in steps]).arrange(RIGHT, buff=0.32).shift(UP * 0.9)
        arrows = VGroup(*[Arrow(boxes[i][0].get_right(), boxes[i + 1][0].get_left(), buff=0.04,
                                stroke_width=3, color=WIRE, max_tip_length_to_length_ratio=0.4)
                          for i in range(len(boxes) - 1)])
        explain = [
            "It starts with your C file, plain text.",
            "The compiler, gcc, translates C into RISC-V assembly: the same kind of text you wrote "
            "by hand in course one. That is lesson two.",
            "The assembler turns each assembly line into its 32-bit instruction word.",
            "The linker puts all the pieces together: your program, a small start-up file, a few "
            "helper functions, and a linker script that says where everything lives in memory. "
            "Lessons three and four.",
            "A small script turns the linked program into two files, one for instruction memory "
            "and one for data memory.",
            "And the testbench loads them into the memories around your CPU and lets it run. "
            "Lesson five puts it all together.",
        ]
        for i, line in enumerate(explain):
            anims = [FadeIn(boxes[i], shift=UP * 0.2)] + ([GrowArrow(arrows[i - 1])] if i else [])
            self.say(line, *anims, run_time=0.8)
        extra = VGroup(block("crt0.S\nstart-up", 1.6, 0.75, size=13, color=ACCENT),
                       block("runtime.c\nprint", 1.6, 0.75, size=13, color=ACCENT),
                       block("libgcc\nmul / div", 1.6, 0.75, size=13, color=ACCENT),
                       block("link.ld\nmemory map", 1.6, 0.75, size=13, color=ACCENT)) \
            .arrange(RIGHT, buff=0.25).next_to(boxes[3], DOWN, buff=1.0)
        lines = VGroup(*[Line(e.get_top(), boxes[3][1].get_bottom() + DOWN * 0.05, color=ACCENT,
                              stroke_width=2) for e in extra])
        self.say("These four extra pieces feed the linker. We will meet each one of them in this "
                 "course.", LaggedStart(*[FadeIn(e) for e in extra], lag_ratio=0.2), Create(lines))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("What changes in your CPU?")
        core = block("your pipelined\nCPU core\n(unchanged)", 3.2, 2.4, color=ACCENT, size=20)
        around = VGroup(
            block("ROM 16 KB\ninstructions", 2.6, 1.0, color=SC["IF"], size=16),
            block("RAM 16 KB\ndata + stack", 2.6, 1.0, color=SC["MEM"], size=16),
            block("I/O\nconsole, exit", 2.6, 1.0, color=BAD, size=16),
        ).arrange(DOWN, buff=0.35)
        VGroup(core, around).arrange(RIGHT, buff=1.6).shift(DOWN * 0.2)
        links = VGroup(*[Arrow(core.get_right(), a.get_left(), buff=0.1, stroke_width=3, color=WIRE)
                         for a in around])
        self.say("Here is the best news of the whole course. Your CPU core does not change at all. "
                 "Not one line of its Verilog.", FadeIn(core))
        self.say("What C needs lives around the core. Bigger memories, because C programs and their "
                 "data do not fit in 512 and 64 words. A fixed map that says which address is what. "
                 "And a way to print text and to stop, because there is no screen and no operating "
                 "system.", LaggedStart(*[FadeIn(a, shift=LEFT * 0.2) for a in around], lag_ratio=0.3),
                 Create(links), run_time=2)
        self.say("For now all of this lives in a testbench, so you can run C today. Later, in the SoC "
                 "step of the roadmap, you will build the same things as real hardware.")
        self.clear_all()

        self.outro([
            "Course 1: a verified 5-stage pipeline, CPI 1.54.",
            "The CPU only executes 32-bit instruction words.",
            "The toolchain turns C into those words: compiler, assembler, linker.",
            "Start-up code, a memory map, libgcc and a print library complete it.",
            "The CPU core stays exactly as it is.",
        ], next_title="From C to instructions: the compiler")
