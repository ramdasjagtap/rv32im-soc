#define UART_TXDATA (*(volatile unsigned int *)0x10001000)
#define UART_STATUS (*(volatile unsigned int *)0x10001004)
#define UART_RXDATA (*(volatile unsigned int *)0x10001008)
#define PROG_START 0x200
volatile unsigned int *p = (volatile unsigned int *)PROG_START;
// receive one byte
static unsigned int getc(unsigned int *sum) {
  while (!(UART_STATUS & 2))
    ;
  unsigned int c = UART_RXDATA & 0xff;
  UART_STATUS = (1 << 1);
  *sum += c;
  return c;
}

// send one byte
static void putc(unsigned int c) {
  while (UART_STATUS & 1)
    ;
  UART_TXDATA = c;
}

// receive a 32 bit word, lowest byte first
static unsigned int get32(unsigned int *sum) {
  unsigned int w = 0;
  for (int i = 0; i < 32; i += 8) {
    w |= getc(sum) << i;
  }
  return w;
}

// main
void main(void) {
  for (;;) {
    unsigned int sum = 0;
    while (getc(&sum) != 0x55)
      ;
    sum = 0;

    unsigned int n = get32(&sum);
    volatile unsigned int *p = (volatile unsigned int *)PROG_START;
    while (n--) {
      *p++ = get32(&sum);
    }
    n = get32(&sum);

    volatile unsigned char *q =
        (volatile unsigned char *)0x00010000; // start of dmem
    while (n--) {
      *q++ = getc(&sum);
    }

    unsigned int mine = sum & 0xff;
    if (getc(&sum) == mine) {
      putc('K');
      ((void (*)(void))PROG_START)(); // jump to the program
    }
    putc('E');
  }
}
