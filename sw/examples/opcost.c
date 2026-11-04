/* opcost.c - what does one operation cost? Measured with the CYCLES register.
 *
 * Each test runs the same loop N times: load two numbers, do ONE operation,
 * store the result. The loads and the store go through `volatile`, so the
 * compiler cannot move the work out of the loop or skip it.
 *
 * The "add" loop is the baseline. The extra cycles of the other loops, divided
 * by N, are what one multiply, divide or remainder really costs:
 *   built with -march=rv32i   a call into libgcc (__mulsi3, __divsi3, ...)
 *   built with -march=rv32im  one instruction (and the divider stall for / and %)
 *
 * Lines with "[cycles]" are measurements: run_c.sh shows them but does not
 * compare them, because the single-cycle CPU and the pipeline differ there. */
#include "runtime.h"

#define N 64

volatile int va = 1234567, vb = 89;   /* volatile: read from memory every time */
volatile int sink;                    /* volatile: written to memory every time */

static void report(const char *name, unsigned int cyc, unsigned int base)
{
    print(name);
    print_int((int)(cyc / N));
    print(" cycles per loop, ");
    print_int(((int)cyc - (int)base) / N);     /* can be 0: then it costs the same as add */
    print(" more than add  [cycles]\n");
}

int main(void)
{
    unsigned int t0, t_add, t_mul, t_div, t_rem;

    t0 = CYCLES;
    for (int i = 0; i < N; i++) sink = va + vb;
    t_add = CYCLES - t0;

    t0 = CYCLES;
    for (int i = 0; i < N; i++) sink = va * vb;
    t_mul = CYCLES - t0;

    t0 = CYCLES;
    for (int i = 0; i < N; i++) sink = va / vb;
    t_div = CYCLES - t0;

    t0 = CYCLES;
    for (int i = 0; i < N; i++) sink = va % vb;
    t_rem = CYCLES - t0;

    print("one operation inside a loop, 64 times:\n");
    print("add: "); print_int((int)(t_add / N)); print(" cycles per loop  [cycles]\n");
    report("mul: ", t_mul, t_add);
    report("div: ", t_div, t_add);
    report("rem: ", t_rem, t_add);

    /* the results themselves are the same on every CPU, so they are compared */
    print("1234567 * 89 = "); print_int(va * vb); print("\n");
    print("1234567 / 89 = "); print_int(va / vb); print("\n");
    print("1234567 % 89 = "); print_int(va % vb); print("\n");
    return 0;
}
