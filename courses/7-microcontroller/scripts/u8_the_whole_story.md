# Lesson 8: Your microcontroller, from step 0 to the finished chip

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-8) (length 13:07), or `videos/u8_the_whole_story.mp4` after `./render.sh`. Subtitles: `videos/u8_the_whole_story.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:04` What you are going to see
* `00:35` Step 0: a single-cycle CPU
* `01:10` Step 1: the pipeline
* `01:51` Step 2: a system on a chip, and C
* `02:28` Step 3: multiply and divide
* `03:04` Step 4: the UART
* `03:37` Step 5: on the real board
* `04:11` Step 6: the bootloader
* `04:46` Step 7: traps and interrupts
* `05:33` Step 8: GPIO: pins, buttons, lights
* `06:04` Step 9: SPI: the fast bus
* `06:39` Step 10: I2C: two wires, many chips
* `07:12` Step 11: the interrupt controller
* `07:45` Step 12: PWM: more than on and off
* `08:23` Step 13: real memory
* `08:59` Step 14: ADC: read a voltage
* `09:30` Step 15: DMA: copy without the CPU
* `10:16` Everything together
* `11:21` Your chip in numbers
* `11:46` What is proven, and what is not
* `12:18` What comes next
* `12:40` The whole way

## What you are going to see

**[00:05]** This is the story of your microcontroller. It took sixty days, one hundred and seventy-three commits, and sixteen steps.

**[00:14]** For every step we ask three questions. What was the problem? What did you build? And what can the chip do now that it could not do before?

**[00:27]** And this map shows the chip. At the beginning it is empty. Watch how it fills up.

## Step 0: a single-cycle CPU

**[00:37]** Step zero. A processor that does everything in one clock. It fetches an instruction, decodes it, calculates, uses the memory, and writes the result back.

**[00:48]** It is simple and correct, but slow. The clock must wait for the longest path. On a Cyclone four FPGA that was 37.9 megahertz.

**[00:58]** You never threw it away. Even today it is the reference. Your fast processor must give exactly the same results as this slow one.

## Step 1: the pipeline

**[01:11]** Step one cuts this long path into five short stages. While one instruction calculates, the next is decoded, and another is fetched. Like cars on an assembly line.

**[01:24]** But the second instruction needs the result of the first, which is not written back yet. So you built forwarding: the result takes a short cut to where it is needed.

**[01:37]** Some cases still cost time. A load can cost one clock, and a taken branch costs two. On your test programs, one instruction takes 1.53 clocks on average.

## Step 2: a system on a chip, and C

**[01:52]** A processor alone is not a computer. So in step two you built the system around it. The address of a load or store now decides who answers.

**[02:04]** One range is memory. Another range is for devices. Every device you built later got its own page in this map, and nothing else had to change.

**[02:16]** At the same time the chip learned C. A few lines of start-up code set the stack pointer, clear the variables, and call main.

## Step 3: multiply and divide

**[02:29]** C programs multiply and divide. Without hardware for it, the compiler calls slow functions. Step three added both to the processor.

**[02:39]** Multiplying fits into one clock, because the FPGA has multiplier blocks. Dividing does not. A divider that finishes in one clock would pull the whole chip down to ten megahertz.

**[02:52]** Your divider makes one bit per clock instead, and the pipeline waits for it. One slow instruction, and a fast clock for all the others.

## Step 4: the UART

**[03:05]** Step four gave the chip a voice. A UART sends a letter over a single wire, one bit after the other. First a start bit, then eight data bits, then a stop bit.

**[03:19]** Each bit lasts four hundred and thirty-four clocks. The receiver looks at the middle of each bit, where the level is safe.

**[03:29]** From now on, print in a C program means real signals on a real wire.

## Step 5: on the real board

**[03:38]** Until now all of this lived in a simulator. In step five it became real, on a PYNQ-Z2 board.

**[03:47]** The board gives a clock of 125 megahertz. A clock manager in the FPGA makes fifty from it. The UART pins go to a small USB adapter, and from there to your PC.

**[04:02]** On the sixth of November the Fibonacci numbers came out of real hardware. Your own processor ran a C program.

## Step 6: the bootloader

**[04:13]** There was one annoying thing. Every change in a C program needed a new bitstream, and that takes minutes.

**[04:21]** So you wrote a bootloader. It is a very small program that always starts first. It receives your program over the UART, writes it into the program memory, checks it, and jumps to it.

**[04:36]** For this, the processor had to learn to write its own program memory. Since then, a new program takes seconds.

## Step 7: traps and interrupts

**[04:47]** Step seven was the hardest one in the processor. Until now it had to ask every device again and again: is there anything new? With interrupts, the device calls.

**[05:00]** The timer calls. The processor remembers where it was, jumps to a handler, does a little work, and returns. Main never notices.

**[05:10]** In a pipeline this is difficult, because five instructions are half finished at that moment. Yours are precise: everything before that point is done, and nothing after it has happened.

**[05:23]** The proof was one program that echoed your keys, blinked an LED, and searched for primes, all at once.

## Step 8: GPIO: pins, buttons, lights

