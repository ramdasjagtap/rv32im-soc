# Lesson 5: The software side: handlers in C

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-5) (length 09:08), or `videos/t5_handlers_in_c.mp4` after `./render.sh`. Subtitles: `videos/t5_handlers_in_c.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` A handler is not a function call
* `01:21` Let the compiler do it
* `02:07` The expensive version: calling a function
* `03:02` Switching interrupts on
* `04:01` The interrupt-driven echo, measured
* `05:04` The timer: mtime and mtimecmp
* `06:04` A periodic tick
* `06:55` Four classic bugs
* `08:29` Recap

## A handler is not a function call

**[00:06]** The hardware saves the program counter in mepc and jumps to mtvec. Everything else is software, and software is where most interrupt bugs live.

**[00:17]** Here is the main loop of the interrupt driven echo, real compiler output. The load has just put a value into a5. Now, between two instructions, the interrupt arrives.

**[00:29]** The handler starts running. Notice that it also uses a5, and a4. If it simply overwrote them, then after mret, main would continue with a garbage value in a5.

**[00:42]** With a normal function call, this is not a problem. The calling convention says the caller must save the temporary and argument registers, because it knows it is making a call.

**[00:56]** An interrupt is different. The interrupted code did not call anybody. It had no chance to save anything. So the handler must save every register it touches, temporaries included.

**[01:08]** And it must return with mret, which restores the interrupt enable and jumps to mepc. A plain return would jump to whatever happens to be in ra.

## Let the compiler do it

Source (`data/csr_demo.c`):

```c
void __attribute__((interrupt("machine")))
trap_handler(void) {
    ticks = ticks + 1;
}
```

gcc 13.2, `-O2` (`data/csr_demo.dis`):

```
  0: addi sp,sp,-16
  4: sw a4,12(sp)
  8: lui a4,0x0
  c: sw a5,8(sp)
 10: lw a5,0(a4)
 14: addi a5,a5,1
 18: sw a5,0(a4)
 1c: lw a4,12(sp)
 20: lw a5,8(sp)
 24: addi sp,sp,16
 28: mret
```

**[01:22]** Writing this save and restore code by hand, in assembly, is tedious and easy to get wrong. Fortunately, gcc can do it. You mark the function with the attribute interrupt, machine.

**[01:35]** Here is a tiny handler that only counts ticks, and next to it, what gcc made of it. It reserves sixteen bytes of stack, saves a4 and a5, the two registers it needs, and does its work.

**[01:51]** Then it restores both registers, gives the stack back, and ends with mret instead of ret. Eleven instructions in all. Only the registers it really uses are saved.

## The expensive version: calling a function

A handler that calls a function (`data/uart_handler_call.c`, gcc 13.2 `-O2`):

```
  0: addi sp,sp,-64
  4: sw a5,24(sp)
  8: lui a5,0x10001
  c: sw a0,44(sp)
 10: lw a0,8(a5)
 14: sw a4,28(sp)
 18: sw ra,60(sp)
 1c: andi a0,a0,255
 20: sw t0,56(sp)
 24: sw t1,52(sp)
 28: sw t2,48(sp)
 2c: sw a1,40(sp)
 30: sw a2,36(sp)
 34: sw a3,32(sp)
 38: sw a6,20(sp)
 3c: sw a7,16(sp)
 40: sw t3,12(sp)
 44: sw t4,8(sp)
 48: sw t5,4(sp)
 4c: sw t6,0(sp)
 50: auipc ra,0x0
 54: jalr ra,0(ra)
 58: lui a5,0x10001
 5c: addi a4,zero,2
 60: sw a4,4(a5)
 64: lw ra,60(sp)
 68: lw t0,56(sp)
 6c: lw t1,52(sp)
 70: lw t2,48(sp)
 74: lw a0,44(sp)
 78: lw a1,40(sp)
 7c: lw a2,36(sp)
 80: lw a3,32(sp)
 84: lw a4,28(sp)
 88: lw a5,24(sp)
 8c: lw a6,20(sp)
 90: lw a7,16(sp)
 94: lw t3,12(sp)
 98: lw t4,8(sp)
 9c: lw t5,4(sp)
 a0: lw t6,0(sp)
 a4: addi sp,sp,64
 a8: mret
```

**[02:07]** Now a small change. The handler reads the received byte and passes it to another function, on key. Look what that does to the compiled code.

**[02:19]** Forty three instructions. Sixteen stores at the start, sixteen loads at the end.

**[02:25]** Why? The compiler cannot see inside on key. That function is allowed to use any caller saved register: ra, the seven temporaries and the eight argument registers. Sixteen registers.

**[02:38]** As far as the compiler knows, the interrupted code needs all of them. So all sixteen are saved and restored, every time.

**[02:47]** The rule that follows is one every embedded programmer learns. Keep handlers short. Do the urgent part, set a flag or put the byte in a buffer, and let main do the rest.

## Switching interrupts on

`data/irq_echo.c`:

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

Its main, compiled (`data/irq_echo.dis`):

```
 b0: lui a5,0x0
 b4: addi a5,a5,84
 b8: csrrw zero,mtvec,a5
 bc: lui a5,0x1
 c0: addi a5,a5,-2048
 c4: csrrs zero,mie,a5
 c8: csrrsi zero,mstatus,8
 cc: lui a4,0x10
 d0: lw a5,0(a4)
 d4: addi a5,a5,1
 d8: sw a5,0(a4)
 dc: jal zero,d0
```

