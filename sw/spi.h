// clang-format off: the register tables and comments in this file are lined up by hand
/* spi.h - the SPI master, code/spi.v at 0x1000_4000 (step 11).
 *
 *   SPI_DATA    write: start a transfer that sends this byte (ignored while busy).
 *               read:  the byte received in the last transfer.
 *   SPI_STATUS  bit 0 SPI_BUSY: 1 while the 8 bits are being shifted.
 *               bit 1 SPI_DONE: a transfer has ended (step 13a). Write 1 to clear;
 *               a new transfer clears it too.
 *   SPI_CTRL    bit 0 CPHA, bit 1 CPOL (SPI_MODE0..3), bits 15:8 the divider:
 *               SCLK = 50 MHz / (2 * (div + 1)). After reset: mode 0, div 24 = 1 MHz.
 *               bit 2 SPI_IE: 1 = interrupt when a transfer has ended.
 *   SPI_CS      bit 0 is the cs_n pin: 0 = the device is selected. After reset: 1.
 *
 * SPI is full duplex: every byte sent brings one byte back. To read, send a dummy byte
 * (0x00) and take what comes back. Change SPI_CTRL only while SPI_CS = 1: a new CPOL
 * moves SCLK, and a selected device would see that as a clock edge.
 */
#ifndef SPI_H
#define SPI_H

#define SPI_DATA   (*(volatile unsigned int *)0x10004000)
#define SPI_STATUS (*(volatile unsigned int *)0x10004004)
#define SPI_CTRL   (*(volatile unsigned int *)0x10004008)
#define SPI_CS     (*(volatile unsigned int *)0x1000400C)

#define SPI_BUSY   1u
#define SPI_DONE   2u

#define SPI_MODE0  0u                         /* CPOL 0, CPHA 0 */
#define SPI_MODE1  1u                         /* CPOL 0, CPHA 1 */
#define SPI_MODE2  2u                         /* CPOL 1, CPHA 0 */
#define SPI_MODE3  3u                         /* CPOL 1, CPHA 1 */
#define SPI_IE     4u                         /* SPI_CTRL */
#define SPI_DIV(d) ((unsigned int)(d) << 8)   /* SPI_CTRL = SPI_MODE0 | SPI_DIV(24) */

/* send one byte, wait until it is out, return the byte that came back */
static inline unsigned int spi_xfer(unsigned int b) {
  SPI_DATA = b;
  while (SPI_STATUS & SPI_BUSY)
    ;
  return SPI_DATA;
}

#endif
