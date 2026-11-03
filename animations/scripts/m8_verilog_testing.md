# Lesson 8: Verilog patterns, testing, and your steps

Video: [watch online](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-8) (length 06:40), or `videos/m8_verilog_testing.mp4` after `./render.sh`. Subtitles: `videos/m8_verilog_testing.srt`.

Read each paragraph while the video shows the matching picture. The time in brackets is where it starts in the video, so you can pause, rewind or jump straight to a part.

## Contents

* `00:05` What you will write
* `00:27` Pattern 1: signed multiply in Verilog
* `00:54` The signedness trap
* `01:41` Pattern 2: the divider skeleton
* `02:27` Pattern 3: wiring it into the pipeline
* `03:06` Bugs to avoid
* `03:31` The corner cases the tests will check
* `04:03` Four levels of testing
* `04:50` Your steps
* `05:41` The road from here
* `06:11` Recap

## What you will write

**[00:05]** This last lesson is practical. Two new files, four small edits to files you already have. As before, you write the RTL, and I write the testbenches.

**[00:17]** This lesson shows the Verilog patterns you will need, and skeletons with gaps for you to fill. Not finished modules.

## Pattern 1: signed multiply in Verilog

**[00:28]** Pattern one is the thirty three bit trick from lesson two, written in Verilog. Extend each operand by one bit, either its sign bit or a zero.

**[00:40]** Declare both as signed, multiply once, and pick the half you need. Working out sign a and sign b from funct3 is your job: look at the table in lesson two.

## The signedness trap

**[00:54]** Verilog has one rule that catches everyone. An expression is signed only if all of its operands are signed. Mix one unsigned operand in, and the whole multiply becomes unsigned, silently.

**[01:08]** So the second line here is wrong for mulhsu, even though it looks right. That is exactly why the thirty three bit version is easier: both operands are signed, always, and the extra bit carries the meaning.

**[01:24]** A second trap: the width. Verilog computes a product only as wide as the place it goes to. Assign a sixty four bit product to a thirty two bit wire, and the high half is simply gone.

## Pattern 2: the divider skeleton

Divider skeleton (fill in the gaps):

```verilog
always @(posedge clk or posedge reset)
  if (reset) begin
    busy <= 0;  done <= 0;
  end else if (start) begin           // first cycle of a divide in EX
    // copy |a| and |b|, remember the signs, r <= 0, count <= 0
    busy <= 1;  done <= 0;
  end else if (busy) begin
    // one restoring step on {r, q}: shift left, compare r with d,
    // subtract and set the new quotient bit if it fits
    if (count == ____) begin  busy <= 0;  done <= 1;  end
    count <= count + 1;
  end else
    done <= 0;                          // done is a one-cycle pulse
```

**[01:41]** Pattern two is the divider. It is the three-state machine from lesson three. Here is the skeleton: reset, start, busy, and back to idle.

**[01:52]** On start, copy the operands and their signs. You learned in lesson seven why: the forwarded values will be gone in the next cycle.

**[02:02]** While busy, do one restoring step per cycle. When the count reaches the end, set done for exactly one cycle, and put the sign fix-up of lesson five in that last step.

**[02:17]** And done must drop again in the next cycle. Otherwise a second divide right behind the first would think it is already finished.

## Pattern 3: wiring it into the pipeline

**[02:28]** Pattern three is the glue, straight from the signal table of lesson seven. The result mux, the DivE signal, the start condition, and the stall.

**[02:39]** Look at DivStart: a divide in execute, the divider not busy, and not just done. That makes start a single pulse, even though DivE stays high for thirty four cycles.

**[02:52]** And the ID/EX registers change from floprc to flopenrc, with the enable driven by not StallE. The EX/MEM registers change the same way, from flopr to floprc, with FlushM.

## Bugs to avoid

**[03:06]** Here are the bugs that almost everyone hits once. Read them now, and you will recognise them in the waveform later.

