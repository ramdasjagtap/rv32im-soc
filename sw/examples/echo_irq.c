#include "csr.h"
#include "runtime.h"

static volatile unsigned int count;
static volatile unsigned int keys;

void __attribute__((interrupt("machine"))) on_trap(void) {
  if (read_csr(mcause) == 0x8000000B) {
    int c = UART_RXDATA & 0xff;
    UART_STATUS = UART_RX_VALID;
    if (c >= 'a' && c <= 'z')
      c -= 32;
    put_char(c);
    keys++;
  }
}

int main() {
  print("echo  by interrupt\n");
  write_csr(mtvec, (unsigned int)on_trap);
  set_csr(mie, MIE_MEIE);
  set_csr(mstatus, MSTATUS_MIE);
  for (;;) {
    count++;
    if (keys == 5) {
      print("\n main loop ran");
      print_int(count);
      print("times \n");
      EXIT = 0;
    }
  }
}
