# Course 6: The journey so far, and the road ahead

Two narrated parts, made like course 5 (Manim and the Kokoro voice). Part 1 walks the whole
project once more: what was built, why, one measured number per step, and how a C program got
into the machine and its output got out. Part 2 looks forward: your own microcontroller, a
processor with two cores, firmware, bootloaders and operating systems, research directions
and applications.

| # | Part | Script | What it covers |
|---|---|---|---|
| 1 | The journey so far | [script](scripts/r1_the_journey.md) | single-cycle, pipeline, C, SoC and the address decoder, M extension, UART, the PYNQ-Z2, the bootloader, traps and interrupts, how C ran at each step, the test suite |
| 2 | The road ahead | [script](scripts/r2_the_road_ahead.md) | a microcontroller (GPIO, PWM, SPI, I2C, interrupt controller, block RAM, flash boot, JTAG, AXI), two cores (mhartid, two fetch ports, arbiter, the A extension, CLINT, booting both cores), the boot chain and the OS ladder (scheduler, FreeRTOS, Zephyr, Linux), research, applications, a suggested order |

`./render.sh` also joins the two parts into one video, `videos/r_full.mp4`.

## Where the numbers come from

Every number shown was measured on this repository:

| Number | Source |
|---|---|
| 26.4 ns, 37.9 MHz (single-cycle) | course 1: Quartus, Cyclone IV |
| CPI 1.536, 25,999 instructions | `logs/benchmark_report.txt` (5 programs, compared with the single-cycle reference) |
| 81.9 MHz, 10.5 MHz with a one-cycle divide | course 3: Vivado, Artix-7 |
| 434 clock cycles per bit | 50 MHz / 115200 baud (`fpga/fpga_top.v`) |
| +1.41 ns slack, 4,294 LUTs, 4 DSPs, 2,444 LUTs as memory | `build/fpga/boot/timing.rpt`, `utilization.rpt` (the bootloader build) |
| fib: 112 words, 460 bytes, 40 ms | `build/sw-rv32im-boot/fib/packet.hex` |
| 4132 cycles, 692 passes (polling) | course 5, `courses/5-traps/data/measurements.md` |
| about 25 cycles per key in the handler | course 5, the same file |
| 20,961 passes of main's loop, 5 keys | `make fpga-sim PROG=echo_irq ARGS="+keys=hello +ms=10"` |
| 131 commits, about 1,950 lines | `git rev-list --count HEAD`, `wc -l code/*.v fpga/fpga_top.v boot/boot.c` (13 Dec 2026) |

Part 2 is a plan, not a measurement: the register layouts (GPIO at 0x1000_3000) and the step
numbers (10a to 10f) are proposals.

## Rebuilding the videos

```
cd courses/6-roadmap
./render.sh              # 1080p, both parts -> videos/ and scripts/
./render.sh preview r2   # quick 480p preview of part 2
```

The voice needs `kokoro-onnx` (see `add_audio.py`); set `TTS_PYTHON` and `KOKORO_DIR` if it is
installed in its own environment. The MP4 files are not kept in git.

| File | What it is |
|---|---|
| `r_common.py` | helpers for this course: big numbers, the road of milestones, checklists |
| `t_common.py`, `m_common.py`, `c_common.py`, `common.py` | shared with course 5 (the SoC drawing, tables, code cards, narration timing) |
| `r1_the_journey.py`, `r2_the_road_ahead.py` | one file per part |
| `add_audio.py` | speaks the narration (course 5's, with the words of this course added) |
