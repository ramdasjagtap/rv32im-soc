// clang-format off: the register tables and comments in this file are lined up by hand
/* adc.h - the analog inputs, code/adc.v at 0x1000_8000 (step 16a).
 *
 *   ADC_STATUS   bit 0 NEW: a new A0 sample. Write 1 to clear.
 *   ADC_IRQ_EN   bit 0 = 1: NEW interrupts, source 6 of the interrupt controller.
 *   ADC_A(n)     the newest value of pin A0 .. A5, 0 .. 4095 for 0 .. 3.3 V. Never waits.
 *   ADC_TEMP     the chip temperature, raw: degrees C = ADC_TEMP * 503.975 / 4096 - 273.15
 *
 * NEVER more than 3.3 V on A0 .. A5.
 */
#ifndef ADC_H
#define ADC_H

#define ADC_STATUS   (*(volatile unsigned int *)0x10008000)
#define ADC_IRQ_EN   (*(volatile unsigned int *)0x10008004)
#define ADC_A(n)     (*(volatile unsigned int *)(0x10008010 + 4 * (n)))
#define ADC_TEMP     (*(volatile unsigned int *)0x10008028)

#define ADC_NEW      1u

#endif
