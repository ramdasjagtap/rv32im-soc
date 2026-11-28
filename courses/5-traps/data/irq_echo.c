#include "runtime.h"

volatile unsigned int work;     /* main's counter: real work done while waiting */

void __attribute__((interrupt("machine"))) on_uart(void)
{
    int c = UART_RXDATA & 0xff;
    UART_STATUS = UART_RX_VALID;          /* clear rx_valid: the interrupt line drops */
    if (c >= 'a' && c <= 'z')
        c = c - 32;
    UART_TXDATA = c;
}

int main(void)
{
    asm volatile ("csrw mtvec, %0" :: "r"(on_uart));
    asm volatile ("csrs mie, %0"   :: "r"(1u << 11));   /* MEIE: the UART line */
    asm volatile ("csrsi mstatus, 8");                  /* MIE: interrupts on   */
    for (;;)
        work++;
}
