# Lesson 7: Put it together, and say it with proof

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-7) (length 05:07), or `videos/u7_finish.mp4` after `./render.sh`. Subtitles: `videos/u7_finish.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` One program that uses everything
* `00:53` One round, in time
* `01:37` The definition of done
* `02:29` What you can say
* `03:16` What it still does not have
* `03:59` Questions you should be able to answer
* `04:29` Your next step
* `04:48` Recap

## One program that uses everything

**[00:06]** All blocks are in place. Each has its own test. But a chip is more than its blocks. The last proof is one program in which everything works at the same time.

**[00:21]** Here is a plan. The timer starts a round, every ten milliseconds.

**[00:26]** The I2C reads the motion sensor, step by step, in its interrupts. The ADC reads a knob.

**[00:34]** The PWM shows both. The LED follows the knob, and a servo follows the tilt of the board.

**[00:42]** DMA sends a line of text to the PC. A button switches the display. And the interrupt controller keeps all of them in order.

## One round, in time

**[00:54]** What does the processor do in those ten milliseconds? Here is a sketch. The coloured marks are the moments in which it works.

**[01:04]** Twenty short steps for the sensor. A moment for the knob and the servo. A little longer to format a line of text. Then, much later, one interrupt that says: the text is sent.

**[01:19]** Almost everything else is empty. So how do you prove it? Let main count its loops, and compare with the count when nothing else runs. The difference is what your interrupts cost. Print it as free time, in percent.

## The definition of done

**[01:38]** When may you say that it is done? Not when the code is written. Write the list before you need it.

**[01:47]** First the open points of today: the motion sensor and the flash chip, on the real board. Then each new block, with its own proof.

**[01:58]** Then the whole. The full test suite passes. The final program runs for an hour without an error. And you have written one page of datasheet, because a chip nobody can use is not finished.

**[02:13]** One item deserves a word: the RISC-V architecture tests. So far your processor is checked against tests that Claude wrote. The official suite checks it against the standard. That is a much stronger sentence.

## What you can say

**[02:29]** When every box is ticked, this is a true sentence, and you can show every word of it.

**[02:37]** I designed a 32-bit RISC-V microcontroller in Verilog. A five-stage pipeline with precise traps. An interrupt controller. One hundred and twenty-eight kilobytes of memory, and eight kinds of devices. It runs at 50 MHz on an FPGA, with a bootloader and drivers that I also wrote.

**[02:57]** Be exact about two points, if somebody asks. The analog converter itself is part of the FPGA. You designed the interface. And the testbenches, and part of the tooling, were written by Claude. Saying so makes the rest more believable, not less.

## What it still does not have

**[03:17]** And what is still missing, compared with a chip from the shop? One thing matters: the program that survives when the power goes off.

**[03:27]** You will have all the parts for it. The bootloader copies a program from the SPI flash into memory, with DMA, and jumps to it. The FPGA itself can load its bitstream from an SD card on your board.

**[03:44]** A watchdog is an easy exercise after the PWM. Low power and a debug port are not worth it here. And Linux is a second project, with external memory, caches, and an MMU.

## Questions you should be able to answer

**[04:00]** Finally, somebody will ask you about it: a teacher, a colleague, an interviewer. Here are five questions. Pause the video, and answer each one aloud.

**[04:15]** Four of them have answers on the page. The fifth has not. Only you know it, and it is the one people remember. So write your bugs down while you work.

## Your next step

**[04:30]** This is where you are going. A complete chip, and you know every wire in it.

**[04:38]** And it starts small. Test the sensor on your board. Then open i2c dot v, and fill in six blanks. Good luck.

## Recap

**[04:49]** Done means proven: every block has a test, and one program uses them all.

**[04:55]** Say exactly what you built, and what you did not.

**[05:00]** The best next step after this course: boot from SPI flash.
