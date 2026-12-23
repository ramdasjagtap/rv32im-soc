# Video courses

Narrated lessons about this CPU, made with [Manim Community](https://www.manim.community/)
and a text-to-speech voice. Watch them on the course page:
**https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99**

| Folder | Course | Lessons | Made from |
|---|---|---|---|
| [`1-pipelining/`](1-pipelining) | Pipelining your RV32I CPU | 7 | tag `archive/pipelined-cpu-animations` |
| [`2-running-c/`](2-running-c) | Running C on your RISC-V CPU | 6 | tag `archive/c-on-cpu-course` |
| [`3-m-extension/`](3-m-extension) | The M extension on your pipelined CPU | 8 | tag `archive/m-extension-course` |
| [`5-traps/`](5-traps) | Traps and interrupts on your RISC-V CPU | 8 | this folder (`data/` holds the measured runs) |
| [`6-roadmap/`](6-roadmap) | The journey so far, and the road ahead | 2 | this folder |
| [`7-microcontroller/`](7-microcontroller) | Finish your microcontroller ([own page](https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3)) | 8 | this folder |

Each folder holds the lesson sources (`*.py`), the reading scripts (`scripts/*.md`), the
subtitles (`videos/*.srt`) and its own `render.sh`. The rendered videos (`videos/*.mp4`)
are not in git.

**Re-rendering.** Several lessons show real compiler output and real simulation results
of the code *as it was when the course was made*. Since then the code has moved on (for
example, `put_char` now goes through the UART), so to reproduce a course exactly, render
it from the tag in the last column (the course folders were introduced later, so the
lessons sit in `animations/` there):

```
git worktree add ../course3 archive/m-extension-course     # course 3 as it was
cd ../course3 && sw/build.sh && MARCH=rv32im sw/build.sh && animations/render.sh h m
```
