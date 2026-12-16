// clang-format off: the register tables and comments in this file are lined up by hand
/* gpio.h - the GPIO, code/gpio.v at 0x1000_3000 (step 10a).
 *
 *   GPIO_DIR  1 = the pin drives (output), 0 = input. All 0 after reset: an LED
 *             lights only after its DIR bit is set.
 *   GPIO_OUT  the value driven on the output pins.
 *   GPIO_IN   the level on every pin, two clock cycles late (the synchroniser).
 *             Output pins read back what they drive (fpga/fpga_top.v loops them back).
 *   GPIO_IRQ_EN    (step 10b) 1 = a press (rising edge) on this pin interrupts.
 *   GPIO_IRQ_PEND  (step 10b) which pins had a rising edge; write 1 to clear that bit
 *             (W1C). The GPIO shares the external interrupt with the UART: mcause
 *             MCAUSE_EXT, then the handler asks each device whether it was pending.
 *   GPIO_OUT_SET / _CLR / _TGL  (step 10a+, write only, read 0)
 *             one store sets / clears / toggles the OUT bits that are 1 in the value,
 *             and leaves the others alone. Unlike GPIO_OUT |= x (lw, or, sw), it cannot
 *             be cut by an interrupt, so it is safe in main and in a handler at once.
 *   GPIO_DEBOUNCE  (step 10b-4) 1 = this pin is debounced: a new level counts only after
 *             3 samples 1 ms apart agree (2-3 ms). For buttons and switches; never for
 *             fast signals. IN and IRQ_PEND see the debounced level.
 *
 * The bit names below are the wiring in fpga/fpga_top.v on the PYNQ-Z2.
 * A button reads 1 while it is pressed; a switch reads 1 when it is up (on).
 */
#ifndef GPIO_H
#define GPIO_H

#define GPIO_OUT   (*(volatile unsigned int *)0x10003000)
#define GPIO_IN    (*(volatile unsigned int *)0x10003004)
#define GPIO_DIR   (*(volatile unsigned int *)0x10003008)
#define GPIO_IRQ_EN   (*(volatile unsigned int *)0x1000300C)
#define GPIO_IRQ_PEND (*(volatile unsigned int *)0x10003010)
#define GPIO_OUT_SET (*(volatile unsigned int *)0x10003014)
#define GPIO_OUT_CLR (*(volatile unsigned int *)0x10003018)
#define GPIO_OUT_TGL (*(volatile unsigned int *)0x1000301C)
#define GPIO_DEBOUNCE (*(volatile unsigned int *)0x10003020)

/* inputs */
#define GPIO_BTN1  (1u << 0)
#define GPIO_BTN2  (1u << 1)
#define GPIO_BTN3  (1u << 2)
#define GPIO_SW0   (1u << 3)
#define GPIO_SW1   (1u << 4)
#define GPIO_BTNS  (7u << 0)       /* all three buttons */
#define GPIO_SWS   (3u << 3)       /* both switches     */

/* outputs: the two RGB LEDs */
#define GPIO_LD4_R (1u << 8)
#define GPIO_LD4_G (1u << 9)
#define GPIO_LD4_B (1u << 10)
#define GPIO_LD5_R (1u << 11)
#define GPIO_LD5_G (1u << 12)
#define GPIO_LD5_B (1u << 13)
#define GPIO_LD4   (7u << 8)       /* LD4: red, green, blue */
#define GPIO_LD5   (7u << 11)      /* LD5: red, green, blue */

#endif
