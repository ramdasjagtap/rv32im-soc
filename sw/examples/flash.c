#include "runtime.h"
#include "spi.h"

static unsigned int read_id(void) {
  unsigned int id;
  SPI_CS = 0;
  spi_xfer(0x9F);
  id = spi_xfer(0) << 16;
  id |= spi_xfer(0) << 8;
  id |= spi_xfer(0);
  SPI_CS = 1;
  return id;
}

int main(void) {

  unsigned int id0, id3;
  SPI_CTRL = SPI_MODE0 | SPI_DIV(4);
  id0 = read_id();
  print("mode 0: JEDEC ID ");
  print_hex(id0);
  print("\n");

  SPI_CTRL = SPI_MODE3 | SPI_DIV(4);
  id3 = read_id();
  print("mode 3: JEDEC ID ");
  print_hex(id3);
  print("\n");

  if (id0 == 0xEF4017 && id3 == 0xEF4017)
    print("W25Q64 found \n");
  else
    print("no W25Q64 \n");
  return 0;
}