**[03:03]** Here is the main function of the interrupt driven echo, and its real compiled code. Setting up takes three CSR instructions.

**[03:12]** First, write the handler's address into mtvec. Where to go.

**[03:17]** Second, set bit eleven of mie: the machine external interrupt, which in our design is the UART's receive line. The compiler built the value 0x800 with lui and addi.

**[03:30]** Third, set MIE, bit three of mstatus. That is the master switch. From this instruction on, the byte can interrupt.

**[03:39]** The order matters. Enable last, after mtvec points somewhere sensible. Otherwise an early interrupt would jump to address zero, which is the start of the program.

**[03:51]** After that, main simply increments a counter, forever. That counter is our measure of how much real work main gets done.

## The interrupt-driven echo, measured

**[04:02]** And the handler. Read the byte, clear rx valid so the interrupt line drops, turn a lower case letter into upper case, and send it back. gcc made 23 instructions of it.

**[04:16]** We ran this program on the reference design, at the board's real speed: fifty megahertz, 115,200 baud, and sent one byte.

**[04:25]** The trap is taken in the very cycle that rx valid rises. The handler's first instruction reaches the execute stage three cycles later, and mret leaves it twenty five cycles after the trap.

**[04:39]** And main? In the same window, its loop ran seven hundred and two times. It barely noticed the byte arriving.

**[04:48]** Compare that with lesson one. With polling, the loop ran six hundred and ninety two times and did no useful work at all. Here, the useful work is what ran seven hundred times.

## The timer: mtime and mtimecmp

**[05:05]** Interrupts from the UART answer the outside world. The second source answers a different question: what time is it? For that, RISC-V defines two registers, mtime and mtimecmp.

**[05:17]** mtime is a sixty four bit counter that goes up by one every clock. mtimecmp is an alarm that software writes. Whenever mtime is greater than or equal to mtimecmp, the timer interrupt is pending: that is the MTIP bit, bit seven of mip.

**[05:36]** They are not CSRs. They sit on the bus like the UART. In our design, the timer is a new device at 0x1000_2000, right next to the UART's page: mtime at offsets zero and four, mtimecmp at eight and twelve.

**[05:53]** Many chips put this block, the CLINT, at 0x0200_0000. The address is the designer's choice, so we keep our devices together.

## A periodic tick

A periodic tick for the planned timer (a sketch):

```c
#define MTIMECMP_LO (*(volatile unsigned int *)0x10002008)
#define MTIMECMP_HI (*(volatile unsigned int *)0x1000200C)

/* sketch for the planned timer: one tick every PERIOD cycles */
void __attribute__((interrupt("machine"))) on_timer(void)
{
    next = next + PERIOD;              /* 64-bit, kept in a global */
    MTIMECMP_HI = 0xFFFFFFFF;          /* 1. no alarm while we write */
    MTIMECMP_LO = (unsigned int)next;  /* 2. low half              */
    MTIMECMP_HI = next >> 32;          /* 3. high half             */
    ticks++;
}
```

**[06:04]** A periodic tick is simple. Each time the timer interrupt fires, the handler moves the alarm one period further. Writing mtimecmp is what clears the interrupt: mtime is now below the alarm again.

**[06:19]** There is one subtle point. mtimecmp is sixty four bits, but our stores are thirty two. Between the two stores, the register holds half the old value and half the new one.

**[06:33]** If that mixed value happens to be smaller than mtime, a false interrupt fires. So first write all ones into the high half: the alarm is now far in the future. Then the low half. Then the real high half. At no moment is the alarm earlier than intended.

## Four classic bugs

**[06:55]** Let us finish with four bugs that almost everyone writes once. I show them now so that you recognise them when they happen to you.

**[07:06]** One. The handler does not clear the source. Our interrupts are level triggered: while rx valid is one, the interrupt stays pending, and right after mret the handler is entered again. A silent hang.

**[07:21]** Two. An ecall handler that forgets to add four to mepc. mret returns to the ecall itself, which traps again. Another silent hang.

**[07:31]** Three. A shared variable without volatile. Main may keep it in a register and never see the handler's update.

**[07:40]** Four. A handler that takes too long. One byte takes about four thousand cycles at this baud rate. Our UART holds one received byte. Spend longer than that, and the next byte is lost.

**[07:55]** Before the recap, one question for you. The handler that called on key saved sixteen registers, but none of s zero to s eleven. Why is that enough? Pause and think.

**[08:10]** Because s zero to s eleven are callee saved. Every function, on key included, already promises to restore any of them that it uses. And the handler's own code saves the ones it uses itself. So they come back intact anyway.

## Recap

**[08:29]** A handler interrupts code that did not call it: save every register you touch

**[08:36]** interrupt("machine") makes gcc save them and end with mret

**[08:40]** Calling a function from a handler costs 16 saves and 16 restores

**[08:46]** Set up: mtvec, then mie, then MIE in mstatus, in that order

**[08:51]** Measured: 25 cycles per byte in the handler, main kept working

**[08:57]** The timer: mtime counts, mtimecmp is the alarm, write it high-low-high

**[09:02]** In the next lesson: Precise traps in a pipeline.
