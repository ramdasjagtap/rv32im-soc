void on_key(int c);
void __attribute__((interrupt("machine"))) uart_handler(void) {
    on_key(*(volatile unsigned int *)0x10001008 & 0xff);
    *(volatile unsigned int *)0x10001004 = 2;
}
