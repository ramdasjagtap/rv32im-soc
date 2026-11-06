# From single-cycle to pipelined: an animated course

Seven short animated lessons explain why your single-cycle RV32I CPU (now frozen in `../../ref/single_cycle`)
should become a 5-stage pipelined CPU, what pipelining is, and how to convert it,
down to the Verilog. They are written for a first-year engineering student: no
step is skipped, and every new word is explained before it is used.

The animations are made with [Manim](https://www.manim.community/). They use your
own datapath, your own module and signal names, and the numbers from your own
benchmark (`../../logs/benchmark_report.txt`).

## The lessons

| # | Video | Reading script | Length | What you learn |
|---|---|---|---|---|
| 1 | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-1) | [script](scripts/01_why_pipeline.md) | 6:20 | Why the single-cycle CPU is slow: the clock must fit the slowest instruction (`lw`), and most of the hardware sits idle. Uses your Quartus numbers: 26.4 ns, 37.9 MHz. |
| 2 | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-2) | [script](scripts/02_what_is_pipelining.md) | 6:25 | Pipelining explained with laundry. Latency vs throughput. The five stages IF, ID, EX, MEM, WB. Reading a pipeline diagram. Why the clock is set by the slowest *stage*. |
| 3 | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-3) | [script](scripts/03_cut_into_stages.md) | 6:53 | Cutting your datapath into stages. Why plain wires break. Inserting the four pipeline registers, what each one stores, and watching instructions flow. |
| 4 | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-4) | [script](scripts/04_travelling_signals.md) | 5:45 | Control signals, `rd` and the PC must travel with their instruction. The classic "wrong destination register" bug. Naming signals F/D/E/M/W. |
| 5 | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-5) | [script](scripts/05_data_hazards.md) | 7:55 | Data hazards. Register file write on `negedge`, stalling, forwarding (with the hardware and the exact rule), and the load-use stall. |
| 6 | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-6) | [script](scripts/06_control_hazards.md) | 5:14 | Branches and jumps: predict not taken, flush on a taken branch, and the 2-cycle penalty. CPI estimate from your benchmark's instruction mix. |
| 7 | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#lesson-7) | [script](scripts/07_verilog_recipe.md) | 9:48 | The conversion in Verilog, file by file: new modules, each stage, the hazard unit, controller and top level, and how to test. |

Total: about 48 minutes.

## How to watch

**Online:** [https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99)

The course page plays every lesson with its spoken narration in any browser,
phone included. The reading script runs beside the video: the paragraph being
spoken is highlighted, and tapping a timestamp jumps the video there. The page
is private: you need to be signed in to claude.ai with the account that owns it,
and you can share it with others from the page's Share menu.

The videos are not stored in git (they are about 50 MB). To get local copies,
run `./render.sh` (and `add_audio.py` for the voice); they appear in `videos/`,
which git ignores.

Tips:

1. The subtitles (`videos/NN_name.srt`) contain the narration word for word. On
   the page, the *Subtitles* button turns them on; VLC and mpv load them
   automatically next to a local video.
2. The **reading script** (`scripts/`) has every paragraph with a timestamp like
   **[02:15]**, the moment in the video it belongs to, plus all the Verilog code
   shown in the videos, ready to copy.
3. Pause a lot. Each video waits for the narration, but pausing on a diagram and
   tracing it with your finger is the fastest way to learn it.

Watch in order. Each lesson ends with a recap and uses the words from the
previous one.

## The big picture in one page

* **Single-cycle**: one instruction per clock, CPI = 1, but the clock period must
  fit the longest path (load: instruction memory → register file → ALU → data
  memory → register file). Your Cyclone IV result: 26.4 ns, so 37.9 MHz.
* **Pipelining**: split the work into 5 stages (IF, ID, EX, MEM, WB) with a
  register between each pair. Up to 5 instructions are in the CPU at once. The
  clock period only has to fit the slowest stage.
* **Latency vs throughput**: one instruction is not faster (it is a little slower),
  but many more instructions finish per second.
* **Travel with the instruction**: control signals (E, M and W bundles), `rd`,
  the PC and PC+4 go through the pipeline registers. Name signals by stage:
  `InstrD`, `RdE`, `ALUResultM`, `RegWriteW` ...
* **Data hazards**: write the register file on `negedge`; forward `ALUResultM`
  (from MEM) and `ResultW` (from WB) to the ALU inputs; stall 1 cycle for a
  load followed by a use.
* **Control hazards**: predict not taken; on a taken branch or a jump, flush IF/ID
  and ID/EX (2-cycle penalty).
* **Hazard unit**: `ForwardAE/BE`, `StallF = StallD = lwStall`, `FlushD = PCSrcE`,
  `FlushE = lwStall | PCSrcE`.
* **Two things specific to your design** (lesson 7):
  `lui`/`auipc`/`jal` results do not come out of the ALU, so the MEM stage must
  forward `FwdM` (the value the instruction will really write), not `ALUResultM`.
  And `maindec.v` must not output `x`, or the hazard unit's outputs become `x` in
  simulation.

