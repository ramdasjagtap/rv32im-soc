# Course 5 storyboard: Traps and interrupts on your RISC-V CPU

Eight narrated lessons, about 55 minutes. The voice is a computer architecture professor:
precise, calm, asks the viewer questions and waits, explains *why* before *how*, and is honest
about trade-offs. The student wrote every line of the CPU's Verilog and will write the trap
hardware too, so the course gives **decisions and their reasons, not finished modules**:
port lists, equations, timing charts, and "Think" questions, never a complete `csr.v`.

Every number comes from `data/measurements.md` (measured on this repository). Every listing
comes from `data/` (real gcc 13.2 output) or from `code/` as it is today.

Colour rule (see `t_common.py`): hardware blue, software orange, PC tools grey dashed,
exceptions red, interrupts cyan, CSRs purple, parts the student will add light green.

## Lesson 1: Where we are, and what is missing (~6 min)

1. **The machine today.** The SoC diagram (`Soc()`): RV32IM 5-stage pipeline, imem 512 words
   with a write port, dmem 16 KB, UART at `0x1000_1000`, decoder, io port. It runs on the
   PYNQ-Z2, and programs arrive over the UART through the bootloader (`make load`).
   Applause moment: the student built all of this.
2. **Gap 1: the CPU can only wait by looping.** `data/echo.c` and the real loop from
   `data/echo_main.dis` (`bc: lw`, `c0: andi`, `c4: beq`). Measured: for one byte at 115200
   baud the loop runs **692 times, 4132 cycles**, about 6 cycles a pass (lw, one load-use
   bubble, andi, beq, two flushed). During that time the CPU can do nothing else.
3. **Gap 2: mistakes go unnoticed.** The word `0x00000000` is not an instruction. Show the
   `default:` row of `code/maindec.v`: RegWrite 0, MemWrite 0, so it behaves as a nop. A wild
   jump into data, or into zeroed memory, slides on silently. A real machine stops and
   reports *what* went wrong and *where*.
4. **Gap 3: no sense of time, no way to ask for help.** No timer: a delay is a loop counted
   by hand. `CYCLES` reads 0 on the board. `ecall` (how a program asks an operating system
   for a service) has nowhere to go.
5. **One mechanism fixes all three: the trap.** A hardware-forced jump to a known address,
   which remembers where it came from and why, and a way back.
6. **The course map** (8 lessons) and the steps 9a to 9e the student will build.
   Recap, next: polling versus interrupts.

## Lesson 2: Polling versus interrupts (~6 min)

1. **Two ways to wait.** Polling: ask the device again and again. Interrupt: the device
   signals the CPU. Timelines side by side for one byte (4132 cycles).
2. **Measured on the reference design.** Interrupt-driven echo (`data/irq_echo.c`): the trap
   is taken in the cycle `rx_valid` rises, the handler finishes (`mret`) after **25 cycles**,
   and in the same window `main` ran its own loop **702 times**. Polling: 692 passes of pure
   waiting. 25 cycles of 4340 per byte is about 0.6 percent.
3. **Polling is not wrong.** When events come back to back and you have nothing else to do,
   polling is simpler and faster: the bootloader stays polled. Interrupts win when events
   are rare or irregular, or the CPU has other work. (DMA, one sentence, as the third way.)
4. **Vocabulary.** Exception: synchronous, caused by an instruction (illegal instruction,
   ecall, ebreak, misaligned access, page fault). Interrupt: asynchronous, caused by the
   outside (timer, device, another core). Trap: either one. Handler. Return.
5. **Why one mechanism for both.** In both cases: stop the normal flow, jump to a handler,
   come back. The hardware is the same; only the cause differs.
6. **What the hardware must provide** (a checklist that drives the rest of the course):
   where to go (`mtvec`), where we were (`mepc`), why (`mcause`), on and off switches
   (`mstatus.MIE`, `mie`), what is pending (`mip`), a way back (`mret`). All of these are
   registers of a new kind, CSRs, so first we need instructions to reach them: Zicsr.
   Think: "Which of these could be ordinary memory-mapped registers instead? Why are they not?"

