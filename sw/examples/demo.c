#include "csr.h"
#include "runtime.h"

#ifndef TICK_MS
#define TICK_MS 1
#endif
#define PERIOD (CLOCK_HZ / 1000 * TICK_MS)

static volatile unsigned int ticks, keys;
static unsigned long long next;

void __attribute__((interrupt("machine"))) on_trap(void) {
  unsigned int cause = read_csr(mcause);
  if (cause == MCAUSE_UART) {
    int c = UART_RXDATA & 0xff;
    UART_STATUS = UART_RX_VALID;
    if (c >= 'a' && c <= 'z')
      c -= 32;
    put_char(c);
    keys++;
  } else if (cause == MCAUSE_TIMER) {
    next += PERIOD;
    set_mtimecmp(next);
    ticks++;
    LEDS = ticks & 1;
  }
}

static void out(char c) {
  for (;;) {
    while (UART_STATUS & UART_TX_BUSY)
      ;
    clear_csr(mstatus, MSTATUS_MIE);
    if (!(UART_STATUS & UART_TX_BUSY))
      break;
    set_csr(mstatus, MSTATUS_MIE);
  }
  UART_TXDATA = c;
  set_csr(mstatus, MSTATUS_MIE);
}

static void say(const char *s) {
  while (*s)
    out(*s++);
}
static void say_int(unsigned int n) {
  char b[12];
  int i = 0;
  do {
    b[i++] = '0' + n % 10;
    n /= 10;
  } while (n);
  while (i)
    out(b[--i]);
}

int main(void) {
  write_csr(mtvec, (unsigned int)on_trap);
  next = read_mtime() + PERIOD;
  set_mtimecmp(next);
  set_csr(mie, MIE_MEIE | MIE_MTIE);
  set_csr(mstatus, MSTATUS_MIE);
  for (unsigned int round = 0;; round++) {
    int primes = 0;
    for (int n = 2; n < 1000; n++) {
      int p = 1;
      for (int d = 2; d * d <= n; d++) {
        if (n % d == 0) {
          p = 0;
          break;
        }
      }
      primes += p;
    }
    say("round ");
    say_int(round);
    say(": ");
    say_int(primes);
    say(" primes, ticks ");
    say_int(ticks);
    say(", keys ");
    say_int(keys);
    say("\n");
  }
}