**[03:15]** The funct7 one is sneaky. If you only test bit zero, a sub or an sra still works. If you test the wrong bit, your old programs break, so the old tests must keep passing.

## The corner cases the tests will check

| op | rs1 | rs2 | rd | why |
|---|---|---|---|---|
| div | 0x0000_0007 | 0xFFFF_FFFE | 0xFFFF_FFFD | rounds toward zero |
| rem | 0xFFFF_FFF9 | 0x0000_0002 | 0xFFFF_FFFF | sign of the dividend |
| div | 0x0000_0005 | 0x0000_0000 | 0xFFFF_FFFF | divide by zero |
| divu | 0x0000_0005 | 0x0000_0000 | 0xFFFF_FFFF | divide by zero |
| rem | 0xFFFF_FFFB | 0x0000_0000 | 0xFFFF_FFFB | divide by zero |
| div | 0x8000_0000 | 0xFFFF_FFFF | 0x8000_0000 | overflow |
| rem | 0x8000_0000 | 0xFFFF_FFFF | 0x0000_0000 | overflow |
| mulh | 0x8000_0000 | 0x8000_0000 | 0x4000_0000 | most negative squared |
| mulhu | 0xFFFF_FFFF | 0xFFFF_FFFF | 0xFFFF_FFFE | largest unsigned squared |
| mulhsu | 0xFFFF_FFFF | 0xFFFF_FFFF | 0xFFFF_FFFF | -1 × 4,294,967,295 |

**[03:32]** These are the corner cases from lessons two and five, with the exact answers. The unit test checks all of them, plus a hundred thousand random operands against a reference model.

**[03:45]** Look at the divide by zero rows: all ones for the quotient, the dividend for the remainder, whatever the sign. And minus two to the thirty one divided by minus one gives back minus two to the thirty one.

## Four levels of testing

**[04:03]** Testing comes in four levels, from small to big, like in course one.

**[04:10]** First each new module on its own. Then a self-checking assembly program in the pipeline, with divides next to loads, branches and dependent instructions.

**[04:20]** And finally your C programs. The frozen single-cycle CPU has no M extension, so it cannot be the reference directly. Instead, each program is built twice. The rv32i build runs on the reference, the rv32im build runs on your CPU, and the console output and exit code must match.

**[04:41]** The build script already knows how. MARCH equals RV32IM puts the M versions in their own folder.

## Your steps

**[04:50]** Here is the plan, in four steps. Step 7a: write muldiv dot v with all eight operations, combinational for now, using Verilog's own divide. My testbench tells you when it is right.

**[05:04]** Step 7b: connect it to the pipeline. When it works, your C programs built for RV32IM give the same output as before, only much faster.

**[05:15]** Step 7c: synthesize it, and see the ten megahertz with your own eyes. Then step 7d: replace the divide with the iterative divider and the stall. The clock comes back up, and every test still passes.

**[05:31]** Correct first, then fast. Each step is tested before the next one starts, exactly like the pipeline in course one.

## The road from here

**[05:41]** And after that, the road continues. Your CPU will be a complete RV32IM core. Next comes the UART, so that it can print over a real wire. Then interrupts, a boot loader, and finally branch prediction.

**[05:57]** That is the end of this course. Go back to any lesson whenever you need it. The reading scripts have every table and every number. Good luck with step 7a.

## Recap

**[06:11]** Multiply: one signed 33 × 33 product; beware mixed signedness and widths.

**[06:17]** Divider: IDLE / BUSY / DONE, copy operands on start, done is a one-cycle pulse.

**[06:24]** Glue: ExResultE mux, DivStart, divStall; flopenrc for ID/EX, floprc for EX/MEM.

**[06:29]** Tests: unit, divider timing, assembly in the pipeline, C rv32im vs rv32i.

**[06:35]** Steps 7a to 7d: correct first, then fast.
