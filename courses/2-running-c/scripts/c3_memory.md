# Lesson 3: Memory: where everything lives

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-3) (length 04:47), or `videos/c3_memory.mp4` after `./render.sh`. Subtitles: `videos/c3_memory.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` A program has different kinds of stuff
* `01:07` Your CPU has two memories
* `01:38` The memory map
* `02:46` The linker script writes the map down
* `03:32` Two memory images
* `04:17` Recap

## A program has different kinds of stuff

**[00:05]** Look at a C program and ask: what has to be stored where? It is not only instructions. There are numbers, text, variables. The compiler sorts all of it into groups called sections.

**[00:20]** The machine code itself goes into a section called dot text.

**[00:25]** Text in quotes is a constant that never changes. It goes into dot rodata, read-only data.

**[00:33]** A global variable with a starting value, like our array, goes into dot data. Its ten starting values must already be in memory when the program begins.

**[00:44]** A global without a value starts at zero. That is dot bss. Only its size is stored, and the start-up code fills it with zeros.

**[00:56]** And local variables inside functions live on the stack, which grows and shrinks while the program runs. Here sum even stays in a register.

## Your CPU has two memories

**[01:07]** Now remember how your CPU is built. It has two separate memories. Fetch reads instructions from instruction memory. Loads and stores, lw and sw, only talk to data memory.

**[01:20]** That has a surprising consequence. The string constant is read by print, with load instructions. A load can only see data memory. So even though it is constant, dot rodata must be in data memory, not next to the code.

## The memory map

**[01:39]** So we need a map: a rule that says which address is what. This is the one used in this course.

**[01:48]** Address zero is ROM, the instruction memory. After reset the PC starts at zero, so the program's first instruction must be there. 16 kilobytes, 32 times more than the 512 words before.

**[02:02]** At hex one zero zero zero zero starts RAM, the data memory, also 16 kilobytes. Constants, globals and zero-globals go to the bottom.

**[02:12]** The stack starts at the very top of RAM and grows down towards them.

**[02:19]** And far away, at hex one zero zero zero zero zero zero zero, three addresses that are not memory at all. They are how the program prints and stops. Lesson four.

**[02:32]** The empty space between the regions does not exist in hardware. The address decoder simply looks at the top bits of an address to pick ROM, RAM or I/O.

## The linker script writes the map down

```
MEMORY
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
}
```

(the full file is `sw/link.ld`)

**[02:46]** The linker learns this map from a file called the linker script, sw slash link dot ld. Here are its important lines.

**[02:56]** MEMORY lists the two memories with their start address and size.

**[03:01]** dot text goes into ROM. KEEP text dot start makes sure the start-up code comes first, at address zero.

**[03:10]** rodata and data go into RAM, because loads must be able to read them.

**[03:17]** For bss, the script records where it starts and ends, so the start-up code knows what to fill with zeros.

**[03:26]** And stack top is the end of RAM, where the stack pointer begins.

## Two memory images

**[03:33]** After linking, one more small script, elf2hex, splits the program into the two files your memories need.

**[03:41]** text dot hex has one instruction word per line, for ROM. data dot hex has the bytes of rodata and data, for RAM. Look: 01, 00, 00, 00, then 02, 00, 00, 00. Those are our numbers one and two, four bytes each, lowest byte first.

**[04:00]** The testbench loads both files before the CPU starts. On a real chip nobody would do that for you: a boot loader has to copy the data into RAM. That is exactly step four of your roadmap.

## Recap

**[04:18]** .text code, .rodata constants, .data globals, .bss zero globals, stack locals.

**[04:23]** Loads only see data memory, so .rodata goes to RAM too.

**[04:28]** Map: ROM at 0, RAM at 0x0001_0000, I/O at 0x1000_0000.

**[04:33]** The linker script sw/link.ld writes the map down.

**[04:37]** elf2hex makes text.hex (ROM) and data.hex (RAM).

**[04:41]** In the next lesson: Start-up code, the stack, and printing.
