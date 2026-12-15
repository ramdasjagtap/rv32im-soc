#include "csr.h"
#include "gpio.h"
#include "runtime.h"

static volatile unsigned int count[3];
static volatile unsigned int keys;
static volatile unsigned int last_key;

void __attribute__((interrupt("machine"))) on_trap(void) {

  if (read_csr(mcause) != MCAUSE_EXT)
    return;

  if (UART_RX_VALID & UART_STATUS) {
    last_key = UART_RXDATA & 0xff;
    UART_STATUS = UART_RX_VALID;
    keys++;
  }

  unsigned int p = GPIO_IRQ_PEND;
  if (p) {
    GPIO_IRQ_PEND = p;
    for (int i = 0; i < 3; i++) {
      if (p & (1u << i))
        count[i]++;
    }
    GPIO_OUT_TGL = GPIO_LD5_B;
  }
}

int main(void) {
  GPIO_DIR = GPIO_LD5;
  GPIO_IRQ_EN = GPIO_BTNS;
  GPIO_DEBOUNCE = GPIO_BTNS;
  write_csr(mtvec, (unsigned int)on_trap);
  set_csr(mie, MIE_MEIE);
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
    print("round ");
    print_int(round);
    print(": ");
    print_int(primes);
    print(" primes, BTN1 ");
    print_int(count[0]);
    print(" BTN2 ");
    print_int(count[1]);
    print(" BTN3 ");
    print_int(count[2]);
    print(", keys ");
    print_int(keys);
    print(" last '");
    put_char(last_key ? last_key : '-');
    print("'\n");
  }
}
