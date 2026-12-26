// clang-format off: the register tables and comments in this file are lined up by hand
/* intc.h - the interrupt controller, code/intc.v at 0x1000_6000 (step 13b).
 *
 *   INTC_PENDING  read: who is asking right now, bit n = source n (also when not enabled).
 *   INTC_ENABLE   bit n = 1: source n may interrupt. After reset 6: UART and GPIO.
 *   INTC_CLAIM    read: the lowest number that is asking and enabled, 0 = nobody.
 *
 * The controller stores nothing: clear the event in the device, then CLAIM moves on.
 */
#ifndef INTC_H
#define INTC_H

#define INTC_PENDING (*(volatile unsigned int *)0x10006000)
#define INTC_ENABLE  (*(volatile unsigned int *)0x10006004)
#define INTC_CLAIM   (*(volatile unsigned int *)0x10006008)

#define IRQ_UART     1u
#define IRQ_GPIO     2u
#define IRQ_SPI      3u
#define IRQ_I2C      4u
#define IRQ_DMA      5u
#define IRQ_ADC      6u

#define INTC_BIT(n)  (1u << (n))              /* INTC_ENABLE |= INTC_BIT(IRQ_I2C); */

#endif
