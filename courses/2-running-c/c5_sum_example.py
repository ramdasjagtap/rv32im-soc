"""Course 2, lesson 5 - Example: the sum of 10 numbers, end to end."""
from c_common import *


class C5_SumExample(CLesson):
    lesson_id = "05"
    lesson_title = "Example: the sum of 10 numbers"
    video_name = "c5_sum_example"

    def construct(self):
        self.intro()
        src = pretty(read("sw/examples/sum10_exit.c").split("*/", 1)[1].strip("\n"))

        # ------------------------------------------------------------------
        self.chapter("Step 1: write the program")
        c = self.code(src, size=21, max_h=4.6)
        self.note("`sw/examples/sum10_exit.c`:\n\n```c\n" + src + "\n```")
        self.say("Time to put everything together. Here is our first real C program for your CPU, "
                 "sw slash examples slash sum10 underscore exit dot c. It adds ten numbers and "
                 "returns the sum. No printing yet: the answer comes back as the exit code.", FadeIn(c))
        self.say("Notice that it does not include anything. It needs no library at all, only the "
                 "start-up code that calls main.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 2: build it")
        t = self.terminal(["$ sw/build.sh sw/examples/sum10_exit.c",
                           "build/sw/sum10_exit/prog.elf: .text 100 bytes, .rodata 0 bytes,",
                           "                             .data 40 bytes, .bss 0 bytes",
                           "$ ls build/sw/sum10_exit/",
                           "data.hex  prog.dis  prog.elf  text.hex"], size=19)
        self.say("Build it with one command. The script compiles, links, and writes four files.",
                 FadeIn(t))
        self.say("The report says dot text is one hundred bytes: twenty-five instructions. And dot "
                 "data is forty bytes: our ten numbers, four bytes each. Exactly what we expect.",
                 Indicate(t.rows[1], color=ACCENT, scale_factor=1.02), Indicate(t.rows[2], color=ACCENT, scale_factor=1.02))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 3: look inside")
        crt = dis_function("_start", "sum10_exit")
        mn = dis_function("main", "sum10_exit")
        d1 = self.code("\n".join(crt), lang="asm", size=18, max_w=6.4, max_h=5.9).to_edge(LEFT, buff=0.5)
        d2 = self.code("\n".join(mn), lang="asm", size=18, max_w=6.0, max_h=5.9)
        d2.next_to(d1, RIGHT, buff=0.5).align_to(d1, UP)
        h1 = T("_start  (crt0.S)  16 instructions", size=19, color=ACCENT).next_to(d1, DOWN, buff=0.15)
        h2 = T("main  9 instructions", size=19, color=GOOD).next_to(d2, DOWN, buff=0.15)
        self.note("`build/sw/sum10_exit/prog.dis`:\n\n```\n" + "\n".join(crt + [""] + mn) + "\n```")
        self.say("prog dot dis is the disassembly: the whole program, every single instruction your "
                 "CPU will see. All twenty-five of them fit on one screen.", FadeIn(d1), FadeIn(d2))
        self.say("The first sixteen are crt0, from lesson four: stack pointer, the bss loop, call "
                 "main, and the store to EXIT.", Create(SurroundingRectangle(d1, color=ACCENT, buff=0.05)),
                 FadeIn(h1))
        self.say("The last nine are main, from lesson two. That is the entire program. Nothing "
                 "hidden, no operating system.", Create(SurroundingRectangle(d2, color=GOOD, buff=0.05)),
                 FadeIn(h2))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 4: run it on your CPU")
        t2 = self.terminal(["$ .test/run_c.sh sum10_exit",
                            "",
                            "program     exit  instructions  pipelined cycles   CPI  result",
                            "sum10_exit    55            57                85  1.49  PASS"], size=19)
        self.say("Now run it. The script runs the program on your pipelined CPU and on the frozen "
                 "single-cycle CPU, and checks that both give the same result.", FadeIn(t2))
        self.say("Exit code fifty-five. One plus two plus three, up to ten, is fifty-five. Your "
                 "pipelined CPU just ran its first C program.", Indicate(t2.rows[3], color=GOOD, scale_factor=1.02))
        self.clear_all(keep_title=True)

        # ------------------------------------------------------------------
        self.chapter("Where do 57 instructions and 85 cycles come from?")
        acc = VGroup(
            M("crt0 before main      9 instructions", size=21),
            M("main: 4 + 10 x 4 + 1  45 instructions", size=21),
            M("crt0 after main       3 instructions", size=21),
            M("total                 57 instructions", size=21, color=ACCENT),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.16).shift(UP * 1.6)
        self.say("Let's check every number, because you can. crt0 runs nine instructions before main. "
                 "The bss is empty, so its loop exits at once.", FadeIn(acc[0]))
        self.say("main: four to set up, ten loop rounds of four instructions, and the return. Forty "
                 "five. Then three more in crt0 to write the exit code. Fifty-seven.",
                 FadeIn(acc[1]), FadeIn(acc[2]), FadeIn(acc[3]))
        cyc = VGroup(
            M("57 instructions                     57 cycles", size=21),
            M("pipeline fill (5 stages)            + 4", size=21),
            M("taken bgeu in crt0          1 x 2   + 2", size=21),
            M("call main, return (jalr)    2 x 2   + 4", size=21),
            M("loop bne taken              9 x 2   + 18", size=21),
            M("                                    = 85 cycles,  CPI 1.49", size=21, color=ACCENT),
        ).arrange(DOWN, aligned_edge=LEFT, buff=0.14).next_to(acc, DOWN, buff=0.6)
        self.say("And the eighty-five cycles? Fifty-seven for the instructions, plus four to fill "
                 "the pipeline at the start.", FadeIn(cyc[0]), FadeIn(cyc[1]))
        self.say("Plus two for every flush from course one. One taken bgeu in crt0, the call and the "
                 "return, and the loop branch, taken nine times. Twelve flushes, twenty-four cycles. "
                 "Fifty-seven plus four plus twenty-four is exactly eighty-five.",
                 LaggedStart(*[FadeIn(x) for x in cyc[2:]], lag_ratio=0.4), run_time=2)
        self.say("There is no load-use stall here, because gcc placed the add two instructions after "
                 "the load. Everything you learned about hazards shows up in a real C program.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Step 5: print the answer")
        src2 = pretty(read("sw/examples/sum10.c").split("*/", 1)[1].strip("\n"))
        c2 = self.code(src2, size=18, max_w=7.0, max_h=5.4).to_edge(LEFT, buff=0.4)
        t3 = self.terminal(["$ .test/run_c.sh sum10", "=== sum10", "sum of 1..10 = 55", "",
                            "instructions 321", "cycles       474", "CPI          1.48"], size=19)
        t3.next_to(c2, RIGHT, buff=0.5)
        self.note("`sw/examples/sum10.c`:\n\n```c\n" + src2 + "\n```")
        self.say("Exit codes are a little boring. sum10 dot c includes runtime dot h and prints the "
                 "result with print and print_int.", FadeIn(c2))
        self.say("And there it is: sum of one to ten equals fifty-five, printed by your CPU, one "
                 "character at a time, through the CONSOLE address.", FadeIn(t3, shift=LEFT * 0.2))
        self.say("Look at the cost though. Three hundred and twenty-one instructions instead of "
                 "fifty-seven, and the adding did not change. The rest is printing: a few "
                 "instructions for every character, and print_int needs divide by ten to turn "
                 "fifty-five into the characters five and five. Divide comes from libgcc, in "
                 "software.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Try it yourself")
        ex = bullet_list([
            "change the numbers, or use 20 of them",
            "print the largest number in the array",
            "print the average (uses __divsi3)",
            "print the sum of squares (uses __mulsi3)",
            "count the cycles: read CYCLES before and after the loop",
        ], size=24).shift(UP * 0.4)
        how = M("cp sw/examples/sum10.c sw/examples/mine.c  ...  .test/run_c.sh mine", size=19,
                color=GOOD).to_edge(DOWN, buff=0.8)
        self.say("Now it is your turn. Copy sum10 dot c to a new file in sw slash examples, change "
                 "it, and run it with run_c dot sh and its name. Here are five ideas, from easy to "
                 "a little harder.", LaggedStart(*[FadeIn(e, shift=RIGHT * 0.2) for e in ex], lag_ratio=0.3),
                 FadeIn(how), run_time=2.5)
        self.say("For the last one: read CYCLES into a variable before and after the loop, and "
                 "print the difference. Your program measures itself.")
        self.clear_all()

        self.outro([
            "sw/build.sh compiles and links; prog.dis shows every instruction.",
            ".test/run_c.sh runs it on both CPUs and checks they agree.",
            "sum10_exit: 57 instructions, 85 cycles, exit code 55.",
            "Every extra cycle is a pipeline fill or a branch/jump flush.",
            "Printing numbers costs more than the sum: division in software.",
        ], next_title="Bigger C programs")
