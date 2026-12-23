# Lesson 6: DMA: copying without the CPU

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-6) (length 08:15), or `videos/u6_dma.mp4` after `./render.sh`. Subtitles: `videos/u6_dma.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Why interrupts are not enough
* `01:13` Two masters, one bus
* `02:52` One byte at a time
* `04:31` Registers, at 0x1000_9000
* `04:56` The design
* `05:58` Who owns the buffer?
* `06:56` How you know it works
* `07:38` Recap

## Why interrupts are not enough

**[00:06]** In lesson one, interrupts freed the processor. Is that always so? I measured one job on the reference design: read two hundred and fifty-six bytes from the flash.

**[00:18]** First with a slow SPI, at one megahertz. Polling keeps the processor busy all the time.

**[00:26]** With an interrupt for every byte, it is free for eighty percent of the time. Good.

**[00:33]** Now the fast SPI, twelve times faster. Polling needs twelve thousand clocks.

**[00:39]** And interrupts? Twenty-five thousand. More than twice as slow as simply waiting.

**[00:44]** Why? One interrupt costs about ninety-two clocks, whatever it does. At this speed a byte takes only about thirty. The overhead is larger than the work.

**[00:56]** The third row is the subject of this lesson. A small machine copies the bytes, and calls the processor once, at the end. It is the fastest at both speeds, and the processor is almost completely free.

## Two masters, one bus

**[01:13]** Until now, only the processor could drive an address. It was the only master of the bus. DMA, direct memory access, is a second master.

**[01:25]** Two masters could fight. Your design makes it easy, for two reasons. First, the RAM has a second port since lesson four. DMA reads and writes memory there, and never touches the processor's side.

**[01:39]** Second, the device bus is mostly unused. The processor needs it only when a load or a store to a device is in the memory stage.

**[01:51]** So the rule is short. If the processor needs the bus in this clock, it gets it. Otherwise DMA may have it. The processor never waits, so your pipeline does not change.

**[02:06]** And this is all of it. An arbiter of one line, and three selectors.

**[02:12]** Is that fair? Could DMA wait forever, because the processor always goes first?

**[02:21]** Only if the processor used a device in every single clock. But even the tightest polling loop is a load, a test, and a branch. There are always gaps.

**[02:34]** One trap to avoid: the select wires of the two memories must come from the processor's own address, not from the shared one. The processor may use its RAM in the very clock in which DMA uses a device.

## One byte at a time

**[02:52]** Inside, DMA is a state machine, like the ones you have written before. Let us read three bytes from the flash into memory.

**[03:03]** SPI has a peculiar habit. To receive a byte, you must send one. So the first state writes a dummy byte, hex FF, to start the transfer. I call it the kick.

**[03:17]** The next state waits until the SPI is ready, and until the bus is free. Then it takes the byte.

**[03:26]** The last state writes the byte into RAM, through port B. Address up by one, count down by one, and again, until count is zero.

**[03:37]** Watch it run. The kick goes out, a byte comes back, and it lands in memory.

**[03:47]** Count is two. Kick, read, write.

**[03:52]** Count is one, so this is the last byte.

**[03:59]** Three bytes, and then done is one, and the processor gets one interrupt. Not three. And for two hundred and fifty-six bytes, still one.

**[04:10]** And if the processor uses a device at that moment? DMA asks, and waits. Here for three clocks. In the first free clock it gets the grant, and goes on.

**[04:23]** This is called cycle stealing. Although here nothing is stolen: DMA only takes what nobody uses.

## Registers, at 0x1000_9000

**[04:32]** To start it, the program says from where, to where, and how many. The control register holds the direction, the kick, the interrupt enable, and which ready wire to watch.

**[04:45]** That last field makes the block general. The same machine can send a text to the UART, with no processor in between.

## The design

**[04:57]** This is the longest block of the course, so take it in two halves. First from RAM to a device, tested with the UART. Then from a device to RAM, tested with the SPI. Here is the second half.

**[05:14]** In which states does it write to a device? One is obvious. The other is the dummy byte. And in which single state does it write to the RAM?

**[05:28]** Notice that kick and dev read move on only when the grant is one. Forget that, and it works in every test, until the processor touches a device at the wrong moment. That is why one of the tests does exactly this.

**[05:46]** And last. When this byte is the last one, what does count still say? The count goes down in the same clock.

## Who owns the buffer?

**[05:59]** In C, reading the flash looks like this. The command and the address go by hand, because they are only four bytes. Then you fill in the form, and start.

**[06:12]** Look at the last line. The function returns at once. The data is not there yet.

**[06:20]** So there is a new rule. From start to done, the buffer belongs to DMA.

**[06:27]** Never give it a local array, and then return from the function. DMA would write into a stack that belongs to somebody else by then. Those bugs are very hard to find.

**[06:41]** Look at the data only after done. On a processor with a cache there would be one more problem: old data in the cache. You have no cache, so you are safe, for now.

## How you know it works

**[06:57]** Five tests, and the third is the one that finds the real bugs.

**[07:03]** A text sent to the UART arrives complete, and in order.

**[07:08]** Two hundred and fifty-six known bytes from the flash model, into an address that is not a multiple of four.

**[07:17]** The same again, while the processor hammers a GPIO register. Both the data and the processor's own accesses must be right.

**[07:27]** A count of one. And a count of zero, which must do nothing at all.

**[07:34]** And exactly one interrupt per block.

## Recap

**[07:38]** One interrupt costs about 92 clocks: too much for every byte of a fast device.

**[07:45]** DMA is a second master. It copies, and calls the CPU once at the end.

**[07:52]** The CPU goes first; DMA uses the free clocks and the second RAM port.

**[07:58]** DMA moves on only when the grant is 1.

**[08:03]** From START to DONE, the buffer belongs to DMA.

**[08:07]** In the next lesson: put it together, and say it with proof.