## The solution folder (try it yourself first!)

`solution/` holds a complete pipelined core assembled from exactly the code
shown in lesson 7, plus a script that runs it next to your single-cycle CPU and
compares every register and memory word:

```
cd courses/1-pipelining/solution && ./check.sh
program                single-cycle    pipelined   ratio  result
sum.hex                         304          504    1.66  PASS
fib.hex                       20712        31566    1.52  PASS
fact.hex                        319          471    1.48  PASS
sort.hex                       3625         5750    1.59  PASS
bytes.hex                      1034         1636    1.58  PASS
hazard_test.hex                  27           37    1.37  PASS
```

All results are identical, and the pipelined CPI over the five benchmark
programs is about 1.54. `hazard_test.S` is a small program with one case for
each hazard (including `lui`/`auipc`/`jal` followed by a use), so you can use it
on your own pipeline too: `./check.sh your_program.hex`.

The solution was checked in simulation (Icarus Verilog) only. It has not been
synthesised, so its Fmax is still for you to measure. Try writing your own
version before you look at it.

## Learning resources

Every link below was checked when this course was written.

**Recommended order:**
[Wikipedia: Classic RISC pipeline](https://en.wikipedia.org/wiki/Classic_RISC_pipeline) →
[Harris & Harris Chapter 7 videos, parts 13-15](https://pages.hmc.edu/harris/ddca/ddcarv/ddcarv_videos.html) →
watch it happen in [Ripes](https://github.com/mortbopet/Ripes) or [SonicRV](https://sonic-rv.ics.jku.at) →
practise with the [CS61C hazards worksheet](https://inst.eecs.berkeley.edu/~cs61c/fa23/pdfs/discussions/disc08.pdf) →
read [a reference implementation](https://github.com/BoChen-Ye/RISC-V-five-stage-CPU).

### Books

| Resource | Why | Level | Cost |
|---|---|---|---|
| [Harris & Harris, *Digital Design and Computer Architecture, RISC-V Edition*: companion site](https://pages.hmc.edu/harris/ddca/ddcarv.html) | The book your CPU is based on. Chapter 7 builds exactly this pipeline with the same signal names. The companion site has free slides, figures, HDL and labs. | Beginner | Book paid, extras free |
| [H&H Appendix B: RISC-V ISA summary (PDF)](https://pages.hmc.edu/harris/ddca/ddcarv/DDCArv_AppB_Harris.pdf) | One-page instruction encodings to keep open while coding. | Beginner | Free |
| [Patterson & Hennessy, *Computer Organization and Design, RISC-V Edition*](https://shop.elsevier.com/books/computer-organization-and-design-risc-v-edition/patterson/978-0-12-820331-6) | Chapter 4 explains the same pipeline a second way. The 200/100/200/200/100 ps stage times in lessons 1-2 come from here. | Intermediate | Paid |

### Videos

| Resource | Why | Level |
|---|---|---|
| [H&H book videos (index)](https://pages.hmc.edu/harris/ddca/ddcarv/ddcarv_videos.html) | Chapter 7 parts 1-6 cover the single-cycle CPU you have, parts 13-16 pipelining. | Beginner |
| [DDCA Ch7 Part 13: Pipelined Processor](https://www.youtube.com/watch?v=UZdURUwQMmk) | Pipeline registers and the five stages. | Beginner |
| [DDCA Ch7 Part 14: Data Hazards](https://www.youtube.com/watch?v=zuegcg6ZSFQ) | Forwarding and load-use stalls. | Beginner |
| [DDCA Ch7 Part 15: Control Hazards](https://www.youtube.com/watch?v=VcnwVxD4LAc) | Flushing on taken branches. | Beginner |
| [Onur Mutlu (ETH Zürich), Lecture 13: Pipelining](https://www.youtube.com/watch?v=9Hj48Q_HCQY) | A full university lecture: why pipelining works and where it breaks. | Intermediate |
| [Onur Mutlu, DDCA Spring 2023 playlist](https://www.youtube.com/playlist?list=PL5Q2soXY2Zi-EImKxYYY1SZuGiOAOBKaf) | The whole first-year course. | Intermediate |
| [Berkeley CS61C](https://cs61c.org/) | Lectures "RISC-V 5-Stage Pipeline I-III" (slides are public). | Intermediate |

### Simulators: see a pipeline run

| Resource | Why | Level |
|---|---|---|
| [Ripes](https://github.com/mortbopet/Ripes) ([in the browser](https://ripes.dk/)) | Visual RISC-V simulator. Pick the 5-stage processor and step cycle by cycle: you can watch forwarding, stalls and flushes happen. | Beginner |
| [SonicRV](https://sonic-rv.ics.jku.at) | Draws the Harris & Harris single-cycle, multicycle and pipelined processors, the closest match to this course. | Beginner |
| [WebRISC-V](https://webriscv.altervista.org) | Browser pipeline simulator. Turn forwarding on and off to see what it saves. | Beginner |
| [Venus](https://venus.cs61c.org) | Not pipelined, but handy for writing and stepping small RV32I test programs. | Beginner |

### Practice and reference

| Resource | Why | Level |
|---|---|---|
| [CS61C worksheet: Pipelining & Hazards](https://inst.eecs.berkeley.edu/~cs61c/fa23/pdfs/discussions/disc08.pdf) ([solutions](https://inst.eecs.berkeley.edu/~cs61c/fa23/pdfs/discussions/disc08-sols.pdf)) | Find hazards and count stalls with pen and paper. | Beginner |
| [Wikipedia: Classic RISC pipeline](https://en.wikipedia.org/wiki/Classic_RISC_pipeline) | Short overview of the stages, bypassing and interlocks. | Beginner |
| [Wikipedia: Instruction pipelining](https://en.wikipedia.org/wiki/Instruction_pipelining) | Throughput, bubbles, illustrated. | Beginner |
| [Wikipedia: Hazard (computer architecture)](https://en.wikipedia.org/wiki/Hazard_(computer_architecture)) | Data, structural and control hazards. | Beginner |
| [riscv/learn](https://github.com/riscv/learn) | RISC-V International's curated list of learning material. | Beginner |
| [RISC-V ratified specifications](https://riscv.org/technical/specifications/) | The official ISA manual (Volume I defines RV32I). | Intermediate |

### Other pipelined RISC-V cores to read

These are small student projects, good for comparing ideas. They have not been checked like the solution above.

| Repository | Notes |
|---|---|
| [BoChen-Ye/RISC-V-five-stage-CPU](https://github.com/BoChen-Ye/RISC-V-five-stage-CPU) | Verilog, Harris & Harris style, single-cycle and pipelined versions side by side (small instruction subset). |
| [MarcEftimie/Pipelined_RISC-V_CPU](https://github.com/MarcEftimie/Pipelined_RISC-V_CPU) | SystemVerilog, pipelined from a single-cycle design, uses the same hazard signal names. |
| [DailingW/ddca_processors](https://github.com/DailingW/ddca_processors) | SystemVerilog, follows the DDCA book, single-cycle and pipelined folders. |
| [YousefElmenshawy/Pipelined-RISC-V-Processor](https://github.com/YousefElmenshawy/Pipelined-RISC-V-Processor) | Verilog, full RV32I, separate forwarding and hazard units (different naming). |

## A note on the numbers

* Stage delays of 200/100/200/200/100 ps (lessons 1-2) are the classic
  textbook example from Patterson & Hennessy. They are round numbers for learning.
* 26.4 ns, 37.9 MHz, the critical path and the instruction mix (lessons 1, 3, 6)
  come from your `make bench` run on 2026-10-28 (`../../logs/benchmark_report.txt`).
* The CPI of about 1.5 in lesson 6 is an estimate from the instruction mix.
  Simulating the solution gives 1.54. The pipelined Fmax and the overall speed-up
  (lesson 6 guesses "about 2x") are estimates until you run `make bench` on your
  own pipeline.

## Rebuilding the videos

You only need this if you change a lesson. Requirements: Python 3, Manim
Community 0.22, ffmpeg, a LaTeX install (Manim's dependency), and the *Inter*
and *DejaVu Sans Mono* fonts.

```
./render.sh            # all lessons, 1080p 30 fps -> videos/ and scripts/
./render.sh preview    # fast 480p preview
./render.sh h 5        # only lesson 5
```

### The voice

The narration is generated, not recorded. `add_audio.py` reads each subtitle line
with [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), an open-source
text-to-speech model (Apache-2.0) that runs offline on the CPU, using the
`af_heart` voice. Each line starts when its subtitle appears. A line that would
run into the next one is spoken slightly faster (at most 1.3x). The voice is
usually within a second of the pictures; in a few dense passages full of signal
names it falls up to 3 seconds behind and catches up at the next pause. CPU words are spelled out
for the voice (`PCSrcE` → "P C source E", `x5` → "x 5", `IF/ID` → "I F slash I D").
`python add_audio.py --show-text videos/*.mp4` prints exactly what is spoken.

To regenerate the voice (for example after re-rendering a lesson):

```
pip install kokoro-onnx soundfile
# model files, ~330 MB, put both in animations/.kokoro/ (git-ignored):
#   https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
#   https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin
python add_audio.py videos/*.mp4                # or --voice am_michael for a male voice
```

`render.sh` calls `add_audio.py` on its own when `kokoro-onnx` is installed.

### Files

| File | What it is |
|---|---|
| `common.py` | Shared look, the datapath drawing, the pipeline chart, and the `Lesson` base class. `say()` plays animations and waits for the narration; the same text becomes the subtitles and the reading script, so they always match the video. |
| `l1_...py` to `l7_...py` | One file per lesson. |
| `add_audio.py` | Speaks the narration (from the `.srt` files) with a text-to-speech voice and puts it into the videos. |
| `videos/` | SRT subtitles (in git) and rendered MP4s (local only, git-ignored). |
| `scripts/` | Reading scripts, generated during rendering. |
| `solution/` | Checked pipelined core and `check.sh`. |
| `media/`, `logs/` | Manim's cache and render logs (git-ignored). |
