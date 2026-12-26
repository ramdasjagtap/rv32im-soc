// clang-format off: the register tables and comments in this file are lined up by hand
/* dma.h - DMA, code/dma.v at 0x1000_9000 (course 7, lesson 6): copies bytes without the CPU.
 *
 *   DMA_RAM     address in data memory (goes up by 1 for each byte)
 *   DMA_DEV     address of the device's data register: DMA_DEV = (unsigned int)&UART_TXDATA;
 *   DMA_COUNT   how many bytes. 0 = START does nothing.
 *   DMA_CTRL    DMA_START    go
 *               DMA_TO_RAM   device to RAM (without it: RAM to device)
 *               DMA_KICK     write 0xFF to the device before each byte (the SPI needs it to receive)
 *               DMA_IE       interrupt at the end, source 5 of the interrupt controller
 *               DMA_UART or DMA_SPI: wait until this device is ready before each byte
 *   DMA_STATUS  bit 0 DMA_BUSY, bit 1 DMA_DONE: write DMA_DONE to clear it
 *
 * From START to DONE the buffer AND the device belong to DMA: do not change the buffer,
 * and do not use put_char or print while DMA is sending to the UART.
 */
#ifndef DMA_H
#define DMA_H

#define DMA_RAM     (*(volatile unsigned int *)0x10009000)
#define DMA_DEV     (*(volatile unsigned int *)0x10009004)
#define DMA_COUNT   (*(volatile unsigned int *)0x10009008)
#define DMA_CTRL    (*(volatile unsigned int *)0x1000900C)
#define DMA_STATUS  (*(volatile unsigned int *)0x10009010)

#define DMA_START   1u                        /* DMA_CTRL */
#define DMA_TO_RAM  2u
#define DMA_KICK    4u
#define DMA_IE      8u
#define DMA_UART    (1u << 4)
#define DMA_SPI     (2u << 4)

#define DMA_BUSY    1u                        /* DMA_STATUS */
#define DMA_DONE    2u

#endif
