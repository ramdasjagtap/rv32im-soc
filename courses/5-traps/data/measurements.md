# Where the numbers in course 5 come from

Measured on 2026-11-28 on this repository (tag `v6-bootloader` + the commits after it).

## Polling (lessons 1, 2)

`sw/examples/echo.c`, built with `MARCH=rv32im sw/build.sh`, run on `code/soc.v` with
`CLKS_PER_BIT = 434` (50 MHz, 115200 baud, as on the PYNQ-Z2). One byte sent on `uart_rx`:

* from the start bit to the moment the program reads RXDATA: **4132 cycles**
* the polling loop (`bc: lw`, `c0: andi`, `c4: beq`) ran **692 times**, **5.97 cycles** per pass
  (lw, one load-use bubble, andi, beq, two flushed instructions after the taken branch)

## Interrupts (lessons 2, 5, 6)

A reference copy of the pipeline with the design this course recommends (CSRs and traps in
EX, a valid bit per stage, timer at `0x1000_2000`, the UART's `rx_valid` as the external
interrupt). It is not in the repository: the RTL is yours to write.

* `data/irq_echo.c` (the same echo, interrupt driven), same UART speed, one byte:
  the trap is taken in the cycle `rx_valid` rises, the handler's first instruction is in EX
  **3 cycles** later, `mret` leaves EX **25 cycles** after the trap. Meanwhile `main`'s
  `work++` loop ran **702 times** in a 4940-cycle window.
* timer interrupt arriving while a `div` is in EX: taken **15 cycles** later, when the divide
  had finished (the design does not take interrupts while EX holds a divide; worst case
  about 34 cycles).
* `data/trap_test.S` (illegal word, ecall, ebreak, CSR read-modify-write, write to a
  read-only CSR, forwarding into and out of CSR instructions, a timer interrupt):
  all results as expected, see `data/trap_trace.txt`.
* the whole existing test suite (`.test/ci.sh`) still passes on the reference copy, except
  one line of `make test-decoder`: `0x1000_2000` is now the timer, not plain I/O.

## Compiler output (lessons 3, 5)

`riscv64-unknown-elf-gcc 13.2.0`, `-O2`:

* `data/csr_demo.c` with `-march=rv32im` fails: see `data/rv32im_error.txt`.
  With `-march=rv32im_zicsr`: `data/csr_demo.dis`.
* a handler that calls a function (`data/uart_handler_call.c`): gcc saves all 16
  caller-saved registers, **43 instructions** in all (`data/uart_handler_call.dis`).
