# Course 5: Traps and interrupts on your RISC-V CPU

Eight narrated lessons about the next step of the CPU: the Zicsr instructions, machine mode,
exceptions and interrupts, and how to make traps precise in the 5-stage pipeline.

**Watch online:** <https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-1> (the page has all the courses; see
[`../README.md`](../README.md)). It plays each lesson with its narration, and the reading
script runs alongside the video, highlighting the paragraph being spoken.

## The lessons

The first half is the *why* and the architecture: what the SoC cannot do today, polling
against interrupts, the CSR instructions, the machine-mode trap registers and what C
handlers look like. The second half is your design: where traps are taken in the pipeline,
valid bits, priorities, the divider, the modules and signals to add, and how it will be
tested. The videos give decisions, their reasons, port lists and equations, not finished
modules. The RTL is still yours to write.

| # | Lesson | Watch | Script | Length |
|---|---|---|---|---|
| 1 | Where we are, and what is missing | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-1) | [script](scripts/t1_where_we_are.md) | 7:18 |
| 2 | Polling versus interrupts | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-2) | [script](scripts/t2_polling_vs_interrupts.md) | 7:00 |
| 3 | Zicsr: six instructions for a second register file | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-3) | [script](scripts/t3_zicsr.md) | 9:55 |
| 4 | Machine mode and the trap CSRs | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-4) | [script](scripts/t4_machine_mode.md) | 9:02 |
| 5 | The software side: handlers in C | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-5) | [script](scripts/t5_handlers_in_c.md) | 9:08 |
| 6 | Precise traps in a pipeline | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-6) | [script](scripts/t6_precise_traps.md) | 7:30 |
| 7 | The hardware plan: modules and signals | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-7) | [script](scripts/t7_hardware_plan.md) | 11:09 |
| 8 | Testing, the board demo, and your steps | [watch](https://claude.ai/artifact/PW7yCG2yHg3Wqupkjkna99#t-lesson-8) | [script](scripts/t8_testing_steps.md) | 9:00 |

Total: about 70 minutes. The plan behind the lessons is in [`storyboard.md`](storyboard.md).

### Where the numbers come from

Every number in the videos was measured on this repository; [`data/measurements.md`](data/measurements.md)
says how. In short:

* **Polling:** `sw/examples/echo.c` on `code/soc.v` at 50 MHz and 115200 baud. One byte
  costs 4132 cycles; the polling loop runs 692 times.
* **Interrupts:** a reference copy of the pipeline built the way the course recommends (it is
  not in the repository). The interrupt-driven echo (`data/irq_echo.c`) spends 25 cycles per
  byte in its handler; the handler's first instruction is in EX 3 cycles after the interrupt.
* **Compiler output:** gcc 13.2, `-O2`, kept in `data/*.dis`.

### Your steps

| Step | You write | Done when |
|---|---|---|
| 9a | `csr.v`: Zicsr, `mcycle`, `minstret` | the CSR test passes, C can read the cycle count |
| 9b | trap CSRs, `ecall`, `ebreak`, `mret`, illegal instruction | a trap runs the handler and `mret` returns to the right place |
| 9c | precise traps in the pipeline: valid bits, flushes, priorities | `mepc` is right after a load, a branch and a divide |
| 9d | `timer.v` and the timer interrupt | LED 0 blinks from an interrupt, in simulation and on the board |
| 9e | the UART receive interrupt | the echo program no longer polls |

## Rebuilding the videos

The lessons read only files in this folder (`data/`) and in `code/`, so nothing has to be
built first:

```
cd courses/5-traps
./render.sh              # 1080p, all lessons -> videos/ and scripts/
./render.sh preview t6   # quick 480p preview of one lesson
```

`render.sh` adds the spoken narration with `add_audio.py` (the Kokoro text-to-speech
model, run offline) when `kokoro-onnx` is installed. The MP4 files are not kept in git;
the page linked above hosts them.

| File | What it is |
|---|---|
| `t_common.py` | helpers for course 5: the SoC drawing with the timer, register fields, the course look |
| `m_common.py`, `c_common.py`, `common.py` | shared with courses 2 and 3: tables, code cards, narration timing, subtitles, reading scripts |
| `t1_*.py` to `t8_*.py` | one file per lesson |
| `add_audio.py` | speaks the narration and adds it to the videos |
| `data/` | the real compiler output and measured runs the lessons show |
| `scripts/`, `videos/` | reading scripts and subtitles (the videos themselves are not in git) |
