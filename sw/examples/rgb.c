#include "gpio.h"
#include "runtime.h"

int main(void) {
  GPIO_DIR = GPIO_LD4 | GPIO_LD5;

  unsigned int last_sw = 0xFFFFFFFFu;
  unsigned int last_btn = 0;

  for (;;) {
    unsigned int in = GPIO_IN;
    unsigned int s = (in & GPIO_SWS) >> 3;
    unsigned int b = in & GPIO_BTNS;

    if (s != last_sw) {
      unsigned int col = (s == 0)   ? GPIO_LD4_R
                         : (s == 1) ? GPIO_LD4_G
                         : (s == 2) ? GPIO_LD4_B
                                    : GPIO_LD4;
      GPIO_OUT = (GPIO_OUT & ~GPIO_LD4) | col;
      print("switches ");
      print_int(s);
      print("\n");
      last_sw = s;
    }

    unsigned int pressed = b & ~last_btn;
    if (pressed) {
      print("button ");
      print_int(pressed & GPIO_BTN1 ? 1 : pressed & GPIO_BTN2 ? 2 : 3);
      print(" pressed\n");
      GPIO_OUT ^= GPIO_LD5_B;
    }
    last_btn = b;
  }
}
