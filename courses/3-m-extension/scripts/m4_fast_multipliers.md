# Lesson 4: Fast multipliers: Booth, Wallace trees, DSP blocks

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-4) (length 07:27), or `videos/m4_fast_multipliers.mp4` after `./render.sh`. Subtitles: `videos/m4_fast_multipliers.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Two ways to go faster
* `00:32` Booth's idea: a run of ones
* `01:06` Booth recoding, radix 2
* `01:56` Radix-4 Booth: half the partial products
* `02:48` The carry-save adder: 3 numbers in, 2 out
* `03:49` The Wallace tree
* `04:42` A complete fast multiplier
* `05:19` On an FPGA: DSP blocks
* `06:28` All the multipliers side by side
* `06:51` Recap

## Two ways to go faster

**[00:05]** The array multiplier from the last lesson has two problems. It makes thirty two partial products, and it adds them one after the other, in a long chain.

**[00:18]** So there are two ways to make it faster. Make fewer partial products. And add them in a tree, so that many additions happen at the same time. Fast multipliers do both.

## Booth's idea: a run of ones

**[00:33]** Look at the multiplier 0111 1100, one hundred twenty four. Normal multiplication makes one partial product for each of its five ones: five additions.

**[00:44]** But a run of ones has a shortcut. 0111 1100 is the same as 1000 0000 minus 0000 0100. One hundred twenty eight minus four.

**[00:55]** So instead of five additions, one addition and one subtraction. Andrew Booth found this in 1950, and every fast multiplier since builds on it.

## Booth recoding, radix 2

**[01:07]** To find the add and subtract positions, Booth looks at each bit together with the bit to its right. A one after a zero, reading from the right, starts a run: subtract. A zero after a one ends a run: add. Two equal bits: nothing.

**[01:26]** For our example, the digits come out as plus one in the top position and minus one at position two, zero everywhere else. That is exactly one hundred twenty eight minus four.

**[01:40]** A nice bonus: Booth recoding handles signed numbers directly. No separate fix for the sign bit is needed. But radix two has a weakness: a pattern like 0101 0101 still gives one digit per bit.

## Radix-4 Booth: half the partial products

**[01:56]** The modified Booth algorithm, called radix four, fixes that. It steps two bits at a time, and looks at three bits: the two new ones plus the one to the right.

**[02:10]** Each group gives a digit between minus two and plus two. And every one of those partial products is easy: zero, the multiplicand, or the multiplicand shifted by one, possibly negated.

**[02:24]** Our example needs just two nonzero digits: plus two times sixty four, and minus one times four. One hundred twenty four.

**[02:33]** The important part: one digit per two bits. A thirty two bit multiply now has sixteen partial products instead of thirty two. Seventeen for unsigned numbers, because of one extra digit on top.

## The carry-save adder: 3 numbers in, 2 out

**[02:49]** Now the second trick. Normally an adder takes two numbers and makes one, and the carry has to ripple through all bits. A carry-save adder takes three numbers and makes two.

**[03:02]** It is just a row of full adders, one per bit position, that are not connected to each other. Each one adds the three bits of its column, and outputs a sum bit and a carry bit.

**[03:18]** The sums form one number. The carries form another, shifted one place left, because a carry is worth twice as much. Nothing ripples, so it is as fast as a single full adder, for any width.

**[03:34]** Check: the sum is zero and the carry vector is fourteen. Zero plus fourteen is five plus six plus three. We still owe one real addition at the end, but only one.

## The Wallace tree

**[03:49]** Now put many carry-save adders together. Start with the sixteen partial products from radix-four Booth.

**[03:56]** Group them in threes and send each group through a carry-save adder. Every three rows become two, all at the same time. Sixteen rows become 11.

**[04:08]** Repeat. 8, 6, 4, 3, and finally two. Each step costs only one full adder delay.

**[04:15]** That is 6 levels instead of fifteen additions in a chain. Then one fast adder, with carry lookahead, adds the last two numbers. This shape is called a Wallace tree, after Chris Wallace, who proposed it in 1964.

**[04:31]** A close relative, the Dadda tree, reduces the rows a bit more lazily and needs slightly fewer adders. Same speed, same idea.

## A complete fast multiplier

**[04:42]** Put together, a fast multiplier looks like this. The recoder turns the multiplier into Booth digits. Each digit selects a partial product of the multiplicand. The tree squeezes them into two numbers, and the final adder makes the product.

**[04:59]** The delay now grows with the logarithm of the width, not with the width. Fast CPUs go one step further: they put pipeline registers inside the multiplier. A multiply then takes two to four cycles, but a new one can start every cycle.

## On an FPGA: DSP blocks

**[05:19]** On an FPGA you do not build any of this from logic cells. The chip already contains hard-wired multipliers. On your Artix-7 they are called DSP48 blocks: a twenty five by eighteen bit multiplier with an adder and optional registers.

**[05:36]** A thirty two by thirty two product does not fit in one block, so the synthesis tool splits it into pieces and uses several blocks, plus adders to combine them.

**[05:50]** We tried it on your pipeline. Adding a one-cycle multiply in the execute stage takes the maximum clock from 81.9 megahertz down to 67.0. The test unit had three separate products and used twelve DSP blocks. One shared thirty three bit product would need fewer.

**[06:09]** That is a real cost, about eighteen percent of clock speed. But it buys a four to seven times speedup on programs that multiply and divide. And the DSP registers give us a way back, if we ever need it: a two-cycle multiply.

## All the multipliers side by side

**[06:29]** Here is the whole family side by side.

**[06:33]** For your CPU the choice is easy. You write a star b in Verilog, and the synthesis tool maps it onto DSP blocks. One cycle in the execute stage, no state machine, no stall. Lesson eight shows the Verilog pattern.

## Recap

**[06:51]** Booth radix 2: a run of ones = one add and one subtract; signed for free.

**[06:58]** Radix-4 Booth: digits -2..+2, 16 partial products instead of 32.

**[07:03]** Carry-save adder: 3 numbers in, 2 out, one full-adder delay.

**[07:08]** Wallace tree: 16 rows to 2 in 6 levels, then one fast adder.

**[07:14]** On an FPGA: DSP blocks; one-cycle multiply on your pipeline: 81.9 → 67.0 MHz.

**[07:21]** In the next lesson: Binary division and the RISC-V rules.
