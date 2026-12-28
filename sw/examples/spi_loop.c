#include "csr.h"
#include "dma.h"
#include "intc.h"
#include "runtime.h"
#include "spi.h"

static const char text[] = "DMA prints this line while the CPU counts.\n";
static volatile unsigned char buf[10];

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
  static const unsigned char out[4] = {0x55, 0xA5, 0x00, 0xC3};

  SPI_CTRL = SPI_MODE0 | SPI_DIV(4);
  SPI_CS = 0;

  for (int i = 0; i < 4; i++) {
    print_hex(spi_xfer(out[i]));
    put_char(' ');
  }
  print("\n");

  for (int i = 0; i < 10; i++) {
    buf[i] = 0xAA;
  }
  DMA_RAM = (unsigned int)buf;
  DMA_DEV = (unsigned int)&SPI_DATA;
  DMA_COUNT = 8;
  DMA_STATUS = DMA_DONE;
  DMA_CTRL = DMA_START | DMA_TO_RAM | DMA_KICK | DMA_SPI;

  while (!(DMA_STATUS & DMA_DONE))
    ;

  for (int i = 0; i < 10; i++) {
    print_hex(buf[i]);
    put_char(' ');
  }

  /*
  set_csr(mtvec, (unsigned int)on_trap);
  INTC_ENABLE = INTC_BIT(IRQ_DMA);
  set_csr(mie, MIE_MEIE);
  set_csr(mstatus, MSTATUS_MIE);
*/

  print("\n");
  SPI_CS = 1;
  return 0;
}