## Lesson 3: Zicsr, six instructions for a second register file (~7 min)

1. **The CSR address space.** 12-bit address, 4096 CSRs. Bits [11:10] = `11` means read-only,
   bits [9:8] the lowest privilege level that may touch it (`11` = machine). Decode two real
   addresses: `0x305` (mtvec: read/write, machine) and `0xC00` (cycle: read-only, user).
2. **Encoding.** I-type layout with opcode `1110011` (SYSTEM): csr[31:20], rs1/uimm[19:15],
   funct3, rd. The funct3 table: 001 csrrw, 010 csrrs, 011 csrrc, 101/110/111 the immediate
   forms with `{27'b0, instr[19:15]}`. funct3 000 is ecall/ebreak/mret (lesson 4).
3. **One atomic step.** rd gets the old value, the CSR gets the new one, in the same
   instruction. Why atomic matters: setting one bit with a separate read, OR, write could be
   torn apart by an interrupt between the steps.
4. **The x0 rules.** csrrs/csrrc with rs1 = x0 (or uimm = 0) must not write: that is how
   pure reads work. csrrw with rd = x0 need not read.
5. **Pseudo-instructions and real encodings.** `csrr`, `csrw`, `csrs`, `csrc`, `csrsi`,
   `rdcycle`. From `data/csr_demo.dis`: `csrrw zero,mtvec,a5` is `30579073`; split it into
   fields on screen. `csrrs a0,mcycle,zero` is `b0002573`. `mret` is `30200073`, `ecall`
   `00000073`.
