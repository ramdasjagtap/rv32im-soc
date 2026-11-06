#include "runtime.h"

int main(void) {
  int sum = 0;
  print("sum of 10 number\n");
  for (int j = 0; j <= 10; j++) {
    sum += j;
  }
  print_int(sum);
  put_char(' ');
  return 0;
}
