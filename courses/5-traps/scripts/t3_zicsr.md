# Lesson 3: Zicsr: six instructions for a second register file

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-3) (length 09:55), or `videos/t3_zicsr.mp4` after `./render.sh`. Subtitles: `videos/t3_zicsr.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` A second register file
* `01:11` The CSR address space
* `02:23` The encoding
* `03:14` One atomic step
* `04:06` The x0 rules
* `05:03` Pseudo-instructions, and what gcc really makes
* `05:54` Decoding 0x30579073
* `06:50` Telling the toolchain
* `07:27` Counters: mcycle and minstret
* `08:38` A question for you
* `09:12` Recap

## A second register file

**[00:06]** At the end of the last lesson we wrote a list. To take a trap, the hardware needs a place to jump to, a place to remember where it was, a reason, and switches to turn interrupts on and off.

**[00:23]** Why not simply put these at some memory address, like the UART? Four reasons. They control the processor itself, so they belong inside the core, next to the program counter.

**[00:36]** A trap handler must still find them when the program has broken its memory. They must be read and changed in a single instruction, as we will see. And later, when there are several privilege levels, the hardware must be able to forbid access.

**[00:55]** RISC-V calls them control and status registers, CSRs. They form a second register file next to x0 to x31, with its own addresses and its own six instructions. That small extension is called Zicsr.

## The CSR address space

**[01:12]** A CSR has a twelve bit address, room for four thousand and ninety six of them. The top four bits of the address tell you two things about the register.

**[01:25]** Take 0x305, the address of mtvec. In binary: 00, 11, then 0000 0101.

**[01:33]** Bits eleven and ten are zero zero, so the register can be written. Any pattern except one one means read and write. Bits nine and eight are one one: only machine mode, the most privileged level, may touch it.

**[01:50]** Now 0xC00, the address of the cycle counter. Bits eleven and ten are one one: read-only. Writing it is an error, an illegal instruction. Bits nine and eight are zero zero: even user programs may read it.

**[02:06]** So the hardware can check a CSR access from the address alone, without a table of permissions. Keep that in mind for your own CSR unit: a write to an address that starts with one one must trap.

## The encoding

**[02:24]** All six CSR instructions share one format, the I-type format you already decode. The opcode is 1110011, called SYSTEM. Where an add immediate keeps its constant, a CSR instruction keeps the twelve bit CSR address.

| funct3 | instruction | new CSR value | src |
|---|---|---|---|
| 001 | csrrw | src | register rs1 |
| 010 | csrrs | old  |  src | register rs1 |
| 011 | csrrc | old  &  ~src | register rs1 |
| 101 | csrrwi | src | uimm, zero-extended |
| 110 | csrrsi | old  |  src | uimm, zero-extended |
| 111 | csrrci | old  &  ~src | uimm, zero-extended |

**[02:39]** funct3 picks the operation. Read and write, read and set bits, read and clear bits.

**[02:46]** Then the same three again, with bit two of funct3 set. In these the rs1 field is not a register number but a small constant from zero to thirty one, zero-extended. It is called uimm.

**[03:01]** And funct3 zero zero zero is not a CSR instruction at all: that is where ecall, ebreak and mret live. We meet them in the next lesson.

## One atomic step

**[03:15]** Every CSR instruction does two things in the same instruction. It copies the old value of the CSR into rd, and it writes the new value into the CSR. Both happen, or neither.

**[03:29]** Why insist on one step? Set a single bit with three ordinary steps: read, OR, write back. Now let an interrupt arrive in between, and let the handler change the same register. Step three writes back the old copy, and the handler's change is lost.

**[03:48]** With csrrs the read, the OR and the write are one instruction. An interrupt can come before it or after it, never in the middle. This is the main reason the CSR instructions look the way they do.

## The x0 rules

**[04:06]** Two rules involve the zero register, and they matter for your hardware.

**[04:12]** First: a csrrs or csrrc whose rs1 is x0 sets or clears no bits, and the specification says it must not write the CSR at all. The same holds for the immediate forms when uimm is zero. That is how a pure read is written.

**[04:32]** Second: a csrrw whose rd is x0 does not need to read the CSR. For our registers reading has no side effects, so this one costs you nothing.

**[04:44]** Here is why the first rule is important. The cycle counter is read-only. Reading it uses csrrs with rs1 equal to x0. If your hardware counted that as a write, every read of the cycle counter would trap as an illegal instruction.

## Pseudo-instructions, and what gcc really makes

