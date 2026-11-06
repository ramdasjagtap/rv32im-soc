# Lesson 3: Shift-and-add and array multipliers

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-3) (length 06:25), or `videos/m3_simple_multipliers.mp4` after `./render.sh`. Subtitles: `videos/m3_simple_multipliers.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Idea 1: one partial product per clock
* `00:48` Step by step: 1011 × 1101
* `01:43` Idea 2: a smarter layout
* `02:48` The control FSM
* `03:26` The full adder
* `03:56` Idea 3: unroll it, the array multiplier
* `05:10` Small and slow, or big and fast
* `05:48` Recap

## Idea 1: one partial product per clock

**[00:05]** Adding all the partial products at once needs a lot of hardware. The cheapest multiplier does the opposite: it handles one partial product per clock cycle, with a single adder.

**[00:19]** A register holds the multiplicand. Every cycle it shifts one place to the left, so it is always lined up with the next partial product.

**[00:30]** Another register holds the multiplier and shifts right. Its lowest bit decides: add the multiplicand to the product this cycle, or not.

**[00:40]** A small control unit counts the cycles and stops after n of them. That is the whole machine.

## Step by step: 1011 × 1101

| cycle | action | product | multiplicand | multiplier |
|---|---|---|---|---|
| start |  | 00000000 | 00001011 | 1101 |
| 1 | add | 00001011 | 00010110 | 0110 |
| 2 | no add | 00001011 | 00101100 | 0011 |
| 3 | add | 00110111 | 01011000 | 0001 |
| 4 | add | 10001111 | 10110000 | 0000 |

**[00:49]** Let's run eleven times thirteen through it. At the start the product is zero, the multiplicand is 1011, and the multiplier is 1101.

**[00:59]** Cycle one. The lowest multiplier bit is one, so we add: the product becomes 1011. Then the multiplicand shifts left and the multiplier shifts right.

**[01:10]** Cycle two. The lowest bit is now zero: no add. Only the shifts happen.

**[01:17]** Cycle three. A one again: we add the shifted multiplicand, 101100, and the product becomes 110111.

**[01:24]** Cycle four. One more add, and the product is 10001111. One hundred forty three, the same answer as on paper.

**[01:33]** Four bits took four cycles. Thirty two bits would take thirty two cycles, plus one or two to start and finish.

## Idea 2: a smarter layout

**[01:44]** The textbook machine wastes hardware. Its adder and its multiplicand register are two n bits wide, but half of each is always zero.

**[01:54]** Real designs use a better layout. The multiplicand never moves. The product register is two n bits wide, and its low half starts out holding the multiplier itself.

**[02:06]** Each cycle, an n-bit adder adds the multiplicand into the high half, if the lowest bit is one. Then the whole register shifts right by one. The used-up multiplier bit falls out on the right, and a finished product bit moves in.

Refined shift-and-add, 1011 × 1101:

| cycle | action | high | low |
|---|---|---|---|
| start |  | 0000 | 1101 |
| 1 | add | 0101 | 1110 |
| 2 | no add | 0010 | 1111 |
| 3 | add | 0110 | 1111 |
| 4 | add | 1000 | 1111 |

**[02:25]** Here is the same multiplication in the smarter machine. Watch the low half: the multiplier bits are pushed out one by one, while the product grows in from the left.

**[02:38]** After four cycles the register holds 1000 1111, one hundred forty three, again. Half the adder, one register less, same answer.

## The control FSM

**[02:49]** Who decides when to stop? A tiny state machine with three states.

**[02:55]** In IDLE it waits for a start signal. Then it moves to BUSY, where it does one add and shift step per cycle and counts.

**[03:06]** When the counter reaches n minus one, it goes to DONE for one cycle: the result is ready. Then back to IDLE.

**[03:16]** Two outputs matter for a CPU: busy, and done. Remember them. In lesson seven, busy is exactly what tells the pipeline to wait.

## The full adder

**[03:27]** Before the next idea we need one building block: the full adder. It adds three bits, a, b and a carry in, and produces a sum bit and a carry out.

**[03:41]** Put n of them in a row, each carry feeding the next, and you have an n-bit adder. The catch: the last sum bit is only ready when the carry has rippled through every stage.

## Idea 3: unroll it, the array multiplier

**[03:57]** The shift-and-add machine uses one adder four times. Now do the opposite: build four copies of it, one under the other, and let the data flow straight through. No clock, no counter.

**[04:11]** Each square is one AND gate making one partial-product bit, with its bit numbers i and j. Every row is shifted one place left, just like on paper.

**[04:23]** Under every row sits a row of full adders. It adds that row to the sum of all the rows above. Out of the bottom comes the product, in one go.

**[04:37]** This is the array multiplier. It is fast in the sense that it needs only one clock cycle. But look at the cost: for thirty two bits, about a thousand full adders.

**[04:51]** And the signal still has to pass through every row, and then along the bottom: about two n adder delays. For thirty two bits that is a very long path, and the clock of the whole CPU would have to wait for it.

## Small and slow, or big and fast

**[05:11]** So we have two extremes. Shift and add is tiny but needs thirty two cycles. The array is one cycle, but huge and slow to settle.

**[05:22]** Small cores do use shift and add. The PicoRV32 core, for example, offers a small multi-cycle multiplier like this as an option. But for a CPU like yours we want something better than both.

**[05:37]** Fast multipliers use two tricks: make fewer partial products, and add them in a tree instead of a chain. That is the next lesson.

## Recap

**[05:49]** Shift-and-add: one adder, one partial product per cycle, n cycles.

**[05:54]** Smarter layout: n-bit adder, multiplier in the low half of the product register.

**[06:00]** A 3-state FSM (IDLE, BUSY, DONE) runs it; busy will stall the pipeline.

**[06:06]** Array multiplier: n rows of ANDs and adders, one cycle, about 2n adder delays.

**[06:12]** Neither is great for a CPU: next, fewer partial products and adder trees.

**[06:18]** In the next lesson: Fast multipliers: Booth, Wallace trees, DSP blocks.
