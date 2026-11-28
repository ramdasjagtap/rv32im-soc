# Lesson 2: Polling versus interrupts

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-2) (length 07:00), or `videos/t2_polling_vs_interrupts.mp4` after `./render.sh`. Subtitles: `videos/t2_polling_vs_interrupts.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Two ways to wait
* `01:17` Measured, not imagined
* `02:36` Polling is not wrong
* `03:39` Exceptions and interrupts
* `04:38` One mechanism for both
* `05:17` What the hardware must provide
* `06:24` Recap

## Two ways to wait

**[00:05]** There are exactly two ways for a processor to learn that something has happened outside.

**[00:12]** The first: keep asking. Is there a byte? No. Is there a byte? No. That is polling, and it is what your echo program does today.

**[00:24]** The second: let the device tell you. The processor goes about its business, and when the byte arrives, the UART raises a signal and the processor is interrupted. That is an interrupt.

**[00:39]** Let us draw both on the same time axis: the forty three hundred cycles during which one character travels down the serial line at 115200 baud.

**[00:50]** With polling, the processor spends 4132 of them going round the same three instructions. Red means the cycles are gone: nothing useful happens.

**[01:00]** With an interrupt, the processor keeps running its own program. Only when the stop bit has arrived does it spend a short moment in a handler, the thin cyan sliver at the end, and then it goes back.

## Measured, not imagined

`data/irq_echo.c`, the same echo, interrupt driven:

```c
#include "runtime.h"

volatile unsigned int work;     /* main's counter: real work done while waiting */

void __attribute__((interrupt("machine"))) on_uart(void)
{
    int c = UART_RXDATA & 0xff;
    UART_STATUS = UART_RX_VALID;          /* clear rx_valid: the interrupt line drops */
    if (c >= 'a' && c <= 'z')
        c = c - 32;
    UART_TXDATA = c;
}

int main(void)
{
    asm volatile ("csrw mtvec, %0" :: "r"(on_uart));
    asm volatile ("csrs mie, %0"   :: "r"(1u << 11));   /* MEIE: the UART line */
    asm volatile ("csrsi mstatus, 8");                  /* MIE: interrupts on   */
    for (;;)
        work++;
}
```

**[01:18]** Is that picture honest? I built a reference copy of your pipeline with the trap hardware this course recommends, and ran the same echo, written with an interrupt handler. The copy is not in the repository: that hardware is yours to write.

**[01:37]** The handler does what get char and put char did: read the byte, clear receive valid, convert, send. Do not worry yet about the attribute or the strange CSR lines; lessons three to five explain every one of them.

**[01:54]** And main? Main no longer waits at all. It just counts, forever. That counter is our stand-in for real work.

**[02:03]** Here are the measured numbers. The trap is taken in the very cycle the byte becomes valid, and 25 cycles later the handler has returned.

**[02:14]** In the same window, main went round its loop 702 times. Compare that with the 692 passes of pure waiting before. Same hardware, same byte, but the processor's attention is free.

**[02:27]** Twenty five cycles out of forty three hundred: about six tenths of one percent of the processor.

## Polling is not wrong

**[02:36]** Now a word of caution, because engineering is about trade-offs. Polling is not wrong. It is wrong for the echo program, which waits a long time for rare events.

**[02:49]** Poll when events come back to back and you have nothing else to do. Then an interrupt only adds the cost of entering and leaving a handler, for every single event.

**[03:02]** Interrupt when events are rare or irregular, or when the processor has other work, or should sleep until something happens.

**[03:12]** Your bootloader is the perfect example. While a program streams in, the bytes arrive one after another and there is nothing else to do. It stays polled, and that is the right decision.

**[03:26]** For completeness: large systems have a third way, direct memory access, a small engine that moves whole blocks of data without the processor. We will not need it.

## Exceptions and interrupts

**[03:39]** Now some vocabulary, because the words matter. There are two kinds of events that stop a program.

**[03:48]** An exception is synchronous. It is caused by the instruction itself: an illegal word, an ecall, an ebreak, a misaligned access, a page fault in a machine with virtual memory. Run the program again with the same input, and it happens at exactly the same instruction.

**[04:08]** An interrupt is asynchronous. It comes from outside: a timer, a device, another core. It has nothing to do with the instruction that happens to be running. Run the program again, and it lands somewhere else.

**[04:24]** And the word for either one is trap. A trap stops the normal flow and runs a handler. This is the RISC-V terminology, and we will use it from now on.

## One mechanism for both

**[04:39]** Why should one mechanism serve both? Look at what has to happen. Stop the program. Jump to a handler. Deal with the cause. Return.

**[04:49]** Only two details differ: what caused the trap, and where to come back to. The hardware path is the same, so we build it once.

**[05:00]** The second row is subtle, and we will return to it in lesson four. An instruction that caused an exception must not simply run again. An instruction that was interrupted never ran at all, so it must.

## What the hardware must provide

**[05:18]** So, as an architect, write down what the hardware must provide. A list of requirements, before any design.

**[05:26]** Somewhere to go: the address of the handler, the trap vector, mtvec. Somewhere to remember where we were: mepc. A record of why: mcause.

**[05:37]** Switches to turn interrupts on and off, globally with the MIE bit of mstatus, and per source with mie. A way to see what is waiting: mip. And a way back: the instruction mret.

**[05:52]** Notice that almost all of them are registers, but not ordinary ones. They control the processor itself. RISC-V calls them control and status registers, CSRs, and keeps them in a separate address space. To reach them, we first need new instructions. That is the extension called Zicsr.

**[06:12]** Here is a question to think about before the next lesson. Why not simply make these ordinary memory-mapped registers, like the UART's? What could go wrong?

## Recap

**[06:25]** Polling asks again and again; an interrupt lets the device signal the CPU.

**[06:31]** Measured: polling spends 4132 cycles per character, the handler 25.

**[06:36]** Polling is still right when events come back to back: the bootloader stays polled.

**[06:42]** Exception: caused by an instruction. Interrupt: caused by the outside. Trap: either.

**[06:48]** The hardware needs mtvec, mepc, mcause, enables, pending bits, and mret.

**[06:53]** In the next lesson: Zicsr: six instructions for a second register file.
