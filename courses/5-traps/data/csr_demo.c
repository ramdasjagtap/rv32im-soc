volatile unsigned int ticks;

static inline unsigned int read_cycle(void) {
    unsigned int c;
    asm volatile ("csrr %0, mcycle" : "=r"(c));
    return c;
}

void __attribute__((interrupt("machine"))) trap_handler(void) {
    ticks = ticks + 1;
}

unsigned int demo(void) {
    asm volatile ("csrw mtvec, %0" :: "r"(trap_handler));
    asm volatile ("csrs mie, %0" :: "r"(1u << 7));
    asm volatile ("csrsi mstatus, 8");
    asm volatile ("ecall");
    return read_cycle();
}
