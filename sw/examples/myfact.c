#include "runtime.h"

int main(void) {
  unsigned int t0 = CYCLES;

  int n = 12;
  int fact = 1;

  for (int i = 1; i <= n; i++) {
    fact = fact * i;
    print(" ");
  }

  print_int(fact);
  print("\n");

  unsigned int t = CYCLES - t0;

  print("Cycles taken: ");
  print_int(t);
  print("[cycles]\n");

  return fact;
}
