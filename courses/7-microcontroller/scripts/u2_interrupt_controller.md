# Lesson 2: One register that says who called

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-2) (length 07:46), or `videos/u2_interrupt_controller.mp4` after `./render.sh`. Subtitles: `videos/u2_interrupt_controller.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` The problem
* `00:40` The idea: ask once
* `01:50` Who gets number one?
* `02:32` Registers, at 0x1000_6000
* `03:12` The design
* `04:34` The handler becomes short
* `05:32` How the big ones do it
* `06:03` Extra: let the sensor call you
* `06:42` How you know it works
* `07:15` Recap

## The problem

**[00:06]** After lesson one, four devices share one wire into the processor. So your handler looks like this. It asks every device in turn: was it you?

**[00:17]** It works, and it has three problems. Every question costs time.

**[00:23]** The order of the lines decides who is served first, and nobody will remember that in a year.

**[00:31]** And a device without its own enable bit, like your UART, can never be told to be quiet.

## The idea: ask once

**[00:41]** An interrupt controller moves this work into hardware. Every device gets a number, and its own wire into the block.

**[00:50]** The first column is pending: who is asking right now. The second is enable: who is allowed to ask.

**[00:59]** Only a device with both reaches the priority encoder, and the encoder gives you one number. That is the claim register. Zero means nobody.

**[01:09]** Watch. The I2C finishes a byte. Claim reads four.

**[01:14]** Before the handler starts, a button is pressed. Now two devices are asking. The lowest number wins, so claim reads two.

**[01:23]** The handler serves the button and clears it in the GPIO. That request disappears, and claim changes to four by itself.

**[01:33]** It serves the I2C, clears done, and claim reads zero. Nobody is left, so the handler returns.

**[01:40]** And if the ADC raises its wire while its enable is off, pending shows it, but nothing else happens.

## Who gets number one?

**[01:51]** The lowest number wins, so who should get number one? Think about it: your UART holds just one received byte.

**[02:03]** Priority should follow the deadline, not the importance. At this baud rate, the next character is complete after eighty-seven microseconds, and overwrites the old one. If you are late, a character is lost for good.

**[02:18]** An I2C or SPI master that waits loses nothing but time, because it is your side that starts every byte. So the UART is number one, and the buses come later.

## Registers, at 0x1000_6000

**[02:33]** Three registers are enough. Pending, enable, and claim.

**[02:37]** Look at the reset value of enable: six. Bits one and two are on, the UART and the GPIO. Why? Because your old programs know nothing about this block. With this value they still work, unchanged.

**[02:53]** And notice what is missing: a memory for the events. Pending is only the wires themselves. Every device already remembers its own event, so a second copy here would have to be cleared too, and the two could disagree. One event, one memory.

## The design

**[03:13]** Here is the heart of the block, with its blanks. The full skeleton is on the page.

**[03:21]** Active means: asking, and allowed to ask. The interrupt wire is one if any of the thirty-two bits is one. Verilog has a one-character way to write that.

**[03:34]** Now the priority encoder. Thirty-two wires go in, one number comes out. The for loop is not a loop in time. It is unrolled into hardware, thirty-one small selectors in a chain.

**[03:49]** In an always block, the last assignment wins. In hardware, that is the last selector in the chain, the one next to the output.

**[04:00]** You want the lowest number to win. So should the loop count up from one, or down from thirty-one?

**[04:12]** Down. The loop ends at one, so number one is assigned last, and nothing can overwrite it.

**[04:20]** In soc dot v, the OR of four wires disappears. The wires go into the controller, each at its number. Bit zero stays zero, so that number zero can mean nobody.

## The handler becomes short

**[04:35]** And this is the handler now. One load, and a switch.

**[04:40]** The while loop saves time when two devices call close together. The second one is served without leaving the trap and entering it again.

**[04:51]** The default line saves you from a classic hang. If somebody enables a source and forgets the handler, the request never goes away, and the processor would stay in the trap forever. This line switches that source off.

**[05:08]** A question. Claim says four, the handler does its work, but forgets to clear done in the I2C. What happens?

**[05:20]** Claim still says four. The loop never ends. The controller only passes on what the device says, so the event must be cleared in the device.

## How the big ones do it

**[05:32]** Is this a toy? No. The standard RISC-V interrupt controller, the PLIC, works in the same way. You read a claim register and get a number.

**[05:44]** It adds programmable priorities, and a complete step, which matters when several processors share one controller. With one processor, you do not need it.

**[05:54]** ARM's NVIC goes one step further. The hardware itself jumps to a separate handler for each device.

## Extra: let the sensor call you

**[06:03]** Now a gift that costs no new hardware block. Your motion sensor has an interrupt pin. It pulses when a new sample is ready.

**[06:14]** Wire it to a free pin, bring it into a free GPIO bit, and your edge detector does the rest. The handler starts the I2C conversation of lesson one, and the whole reading runs by itself.

**[06:30]** One trap for you: leave the debouncer off for this pin. The pulse lasts about fifty microseconds, and your debouncer throws away everything shorter than two milliseconds.

## How you know it works

**[06:43]** Again, five things to prove.

**[06:46]** One source: claim gives its number, and zero after the device is cleared.

**[06:52]** Two sources in the same clock: the lower number first, then the other.

**[06:58]** Raised but disabled: pending shows it, and the interrupt wire stays zero.

**[07:04]** Enable it while it is raised, and the wire rises at once.

**[07:09]** And your old interrupt programs still pass, without changing a line.

## Recap

**[07:16]** An interrupt controller answers "who called?" with one read.

**[07:20]** Active means pending and enabled; the lowest active number wins.

**[07:25]** Priority follows the deadline: the UART loses data after 87 microseconds.

**[07:30]** The controller stores no events. Clear the event in the device.

**[07:36]** The reset value keeps your old programs alive.

**[07:40]** In the next lesson: PWM, a counter and a compare.
