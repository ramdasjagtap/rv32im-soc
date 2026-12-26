# RV32IM microcontroller: datasheet and user manual

A 32-bit RISC-V microcontroller in Verilog, running at 50 MHz on a PYNQ-Z2 board
(Zynq-7020 FPGA). Describes the design at tag `v15-dma`.

**Contents**

1. [Overview](#1-overview)
2. [First steps](#2-first-steps)
3. [Pins and wiring](#3-pins-and-wiring)
4. [Memory map](#4-memory-map)
5. [The CPU](#5-the-cpu)
6. [Interrupts](#6-interrupts)
7. [Peripherals](#7-peripherals): [UART](#71-uart), [timer](#72-timer), [GPIO](#73-gpio),
   [SPI](#74-spi), [I2C](#75-i2c), [interrupt controller](#76-interrupt-controller),
   [PWM](#77-pwm), [ADC](#78-adc), [DMA](#79-dma), [board registers](#710-board-registers)
8. [Bootloader](#8-bootloader)
9. [Writing programs in C](#9-writing-programs-in-c)
10. [Limits you should know](#10-limits-you-should-know)
11. [Size, speed and test status](#11-size-speed-and-test-status)

---

## 1. Overview

| | |
|---|---|
| CPU | RV32IM + Zicsr, five-stage pipeline, machine mode, precise traps |
| Clock | 50 MHz |
| Program memory | 64 KB block RAM (63.5 KB for your program, 512 bytes for the bootloader) |
| Data memory | 64 KB block RAM, two ports |
| UART | 1, 115200 baud, 8N1 |
| Timer | 64-bit, counts every clock, one compare register |
| GPIO | 32 bits, 13 of them wired on the board; edge interrupt and debouncer per pin |
| SPI | 1 master, all four modes, 98 kHz to 25 MHz |
| I2C | 1 master, 100 kHz |
| PWM | 4 channels, 32-bit period and duty |
| ADC | 6 analog pins and the chip temperature, 12 bits (the FPGA's XADC does the conversion) |
| DMA | 1 channel, memory to device or device to memory, byte by byte |
| Interrupts | timer, and an interrupt controller with 6 sources |

```
          +-------+  port A   +-------------+  port B   +-------+
          |  CPU  |---------->| data memory |<----------|  DMA  |
          | RV32IM|           |    64 KB    |           |       |
          +---+-+-+           +-------------+           +---+---+
              | |                                           |
 +----------+ | |          the CPU goes first               |
 | program  |<+ +-------------->[ arbiter ]<----------------+
 | memory   |                        |
 |  64 KB   |                        |  device bus, 0x1000_xxxx
 +----------+     +------+------+----+-+------+------+------+------+------+
                  |      |      |      |      |      |      |      |      |
                UART  timer   GPIO   SPI    I2C    INTC   PWM    ADC    DMA
                                                                        registers
```

---

## 2. First steps

You need: a PYNQ-Z2, its USB cable, a **3.3 V** USB-serial adapter, Vivado, and
`riscv64-unknown-elf-gcc`.

1. Connect the serial adapter (Pmod JA):

   | Board | Adapter |
   |---|---|
   | JA pin 1 (`uart_tx`) | RXD |
   | JA pin 2 (`uart_rx`) | TXD |
   | JA pin 5 | GND |

   Do not connect the adapter's power pin.

2. Set the boot jumper JP1 to JTAG, connect the board's USB cable, and switch it on.

3. Build the hardware once, and load it into the FPGA:

   ```
   make fpga-boot
   make fpga-program PROG=boot
   ```

4. Send a program. This takes seconds, not minutes:

   ```
   make load PROG=fib
   ```

   The terminal stays open and shows what the program prints. Leave it with `Ctrl-]`.

5. For the next program, press **BTN0** (reset), then `make load PROG=...` again.

The FPGA forgets everything when the power goes off. Then repeat step 3 from `fpga-program`.

---

## 3. Pins and wiring

All digital pins are 3.3 V (LVCMOS33). **They do not tolerate 5 V.**

### Pmod JA

| Pin | Signal | Direction | Use |
|---|---|---|---|
| 1 | `uart_tx` | out | to the adapter's RXD |
| 2 | `uart_rx` | in | from the adapter's TXD |
| 5 | GND | | |

### Pmod JB

| Pin | Signal | Direction | Use |
|---|---|---|---|
| 1 | `spi_cs_n` | out | chip select, active low |
| 2 | `spi_mosi` | out | data to the device |
| 3 | `spi_miso` | in | data from the device (weak pull-up) |
| 4 | `spi_sclk` | out | clock |
| 5, 11 | GND | | |
| 6, 12 | 3.3 V | | supply for small modules |
| 7 | free | | |
| 8 | `pwm_pin` | out | PWM channel 3, for example a servo's signal |
| 9 | `i2c_scl` | open drain | I2C clock |
| 10 | `i2c_sda` | open drain | I2C data |

The I2C lines need pull-up resistors to 3.3 V. Most modules, such as the GY-521, have them.
A servo needs its own 5 V supply: join only the grounds.

### Arduino header, analog

| Pin | Register |
|---|---|
| A0 to A5 | `ADC_A(0)` to `ADC_A(5)`, 0 to 3.3 V. **Never more than 3.3 V.** |

### Buttons, switches and LEDs

| Part | Connected to |
|---|---|
| BTN0 | reset |
| BTN1, BTN2, BTN3 | GPIO bits 0, 1, 2 (1 = pressed) |
| SW0, SW1 | GPIO bits 3, 4 (1 = up) |
| LD4 red, green, blue | GPIO bits 8, 9, 10, or PWM channels 0, 1, 2 |
| LD5 red, green, blue | GPIO bits 11, 12, 13 |
| LD0 | blinks while the clock runs |
| LD1 | on = not in reset |
| LD2 | on = the program has ended |
| LD3 | free for your program (`LEDS`) |

---

## 4. Memory map

| Address | What | Size | Access |
|---|---|---|---|
| `0x0000_0000` | program memory: bootloader | 512 bytes | run, store |
| `0x0000_0200` | program memory: your program | 63.5 KB | run, store |
| `0x0001_0000` | data memory: constants, variables, stack | 64 KB | load, store |
| `0x1000_0000` | board registers | 4 KB | |
| `0x1000_1000` | UART | 4 KB | |
| `0x1000_2000` | timer | 4 KB | |
| `0x1000_3000` | GPIO | 4 KB | |
| `0x1000_4000` | SPI | 4 KB | |
| `0x1000_5000` | I2C | 4 KB | |
| `0x1000_6000` | interrupt controller | 4 KB | |
| `0x1000_7000` | PWM | 4 KB | |
| `0x1000_8000` | ADC | 4 KB | |
| `0x1000_9000` | DMA | 4 KB | |

Three rules:

* **Use 32-bit loads and stores for device registers.** Devices ignore the access width. The
  headers in `sw/` do this for you.
* **A load cannot read program memory**; it gives 0. That is why constants are kept in data memory.
* Every other address reads 0, and a store there does nothing. There is no bus error.

---

## 5. The CPU

### Instructions

RV32I, the M extension (multiply and divide) and the six CSR instructions. `fence`, `fence.i`
and `wfi` do nothing. There are no compressed instructions, no atomics and no floating point.

### Time

| Instruction | Clocks |
|---|---|
| most instructions, also `mul` | 1 |
| a load whose result is used by the very next instruction | 1 extra |
| a taken branch, or a jump | 2 extra |
| `div`, `divu`, `rem`, `remu` | 32 extra |

The test programs reach 1.53 clocks per instruction on average.

### Reset

BTN0 or a new bitstream. The CPU starts at address 0. All device registers go back to the values
in chapter 7. **The memories keep their contents**, so a program that is started again may find
old values in initialised variables. Loading it again with the bootloader avoids that.

### Control and status registers (CSRs)

| CSR | Number | Meaning |
|---|---|---|
| `mstatus` | `0x300` | bit 3 MIE: interrupts on. Bit 7 MPIE: the value of MIE before the trap |
| `mie` | `0x304` | bit 7 MTIE: timer. Bit 11 MEIE: interrupt controller |
| `mtvec` | `0x305` | address of the handler, a multiple of 4. One handler for everything |
| `mscratch` | `0x340` | free for the handler |
| `mepc` | `0x341` | where the trap happened; `mret` goes back there |
| `mcause` | `0x342` | why, see below |
| `mtval` | `0x343` | always 0 |
| `mip` | `0x344` | read only. Bit 7: the timer is asking. Bit 11: the interrupt controller is asking |
| `mcycle`, `mcycleh` | `0xB00`, `0xB80` | clocks since reset (read-only copy: `0xC00`, `0xC80`) |
| `minstret`, `minstreth` | `0xB02`, `0xB82` | finished instructions (read-only copy: `0xC02`, `0xC82`) |

After reset all of them are 0 (the counters start at once). Any other CSR number causes an illegal instruction trap.

### Traps

| `mcause` | Reason |
|---|---|
| `2` | illegal instruction, unknown CSR, or a write to a read-only CSR |
| `3` | `ebreak` |
| `11` | `ecall` |
| `0x8000_0007` | timer interrupt |
| `0x8000_000B` | external interrupt: ask the interrupt controller who it was |

A trap copies MIE to MPIE, clears MIE and jumps to `mtvec`. `mret` undoes this. Traps are precise:
everything before the instruction in `mepc` is finished, and nothing after it has happened.

---

## 6. Interrupts

```
 UART  GPIO  SPI  I2C  DMA  ADC
  1     2     3    4    5    6
  +-----+-----+----+----+----+--> interrupt controller --> mie.MEIE --+
                                                                      +--> mstatus.MIE --> trap
                       timer -------------------------> mie.MTIE -----+
```

| Source | Asks when | Cleared by |
|---|---|---|
| timer | `MTIME` has reached `MTIMECMP` | moving `MTIMECMP` into the future |
| 1 UART | a byte has arrived | `UART_STATUS = UART_RX_VALID` |
| 2 GPIO | a rising edge on an enabled pin | writing the bit to `GPIO_IRQ_PEND` |
| 3 SPI | a transfer has ended | `SPI_STATUS = SPI_DONE`, or a new transfer |
| 4 I2C | a command has ended | `I2C_IRQ = I2C_IE \| I2C_DONE`, or a new command |
| 5 DMA | the whole block is copied | `DMA_STATUS = DMA_DONE`, or a new start |
| 6 ADC | there is a new sample of A0 | `ADC_STATUS = ADC_NEW` |

If several sources ask, the lowest number is served first. External interrupts go before the timer.
An interrupt waits until a running divide has finished. The handler is not interrupted itself
unless it switches MIE on again.

**A handler must clear the reason**, or it is called again at once, forever.

A complete example. The timer interrupts every millisecond, and `main` prints three times:

```c
#include "csr.h"
#include "intc.h"
#include "runtime.h"

#define TICK (CLOCK_HZ / 1000) /* 1 ms */

static volatile unsigned int ticks; /* volatile: the handler changes it */

void __attribute__((interrupt("machine"))) on_trap(void) {
  unsigned int id;
  if (read_csr(mcause) == MCAUSE_TIMER) {
    set_mtimecmp(read_mtime() + TICK); /* clears the reason */
    ticks++;
  } else if (read_csr(mcause) == MCAUSE_EXT) {
    while ((id = INTC_CLAIM) != 0) {
      /* case IRQ_UART: ... each device clears its own reason */
      INTC_ENABLE &= ~INTC_BIT(id); /* nobody handles it: switch it off */
    }
  }
}

int main(void) {
  unsigned int seen = 0;
  write_csr(mtvec, (unsigned int)on_trap);
  set_mtimecmp(read_mtime() + TICK);
  set_csr(mie, MIE_MTIE | MIE_MEIE);
  set_csr(mstatus, MSTATUS_MIE);
  while (seen < 3) {
    if (ticks != seen) {
      seen = ticks;
      print("tick ");
      print_int(seen);
      print("\n");
    }
  }
  clear_csr(mstatus, MSTATUS_MIE);
  return 0;
}
```

---

## 7. Peripherals

How to read the tables: **R** read, **W** write, **W1C** write 1 to clear. Bits that are not
listed read 0. "Reset" is the value after reset.

### 7.1 UART

`0x1000_1000`, header `runtime.h`. 115200 baud, 8 data bits, no parity, 1 stop bit.

| Address | Register | Access | Reset | Bits |
|---|---|---|---|---|
| `0x1000_1000` | `UART_TXDATA` | W | 0 | 7:0 the byte to send. Ignored while `TX_BUSY` = 1 |
| `0x1000_1004` | `UART_STATUS` | R, W1C | 0 | 0 `TX_BUSY`. 1 `RX_VALID`: a byte has arrived (W1C) |
| `0x1000_1008` | `UART_RXDATA` | R | 0 | 7:0 the last byte received |

There is no FIFO. If a second byte arrives before you read the first one, the first is lost
without a message. At 115200 baud you have about 87 µs. A byte without a proper stop bit is thrown away.

```c
put_char('A');             /* waits until the UART is free */
int c = get_char();        /* waits for a byte */
print_int(c);
```

### 7.2 Timer

`0x1000_2000`, header `csr.h`. `MTIME` counts every clock: 50,000 per millisecond.

| Address | Register | Access | Reset | Meaning |
|---|---|---|---|---|
| `0x1000_2000` | `MTIME_LO` | R | 0 | the time, low half |
| `0x1000_2004` | `MTIME_HI` | R | 0 | the time, high half |
| `0x1000_2008` | `MTIMECMP_LO` | R, W | `0xFFFF_FFFF` | the alarm, low half |
| `0x1000_200C` | `MTIMECMP_HI` | R, W | `0xFFFF_FFFF` | the alarm, high half |

The timer asks for an interrupt as long as `MTIME` >= `MTIMECMP`. Use `read_mtime()` and
`set_mtimecmp()`: they handle the two halves in the safe order.

```c
unsigned int t0 = MTIME_LO;
while (MTIME_LO - t0 < 50000 * 10)
  ; /* wait 10 ms. The subtraction is right even when the counter wraps */
```

### 7.3 GPIO

`0x1000_3000`, header `gpio.h`. Each register has one bit per pin. The wiring is in chapter 3.

| Address | Register | Access | Reset | Meaning |
|---|---|---|---|---|
| `0x1000_3000` | `GPIO_OUT` | R, W | 0 | the level of the output pins |
| `0x1000_3004` | `GPIO_IN` | R | pins | the level at the pins, two clocks late |
| `0x1000_3008` | `GPIO_DIR` | R, W | 0 | 1 = output, 0 = input |
| `0x1000_300C` | `GPIO_IRQ_EN` | R, W | 0 | 1 = a rising edge on this pin interrupts |
| `0x1000_3010` | `GPIO_IRQ_PEND` | R, W1C | 0 | the enabled pins that had a rising edge |
| `0x1000_3014` | `GPIO_OUT_SET` | W | 0 | sets the `OUT` bits that are 1 |
| `0x1000_3018` | `GPIO_OUT_CLR` | W | 0 | clears them |
| `0x1000_301C` | `GPIO_OUT_TGL` | W | 0 | flips them |
| `0x1000_3020` | `GPIO_DEBOUNCE` | R, W | 0 | 1 = this pin is debounced: a level counts after 3 equal samples, 1 ms apart |

`SET`, `CLR` and `TGL` change pins in one store, so they are safe in `main` and in a handler
at the same time. Edges are recorded only while the pin is enabled in `IRQ_EN`.

```c
GPIO_DIR = GPIO_LD5;             /* LD5 is an output */
GPIO_DEBOUNCE = GPIO_BTNS;
if (GPIO_IN & GPIO_BTN1)
  GPIO_OUT_SET = GPIO_LD5_G;     /* green on */
```

### 7.4 SPI

`0x1000_4000`, header `spi.h`. Master, 8 bits, highest bit first, full duplex.

| Address | Register | Access | Reset | Bits |
|---|---|---|---|---|
| `0x1000_4000` | `SPI_DATA` | R, W | 0 | W: send this byte (ignored while busy). R: the byte received |
| `0x1000_4004` | `SPI_STATUS` | R, W1C | 0 | 0 `BUSY`. 1 `DONE`: a transfer has ended (W1C) |
| `0x1000_4008` | `SPI_CTRL` | R, W | `0x1800` | 0 `CPHA`. 1 `CPOL`. 2 `IE`. 15:8 `DIV` |
| `0x1000_400C` | `SPI_CS` | R, W | 1 | 0 the chip select pin: 0 = selected |

SCLK = 50 MHz / (2 × (DIV + 1)):

| `DIV` | 0 | 4 | 24 (reset) | 255 |
|---|---|---|---|---|
| SCLK | 25 MHz | 5 MHz | 1 MHz | 98 kHz |

Change `SPI_CTRL` only while nothing is selected. To receive a byte you must send one.

```c
unsigned int id;
SPI_CTRL = SPI_MODE0 | SPI_DIV(4); /* 5 MHz */
SPI_CS = 0;
spi_xfer(0x9F);                    /* flash command: read the ID */
id = spi_xfer(0);                  /* the first byte of the answer */
SPI_CS = 1;
print_hex(id);
```

### 7.5 I2C

`0x1000_5000`, header `i2c.h`. Master, 100 kHz. The program runs a conversation command by command.

| Address | Register | Access | Reset | Bits |
|---|---|---|---|---|
| `0x1000_5000` | `I2C_DATA` | R, W | 0 | W: the byte for the next `WRITE`. R: the byte from the last `READ` |
| `0x1000_5004` | `I2C_STATUS` | R | 0 | 0 `BUSY`. 1 `NACK`: after a `WRITE`, 1 = nobody answered |
| `0x1000_5008` | `I2C_CMD` | W | 0 | 1:0 the command. 2 `ACK`: after a `READ`, ask for more. Ignored while busy |
| `0x1000_500C` | `I2C_IRQ` | R, W1C | 0 | 0 `IE` (R, W). 1 `DONE`: a command has ended (W1C) |

| Command | `I2C_START` | `I2C_STOP` | `I2C_WRITE` | `I2C_READ` |
|---|---|---|---|---|
| Value | 0 | 1 | 2 | 3 |

A byte takes about 90 µs. Slow devices that hold SCL low (clock stretching) are not supported,
and neither is a second master on the same wires.

```c
/* read register 0x75 (WHO_AM_I) of an MPU6050 at address 0x68 */
i2c_cmd(I2C_START);
I2C_DATA = 0x68 << 1;        i2c_cmd(I2C_WRITE); /* address, write */
I2C_DATA = 0x75;             i2c_cmd(I2C_WRITE); /* register number */
i2c_cmd(I2C_START);
I2C_DATA = (0x68 << 1) | 1;  i2c_cmd(I2C_WRITE); /* address, read */
i2c_cmd(I2C_READ);                               /* the last byte: no ACK */
i2c_cmd(I2C_STOP);
print_hex(I2C_DATA);                             /* 0x68 */
```

### 7.6 Interrupt controller

`0x1000_6000`, header `intc.h`. Bit n belongs to source n (chapter 6).

| Address | Register | Access | Reset | Meaning |
|---|---|---|---|---|
| `0x1000_6000` | `INTC_PENDING` | R | 0 | who is asking now, also if not enabled |
| `0x1000_6004` | `INTC_ENABLE` | R, W | 6 | who may interrupt. After reset: UART and GPIO |
| `0x1000_6008` | `INTC_CLAIM` | R | 0 | the lowest number that is asking and enabled, 0 = nobody |

It stores nothing. Clear the reason in the device, and `CLAIM` shows the next source.

```c
INTC_ENABLE |= INTC_BIT(IRQ_I2C);  /* let the I2C through */
```

### 7.7 PWM

`0x1000_7000`, header `pwm.h`. Four channels with one common period.

| Address | Register | Access | Reset | Meaning |
|---|---|---|---|---|
| `0x1000_7000` | `PWM_PERIOD` | R, W | 50000 | clocks in one period: 50 MHz / frequency. Do not use 0 |
| `0x1000_7004` | `PWM_ENABLE` | R, W | 0 | 3:0 one bit per channel |
| `0x1000_7010` | `PWM_DUTY(0)` | R, W | 0 | clocks at 1: LD4 red |
| `0x1000_7014` | `PWM_DUTY(1)` | R, W | 0 | LD4 green |
| `0x1000_7018` | `PWM_DUTY(2)` | R, W | 0 | LD4 blue |
| `0x1000_701C` | `PWM_DUTY(3)` | R, W | 0 | JB pin 8 |

`DUTY` = 0 is always off, `DUTY` >= `PERIOD` is always on. New values are used from the next
period on, so there is never a broken pulse. An enabled channel takes its LED from the GPIO.

```c
PWM_PERIOD = 1000000;      /* 50 Hz, for a servo */
PWM_DUTY(3) = 75000;       /* 1.5 ms: the middle position */
PWM_ENABLE = 1u << 3;
```

### 7.8 ADC

`0x1000_8000`, header `adc.h`. The converter runs all the time. A read gives the newest value and never waits.

| Address | Register | Access | Reset | Meaning |
|---|---|---|---|---|
| `0x1000_8000` | `ADC_STATUS` | R, W1C | 0 | 0 `NEW`: a new sample of A0 (W1C) |
| `0x1000_8004` | `ADC_IRQ_EN` | R, W | 0 | 0 = 1: `NEW` interrupts |
| `0x1000_8010` | `ADC_A(0)` | R | 0 | 11:0 pin A0: 0 to 4095 for 0 to 3.3 V |
| `0x1000_8014` | `ADC_A(1)` | R | 0 | pin A1 |
| `0x1000_8018` | `ADC_A(2)` | R | 0 | pin A2 |
| `0x1000_801C` | `ADC_A(3)` | R | 0 | pin A3 |
| `0x1000_8020` | `ADC_A(4)` | R | 0 | pin A4 |
| `0x1000_8024` | `ADC_A(5)` | R | 0 | pin A5 |
| `0x1000_8028` | `ADC_TEMP` | R | 0 | the chip temperature, raw |

* Voltage in mV = value × 3300 / 4096
* Temperature in °C = value × 503.975 / 4096 − 273.15
* Each pin is sampled about 60,000 times per second (calculated from the converter's clock, not measured)

The results can be 0 for a moment after reset, before the first round is over.

```c
print_int(ADC_A(0) * 3300 / 4096); /* millivolts at A0 */
print(" mV\n");
```

### 7.9 DMA

`0x1000_9000`, header `dma.h`. Copies up to a whole buffer, byte by byte, without the CPU.

| Address | Register | Access | Reset | Bits |
|---|---|---|---|---|
| `0x1000_9000` | `DMA_RAM` | R, W | 0 | address in data memory, goes up by 1 for each byte |
| `0x1000_9004` | `DMA_DEV` | R, W | 0 | address of the device's data register, stays the same |
| `0x1000_9008` | `DMA_COUNT` | R, W | 0 | bytes still to copy |
| `0x1000_900C` | `DMA_CTRL` | R, W | 0 | see below |
| `0x1000_9010` | `DMA_STATUS` | R, W1C | 0 | 0 `BUSY`. 1 `DONE` (W1C) |

| `DMA_CTRL` bit | Name | Meaning |
|---|---|---|
| 0 | `DMA_START` | 1 = go. Always reads 0 |
| 1 | `DMA_TO_RAM` | 0 = memory to device, 1 = device to memory |
| 2 | `DMA_KICK` | device to memory: write `0xFF` to the device before each byte. The SPI needs it |
| 3 | `DMA_IE` | 1 = interrupt when the block is finished |
| 5:4 | | before each byte wait for: 0 nothing, 1 the UART (`DMA_UART`), 2 the SPI (`DMA_SPI`). 3 is not used: it waits forever |

* While `BUSY` = 1, writes to all registers except `STATUS` are ignored.
* `DMA_COUNT` = 0 does nothing: no copy and no `DONE`. There is no way to stop a running copy except reset.
* The CPU never waits for DMA. It goes first on the device bus, and data memory has a second port.
* From start to `DONE`, the buffer **and** the device belong to DMA. Do not change the buffer, do
  not print while DMA is using the UART, and do not give it a local array of a function that returns.

```c
/* read 256 bytes from the SPI into buf. The device must be selected already */
static unsigned char buf[256];
DMA_RAM = (unsigned int)buf;
DMA_DEV = (unsigned int)&SPI_DATA;
DMA_COUNT = sizeof(buf);
DMA_CTRL = DMA_START | DMA_TO_RAM | DMA_KICK | DMA_SPI;
while (!(DMA_STATUS & DMA_DONE))
  ; /* or do something useful, and use DMA_IE */
DMA_STATUS = DMA_DONE;
```

### 7.10 Board registers

`0x1000_0000`, headers `runtime.h` and `csr.h`.

| Address | Register | Access | Meaning |
|---|---|---|---|
| `0x1000_0000` | `CONSOLE` | W | simulation only |
| `0x1000_0004` | `EXIT` | W | switches LD2 on. In simulation it ends the run. The runtime writes it after `main` |
| `0x1000_0008` | `CYCLES` | R | simulation only, 0 on the board. Use `MTIME_LO` or `mcycle` |
| `0x1000_000C` | `LEDS` | W | bit 0 = LD3 |

---

## 8. Bootloader

After reset the CPU runs the bootloader (`boot/boot.c`, 0x000 to 0x1FF). It waits for a program on
the UART, writes it into the memories and jumps to 0x200. `make load` and `sw/load.py` speak its protocol:

| Bytes | Content |
|---|---|
| 1 | `0x55`, the start |
| 4 | number of code words, lowest byte first |
| 4 × words | the code, written from `0x0000_0200` |
| 4 | number of data bytes |
| bytes | the data, written from `0x0001_0000` |
| 1 | checksum: the sum of all bytes after `0x55`, lowest 8 bits |

The answer is `K` (loaded, running) or `E` (wrong checksum, send it again). The bootloader does
not check the lengths: a program that is too large must be stopped by the linker, and
`sw/link_boot.ld` does that. The program is lost when the power goes off.

---

## 9. Writing programs in C

Put `mine.c` into `sw/examples/`, then:

```
make fpga-sim PROG=mine        try it in simulation, with the real board timing
make load PROG=mine            run it on the board
```

| Header | Gives you |
|---|---|
| `runtime.h` | `put_char`, `get_char`, `print`, `print_int`, `print_hex`, the UART registers |
| `csr.h` | `read_csr`, `write_csr`, `set_csr`, `clear_csr`, the timer, `LEDS`, `CLOCK_HZ` |
| `gpio.h` `spi.h` `i2c.h` `intc.h` `pwm.h` `adc.h` `dma.h` | the registers of chapter 7 |

There is no C library: no `printf`, no `malloc`, and no floating-point hardware.
The stack starts at `0x0002_0000` and grows down towards your variables. Nothing checks that they do not meet.

Good examples to start from, in `sw/examples/`:

| Program | Shows | Needs |
|---|---|---|
| `fib.c` | printing | only the UART |
| `rgb.c`, `buttons.c` | GPIO, debouncing, GPIO interrupts | nothing |
| `echo_irq.c`, `demo.c` | UART and timer interrupts | nothing |
| `fade.c` | PWM | nothing |
| `imu.c`, `imu_irq.c`, `tilt.c` | I2C, by polling and by interrupts; with PWM | MPU6050 |
| `knob.c` | ADC and chip temperature | a potentiometer at A0 |
| `flash.c`, `flash_rw.c` | SPI | a W25Q64 flash |
| `dma_print.c` | DMA with an interrupt | nothing |

---

## 10. Limits you should know

* **Misaligned loads and stores do not trap**; the result is wrong without a message. Words need an
  address that is a multiple of 4, halfwords a multiple of 2.
* **Not every invalid instruction is caught.** Unknown opcodes and CSRs trap. Some invalid
  combinations inside a known opcode run as if they were something else.
* No user mode, no memory protection, no debug port, no watchdog, no sleep mode.
* The UART and the SPI have no FIFO.
* The I2C has one speed and no clock stretching.
* `ADC_NEW` belongs to A0 only.
* The bitstream and the program are lost when the power goes off.
* The official RISC-V architecture tests have not been run. The CPU is checked by this project's
  own tests, and against the single-cycle CPU it started from.

---

## 11. Size, speed and test status

FPGA: xc7z020clg400-1, 50 MHz. From the Vivado build of 25 December 2026, which contains
everything **except the DMA**:

| | Used | Of the chip |
|---|---|---|
| LUTs | 2,722 | 5.1 % |
| Flip-flops | 2,138 | 2.0 % |
| Block RAM (36 Kb) | 32 | 22.9 % |
| DSP blocks | 4 | 1.8 % |
| Time to spare at 50 MHz | 1.605 ns | timing met |

| Block | Simulation | On the board |
|---|---|---|
| CPU, UART, bootloader, timer, GPIO | passes | works |
| I2C with an MPU6050, interrupt controller, PWM | passes | works |
| 64 KB + 64 KB block RAM | passes | not tested yet |
| ADC | passes | not tested yet |
| DMA | passes | not tested yet |
| SPI with a W25Q64 flash | passes | not tested yet |

Not measured: supply current, temperature range, accuracy of the ADC. For the electrical limits of
the pins, see the Zynq-7020 data sheet (DS187).
