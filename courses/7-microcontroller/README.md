# Course 7: Finish your microcontroller

Eight narrated lessons on the last blocks of the microcontroller. They go with the written course
at **https://claude.ai/artifact/JfZkK7GQTKM5Y2ePeQQYR3**, which has the full skeletons, the answers
to the blanks, the questions and the reading list.

| # | Lesson | Script | What it covers |
|---|---|---|---|
| 0 | Where you are now | [script](scripts/u0_where_you_are.md) | what is proven, comparison with two chips, the device pattern, the order of the work |
| 1 | Let SPI and I2C say "I am done" | [script](scripts/u1_done_interrupts.md) | event and pending bit, set wins over clear, a state machine in C |
| 2 | One register that says who called | [script](scripts/u2_interrupt_controller.md) | PENDING, ENABLE, CLAIM, the priority encoder, PLIC and NVIC |
| 3 | PWM: a counter and a compare | [script](scripts/u3_pwm.md) | period and duty, the shadow register, sharing a pin |
| 4 | Block RAM: 64 KB, and no extra stall | [script](scripts/u4_block_ram.md) | moving a pipeline register into the memory, bubbles, two ports |
| 5 | ADC: read a voltage | [script](scripts/u5_adc.md) | successive approximation, aliasing, the XADC |
| 6 | DMA: copying without the CPU | [script](scripts/u6_dma.md) | measured cost, two masters, the state machine, who owns the buffer |
| 7 | Put it together, and say it with proof | [script](scripts/u7_finish.md) | the final program, the definition of done, what is still missing |

## Where the numbers come from

| Number | Source |
|---|---|
| 5,037 LUTs, 2,444 as memory, 0 block RAMs, +2.695 ns | `build/fpga/boot` reports of 23 Dec 2026 |
| 4,500 clocks per I2C byte | `code/i2c_master.v`: 9 bits x 4 quarters x 125 clocks |
| 92 clocks per interrupt; the polling / interrupt / DMA table | simulation of a private reference design with all blocks, 23 Dec 2026 |
| 32 block RAMs | Yosys, the same reference design. Not built in Vivado |
| imu.c 1,236 of 1,536 bytes | the bootloader build |

The timeline in lesson 7 is a sketch, not a measurement, and says so on screen.

## Rebuilding the videos

```
cd courses/7-microcontroller
./render.sh              # 1080p, all lessons -> videos/ and scripts/
./render.sh preview u3   # quick 480p preview of lesson 3
```

The voice needs `kokoro-onnx` (see `add_audio.py`); set `TTS_PYTHON` and `KOKORO_DIR` if it is
installed in its own environment. The MP4 files are not kept in git. `skel.py` holds the listings
with their blanks; `u_common.py` the helpers of this course; the other `*_common.py` files are
shared with course 6.
