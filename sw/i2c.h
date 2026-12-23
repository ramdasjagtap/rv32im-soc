// clang-format off: the register tables and comments in this file are lined up by hand
/* i2c.h - the I2C master, code/i2c.v at 0x1000_5000 (step 12), 100 kHz.
 *
 *   I2C_DATA    write: the byte the next I2C_WRITE sends.
 *               read:  the byte received by the last I2C_READ.
 *   I2C_STATUS  bit 0 I2C_BUSY: 1 while a command is running.
 *               bit 1 I2C_NACK: after I2C_WRITE, 1 = no device answered.
 *   I2C_CMD     write: start a command, I2C_START, I2C_STOP, I2C_WRITE or I2C_READ.
 *               I2C_READ | I2C_ACK: answer ACK, more bytes wanted. I2C_READ alone: the last byte.
 *   I2C_IRQ     bit 0 I2C_IE: 1 = interrupt when a command has ended (step 13a).
 *               bit 1 I2C_DONE: a command has ended. Write 1 to clear; a new command clears it too.
 *
 * The first byte after a START is the address: (address << 1) | 0 to write, | 1 to read.
 */
#ifndef I2C_H
#define I2C_H

#define I2C_DATA   (*(volatile unsigned int *)0x10005000)
#define I2C_STATUS (*(volatile unsigned int *)0x10005004)
#define I2C_CMD    (*(volatile unsigned int *)0x10005008)
#define I2C_IRQ    (*(volatile unsigned int *)0x1000500C)

#define I2C_BUSY   1u
#define I2C_NACK   2u

#define I2C_IE     1u                         /* I2C_IRQ */
#define I2C_DONE   2u

#define I2C_START  0u
#define I2C_STOP   1u
#define I2C_WRITE  2u
#define I2C_READ   3u
#define I2C_ACK    4u                         /* only together with I2C_READ */

/* run one command, wait until it is over; not 0 = NACK (after I2C_WRITE: nobody answered) */
static inline unsigned int i2c_cmd(unsigned int c) {
  I2C_CMD = c;
  while (I2C_STATUS & I2C_BUSY)
    ;
  return I2C_STATUS & I2C_NACK;
}

#endif
