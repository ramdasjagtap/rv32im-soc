# Lesson 6: Divider circuits: restoring, non-restoring, SRT, Newton

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-6) (length 06:37), or `videos/m6_dividers.mp4` after `./render.sh`. Subtitles: `videos/m6_dividers.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` The restoring divider
* `00:59` Step by step: 1011 ÷ 0011
* `01:36` Non-restoring division
* `02:24` Faster: radix 4 and SRT
* `03:21` Newton-Raphson: divide by multiplying
* `04:09` Why not divide in one cycle?
* `05:06` Dividers side by side
* `05:18` Does a slow divide kill the speedup?
* `06:01` Recap

## The restoring divider

**[00:05]** Long division in hardware looks a lot like the shift-and-add multiplier, run backwards. One register pair, R and Q. Q starts with the dividend, R starts at zero.

**[00:18]** Every cycle the pair shifts left by one. That brings the next dividend bit into R, like bringing down a digit on paper.

**[00:28]** A subtractor computes R minus the divisor. If the result is not negative, the divisor fit: keep the result, and the new quotient bit is one. If it went negative, keep the old R, and the quotient bit is zero. A mux makes that choice.

**[00:48]** The quotient bit goes into the empty spot at the right end of Q. After n cycles, Q holds the quotient and R the remainder.

## Step by step: 1011 ÷ 0011

Restoring division, 1011 ÷ 0011:

| cycle | R after shift | R−D | decision | new R | Q |
|---|---|---|---|---|---|
| 1 | 00001 | -2 | restore, q=0 | 00001 | 0110 |
| 2 | 00010 | -1 | restore, q=0 | 00010 | 1100 |
| 3 | 00101 | 2 | keep, q=1 | 00010 | 1001 |
| 4 | 00101 | 2 | keep, q=1 | 00010 | 0011 |

**[01:00]** Let's divide eleven by three with four-bit registers.

**[01:04]** Cycles one and two: the shifted R is one, then two. Both are smaller than three, the subtraction goes negative, so we restore and the quotient bits are zero.

**[01:17]** Cycle three: R is five. Five minus three is two, not negative: keep it, quotient bit one. Cycle four: R is five again, keep two, another one.

**[01:28]** Q now holds 0011, three, and R holds two. Eleven is three times three plus two.

## Non-restoring division

**[01:37]** The restoring divider has a mux after the subtractor, on the critical path. The non-restoring divider gets rid of it with a clever observation.

**[01:48]** If R went negative, do not undo it. Next cycle, instead of subtracting the divisor, add it. Shifting a negative R and adding D lands exactly where restoring and then subtracting would have landed.

**[02:03]** So every cycle does exactly one addition or one subtraction, chosen by the sign of R. Here is eleven divided by three again.

**[02:13]** Same quotient, 3. If R ends up negative, one final addition corrects the remainder. Here it ended positive, so the remainder is simply two.

## Faster: radix 4 and SRT

**[02:25]** One bit per cycle means thirty two cycles. To go faster, produce two quotient bits per cycle. That is radix four. But now each cycle must find out whether zero, one, two or three times the divisor fits, which needs three subtractors.

**[02:43]** SRT division, named after Sweeney, Robertson and Tocher, makes this cheaper. It allows negative quotient digits. A slightly wrong guess can be corrected in the next step, so the guess only needs a few top bits of the remainder, looked up in a small table.

**[03:02]** That table can be dangerous. In 1994 Intel's Pentium had five missing entries in its SRT table, and some divisions came out wrong in the fourth significant digit. The recall cost Intel about four hundred seventy five million dollars. Test your corner cases.

## Newton-Raphson: divide by multiplying

**[03:22]** A completely different approach: do not divide at all. Compute the reciprocal, one over d, and multiply by it. The Newton-Raphson iteration finds the reciprocal using only multiplications and a subtraction.

**[03:36]** Watch it find one over zero point seven five. Start with a rough guess, one point three. After one step the error drops from three hundredths to eight ten-thousandths, then to half a millionth.

**[03:50]** The number of correct bits doubles with every step. Start from an eight bit guess out of a small table, and two steps give thirty two bits. Floating point units and GPUs divide like this, because they already have a fast multiplier.

## Why not divide in one cycle?

**[04:10]** Why not simply build the divider as one big combinational circuit, like the array multiplier? Because every division step needs the remainder from the step before, with a full carry chain in each. Thirty two subtractions in a row.

**[04:27]** We measured it on your pipeline with Vivado. Without M, eighty one point nine megahertz. With a one-cycle multiply, sixty seven.

**[04:36]** With a one-cycle divide as well: ten point five megahertz. The critical path went through three hundred thirteen levels of logic, and the CPU grew from about sixteen hundred to forty two hundred lookup tables.

**[04:51]** And the clock is shared by every instruction. Every add, every load, every branch would run eight times slower, so that the rare divide can finish in one cycle. A bad trade.

## Dividers side by side

**[05:06]** Side by side. For your CPU, the simple iterative divider is the right choice: one adder, about thirty two cycles, and the clock stays fast.

## Does a slow divide kill the speedup?

| program | rv32i cycles | M, 1-cycle divide | M, 32-cycle divide (estimate) |
|---|---|---|---|
| sum10 | 474 | 272 | 400 |
| sort | 5,576 | 2,000 | 4,560 |
| fib | 3,285 | 807 | 2,471 |
| factorial | 11,298 | 2,542 | 5,358 |
| primes | 26,558 | 3,646 | 11,966 |

**[05:19]** But does a thirty two cycle divide throw away the gain from lesson one? Let's estimate it: count the divides each program executes, and charge thirty two extra cycles for each.

**[05:32]** primes does two hundred sixty divides. Even with the slow divider it is still more than twice as fast as without M, because one hardware divide replaces a sixty-instruction library call.

**[05:46]** And there is a cheap trick for later. Most numbers in real programs are small. A divider can skip the leading zero bits of the dividend, and finish small divisions in a few cycles.

## Recap

**[06:02]** Restoring: shift, subtract, keep or restore; one quotient bit per cycle.

**[06:07]** Non-restoring: add or subtract by the sign of R, no mux on the path.

**[06:14]** Radix-4 SRT: 2 bits per cycle with a lookup table (the Pentium FDIV bug).

**[06:20]** Newton-Raphson: reciprocal by multiplying, correct bits double each step.

**[06:24]** One-cycle divide: 10.5 MHz. Our choice: iterative, about 32 cycles, stall.

**[06:30]** In the next lesson: M in your pipeline: modules and signals.
