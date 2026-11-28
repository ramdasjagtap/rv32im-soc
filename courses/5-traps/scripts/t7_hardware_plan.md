# Lesson 7: The hardware plan: modules and signals

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-7) (length 11:09), or `videos/t7_hardware_plan.mp4` after `./render.sh`. Subtitles: `videos/t7_hardware_plan.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` The new picture
* `00:55` Inside the core: what goes where
* `01:43` Decode: the SYSTEM row
* `02:49` Valid bits through the pipeline
* `03:50` csr.v: the ports
* `05:03` The equations
* `06:30` Datapath: two muxes
* `07:18` Hazard unit: redirect wins
* `08:15` Which words are illegal?
* `08:57` The timer and the decoder
* `09:58` Think
* `10:35` Recap

## The new picture

**[00:06]** Now we turn six lessons of ideas into a plan for your Verilog. This is your system on chip at the end of step nine.

**[00:17]** One new device sits on the bus: a timer at address 0x1000_2000, right after the UART's page. It holds mtime, which counts every clock, and mtimecmp, the alarm.

**[00:29]** And two new wires run into the core. irq_timer comes from the timer. irq_ext comes from the UART: it is simply rx_valid, the bit that says a byte has arrived. These two wires are the interrupt pending bits. The core sees them in mip.

**[00:48]** Everything else you have already built. The real work is inside the core.

## Inside the core: what goes where

**[00:56]** Here are your five stages, and what each one gains. Fetch gains nothing but one more input on the next-PC mux: the handler address or the return address.

**[01:08]** Decode learns to recognise the SYSTEM instructions, and to say: this word is not an instruction at all.

**[01:16]** Execute is where almost everything happens. The CSR file lives here, and here the decision is made: take a trap, return from one, or carry on.

**[01:28]** Memory and write back change very little.

**[01:31]** Two things run through all of it: a valid bit in every pipeline register, and six new control bits that carry what decode found to execute.

| stage | what changes |
|---|---|
| IF | PCNext gets one more mux, last in line (mtvec or mepc) |
| ID | SYSTEM row in maindec, illegal-instruction check |
| EX | csr.v, the trap decision (TrapE, MretGoE) |
| MEM | FlushM also on TrapE |
| WB | ValidW counts minstret |

## Decode: the SYSTEM row

**[01:44]** Start where the instruction first becomes meaningful: decode. This is the default row of your main decoder. Any opcode it does not know lands here, and that includes 1110011, the SYSTEM opcode. Every control signal is zero, so today a CSR instruction does nothing at all.

**[02:04]** Decode produces five new signals. CsrD for the six CSR instructions. EcallD, EbreakD and MretD, each a single exact 32-bit pattern. And IllegalD, for any word that is not a legal instruction.

**[02:18]** One detail for the main decoder row itself. A CSR instruction writes its old value into rd, so RegWrite must be one. The value will come out of execute like an ALU result, so the result source stays the ALU path.

**[02:36]** Whether this is a new row in maindec or a small module beside it is your choice. Either way: five bits, ready for the ID to EX register.

New decode outputs: `CsrD` (SYSTEM opcode, funct3 != 000), `EcallD` (0x00000073), `EbreakD` (0x00100073), `MretD` (0x30200073), `IllegalD` (not a legal encoding). A CSR instruction sets RegWrite; its value comes from ExResultE.

## Valid bits through the pipeline

**[02:49]** Lesson six showed why every stage needs a valid bit. A bubble has no program counter, so an interrupt must never pick a bubble as its victim.

**[03:01]** The bit enters at the IF to ID register as a constant one. It travels with the instruction, and every flush clears it, exactly like the other control bits. A stall holds it, exactly like the other control bits.

**[03:18]** Two of them are used. ValidE gates every trap decision in execute. ValidW tells minstret that a real instruction has just completed. The other two simply carry the bit along.

**[03:32]** A question to keep in mind for later. Your IF to ID register is a flopenrc. What happens when stall and flush arrive in the same cycle? Look at the code, it matters in a moment.

## csr.v: the ports

**[03:51]** Now the new module. I suggest one file, csr.v, placed in execute. Here are its ports. Not its insides: those are yours.

**[04:00]** First, what decode found. The valid bit, the five instruction flags, and funct3, which picks between read-write, set and clear, and between a register and an immediate.

**[04:12]** Then the operands. The CSR address is the immediate field, which your extend unit already produces as an I-type immediate: take the low twelve bits of ImmExtE. Rs1E doubles as the five-bit immediate. SrcA is rs1 after the forwarding mux, so a value computed one instruction earlier is the right one. And PCE, which becomes mepc.

**[04:36]** Last, the status inputs. DivE, because we do not interrupt a divide. The two interrupt lines. And ValidW, to count completed instructions.

**[04:46]** Out come five signals. The value read, which goes into the result mux. TrapE and MretGoE, which tell the hazard unit and the PC what to do. And mtvec and mepc, the two addresses the PC may need.

**csr.v ports** (in EX). Inputs: `clk, reset`; from regE_ctrl `ValidE, CsrE, EcallE, EbreakE, MretE, IllegalE, funct3E`; operands `ImmExtE[11:0]` (CSR address), `Rs1E` (uimm), `SrcA` (rs1 after forwarding), `PCE`; status `DivE, irq_timer, irq_ext, ValidW`. Outputs: `rdata` (to the ExResultE mux), `TrapE`, `MretGoE` (to hazard and the PC mux), `mtvec`, `mepc` (to the PC mux).