6. **The toolchain needs to know.** Real error from `data/rv32im_error.txt`: "extension
   `zicsr' required". The fix: `MARCH=rv32im_zicsr`.
7. **Counters.** `mcycle` and `minstret` are 64 bits, read in two halves. The torn read:
   read high, low, high again, retry if the high half changed. `minstret` counts only
   instructions that complete, which matters in a pipeline (lesson 6).
   Think: "Your pipeline sees `csrrs t0, mscratch, x0`. Which register-file write and which
   CSR write happen?"

## Lesson 4: Machine mode and the trap CSRs (~7 min)

1. **Privilege modes in one minute.** Machine, supervisor, user. Our CPU always runs in
   machine mode: it is the only mode RISC-V requires, and it is enough for bare-metal code.
2. **The registers, field by field** (`reg_fields`): `mstatus` (MIE bit 3, MPIE bit 7, MPP
   bits 12:11 fixed at 11), `mtvec` (BASE, MODE: direct or vectored; we use direct),
   `mepc`, `mcause` (bit 31 = interrupt, then the code), `mtval` (may be 0: legal),
   `mie` and `mip` (bit 3 software, bit 7 timer, bit 11 external), `mscratch`.
3. **The mcause table.** 2 illegal instruction, 3 breakpoint, 11 ecall from M-mode;
   interrupt bit set plus 7 machine timer, 11 machine external.
4. **Trap entry, all in one clock edge:** mepc gets the PC of the instruction, mcause gets
   the cause, MPIE gets MIE, MIE gets 0, PC gets mtvec. **mret:** PC gets mepc, MIE gets
   MPIE, MPIE gets 1.
5. **Walk through a real run** (`data/trap_trace.txt`, `data/trap_test.S`): the illegal word
   at `0x18`: trap, mepc = `0x18`, mcause = 2; the handler reads mcause, adds 4 to mepc, mret
   back to `0x1c`, where the ecall traps with cause 11, and so on.
6. **Why mepc + 4 for exceptions but not for interrupts.** An exception's instruction must
   not run again (or it traps forever); an interrupted instruction never ran and must.
7. **When does an interrupt fire?** `MIE and (mie AND mip) != 0`. Why MIE is cleared on
   entry: otherwise the same level-triggered interrupt re-enters the handler at once.
   Think: "The handler forgets to clear the UART's rx_valid. What happens after mret?"

## Lesson 5: The software side, handlers in C (~6 min)

1. **A handler interrupts code that did not call it.** So it must save every register it
   touches, caller-saved ones included, and return with mret, not ret.
2. **gcc does this for you:** `__attribute__((interrupt("machine")))`. The small handler from
   `data/csr_demo.dis`: saves two registers, mret. The handler that calls a function
   (`data/uart_handler_call.dis`): all 16 caller-saved registers, **43 instructions**.
   Lesson: keep handlers short, do not call functions from them.
3. **Setting up** (`data/irq_echo.c` and its real main in `data/irq_echo.dis`): csrw mtvec,
   csrs mie with bit 11, csrsi mstatus 8, then main does its own work.
4. **The interrupt-driven echo**, measured: 23-instruction handler, 25 cycles trap to mret,
   main's loop ran 702 times while the byte arrived.
5. **The timer.** `mtime` counts every clock, `mtimecmp` is the alarm, MTIP = mtime >=
   mtimecmp. Our choice: memory-mapped at `0x1000_2000` (`+0`/`+4` mtime, `+8`/`+C` mtimecmp),
   next to the UART (the common CLINT layout puts it at `0x0200_0000`; the address is ours to
   choose). A periodic tick: the handler adds the period to mtimecmp. Writing the 64-bit
   compare safely: high word to all ones first, then low, then high.
6. **Four classic bugs.** Not clearing the source (endless re-entry), forgetting mepc + 4 on
   ecall, sharing a variable without `volatile`, a long handler that misses the next byte.
   Think: "Why is it enough to save caller-saved registers, and not s0 to s11?"

## Lesson 6: Precise traps in a pipeline (~8 min)

1. **Five instructions in flight.** Definition of a precise trap: every older instruction
   completed, the trapping one and every younger one has no effect, mepc names exactly the
   trapping instruction. History: early fast machines had imprecise interrupts; making them
   precise in pipelines is a classic problem (Smith and Pleszkun, 1985).
2. **Where each problem is found.** IF: misaligned fetch (none for us). ID: illegal word,
   ecall, ebreak, mret. EX: an unknown CSR address, and our choice for interrupts.
   MEM: load and store faults (none for us). Draw them on the pipeline.
3. **Which stage takes the trap?** The later the stage, the more you can detect, but the
   more you flush and the longer it takes. In our design nothing can fault in MEM or WB,
   so **take every trap in EX**. Then it looks like a taken branch, which the student's
   pipeline already handles (PCSrcE, FlushD, FlushE), plus three extras: the trapping
   instruction itself must not reach MEM (FlushM), PC gets mtvec, and the CSRs are updated.
   PipeChart of an ecall: older instructions in MEM and WB finish, ID and IF are flushed.
4. **Interrupts pick a victim.** The instruction in EX does not run; mepc = its PC; after
   mret it runs again. PipeChart with an interrupt arriving.
5. **Bubbles have no PC.** After a flush or a load-use stall, EX holds a bubble whose PCE is 0.
   Taking an interrupt there would set mepc = 0. So every stage needs a **valid bit**
   (ValidD, ValidE, ValidM, ValidW): interrupts wait for a valid instruction in EX, and
   minstret counts ValidW.
6. **Priorities.** A trap beats a branch in the same cycle, and beats a stall: with a
   load-use stall the PC register and regD are disabled, but the trap must still load mtvec
   and clear regD. Look at `code/flopenrc.v`: clear only works when en is 1.
7. **The divider.** A divide in EX holds the pipeline for 33 cycles. Options: abort and redo
   it, or wait. Our choice: do not take an interrupt while EX holds a divide. Measured:
   **15 cycles** late in the test, worst case about 34.
8. **CSR instructions live in EX too.** Writing a CSR in EX is safe because no older
   instruction can trap after it. The value read goes into ExResultE, so forwarding works
   with no new paths (measured: `csrr` followed by `addi` on the result works).
9. **Latency, measured:** the trap is taken in the cycle the interrupt arrives; the handler's
   first instruction is in EX **3 cycles** later.
   Think: "An interrupt arrives while EX holds a taken branch. What is mepc: the branch, or
   its target?"

## Lesson 7: The hardware plan, modules and signals (~8 min)

1. **The new SoC picture** (`Soc(timer=True, irq=True)`): timer at `0x1000_2000`, two
   interrupt wires: irq_timer and irq_ext (the UART's rx_valid).
2. **Inside the core.** Decode: a SYSTEM row in maindec and an illegal-instruction check
   (CsrD, EcallD, EbreakD, MretD, IllegalD). Six new bits through regE_ctrl. csr.v in EX.
   Valid bits through every pipeline register.
3. **csr.v ports** (inputs: ValidE, CsrE, EcallE, EbreakE, MretE, IllegalE, funct3E, the CSR
   address from ImmExtE[11:0], Rs1E as uimm, SrcA after forwarding, PCE, DivE, irq_timer,
   irq_ext, ValidW; outputs: rdata, TrapE, MretGoE, mtvec, mepc). Why each one is there.
4. **The equations** the student will turn into Verilog: exception = ValidE and (IllegalE or
   EcallE or EbreakE or bad CSR); interrupt = ValidE and MIE and (mie AND mip) != 0 and not
   DivE; TrapE = exception or interrupt; CSR write enable = ValidE and CsrE and not TrapE and
   (csrrw or rs1 field != 0); new value per funct3.
5. **Datapath changes.** ExResultE gets the CSR read value. PCNext gets one more mux, last
   in line: Redirect ? (TrapE ? mtvec : mepc) : the old next PC.
6. **Hazard unit changes.** Redirect = TrapE or MretGoE. FlushD and FlushE also on Redirect.
   StallF and StallD only when not Redirect. FlushM also on TrapE.
7. **Illegal instructions.** The list of legal opcodes; R-type also checks funct7; SYSTEM only
   the encodings we implement (wfi may act as a nop). `0x00000000` and `0xFFFFFFFF` trap.
8. **The timer and the decoder.** timer.v ports; `is_timer = addr[31:12] == 20'h10002`, is_io
   excludes it; the ReadData mux gets one more input. The existing decoder test expects
   `0x1000_2000` to be plain I/O: it will be updated with the timer step.
   Think: "Why must the CSR write be blocked when TrapE is 1?"

