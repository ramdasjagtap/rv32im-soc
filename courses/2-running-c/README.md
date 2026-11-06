# Course 2: Running C on your RISC-V CPU

Six narrated lessons about getting C programs to run on the 5-stage pipelined
RV32I CPU from course 1. They start with a recap, follow a C file through the
compiler, the assembler and the linker into the CPU's memories, run a sum of ten
numbers, and end with sorting, recursion, strings and prime numbers. Every
listing, every output and every cycle count in the videos comes from a real run
on the CPU in this repository.

**Watch online:** <https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-1>
(the page also has course 1). It plays each lesson with its narration, and the
reading script runs alongside the video, highlighting the paragraph being spoken.

| # | Lesson | Watch | Script | Length |
|---|---|---|---|---|
| 1 | Where we are, and the road to C | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-1) | [script](scripts/c1_big_picture.md) | 4:26 |
| 2 | From C to instructions: the compiler | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-2) | [script](scripts/c2_compiler.md) | 5:28 |
| 3 | Memory: where everything lives | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-3) | [script](scripts/c3_memory.md) | 4:47 |
| 4 | Start-up code, the stack, and printing | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-4) | [script](scripts/c4_startup_io.md) | 5:35 |
| 5 | Example: the sum of 10 numbers | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-5) | [script](scripts/c5_sum_example.md) | 4:23 |
| 6 | Bigger C programs | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#c-lesson-6) | [script](scripts/c6_bigger_programs.md) | 5:13 |

Total: about 30 minutes.

The reading scripts in `scripts/` have every paragraph of the narration with the
time it starts in the video, plus all the code shown on screen. The subtitles
(`videos/*.srt`) hold the narration word for word.

## Doing it yourself

The C runtime, the examples and the build script are in [`../../sw/`](../../sw), and
its README explains the memory map. The short version:

```
make c                         # build every program in sw/examples, run it on both CPUs
.test/run_c.sh sum10           # just one
```

## Rebuilding the videos

The lessons read real files (the disassembly, the hex images, the console
output), so build and run the programs first, then render:

```
sw/build.sh && .test/run_c.sh        # from the repository root
cd courses/2-running-c && ./render.sh   # 1080p, all lessons -> videos/ and scripts/
./render.sh preview 5                # quick 480p preview of lesson 5
```

The lessons show the console of the CPU as it was then (`put_char` wrote a testbench
console; now it goes through the UART), so to get the published videos exactly, render
from the tag `archive/c-on-cpu-course`, where this folder is `animations/`
(see [`../README.md`](../README.md)).

`render.sh` adds the spoken narration with `add_audio.py` (the Kokoro
text-to-speech model, run offline) when `kokoro-onnx` is installed. The MP4
files are not kept in git; the page linked above hosts them.

| File | What it is |
|---|---|
| `c_common.py` | helpers for this course: code cards, terminals, the real disassembly |
| `common.py` | shared with course 1: narration timing, subtitles, reading scripts, the datapath drawing |
| `c1_*.py` to `c6_*.py` | one file per lesson |
| `add_audio.py` | speaks the narration and adds it to the videos |
| `scripts/`, `videos/` | reading scripts and subtitles (the videos themselves are not in git) |
