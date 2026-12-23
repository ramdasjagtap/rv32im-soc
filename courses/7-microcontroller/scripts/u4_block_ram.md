# Lesson 4: Block RAM: 64 KB, and no extra stall

Video: [watch online](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3#u-lesson-4) (length 07:32), or `videos/u4_block_ram.mp4` after `./render.sh`. Subtitles: `videos/u4_block_ram.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` Two kinds of memory in the FPGA
* `01:01` Does it slow the processor down?
* `01:32` Move a register, do not add one
* `02:33` A load, clock by clock
* `03:17` Fetch: hold, and become a bubble
* `04:06` Data: the byte selection moves too
* `05:13` How big, and what the second port is for
* `05:51` How you know it works
* `06:56` Recap

## Two kinds of memory in the FPGA

**[00:06]** Your FPGA has two ways to store data. Today, your memories are built from lookup tables, the same ones that build your logic.

**[00:16]** But there are also one hundred and forty real memory blocks on the chip. Each holds thirty-six kilobits, and has two independent ports. You use none of them.

**[00:29]** Why did Vivado not use them? Because of one line of yours. This reads without a clock, and a block RAM cannot do that.

**[00:40]** Write the read at the clock edge, and the tool chooses a block RAM. The way you write the read decides which memory you get.

**[00:51]** And you need the space. Your sensor program already uses twelve hundred of the fifteen hundred bytes that the bootloader leaves.

## Does it slow the processor down?

**[01:02]** Block RAM answers one clock later than you are used to. So here is the big question. Does every fetch, and every load, now cost an extra clock?

**[01:17]** It sounds like it. An earlier plan for this project even called this the hardest step, because the pipeline would have to wait. Your own design shows that this was wrong. Look.

## Move a register, do not add one

**[01:33]** Here is your pipeline today. The instruction memory answers at once, and then a pipeline register catches the instruction. You call it InstrD.

**[01:43]** The data memory answers at once too, and another pipeline register catches the data: ReadDataW.

**[01:50]** Now, what is a block RAM? A memory with a register at its output. And right after each of your memories, there already is a register.

**[02:01]** So take that register out of the pipeline, and let the one inside the memory do its job.

**[02:10]** The number of clocks is the same. In the reference design, every board program still passes, and the hazard unit did not change by one line.

**[02:21]** You only have to wait for a memory that is slower than one clock, like the DDR chips on your board. That is a different project.

## A load, clock by clock

**[02:34]** Let us check the most delicate case. A load, and an add that needs its result at once.

**[02:42]** In clock three, the ALU computes the address. In clock four, the address is at the RAM. The add waits in decode: this is the load-use stall you already have.

**[02:55]** At the edge between four and five, the RAM takes the address. During clock five the data is at its output, in the write back stage.

**[03:07]** And in clock five the add is in execute, and receives x5 through the same forwarding path as before. Exactly as today.

## Fetch: hold, and become a bubble

**[03:18]** There is some work. The old pipeline register could do two things that the memory must now copy. It could hold its value, and it could be cleared.

**[03:30]** Holding is easy. A block RAM has an enable. Which signal of your hazard unit belongs there?

**[03:40]** Clearing is harder, because the RAM output cannot simply be set to zero. But you already have a bit that says whether decode holds a real instruction. You built it for the traps: ValidD.

**[03:55]** So one line does it. If the instruction is not valid, decode sees zero, and your decoder treats it as a bubble.

## Data: the byte selection moves too

**[04:07]** One more thing moves. Think of a load byte. Your data memory picks one byte of the word and extends its sign.

**[04:17]** That logic works on the data. And the data now appears one stage later, in write back. So the logic moves there as well.

**[04:28]** Now be careful. While the load is in write back, another instruction is already in the memory stage. Whose funct 3, and whose byte offset, do you need?

**[04:43]** Those of the load. So two small registers carry them along, from the memory stage into write back. That is pipelining in miniature: data and its control travel together.

**[04:56]** And the devices? They still answer in the same clock. An ordinary register delays their answer by one clock, so it arrives together with the RAM's. One more bit remembers which of the two was asked.

## How big, and what the second port is for

**[05:13]** How much? Your address map has room for sixty-four kilobytes of each. That takes thirty-two of the one hundred and forty blocks.

**[05:23]** Each memory has two full ports. The instruction memory uses one for fetch, and one for the bootloader. The data memory uses one for the processor. The other waits for DMA.

**[05:37]** One warning. If one port writes a word while the other reads the same word in the same clock, the read value is not defined. Remember this when DMA fills a buffer.

## How you know it works

**[05:52]** This change touches the heart of the processor, so the tests are strict.

**[05:58]** The cycles per instruction of every test program are unchanged. If the number goes up, a stall crept in.

**[06:07]** A load followed by its use, for all five kinds of load, and every byte offset.

**[06:14]** A taken branch right after a stall, and a trap right after a load. These test the bubble.

**[06:22]** In Vivado's report: thirty-two block RAMs, and almost no lookup tables used as memory.

**[06:29]** And look at the timing. A block RAM's output is slower than a flip-flop, and your forwarding path starts there. You have two point seven nanoseconds to spare.

**[06:42]** One honest note. I checked the mapping to block RAM with an open source tool, and the behaviour in simulation. It has not been built in Vivado. That first build is yours.

## Recap

**[06:57]** A read at the clock edge becomes a block RAM; a read without one becomes LUTs.

**[07:04]** The register inside the RAM replaces InstrD and ReadDataW: no extra stall.

**[07:10]** When ValidD is 0, decode sees zero: that makes the bubbles.

**[07:15]** funct3 and the byte offset travel with the load into write back.

**[07:21]** The second port of the data memory is reserved for DMA.

**[07:26]** In the next lesson: the ADC, reading a voltage.
