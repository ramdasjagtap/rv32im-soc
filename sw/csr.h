// clang-format off: the register tables and comments in this file are lined up by hand
/* csr.h - CSRs, the timer and interrupts from C (step 9d).
 *
 * Include it next to runtime.h. Programs that include csr.h use traps, so `make c`
 * skips them (the single-cycle reference has no CSRs). Run them with
 *   make fpga-sim PROG=<name>      on fpga_top in simulation (prints the UART, shows led[3])
 *   make load PROG=<name>          on the board, through the bootloader
 *
 * The compiler needs the Zicsr extension for csrr/csrw: sw/build.sh adds _zicsr to MARCH.
 */
#ifndef CSR_H
#define CSR_H

/* ---- CSR access: the name is pasted into the instruction, e.g. read_csr(mcause) ---- */
#define read_csr(csr) ({ unsigned int __v; \
    __asm__ volatile ("csrr %0, " #csr : "=r"(__v)); __v; })
#define write_csr(csr, val) __asm__ volatile ("csrw " #csr ", %0" :: "rK"(val))
#define set_csr(csr, bits)  __asm__ volatile ("csrs " #csr ", %0" :: "rK"(bits))
#define clear_csr(csr, bits) __asm__ volatile ("csrc " #csr ", %0" :: "rK"(bits))

/* ---- bits ---- */
#define MSTATUS_MIE   (1u << 3)    /* mstatus: global interrupt enable          */
#define MIE_MTIE      (1u << 7)    /* mie: the timer may interrupt              */
#define MIE_MEIE      (1u << 11)   /* mie: the external (UART) line, step 9e     */
#define MCAUSE_INT    0x80000000u  /* mcause bit 31: it was an interrupt         */
#define MCAUSE_TIMER  0x80000007u  /* mcause for the machine timer interrupt     */
#define MCAUSE_UART   0x8000000Bu  /* mcause for the external (UART rx) interrupt */
#define MCAUSE_EXT    0x8000000Bu  /* the same: since step 10b the UART AND the GPIO share it */

/* ---- the timer, code/timer.v at 0x1000_2000 ---- */
#define MTIME_LO     (*(volatile unsigned int *)0x10002000)
#define MTIME_HI     (*(volatile unsigned int *)0x10002004)
#define MTIMECMP_LO  (*(volatile unsigned int *)0x10002008)
#define MTIMECMP_HI  (*(volatile unsigned int *)0x1000200C)

/* ---- LEDS: a register in fpga/fpga_top.v on the io port, bit 0 -> led[3] (LD3) ---- */
#define LEDS         (*(volatile unsigned int *)0x1000000C)

/* the clock of the soc on the board: 50 MHz, so mtime counts 50,000,000 per second */
#define CLOCK_HZ     50000000u

/* the 64-bit mtime, read safely in two halves (the high half may tick between the reads) */
static inline unsigned long long read_mtime(void)
{
    unsigned int hi, lo;
    do {
        hi = MTIME_HI;
        lo = MTIME_LO;
    } while (hi != MTIME_HI);
    return ((unsigned long long)hi << 32) | lo;
}

/* set the 64-bit alarm without a false interrupt in between (course 5, lesson 5 at 06:19):
 * high half all ones first (alarm far away), then the low half, then the real high half */
static inline void set_mtimecmp(unsigned long long t)
{
    MTIMECMP_HI = 0xFFFFFFFFu;
    MTIMECMP_LO = (unsigned int)t;
    MTIMECMP_HI = (unsigned int)(t >> 32);
}

#endif
