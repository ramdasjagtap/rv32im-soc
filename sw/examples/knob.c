#include "adc.h"
#include "csr.h"
#include "pwm.h"
#include "runtime.h"

#ifndef PRINT_MS
#define PRINT_MS 500
#endif

static unsigned int read_a0(void) {
  unsigned int sum = 0;
  for (int i = 0; i < 16; i++) {
    ADC_STATUS = ADC_STATUS | ADC_NEW;
    while ((!ADC_STATUS & ADC_NEW))
      ;
    sum += ADC_A(0);
  }
  return sum / 16;
}

static void print_2(int n) {
  print_int(n / 100);
  put_char('.');
  if (n % 100 < 10)
    put_char('0');
  print_int(n % 100);
}

int main(void) {
  unsigned int last = MTIME_LO;

  print("turn the knob\n");
  PWM_DUTY(PWM_RED) = 0;
  PWM_ENABLE = 1u << PWM_RED;

  while (1) {
    unsigned int a = read_a0();
    PWM_DUTY(PWM_RED) = a * PWM_PERIOD / 4096;
    if (MTIME_LO - last >= PRINT_MS * (CLOCK_HZ / 1000)) {
      last = MTIME_LO;
      int t = (int)(ADC_TEMP * 50398 / 4096) - 27315;

      print("A0 ");
      print_int(a * 3300 / 4096);
      print("mV chip ");
      print_2(t);
      print("C\n");
    }
  }
}
