# Lesson 1: Let SPI and I2C say "I am done"

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-1) (length 07:37), or `videos/u1_done_interrupts.mp4` after `./render.sh`. Subtitles: `videos/u1_done_interrupts.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` What waiting costs
* `00:52` Why not simply irq = ~busy?
* `01:45` The pending bit
* `03:06` The registers
* `03:42` The I2C part
* `05:05` The C side: a conversation in steps
* `06:21` How you know it works
* `07:04` Recap

## What waiting costs

**[00:06]** How long does one I2C byte take? Eight data bits and one acknowledge make nine bits. You divided each bit into four quarters of one hundred and twenty-five clocks.

**[00:19]** That is forty-five hundred clocks, or ninety microseconds. Your processor could run a few thousand instructions in that time.

**[00:27]** Instead, it runs this loop, and asks again and again.

**[00:32]** One full reading of the motion sensor needs twenty commands: start, the address, the register, start again, the address, fourteen bytes, and stop.

**[00:42]** Together, about seventy-eight thousand clocks. One point six milliseconds of doing nothing. We want the device to call us instead.

## Why not simply irq = ~busy?

**[00:53]** The first idea is tempting. When the device is not busy, request an interrupt.

**[00:59]** Pause here for a moment. What is this wire right after reset, before the program has sent a single byte?

**[01:11]** It is one. An idle device is also not busy. The processor enters the handler, returns, and enters it again, forever.

**[01:21]** Not busy is a state. What you want to report is an event: busy just went from one to zero.

**[01:31]** But an event lasts a single clock, and the processor may not be able to take it at that moment. So the hardware must remember it, until the program says: seen.

## The pending bit

**[01:46]** Here is the whole mechanism in one picture. A command starts, and busy goes up.

**[01:53]** When busy falls, a wire called finished is one for exactly one clock.

**[01:59]** That sets a flip-flop called done, and done stays. If the program has set the interrupt enable, done also raises the interrupt.

**[02:09]** Later the handler runs. It writes a one to clear done, and the request goes away.

**[02:16]** You have built this once already. The pending register in your GPIO catches a rising edge and is cleared by writing a one. Here you catch a falling edge of busy.

**[02:30]** Two rules make it reliable. First: set wins over clear. If a new event arrives in the very clock in which the program clears the bit, the bit must stay one. Otherwise that event is lost, and the program waits forever.

**[02:48]** In Verilog, the event comes last in the expression.

**[02:52]** Second: a new command clears the old done. Code that polls never clears the bit. If you later switch the interrupt on, a stale one would fire at once.

## The registers

**[03:07]** Where do the two bits live? For I2C, in a new register at offset C. For SPI, in free bits of the registers you have.

**[03:18]** Why the difference? In the first try of the reference design, the I2C bit went into the status register. Two of the old tests failed, because status read six where they expected two.

**[03:32]** That is a real lesson about hardware. Once software exists, a register is a promise. A new register keeps the promise.

## The I2C part

**[03:43]** Now the code, with blanks for you. It goes into i2c dot v, above the line that makes start.

**[03:52]** Finished must be one when busy goes from one to zero. You have busy, and busy D, which is busy one clock ago. Which two values make a falling edge?

**[04:07]** Clear is a store to offset C, with the done bit set in the written word. Which bit was done?

**[04:17]** The interrupt needs two things: something happened, and the program wants to know.

**[04:23]** And here is the pending bit, with both rules in it. The last blank is the event that must never get lost.

**[04:33]** Fill these in yourself. The answers are on the page, under the listing.

**[04:40]** SPI is even simpler. You do not need the old value of busy, because you know the exact clock in which the last edge happens. Make a wire of that condition. The rest is the same pattern.

**[04:56]** In soc dot v, both new wires join the shared one, for now. The next lesson replaces that line.

## The C side: a conversation in steps

**[05:06]** Now the software, and here the way of thinking changes. With polling, your program walked through the conversation from top to bottom.

**[05:16]** With interrupts, each command ends in a separate call of the handler. Between two calls, the program is somewhere else. So it must remember where it was in the conversation.

**[05:29]** One variable for the step, one case for each step. It is a state machine, like your I2C master, only written in C.

**[05:39]** Main calls imu start, and goes on with its own work. The twenty steps run by themselves.

**[05:48]** What does it cost? In the reference design, one interrupt takes about ninety-two clocks: save the registers, do the step, restore. Twenty of them make about nineteen hundred.

**[06:00]** Two percent of the time, instead of all of it.

**[06:05]** Three classic mistakes. Forget volatile, and main waits forever on an old copy. Let main use the device while a conversation runs, and it breaks. Read the buffer too early, and you get half a reading.

## How you know it works

**[06:22]** Before you call it finished, five things must hold. I will write the testbench. You should know what it asks.

**[06:31]** With the enable off, a byte ends without an interrupt, but done still reads one.

**[06:38]** With the enable on, you get exactly one interrupt. Not zero, and not two.

**[06:45]** After the clear, the wire stays zero while the device is idle. This catches the not busy mistake.

**[06:53]** A clear in the same clock as finished leaves done at one. Set wins.

**[06:59]** And every old SPI and I2C test still passes.

## Recap

**[07:05]** Report an event, busy fell, and not a state, not busy.

**[07:10]** An event lasts one clock, so a pending bit remembers it.

**[07:15]** Set wins over clear, and a new command clears the old done.

**[07:21]** In C, a conversation becomes a state machine inside the handler.

**[07:26]** The CPU's share falls from everything to about 2 percent.

**[07:31]** In the next lesson: one register that says who called.
