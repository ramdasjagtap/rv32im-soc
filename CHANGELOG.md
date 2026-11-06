# Changelog

Milestones of the CPU. Each one is a git tag: `git checkout <tag>` shows the project as it
was then.

## v6-bootloader (2026-11-06)
- imem gets a write port; `is_imem` (0x0000_0000 .. 0x0000_07FF) in the address decoder
- `boot/boot.c`: a bootloader in C (0x000 .. 0x1FF) that receives a program over the UART
  (sync byte, lengths, code, data, checksum), stores it at 0x200 and jumps to it
- `sw/load.py`, `make fpga-boot`, `make load PROG=...`: one bitstream, programs in seconds
- tests: `make test-imem-write`, `make test-boot`, `make boot-sim`

## v5-fpga (2026-11-06)
- `fpga/fpga_top.v` for the PYNQ-Z2: MMCM 125 -> 50 MHz, synchronised reset held until
  LOCKED, LEDs (heartbeat, running, done, exit code bit 0)
- `fpga/pynq_z2.xdc`, `make fpga PROG=...`: the C program is baked into the bitstream
  (`imem`/`dmem` `INIT_FILE`); timing met at 50 MHz
- first run on the board: fib through a USB-serial adapter
- tests: `make test-fpga-top`, `make fpga-sim`

## v4-uart (2026-11-05)
- `uart_tx.v`, `uart_rx.v` (8N1, 2-FF synchroniser, mid-bit sampling), `uart.v` registers
  at 0x1000_1000 (TXDATA, STATUS, RXDATA), `is_uart` in the decoder
- the C runtime's `put_char`/`get_char` use the UART
- tests: `make test-uart-tx`, `test-uart-rx`, `test-uart`, `test-soc-uart`

## v3-rv32im (2026-11-04)
- M extension: `muldiv.v` (one 33x33 signed multiply), `divider.v` (restoring, one bit per
  cycle, 33 cycles) with a pipeline stall; benchmarked
- tests: `make test-muldiv`, `test-divider`, `test-m`; C programs built for rv32i and rv32im

## v2-soc (2026-11-02)
- `soc.v`: 16 KB `dmem` with byte/halfword access, `addr_decoder.v`, I/O port; C programs
  run on it (`make c`)

## v1-pipeline (2026-11-01)
- five-stage pipeline from the single-cycle CPU: forwarding, load-use stall, branch flush;
  compared bit for bit against `ref/single_cycle`; benchmark on Artix-7, Cyclone IV, sky130
