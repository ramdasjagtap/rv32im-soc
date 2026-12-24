/* fade.c - the RGB LED LD4 fades in and out: red, green, blue (step 14a-3) */
#include "csr.h"
#include "pwm.h"
#include "runtime.h"

#ifndef STEP_US
#define STEP_US 5000 /* time per brightness step */
#endif
#define STEPS 223 /* 223 * 223 = 49729, just below PERIOD */

static void wait_us(unsigned int us) {
  unsigned int start = MTIME_LO;
  while (MTIME_LO - start < us * (CLOCK_HZ / 1000000))
    ;
}

int main(void) {
  PWM_PERIOD = CLOCK_HZ / 1000; /* clocks for 1 kHz */
  print("fade: red, green, blue\n");

  while (1) {
    for (int ch = PWM_RED; ch <= PWM_BLUE; ch++) {
      PWM_DUTY(ch) = 0;                  /* start dark */
      PWM_ENABLE = 1u << ch;             /* only this channel is on */
      for (int i = 0; i <= STEPS; i++) { /* fade in */
        PWM_DUTY(ch) = i * i; /* the eye needs a square, not a straight line */
        wait_us(STEP_US);
      }
      for (int i = STEPS; i >= 0; i--) { /* fade out */
        PWM_DUTY(ch) = i * i;
        wait_us(STEP_US);
      }
    }
  }
}
