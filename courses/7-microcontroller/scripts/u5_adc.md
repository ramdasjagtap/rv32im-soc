# Lesson 5: ADC: read a voltage

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-5) (length 07:15), or `videos/u5_adc.mp4` after `./render.sh`. Subtitles: `videos/u5_adc.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` From a voltage to a number
* `01:21` Twelve yes-or-no questions
* `02:12` How fast must you sample?
* `02:56` How your logic talks to the XADC
* `04:25` Registers, at 0x1000_8000
* `05:24` From raw numbers to units
* `06:08` How you know it works
* `06:43` Recap

## From a voltage to a number

**[00:06]** Everything so far was digital: one or zero. The world is not. A knob, a battery, a light sensor give a voltage that can be anything in between.

**[00:18]** An analog to digital converter does two things. It samples: it looks at the voltage at one moment.

**[00:26]** And it quantises: it picks the nearest of a fixed number of levels. Eight are drawn here. Twelve bits give four thousand and ninety-six.

**[00:38]** Good news: your FPGA has such a converter inside, called the XADC. You do not build the converter. You build the block that reads it.

**[00:49]** It measures zero to one volt. The board has a resistor divider on the pins A zero to A five that turns three point three volts into one.

**[01:01]** So, seen from the pin, the code is the voltage divided by three point three, times four thousand and ninety-six. One step is less than a millivolt.

**[01:13]** And a rule for your hardware: never put more than three point three volts on these pins.

## Twelve yes-or-no questions

**[01:22]** How does it find the number? It plays a guessing game. Let us put 1.7 volts on the pin, and watch.

**[01:32]** The first question: is it more than half? Half is one point six five volts. Yes. So the largest bit is one.

**[01:42]** Now only the upper half is left. Is it more than the middle of that? No. The next bit is zero.

**[01:51]** Each question cuts what is left in half. After twelve questions, all twelve bits are known.

**[01:58]** The code is two thousand one hundred and ten. Turn it back into millivolts, and you are within one step of the truth. The method is called successive approximation.

## How fast must you sample?

**[02:13]** One more idea before we build. Here is a fast signal, fifty hertz from the mains.

**[02:20]** Now sample it sixty times a second, a little faster than the signal itself. Look only at the yellow points.

**[02:29]** They describe a slow wave of ten hertz, that does not exist. This is aliasing. No software can repair it afterwards, because the false signal and a real one look the same.

**[02:43]** The rule: sample at more than twice the highest frequency in your signal. A knob is happy with a hundred samples a second. Sound needs forty thousand.

## How your logic talks to the XADC

**[02:57]** The XADC goes round its channels by itself. When one conversion ends, it pulses a wire called eoc, end of conversion, and tells you the channel number.

**[03:09]** The result now sits in a register inside the XADC. To read it, you give an address and pulse den, for one clock.

**[03:19]** A few clocks later, data ready is one. Only then is the value on the wires, and you store it.

**[03:28]** When data ready comes, a few clocks have passed. Can you still trust the channel number on the wires?

**[03:39]** No. The converter may have moved on to the next channel. So you remember which one you asked for, in a small register. It is the same lesson as the load in block RAM: a question and its answer must travel together.

**[03:58]** Here are the lines that do it, with four blanks.

**[04:03]** Ask when a conversion ends. The address is simple, because the result registers have the same numbers as the channels.

**[04:12]** Then wait for the answer. The converter gives twelve bits, pushed to the left side of a sixteen bit word. Which bits do you keep?

## Registers, at 0x1000_8000

**[04:26]** To the program, all this is hidden. The block always keeps the newest value of every input, and a load returns it at once. Our third rule again: an answer never waits.

**[04:40]** The converter makes about four hundred and eighty thousand conversions a second. Shared by seven inputs and the calibration, each gets a new value about sixty thousand times a second.

**[04:54]** Where does the XADC itself go? It is a part of the chip, like your clock generator. So it belongs in the FPGA top, and only its wires enter the SoC.

**[05:08]** That keeps your own code free of vendor parts, and in simulation a small stand-in takes its place. The real XADC has not been tried in Vivado yet, so read its messages carefully the first time.

## From raw numbers to units

**[05:25]** In C it is as in your sensor program. Multiply first, divide last, and check that the product fits into thirty-two bits.

**[05:35]** Start with the temperature. It needs no wiring at all, and a running chip should read somewhat above room temperature. If it does, your whole path works.

**[05:47]** And then the nicest line of this lesson. A knob on A zero, and the brightness of the LED follows it. The ADC feeds the PWM.

**[05:58]** Do not trust the last bit or two. Noise makes them jump. The average of sixteen samples is a simple cure.

## How you know it works

**[06:09]** Two tests in simulation, and two on the board.

**[06:13]** In simulation, the stand-in gives each channel its own number. Every register must show its own, and not its neighbour's.

**[06:22]** New is set after each sample of A zero, and cleared by a write.

**[06:29]** On the board, the temperature is believable.

**[06:33]** And A zero connected to ground reads about zero, and connected to three point three volts, about four thousand and ninety-five.

## Recap

**[06:43]** An ADC samples at one moment and picks one of 4096 levels.

**[06:49]** Successive approximation: twelve questions, each halves what is left.

**[06:53]** Sample at more than twice the highest frequency, or you see false signals.

**[06:59]** Remember which channel you asked for: the answer comes later.

**[07:04]** The program never waits: a load returns the newest value.

**[07:09]** In the next lesson: DMA, copying without the CPU.
