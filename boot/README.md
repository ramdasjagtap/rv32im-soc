# The bootloader

`boot/boot.c` is a bootloader: it sits in imem at 0x000..0x1FF (put there by the bitstream),
receives a program over `uart_rx`, stores its code at 0x200 (imem's write port) and its
data at 0x0001_0000, answers `K` and jumps to it (`E` if the checksum is wrong).

![What happens after reset](../docs/img/ds_boot.svg)

```
make boot-sim PROG=fib         simulation: the bootloader in fpga_top, fib sent at 115200 baud
make fpga-boot                 the bitstream with the bootloader (once, about 2 minutes)
make fpga-program PROG=boot    flash it
make load PROG=fib             build fib for 0x200 (BOOT=1, sw/link_boot.ld) and send it with
                               sw/load.py; then the terminal stays open (Ctrl-] to quit)
```
To load the next program, press BTN0 (back to the bootloader), then `make load PROG=...`.
Loadable programs have 16,256 words of imem (0x200..0xFFFF, 63.5 KB). The packet format is in
`boot/packet.py`; `make test-boot` checks the bootloader on its own.

Files: `boot.c` (the bootloader, written by hand in C), `boot_start.S` (sets the stack, jumps to `main`), `boot.ld` (puts it at address 0), `packet.py` (the packet format, also used by `sw/load.py` and the tests), `test_prog.S` (the program `make test-boot` sends).