**[05:34]** Now the chip got its hands. GPIO means pins that a program can read and write. Thirty-two of them, and thirteen are connected to buttons, switches and coloured LEDs.

**[05:47]** A real button is not clean. It bounces, and one press looks like four. So you built a debouncer in hardware. It waits until three samples agree.

**[05:59]** On the board, one press now counts exactly once.

## Step 9: SPI: the fast bus

**[06:05]** The next steps connect your chip to other chips. First SPI. Four wires, and fast. One wire selects the partner, one is the clock, and two carry data, one in each direction.

**[06:19]** Here your chip sends hex 9F. For a flash memory this is the question: who are you?

**[06:27]** In simulation, your programs identify the flash, erase it, write it, and read it back. The test with a real flash chip is still open.

## Step 10: I2C: two wires, many chips

**[06:40]** I2C does the same with only two wires, for many chips. Each chip has an address. It is slower, but sensors love it.

**[06:51]** The trick is called open drain. Nobody ever drives a wire high. A chip can only pull it low, and a resistor pulls it up again. So two chips can never fight.

**[07:05]** On your board it reads a real motion sensor: acceleration, rotation and temperature.

## Step 11: the interrupt controller

**[07:13]** Now several devices want to call, but the processor has only one input for them. So who was it?

**[07:22]** The interrupt controller sits in between. Every device has a number. The handler reads one register, and gets the most urgent one.

**[07:31]** Here a button and the I2C call at the same time. The lowest number wins, so the answer is two: the button. After that, it will be four.

## Step 12: PWM: more than on and off

**[07:46]** How do you dim a light, when a pin is only on or off? You switch it very fast. If it is on for a quarter of the time, it looks dark. On for three quarters, it looks bright.

**[08:03]** Inside there is one counter and a comparator for each channel. The same signal also moves a servo motor.

**[08:11]** Your program tilt joins three steps. The motion sensor is read with interrupts, the processor calculates the brightness, and the light follows your hand.

## Step 13: real memory

**[08:24]** Your memory was made of ordinary logic. It was small, and it used up half of your design. But the FPGA has real memory blocks, and they were all empty.

**[08:38]** There was one difficulty. Block RAM answers one clock later. You solved it well. The memory's own register took the place of a pipeline register, so nothing has to wait.

**[08:51]** The result: seven times the memory, about half the logic, and still 1.53 clocks per instruction.

## Step 14: ADC: read a voltage

**[09:00]** The real world is not only zero and one. A knob gives a voltage that is somewhere in between.

**[09:09]** A converter measures this voltage many times per second, and gives a number from zero to 4095. The converter itself is a part of the FPGA. You built everything around it.

**[09:22]** So a program can read six analog pins, and even the temperature of the chip.

## Step 15: DMA: copy without the CPU

**[09:32]** One thing was left. To print a line, the processor carried every letter to the UART, and waited for it.

**[09:41]** DMA is a small machine for this job. The processor gives it an address and a count, and then forgets about it. DMA takes a byte, waits until the UART is ready, and gives it over.

**[10:00]** Two masters now share one bus. The rule is short: the processor always goes first. In the simulation, forty-three letters went out while the processor was more than ninety-nine point nine percent free.

## Everything together

**[10:17]** The map is full. Now let us follow one real event through the whole chip. This is the program tilt, and it works on your board.

**[10:28]** Main looks at the timer. It is time for a new reading.

**[10:34]** It starts the I2C, which asks the motion sensor, one byte after the other.

**[10:41]** After each byte, the interrupt controller says: number four, the I2C, is done.

**[10:47]** The processor leaves main for a moment. The handler takes the byte, starts the next step, and returns.

**[10:56]** When all bytes are here, main calculates the brightness from the tilt, with your multiplier.

**[11:03]** It writes one number into the PWM, and the light changes.

**[11:08]** Six blocks, and thousands of clocks. For you it is only a hand that moves, and a light that follows. And you know every wire on the way.

## Your chip in numbers

**[11:22]** Here is what you have. A thirty-two bit RISC-V processor at fifty megahertz. One hundred and twenty-eight kilobytes of memory.

**[11:31]** Nine devices, each with its own page in the memory map. And all of it uses about five percent of the FPGA. The last two numbers here are from the build before DMA.

## What is proven, and what is not

**[11:46]** Let us be honest about the state on the twenty-sixth of December. Everything on the left has run on the real board.

**[11:56]** Everything on the right passes its tests in simulation, but the board test is still open. The block RAM, the ADC and the DMA come first.

**[12:08]** And when you tell others about this project, say also that the testbenches were written by Claude. Then everything you say is true.

## What comes next

**[12:19]** What comes next? First the board test. Then one final program that uses all blocks at the same time.

**[12:28]** And after that, the best next step is to start from a flash chip. Then your microcontroller works without a PC, as soon as it gets power.

## The whole way

**[12:41]** Sixty days ago, this map was empty. Then came a processor, a bus, a voice, and hands. It learned to be called, to feel movement, and to let others carry the load.

**[12:55]** This is a microcontroller. And you did not only use it. You built it, and you know every wire in it.