## Lesson 8: Testing, the board demo, and your steps (~6 min)

1. **Tests that will be waiting for you:** `make test-csr` (the unit: all six instructions,
   x0 rules, read-only and unknown addresses), `make test-trap` (a program: illegal word,
   ecall, ebreak, mepc, mcause, forwarding into and out of CSR instructions),
   `make test-irq` (timer interrupts landing on a load-use stall, a taken branch, a divide, a
   CSR write, back-to-back), plus `irq_echo` and a timer program in `make c`.
2. **Corner cases worth a slide:** interrupt on a bubble, on a load with a load-use stall
   behind it, on a branch, during a divide, MIE cleared during the handler, nested traps
   (an ecall inside a handler overwrites mepc: why our handlers must not trap).
3. **The board demo goal:** LED 0 blinks from the timer interrupt while the UART echo runs
   from the receive interrupt, and main counts primes. Three things at once on one core.
4. **Your steps** (table): 9a csr.v + Zicsr + mcycle/minstret; 9b trap CSRs, ecall, ebreak,
   mret, illegal instruction; 9c precise traps in the pipeline (valid bits, flushes,
   priorities); 9d timer.v + timer interrupt; 9e UART receive interrupt.
5. **Questions to answer before you code** (the four from our last session): which stage,
   which rs1 value, how minstret knows a real instruction, the maindec row.
6. **Where this leads:** with traps you can run an RTOS, catch bugs, measure time.
   Next in the roadmap: branch prediction and the official compliance tests.
