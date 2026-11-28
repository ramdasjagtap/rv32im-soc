#include "runtime.h"

int main(void) {

  print("second example \n");
  for (;;) {
    int c = get_char();
    if (c >= 'a' && c <= 'z')
      c = c - 32;
    put_char(c);
  }

  return 0;
}
