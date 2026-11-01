/* factorial.c - recursion (every call gets a stack frame) and multiplication
 * (RV32I has no multiply instruction, so a * b becomes a call to __mulsi3).
 *
 * noinline: at -O2 GCC would otherwise copy factorial() into main() and turn
 * the recursion into a loop, which is faster but hides what we want to see. */
#include "runtime.h"

__attribute__((noinline)) static int factorial(int n)
{
    if (n <= 1)
        return 1;
    return n * factorial(n - 1);
}

int main(void)
{
    for (int n = 1; n <= 10; n++) {
        print_int(n);
        print("! = ");
        print_int(factorial(n));
        print("\n");
    }
    return 0;
}
