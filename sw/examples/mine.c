#include "runtime.h"

int main(void) {
  print("Hello from my CPU!\n");
  for (int i = 1; i <= 10; i++) {
    print_int(i * i);
    put_char(' ');
  }
  put_char('\n');
  return 0;
}
