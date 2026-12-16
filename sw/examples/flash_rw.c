#include "runtime.h"
#include "spi.h"

#define SECTOR 0x012000u

static void cmd_addr(unsigned int cmd, unsigned int addr) {
  spi_xfer(cmd);
  spi_xfer(addr >> 16);
  spi_xfer(addr >> 8);
  spi_xfer(addr);
}

static unsigned int flash_wait(void) {
  unsigned int polls = 0;
  SPI_CS = 0;
  spi_xfer(0x05);
  while (spi_xfer(0) & 1u)
    polls++;
  SPI_CS = 1;
  return polls;
}

static void flash_write_enable(void) {
  SPI_CS = 0;
  spi_xfer(0x06);
  SPI_CS = 1;
}

static void flash_read(unsigned int addr, unsigned char *buf, int n) {
  SPI_CS = 0;
  cmd_addr(0x03, addr);
  for (int i = 0; i < n; i++)
    buf[i] = spi_xfer(0);
  SPI_CS = 1;
}

static unsigned int flash_erase_sector(unsigned int addr) {
  flash_write_enable();
  SPI_CS = 0;
  cmd_addr(0x20, addr);
  SPI_CS = 1;
  return flash_wait();
}

static void print_bytes(const unsigned char *b, int n) {
  for (int i = 0; i < n; i++) {
    put_char(b[i] >= 32 && b[i] < 127 ? b[i] : '.');
  }
}

static unsigned int flash_program(unsigned int addr, const unsigned char *buf,
                                  int n) {
  flash_write_enable();
  SPI_CS = 0;
  cmd_addr(0x02, addr);
  for (int i = 0; i < n; i++)
    spi_xfer(buf[i]);
  SPI_CS = 1;
  return flash_wait();
}

int main(void) {
  unsigned char buf[16];
  const unsigned char msg[] = "Hello, flash!"; /* 13 characters */
  const unsigned char low[] = "hELLO";
  unsigned int polls, ff = 1;

  SPI_CTRL = SPI_MODE0 | SPI_DIV(4);

  flash_read(SECTOR, buf, 13); /* what is there now? */
  print("before: ");
  print_bytes(buf, 13);
  print("\n");

  polls = flash_erase_sector(SECTOR);
  print("erase: ");
  print_int(polls);
  print(" polls\n");
  flash_read(SECTOR, buf, 16);
  for (int i = 0; i < 16; i++)
    if (buf[i] != 0xFF)
      ff = 0; /* every byte must be 0xFF */
  print(ff ? "erased: all FF\n" : "erased: NOT all FF\n");

  polls = flash_program(SECTOR, msg, 13);
  print("program: ");
  print_int(polls);
  print(" polls\n");
  flash_read(SECTOR, buf, 13);
  print("read: ");
  print_bytes(buf, 13);
  print("\n");

  flash_program(SECTOR, low, 5); /* again, WITHOUT an erase */
  flash_read(SECTOR, buf, 13);
  print("no erase: ");
  print_bytes(buf, 13);
  print("\n");
  return 0;
}
