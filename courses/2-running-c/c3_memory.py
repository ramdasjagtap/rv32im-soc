"""Course 2, lesson 3 - Memory: where everything lives."""
from c_common import *

SUM10 = """#include "runtime.h"

int numbers[10] =
    {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};
int calls;

int main(void)
{
    int sum = 0;
    for (int i = 0; i < 10; i++)
        sum += numbers[i];
    print("sum of 1..10 = ");
    print_int(sum);
    return 0;
}"""

LINK = """MEMORY
{
  ROM (rx) : ORIGIN = 0x00000000, LENGTH = 16K
  RAM (rw) : ORIGIN = 0x00010000, LENGTH = 16K
}
SECTIONS
{
  .text   : { KEEP(*(.text.start)) *(.text*) } > ROM
  .rodata : { *(.rodata*) }  > RAM
  .data   : { *(.data*)   }  > RAM
  .bss    : { __bss_start = .;  *(.bss*)
              __bss_end = .; }  > RAM
  __stack_top = ORIGIN(RAM) + LENGTH(RAM);
}"""


class C3_Memory(CLesson):
    lesson_id = "03"
    lesson_title = "Memory: where everything lives"
    video_name = "c3_memory"

    def construct(self):
        self.intro()

        # ------------------------------------------------------------------
        self.chapter("A program has different kinds of stuff")
        c = self.code(SUM10, size=18, max_w=7.0, max_h=5.6).to_edge(LEFT, buff=0.4)
        self.say("Look at a C program and ask: what has to be stored where? It is not only "
                 "instructions. There are numbers, text, variables. The compiler sorts all of it "
                 "into groups called sections.", FadeIn(c))
        secs = [
            ("int main", ".text", "the instructions", SC["IF"],
             "The machine code itself goes into a section called dot text."),
            ("\"sum of 1..10 = \"", ".rodata", "constants: strings, tables", SC["ID"],
             "Text in quotes is a constant that never changes. It goes into dot rodata, read-only "
             "data."),
            ("int numbers[10]", ".data", "globals with a start value", SC["EX"],
             "A global variable with a starting value, like our array, goes into dot data. Its ten "
             "starting values must already be in memory when the program begins."),
            ("int calls;", ".bss", "globals that start at 0", SC["MEM"],
             "A global without a value starts at zero. That is dot bss. Only its size is stored, "
             "and the start-up code fills it with zeros."),
            ("int sum = 0", "stack", "local variables, return addresses", SC["WB"],
             "And local variables inside functions live on the stack, which grows and shrinks "
             "while the program runs. Here sum even stays in a register."),
        ]
        tags = VGroup()
        for i, (key, name, what, col, line) in enumerate(secs):
            tag = VGroup(block(name, 1.45, 0.55, color=col, size=17),
                         T(what, size=16, color=DIM)).arrange(RIGHT, buff=0.25)
            tag.move_to([3.6, 2.3 - i * 0.95, 0], aligned_edge=LEFT).shift(LEFT * 1.2)
            mk = self.mark(c, key, color=col)
            tags.add(tag)
            self.say(line, Create(mk), FadeIn(tag, shift=LEFT * 0.2), run_time=0.8)
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Your CPU has two memories")
        cpu = block("CPU core", 2.6, 2.2, color=ACCENT, size=22)
        im = block("instruction\nmemory", 2.6, 1.3, color=SC["IF"], size=18)
        dm = block("data\nmemory", 2.6, 1.3, color=SC["MEM"], size=18)
        VGroup(im, cpu, dm).arrange(RIGHT, buff=2.0).shift(DOWN * 0.1)
        a1 = Arrow(im.get_right(), cpu.get_left(), buff=0.1, color=SC["IF"])
        a2 = DoubleArrow(cpu.get_right(), dm.get_left(), buff=0.1, color=SC["MEM"])
        l1 = T("fetch only", size=18, color=SC["IF"]).next_to(a1, UP, buff=0.1)
        l2 = T("lw / sw", size=18, color=SC["MEM"]).next_to(a2, UP, buff=0.1)
        self.say("Now remember how your CPU is built. It has two separate memories. Fetch reads "
                 "instructions from instruction memory. Loads and stores, lw and sw, only talk to "
                 "data memory.", FadeIn(VGroup(im, cpu, dm)), GrowArrow(a1), GrowArrow(a2),
                 FadeIn(l1), FadeIn(l2), run_time=1.5)
        q = T("So where must the string \"sum of 1..10 = \" live?", size=26, color=ACCENT).to_edge(DOWN, buff=1.0)
        self.say("That has a surprising consequence. The string constant is read by print, with "
                 "load instructions. A load can only see data memory. So even though it is "
                 "constant, dot rodata must be in data memory, not next to the code.", Write(q))
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The memory map")
        bar_x = -1.6
        regions = [
            ("0x0000_0000", "ROM  16 KB", ".text  (your instructions)", SC["IF"], 2.4, 1.2),
            ("0x0001_0000", "RAM  16 KB", ".rodata  .data  .bss\n\n    free\n\nstack  (grows down)", SC["MEM"], 0.2, 2.4),
            ("0x1000_0000", "I/O", "CONSOLE  EXIT  CYCLES", BAD, -2.6, 0.9),
        ]
        g = VGroup()
        for addr, name, inside, col, y, h in regions:
            r = Rectangle(width=4.2, height=h, stroke_color=col, stroke_width=3, fill_color=BOX,
                          fill_opacity=1).move_to([bar_x, y, 0])
            g.add(VGroup(r, T(inside, size=18).move_to(r),
                         M(addr, size=18, color=col).next_to(r, LEFT, buff=0.25).align_to(r, UP),
                         T(name, size=19, color=col, weight=BOLD).next_to(r, RIGHT, buff=0.3)))
        top = M("0x0001_4000  __stack_top", size=16, color=DIM).next_to(g[1][0], LEFT, buff=0.25).align_to(g[1][0], DOWN)
        self.say("So we need a map: a rule that says which address is what. This is the one used "
                 "in this course.", LaggedStart(*[FadeIn(x) for x in g], lag_ratio=0.3), run_time=1.5)
        expl = [
            "Address zero is ROM, the instruction memory. After reset the PC starts at zero, so the "
            "program's first instruction must be there. 16 kilobytes, 32 times more than the 512 "
            "words before.",
            "At hex one zero zero zero zero starts RAM, the data memory, also 16 kilobytes. "
            "Constants, globals and zero-globals go to the bottom.",
            "The stack starts at the very top of RAM and grows down towards them.",
            "And far away, at hex one zero zero zero zero zero zero zero, three addresses that "
            "are not memory at all. They are how the program prints and stops. Lesson four.",
        ]
        for i, line in enumerate(expl):
            anims = [Indicate(g[min(i, 2)][0], color=ACCENT, scale_factor=1.03)]
            if i == 2:
                anims = [FadeIn(top)]
            self.say(line, *anims)
        self.say("The empty space between the regions does not exist in hardware. The address "
                 "decoder simply looks at the top bits of an address to pick ROM, RAM or I/O.")
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("The linker script writes the map down")
        ls = self.code(LINK, lang="text", size=19, max_h=5.6)
        self.note("```\n" + LINK + "\n```\n\n(the full file is `sw/link.ld`)")
        self.say("The linker learns this map from a file called the linker script, sw slash link "
                 "dot ld. Here are its important lines.", FadeIn(ls))
        talk = [
            (["MEMORY", "RAM (rw)"], "MEMORY lists the two memories with their start address and size."),
            ([".text   :"], "dot text goes into ROM. KEEP text dot start makes sure the start-up code "
                            "comes first, at address zero."),
            ([".rodata :", ".data   :"], "rodata and data go into RAM, because loads must be able "
                                         "to read them."),
            ([".bss    :", "__bss_end"], "For bss, the script records where it starts and ends, so "
                                         "the start-up code knows what to fill with zeros."),
            (["__stack_top"], "And stack top is the end of RAM, where the stack pointer begins."),
        ]
        box = None
        for keys, line in talk:
            nb = self.mark(ls, *keys)
            self.say(line, ReplacementTransform(box, nb) if box else Create(nb), run_time=0.6)
            box = nb
        self.clear_all()

        # ------------------------------------------------------------------
        self.chapter("Two memory images")
        th = VGroup(T("text.hex  →  ROM", size=28, color=SC["IF"], weight=BOLD),
                    M("\n".join(read("build/sw/sum10_exit/text.hex").split()[:6]) + "\n...", size=26,
                      color=FG)).arrange(DOWN, aligned_edge=LEFT, buff=0.2)
        dd = read("build/sw/sum10_exit/data.hex").split()
        dh = VGroup(T("data.hex  →  RAM", size=28, color=SC["MEM"], weight=BOLD),
                    M(dd[0] + "\n" + "\n".join(" ".join(dd[1 + 4 * k:5 + 4 * k]) for k in range(5)) + "\n...",
                      size=26, color=FG)).arrange(DOWN, aligned_edge=LEFT, buff=0.25)
        VGroup(th, dh).arrange(RIGHT, buff=2.5, aligned_edge=UP).shift(UP * 0.5)
        self.say("After linking, one more small script, elf2hex, splits the program into the two "
                 "files your memories need.", FadeIn(th), FadeIn(dh))
        self.say("text dot hex has one instruction word per line, for ROM. data dot hex has the "
                 "bytes of rodata and data, for RAM. Look: 01, 00, 00, 00, then 02, 00, 00, 00. "
                 "Those are our numbers one and two, four bytes each, lowest byte first.",
                 Indicate(dh[1], color=ACCENT, scale_factor=1.03))
        tb = T("The testbench loads both files into the memories before reset ends.\n"
               "A real chip would need a boot loader to do that (roadmap step 4).",
               size=21, color=DIM).to_edge(DOWN, buff=0.6)
        self.say("The testbench loads both files before the CPU starts. On a real chip nobody "
                 "would do that for you: a boot loader has to copy the data into RAM. That is "
                 "exactly step four of your roadmap.", FadeIn(tb))
        self.clear_all()

        self.outro([
            ".text code, .rodata constants, .data globals, .bss zero globals, stack locals.",
            "Loads only see data memory, so .rodata goes to RAM too.",
            "Map: ROM at 0, RAM at 0x0001_0000, I/O at 0x1000_0000.",
            "The linker script sw/link.ld writes the map down.",
            "elf2hex makes text.hex (ROM) and data.hex (RAM).",
        ], next_title="Start-up code, the stack, and printing")
