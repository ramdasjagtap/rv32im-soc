// clang-format off: the register tables and comments in this file are lined up by hand
/* pwm.h - four PWM channels, code/pwm.v at 0x1000_7000 (step 14a).
 *
 *   PWM_PERIOD   clocks in one period, shared by the four channels: 50 MHz / frequency.
 *                After reset 50000 = 1 kHz.
 *   PWM_ENABLE   bits 3:0, one per channel. An enabled channel takes its pin from the GPIO.
 *   PWM_DUTY(n)  clocks with pin n at 1: 0 = always off, PWM_PERIOD or more = always on.
 *
 * A new PERIOD or DUTY is used from the next period on, so there is never a broken pulse.
 */
#ifndef PWM_H
#define PWM_H

#define PWM_PERIOD   (*(volatile unsigned int *)0x10007000)
#define PWM_ENABLE   (*(volatile unsigned int *)0x10007004)
#define PWM_DUTY(n)  (*(volatile unsigned int *)(0x10007010 + 4 * (n)))

/* the wiring in fpga/fpga_top.v: channels 0, 1, 2 = LD4 red, green, blue */
#define PWM_RED      0
#define PWM_GREEN    1
#define PWM_BLUE     2

#endif
