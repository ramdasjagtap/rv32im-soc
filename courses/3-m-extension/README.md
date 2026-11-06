# Video courses

Narrated lessons made with [Manim](https://www.manim.community/), one Python file
per lesson. This folder holds two courses:

* **Course 3: The M extension on your pipelined CPU** (`m1` to `m8`, below)
* **Course 2: Running C on your RISC-V CPU** (`c1` to `c6`, further down)

Course 1, about turning the single-cycle CPU into a pipeline, lives on the
`pipelined-cpu-animations` branch. All three play on one page:
<https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99>. The page plays each lesson
with its narration and runs the reading script alongside the video,
highlighting the paragraph being spoken.

## Course 3: The M extension on your pipelined CPU

Eight lessons on adding multiply and divide to the 5-stage pipeline. The
first half is the arithmetic itself: how binary multiplication and division
work, and the circuits that do them, from shift-and-add up to Booth recoding,
Wallace trees, SRT and Newton-Raphson. The second half is about your design:
which modules change, which signal goes where, the divider stall, the Verilog
patterns you need, and how it all gets tested. The videos show patterns and
skeletons, not finished modules. The RTL is still yours to write.

**Watch online:** <https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-1>

| # | Lesson | Watch | Script | Length |
|---|---|---|---|---|
| 1 | What is the M extension? | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-1) | [script](scripts/m1_what_is_m.md) | 6:36 |
| 2 | Binary multiplication, signed and unsigned | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-2) | [script](scripts/m2_binary_multiply.md) | 6:43 |
| 3 | Shift-and-add and array multipliers | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-3) | [script](scripts/m3_simple_multipliers.md) | 6:25 |
| 4 | Fast multipliers: Booth, Wallace trees, DSP blocks | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-4) | [script](scripts/m4_fast_multipliers.md) | 7:27 |
| 5 | Binary division and the RISC-V rules | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-5) | [script](scripts/m5_binary_divide.md) | 6:21 |
| 6 | Divider circuits: restoring, non-restoring, SRT, Newton | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-6) | [script](scripts/m6_dividers.md) | 6:36 |
| 7 | M in your pipeline: modules and signals | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-7) | [script](scripts/m7_pipeline_integration.md) | 7:40 |
| 8 | Verilog patterns, testing, and your steps | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#m-lesson-8) | [script](scripts/m8_verilog_testing.md) | 6:40 |

Total: about 54 minutes.

### Where the numbers come from

Every number in the videos was measured on this repository, not taken from a
textbook:

* **Instruction and cycle counts** (lessons 1 and 6): the C programs in
  `sw/examples` built twice, with `sw/build.sh` and with
  `MARCH=rv32im sw/build.sh`, and run in simulation. The rv32im runs used a
  copy of the pipeline with a simple one-cycle multiply and divide unit in EX,
  which is what your design will match after step 7b. The "32-cycle divide"
  column in lesson 6 is an estimate: it adds 32 cycles for every divide the
  program executes.
* **Fmax** (lessons 4 and 6): Vivado 2025.1, Artix-7 `xc7a35tcpg236-1`,
  post-route, the same flow as `make syn-vivado`, with the 64-word data memory
  of the benchmark. Without M: 81.9 MHz. With a one-cycle multiply in EX:
  67.0 MHz, 12 DSP blocks. With a one-cycle divide as well: 10.5 MHz, 313 logic
  levels on the critical path, 4,200 LUTs instead of 1,619.
* **Corner cases** (lessons 5 and 8): computed from the RISC-V spec's rules for
  division by zero and overflow.

### Your steps

| Step | You write | Done when |
|---|---|---|
| 7a | `muldiv.v`, all 8 operations, combinational | the unit testbench passes |
| 7b | decode (`MulDiv`), `regE_ctrl` + 1 bit, the result mux in EX | the C programs built with `MARCH=rv32im` print the same as before |
| 7c | `make syn-vivado` | you have seen the 10.5 MHz yourself |
| 7d | the iterative divider, `StallE` and `FlushM` | every test passes and Fmax is back up |

## Course 2: Running C on your RISC-V CPU

Six narrated lessons about getting C programs to run on the pipelined CPU from
course 1. They start with a recap, follow a C file through the compiler, the
assembler and the linker into the CPU's memories, run a sum of ten numbers,
and end with sorting, recursion, strings and prime numbers. Every listing,
every output and every cycle count in the videos comes from a real run on the
CPU in this repository.

**Watch online:** <https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-1>

| # | Lesson | Watch | Script | Length |
|---|---|---|---|---|
| 1 | Where we are, and the road to C | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-1) | [script](scripts/c1_big_picture.md) | 4:26 |
| 2 | From C to instructions: the compiler | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-2) | [script](scripts/c2_compiler.md) | 5:28 |
| 3 | Memory: where everything lives | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-3) | [script](scripts/c3_memory.md) | 4:47 |
| 4 | Start-up code, the stack, and printing | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-4) | [script](scripts/c4_startup_io.md) | 5:35 |
| 5 | Example: the sum of 10 numbers | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-5) | [script](scripts/c5_sum_example.md) | 4:23 |
| 6 | Bigger C programs | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-6) | [script](scripts/c6_bigger_programs.md) | 5:13 |

Total: about 30 minutes.

The C runtime, the examples and the build script are in [`../../sw/`](../../sw), and
its README explains the memory map:

```
make c                         # build every program in sw/examples, run it on both CPUs and the SoC
.test/run_c.sh sum10           # just one
```

## Reading scripts and subtitles

The reading scripts in `scripts/` have every paragraph of the narration with
the time it starts in the video, plus all the code and tables shown on screen.
The subtitles (`videos/*.srt`) hold the narration word for word.

## Rebuilding the videos

The lessons read real files (the disassembly, the hex images, the console
output), so build the programs first, then render:

```
sw/build.sh && MARCH=rv32im sw/build.sh && .test/run_c.sh   # from the repository root
cd animations
./render.sh                 # 1080p, every lesson -> videos/ and scripts/
./render.sh h m             # only course 3 (c for course 2)
./render.sh preview m4      # quick 480p preview of one lesson
```

`render.sh` adds the spoken narration with `add_audio.py` (the Kokoro
text-to-speech model, run offline) when `kokoro-onnx` is installed. The MP4
files are not kept in git; the page linked above hosts them.

| File | What it is |
|---|---|
| `m_common.py` | helpers for course 3: bit rows, tables, the course look |
| `c_common.py` | helpers for course 2: code cards, terminals, the real disassembly |
| `common.py` | shared: narration timing, subtitles, reading scripts, the datapath drawing |
| `m1_*.py` to `m8_*.py`, `c1_*.py` to `c6_*.py` | one file per lesson |
| `add_audio.py` | speaks the narration and adds it to the videos |
| `scripts/`, `videos/` | reading scripts and subtitles (the videos themselves are not in git) |