## The equations

**[05:04]** Inside csr.v, five equations decide everything. Each one is a sentence you already know.

**[05:11]** An exception: a valid instruction in execute that is illegal, an ecall, an ebreak, or a CSR instruction with a bad address. Bad means: no such CSR, or a write to a read-only one, whose address starts with two ones.

**[05:28]** An interrupt: a valid instruction to take as the victim, the global enable MIE, at least one line that is both pending and enabled, and no divide in execute.

**[05:41]** A trap is either of the two. Return from a trap happens when mret is valid in execute, and no trap wins over it.

**[05:52]** And a CSR is written only by a valid CSR instruction that is not being trapped, and that really writes: csrrw always, set and clear only when the rs1 field is not zero.

**[06:06]** The value written depends on funct3. Bit two chooses the source: the forwarded register, or the five-bit immediate. The low two bits choose: write it, set those bits, or clear those bits.

**[06:20]** When several updates meet on one clock edge, use a fixed order: trap entry, otherwise mret, otherwise the CSR write.

```
exception = ValidE & (IllegalE | EcallE | EbreakE | BadCsrE)
interrupt = ValidE & MIE & ((mie & mip) != 0) & ~DivE
TrapE     = exception | interrupt
MretGoE   = ValidE & MretE & ~TrapE
csr_we    = ValidE & CsrE & ~TrapE & (csrrw | rs1 field != 0)
src       = funct3E[2] ? {27'b0, Rs1E} : SrcA
new value: 01 -> src, 10 -> old | src, 11 -> old & ~src
```
BadCsrE: unknown address, or a write to a read-only CSR (address bits 11:10 = 11). Priority on one clock edge: trap entry, else mret, else the CSR write.

## Datapath: two muxes

**[06:30]** Only two lines of your datapath change. Here they are as they are today: the next-PC choice, and the result of execute.

**[06:40]** The next PC gets one more choice, and it must be the last one in line, the one that wins. A trap sends the PC to mtvec, a return sends it to mepc. Whatever a branch or jalr in execute wanted is overruled.

**[06:59]** And the execute result gets the CSR value as one more input. From there it travels exactly like an ALU result: into the EX to MEM register, through the forwarding path, and into rd at write back. No new forwarding wires at all.

## Hazard unit: redirect wins

**[07:19]** The hazard unit. On the left, your assignments today. On the right, the new ones. Call a trap or a return a redirect.

**[07:29]** A redirect flushes decode and execute, the younger instructions, exactly like a taken branch.

**[07:35]** A redirect also beats a stall. Remember the flopenrc question: when enable is zero, clear does nothing. If a load-use stall froze the PC and regD while a trap arrived, the PC would not load mtvec and the wrong instruction would stay in decode. So stalls only act when there is no redirect.

**[07:58]** And a trap clears the EX to MEM register. The victim of an interrupt may be a store: it must not reach memory. An mret does not need this. It travels on harmlessly and counts as completed.

```
Redirect = TrapE | MretGoE
FlushD = PCSrcE | Redirect
FlushE = lwStall | PCSrcE | Redirect
StallF = (lwStall | divStall) & ~Redirect
StallD = (lwStall | divStall) & ~Redirect
StallE = divStall
FlushM = divStall | TrapE
```

## Which words are illegal?

**[08:16]** Now IllegalD. The rule is a whitelist: an encoding is legal only if your CPU implements it. Here is the list, opcode by opcode.

**[08:26]** Register-register instructions also check funct7: base, subtract and shift-arithmetic, or the M extension. SYSTEM is legal only for what we implement. wfi, wait for interrupt, may simply act as a nop, which the specification allows.

**[08:42]** Everything else traps. In particular the two words you meet most when something goes wrong: all zeros, which is erased or uninitialised memory, and all ones. Gap two from lesson one is now closed.

## The timer and the decoder

**[08:58]** The timer is the simplest of the new pieces. Four words on the bus: the two halves of mtime, and the two halves of mtimecmp.

**[09:09]** Its ports look just like your UART's. Select, write enable, a small address, data in and out. Plus one output, the interrupt line.

**[09:19]** The interrupt is a single comparison: mtime greater than or equal to mtimecmp. Reset mtimecmp to all ones, so nothing fires before the software has set an alarm.

**[09:32]** Finally the address decoder. Today is_io takes everything in the 0x1000 range except the UART. Add is_timer for the next page, take it out of is_io, and give the read-data mux in soc.v one more input.

**[09:47]** One warning: the existing decoder test still expects 0x1000_2000 to be plain input output. It will be updated with the timer step.

## Think

**[09:58]** Before we finish, one question. Why must the CSR write be blocked when TrapE is one? Picture an interrupt that picks a csrrw as its victim. Pause the video and think.

**[10:15]** The victim did not run. After mret it runs again, from the start. If the first attempt had already written the CSR, the second attempt would read the new value into rd, not the old one. An instruction that did not run must leave no trace.

## Recap

**[10:35]** New outside the core: timer.v at 0x1000_2000 and two interrupt lines

**[10:41]** Decode: CsrD, EcallD, EbreakD, MretD, IllegalD, and a valid bit

**[10:46]** csr.v in EX: five equations decide trap, return and CSR write

**[10:51]** Datapath: one more input on PCNext (last in line) and on ExResultE

**[10:57]** Hazard: redirect flushes D and E, beats stalls; a trap also flushes M

**[11:03]** In the next lesson: Testing, the board demo, and your steps.
