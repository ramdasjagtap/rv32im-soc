#include "csr.h"
#include "runtime.h"

#define PERIOD (CLOCK_HZ / 1000)

static volatile unsigned int ticks;
static unsigned long long next;

void __attribute__((interrupt("machine"))) on_timer(void) {
  next += PERIOD;
  set_mtimecmp(next);
  ticks++;
  LEDS = ticks & 1;
}

int main(void) {
  write_csr(mtvec, (unsigned int)on_timer);
  next = read_mtime() + PERIOD;
  set_mtimecmp(next);
  set_csr(mie, MIE_MTIE);
  set_csr(mstatus, MSTATUS_MIE);

  /* count something*/
  int round = 0;
  for (;;) {
    int primes = 0;
    for (int n = 2; n < 3000; n++) {
      int p = 1;
      for (int d = 2; d * d <= n; d++)
        if (n % d == 0) {
          p = 0;
          break;
        }
      primes += p;
    }
    print("round");
    print_int(round++);
    print(": ");
    print_int(primes);
    print(" primes, ticks = ");
    print_int(ticks);
    print("/n");
  }
}
