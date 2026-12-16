// clang-format off: the register tables and comments in this file are lined up by hand
/* runtime.h - the smallest possible "C library" for the RV32I CPU.
 *
 * There is no operating system and no printf. The CPU talks to the outside
 * world through memory-mapped I/O (MMIO): addresses that are not memory.
 *
 * Characters go out through the UART (code/uart.v): the same binary prints in
 * simulation and on the FPGA board. CONSOLE, EXIT and CYCLES are testbench
 * devices: they exist only in simulation (on the board EXIT does nothing and
 * CYCLES reads 0).
 */
#ifndef RUNTIME_H
#define RUNTIME_H

/* testbench devices (simulation only) */
#define CONSOLE                                                                \
  (*(volatile unsigned int *)0x10000000)            /* write a character      */
#define EXIT (*(volatile unsigned int *)0x10000004) /* write: stop, with code  \
                                                     */
#define CYCLES                                                                 \
  (*(volatile unsigned int *)0x10000008) /* read: clock cycles     */

/* the UART: your code/uart.v, a real device (also on the FPGA board) */
#define UART_TXDATA                                                            \
  (*(volatile unsigned int *)0x10001000) /* write: send a byte          */
#define UART_STATUS                                                            \
  (*(volatile unsigned int *)0x10001004) /* read: the two bits below;          \
                                            write 2: clear rx_valid      */
#define UART_RXDATA                                                            \
  (*(volatile unsigned int *)0x10001008) /* read: the last byte received */
#define UART_TX_BUSY 1u                  /* STATUS bit 0 */
#define UART_RX_VALID 2u                 /* STATUS bit 1 */

/* send one character: wait until the transmitter is free, then hand it the byte
 * (a write while tx_busy = 1 is ignored by the hardware, so the wait is needed)
 */
static inline void put_char(char c) {
  while (UART_STATUS & UART_TX_BUSY)
    ;
  UART_TXDATA = (unsigned char)c;
}

/* receive one character: wait until a byte has arrived, take it, then clear
 * rx_valid (write 1 to bit 1) so the next call waits for the NEXT byte */
static inline int get_char(void) {
  int c;
  while (!(UART_STATUS & UART_RX_VALID))
    ;
  c = UART_RXDATA & 0xff;
  UART_STATUS = UART_RX_VALID;
  return c;
}

void print(const char *s);      /* a string                 */
void print_int(int n);          /* a signed decimal number  */
void print_hex(unsigned int n); /* 8 hex digits             */

#endif
