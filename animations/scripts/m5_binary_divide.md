# Lesson 5: Binary division and the RISC-V rules

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-5) (length 06:21), or `videos/m5_binary_divide.mp4` after `./render.sh`. Subtitles: `videos/m5_binary_divide.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Long division by hand
* `00:42` Long division in binary
* `01:41` What the answer means
* `02:06` Signed division rounds toward zero
* `02:46` Signed division with an unsigned divider
* `03:31` Dividing by zero
* `03:57` Why all ones? The divider gives it for free
* `04:39` Overflow: the one signed case that does not fit
* `05:14` Why no traps?
* `05:47` Recap

## Long division by hand

**[00:05]** Division is the harder sibling of multiplication. Here is how you learned it: one hundred forty seven divided by eleven.

**[00:15]** Eleven fits into fourteen once, with three left over. Bring down the next digit, seven, to make thirty seven. Eleven fits into that three times, with four left over.

**[00:27]** So the quotient is thirteen and the remainder is four. Notice the important difference to multiplication: each step needs the remainder of the step before. You cannot do the steps in parallel.

## Long division in binary

147 ÷ 11 in binary:

| step | next bit | remainder | fits? | q bit | new remainder |
|---|---|---|---|---|---|
| 1 | 1 | 00001 | no | 0 | 0001 |
| 2 | 0 | 00010 | no | 0 | 0010 |
| 3 | 0 | 00100 | no | 0 | 0100 |
| 4 | 1 | 01001 | no | 0 | 1001 |
| 5 | 0 | 10010 | yes | 1 | 0111 |
| 6 | 0 | 01110 | yes | 1 | 0011 |
| 7 | 1 | 00111 | no | 0 | 0111 |
| 8 | 1 | 01111 | yes | 1 | 0100 |

**[00:42]** In binary it is the same, with one big simplification. The divisor either fits once, or not at all. So each step is just a comparison and maybe a subtraction.

**[00:56]** We bring down one bit of the dividend at a time into the remainder. The first bits make one, then one-zero, then 100, then 1001. All smaller than 1011, so the first four quotient bits are zero.

**[01:12]** At step five the remainder is 10010, eighteen. That is at least eleven: the quotient bit is one, and we subtract eleven to leave seven.

**[01:23]** We keep going, one bit per step, until all eight bits are used.

**[01:29]** Reading the quotient bits from top to bottom gives thirteen, and the final remainder is four. Eight bits took eight steps. Thirty two bits take thirty two.

## What the answer means

**[01:42]** Whatever the method, the result must satisfy one equation: the dividend equals the quotient times the divisor, plus the remainder. One hundred forty seven equals thirteen times eleven plus four.

**[01:55]** And the remainder must be smaller than the divisor. For positive numbers that settles everything. For negative numbers there is a choice to make.

## Signed division rounds toward zero

**[02:07]** Seven divided by two is three, remainder one. But what is minus seven divided by two? Minus three, or minus four?

**[02:16]** RISC-V, like C, rounds the quotient toward zero. So minus seven divided by two is minus three, and the remainder is minus one, because minus three times two plus minus one is minus seven.

**[02:31]** The rule to remember: the remainder always has the sign of the dividend. Seven divided by minus two gives remainder plus one. Minus seven divided by minus two gives remainder minus one.

## Signed division with an unsigned divider

**[02:46]** Hardware usually does not build a separate signed divider. It reuses the unsigned one in four steps.

**[02:54]** Make both numbers positive, by negating the negative ones. Divide them as unsigned numbers.

**[03:01]** Then fix the signs. If exactly one of the two was negative, negate the quotient. If the dividend was negative, negate the remainder, so that it gets the dividend's sign.

**[03:14]** Minus seven divided by two: seven divided by two is three, remainder one. The signs differ, so the quotient becomes minus three. The dividend was negative, so the remainder becomes minus one. Exactly the table from before.

## Dividing by zero

**[03:31]** Now the awkward question. What happens when a program divides by zero?

**[03:37]** Many processors stop the program with an exception. An x86 PC does that. RISC-V decided differently: division never traps. It just returns a fixed, well-defined answer.

**[03:48]** The quotient is all ones, and the remainder is the dividend itself. The same for signed and unsigned.

## Why all ones? The divider gives it for free

**[03:58]** Those values are not random. Run the unsigned long division with a divisor of zero.

**[04:05]** At every step the question is: is the remainder at least zero? The answer is always yes. So every quotient bit is one, and subtracting zero leaves the dividend untouched.

**[04:18]** So an unsigned divider produces the RISC-V answer without any special case. Careful with signed division though. Minus five divided by zero would get its quotient negated by step three, and all ones negated is plus one. Your divider must skip the fix-up when the divisor is zero.

## Overflow: the one signed case that does not fit

**[04:40]** There is one more trap-worthy case. The most negative thirty two bit number, minus two to the thirty one, divided by minus one, should give plus two to the thirty one. That does not fit in thirty two signed bits.

**[04:57]** RISC-V defines that too. The quotient is the dividend itself, minus two to the thirty one, and the remainder is zero. Conveniently, that is what the four-step method gives anyway: the negation wraps around to the same number.

## Why no traps?

**[05:14]** Why did RISC-V choose this? A trap would need an exception path through the pipeline, and you do not even have exceptions yet. C already treats division by zero as undefined. And a program that wants to catch it can test the divisor with one branch.

**[05:34]** For you as the designer this means: no trap, but these exact values. Divide by zero and the overflow case are the first things the testbench will check.

## Recap

**[05:48]** Long division: one quotient bit per step, each step needs the last remainder.

**[05:54]** dividend = quotient × divisor + remainder; RISC-V rounds toward zero.

**[05:59]** The remainder has the sign of the dividend.

**[06:03]** Signed: divide the absolute values, then fix the signs.

**[06:08]** x / 0: quotient all ones, remainder x. MIN / -1: quotient MIN, remainder 0.

**[06:14]** In the next lesson: Divider circuits: restoring, non-restoring, SRT, Newton.