**[05:04]** Nobody writes csrrs with x0 by hand. The assembler gives you short names. csrr reads, csrw writes, csrs and csrc set and clear bits, rdcycle reads the cycle counter. Each one is just one of the six instructions with x0 in the right place.

From `data/csr_demo.dis` (gcc 13.2, -O2, -march=rv32im_zicsr), function `demo`:

```
2c: 000007b7  lui a5,0x0
30: 00078793  addi a5,a5,0
34: 30579073  csrrw zero,mtvec,a5
38: 08000793  addi a5,zero,128
3c: 3047a073  csrrs zero,mie,a5
40: 30046073  csrrsi zero,mstatus,8
44: 00000073  ecall
48: b0002573  csrrs a0,mcycle,zero
4c: 00008067  jalr zero,0(ra)
```

**[05:24]** Here is real output. This small C function, from the data folder of this course, sets mtvec, enables the timer interrupt and global interrupts, executes an ecall, and reads the cycle counter. gcc compiled it, and objdump shows every word.

**[05:41]** Look at the instruction at 0x34: csrrw zero, mtvec, a5. That is csrw. Its machine word is 0x30579073. Let us take it apart.

## Decoding 0x30579073

**[05:55]** Write the word in binary and cut it at the field borders.

**[06:01]** The lowest seven bits are 1110011: SYSTEM. funct3 is 001: csrrw. rd is zero, so nothing is written to the register file.

**[06:12]** The rs1 field is 01111, fifteen, which is register a5. And the top twelve bits are 0011 0000 0101: 0x305, mtvec. So: mtvec gets a5.

**[06:25]** One more, the last CSR instruction of the function: 0xb0002573. funct3 010, csrrs. rs1 is x0, so by the rule we just learned there is no write. rd is a0, and the address is 0xB00, mcycle. A pure read of the cycle counter into a0.

## Telling the toolchain

Compiling `data/csr_demo.c` with `-march=rv32im` (from `data/rv32im_error.txt`):

```
csr_demo.c: Assembler messages:
csr_demo.c:14: Error: unrecognized opcode `csrw mtvec,a5', extension `zicsr' required
```

**[06:51]** One practical detail. Compile the same file with the architecture string we used so far, R V 32 I M, and the assembler refuses.

**[07:02]** The CSR instructions are a separate extension, and recent versions of gcc want you to say that you have it: extension Zicsr required.

**[07:12]** So programs that use CSRs are built with the architecture string rv32im_zicsr. The build script already takes it as the MARCH variable. Only the assembler's knowledge changes; ordinary C code compiles exactly as before.

## Counters: mcycle and minstret

**[07:28]** Two counters come with every RISC-V core. mcycle counts clock cycles, minstret counts instructions that complete. Both are sixty four bits wide, so on a thirty two bit machine each has a low half and a high half.

**[07:45]** Their read-only copies, cycle and instret, sit at the 0xC00 addresses. That is what rdcycle reads. With them, a program on the board can finally measure itself.

Reading a 64-bit counter on RV32:

```asm
again:
    csrr  a1, mcycleh
    csrr  a0, mcycle
    csrr  a2, mcycleh
    bne   a1, a2, again
```

**[07:57]** Reading sixty four bits in two steps has a trap of its own. If the low half rolls over between the two reads, you get a value that is wrong by four billion. The fix is to read the high half, the low half, and the high half again, and to retry if the two high halves differ.

**[08:22]** And one word in the definition of minstret deserves attention: completed. In your pipeline a bubble, or an instruction flushed after a taken branch, has not completed. Lesson six shows how the hardware tells the difference.

## A question for you

**[08:39]** A question for your own design. Your pipeline decodes csrrs t0, mscratch, x0.

**[08:45]** Which register-file write happens, and which CSR write? And which bits of the instruction does your decoder look at to know? Pause the video and answer it on paper.

**[09:00]** t0 gets the value of mscratch. mscratch is not written, because rs1 is x0. Your decoder sees funct3 equal to 010 and an rs1 field of zero.

## Recap

**[09:13]** CSRs: a second register file with 12-bit addresses

**[09:17]** the top address bits say read-only or not, and the privilege level

**[09:22]** six instructions: write, set bits, clear bits, from a register or uimm

**[09:28]** rd gets the old value, the CSR the new one, in one atomic step

**[09:35]** csrrs and csrrc with rs1 equal to x0 do not write

**[09:40]** gcc needs the Zicsr extension in the architecture string

**[09:44]** mcycle and minstret: 64-bit counters, read in two halves

**[09:49]** In the next lesson: Machine mode and the trap CSRs.
