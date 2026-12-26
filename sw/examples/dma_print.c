#include "csr.h"
#include "dma.h"
#include "intc.h"
#include "runtime.h"

static const char text[] = "DMA prints this line while the CPU counts.\n";

static volatile unsigned int done;

static void dma_send(const char *s, unsigned int n) {
  done = 0;
  DMA_RAM = (unsigned int)s;
  DMA_DEV = (unsigned int)&UART_TXDATA;
  DMA_COUNT = n;
  DMA_CTRL = DMA_START | DMA_IE | DMA_UART;
}

void __attribute__((interrupt("machine"))) on_trap(void) {
  if (INTC_CLAIM == IRQ_DMA) {
    DMA_STATUS = DMA_DONE;
    done = 1;
  }
}

int main(void) {
  unsigned int n = sizeof(text) - 1;
  unsigned int loops = 0, t0, clocks;

  write_csr(mtvec, (unsigned int)on_trap);
  INTC_ENABLE = INTC_BIT(IRQ_DMA);
  set_csr(mie, MIE_MEIE);
  set_csr(mstatus, MSTATUS_MIE);

  t0 = MTIME_LO;
  dma_send(text, n);
  while (!done)
    loops++;
  clocks = MTIME_LO - t0;

  print("bytes: ");
  print_int(n);
  print(" clocks: ");
  print_int(clocks);
  print(" loops: ");
  print_int(loops);
  print("\n");
  return 0;
}
