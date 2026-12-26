# Running on the PYNQ-Z2 board

`fpga/fpga_top.v` puts the SoC on a PYNQ-Z2: an MMCM turns the board's 125 MHz into
50 MHz, BTN0 is the reset (held while the MMCM is not locked, released on a clock edge),
the UART runs at 115200 baud on Pmod JA, and the LEDs show what is going on:
LD0 heartbeat, LD1 running, LD2 the program stored to EXIT, LD3 bit 0 of its exit code.
The C program is part of the bitstream: Vivado reads `text.hex` and `data_words.hex`
(`imem.v`/`dmem.v` `INIT_FILE`, set through `fpga_top`'s `TEXT_HEX`/`DATA_HEX`).

```
make test-fpga-top             fpga_top in simulation: clock, reset, LEDs, 115200 baud
make fpga-sim PROG=fib         the board build of fib.c in simulation, exactly as Vivado gets it
make fpga PROG=fib             the same, then Vivado: build/fpga/fib/fpga_top.bit (about 2 minutes)
make fpga-program PROG=fib     load it over the board's USB cable (boot jumper JP1 on JTAG)
python3 -m serial.tools.miniterm /dev/serial/by-id/<adapter> 115200    the console
```

Wiring (`fpga/pynq_z2.xdc`): Pmod JA pin 1 (`uart_tx`) to the adapter's RXD, JA pin 2
(`uart_rx`) to its TXD, JA pin 5 (GND) to its GND. Do not connect the adapter's power pin.
Press BTN0 to run the program again. Global variables are not reset by BTN0: `.data` is
loaded only when the FPGA is configured.

The other pins (SPI, I2C and PWM on Pmod JB, analog inputs A0 to A5, buttons, switches and LEDs) are in
[chapter 3 of the datasheet](../docs/DATASHEET.md#3-pins-and-wiring):

![What to connect where](../docs/img/ds_pins.svg)

Any USB-serial adapter works: a 3.3 V CP2102, or an Arduino Nano with its RST pin tied to
GND (then the FPGA's `uart_tx` goes to the Nano's pin labelled TX1, which feeds its USB chip).
A 5 V adapter such as the Nano must NOT drive `uart_rx` directly: use a resistor divider
(e.g. 1 kOhm in series, 2 kOhm to GND) or a level shifter on that line.

First run on the board (2026-11-06): fib printed `0 1 1 2 ... 377` through an Arduino Nano.
Pressing BTN0 restarts it; the button bounces, so a run can be cut off mid-character.

## Size and timing

The build of 26 December 2026 (bootloader and every block, with the DMA) meets timing at 50 MHz with 1.443 ns to
spare. The longest path goes from the data memory through forwarding and the ALU's comparison to the branch
decision, which flushes the instruction in ID. It uses 2,880 LUTs, 2,197 flip-flops, 32 block RAMs, 4 DSP blocks and the XADC. The reports are in `build/fpga/boot/`.

The first build, for comparison (November 2026, fib baked in): the simulation of the board build finishes after 3.76 ms (42 characters at
115200 baud); Vivado met timing at 50 MHz with 1.7 ns slack; the design used 3,906 LUTs (2,092 of them as memory)
and 1,005 flip-flops of the Zynq-7020.

With the bootloader instead of a baked-in program: see [`../boot/README.md`](../boot/README.md).
