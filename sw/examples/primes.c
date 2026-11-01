/* primes.c - the primes below 100 by trial division. The % operator needs a
 * division, which RV32I does not have, so GCC calls __modsi3 from libgcc. */
#include "runtime.h"

static int is_prime(int n)
{
    if (n < 2)
        return 0;
    for (int d = 2; d * d <= n; d++)
        if (n % d == 0)
            return 0;
    return 1;
}

int main(void)
{
    int count = 0;
    print("primes below 100:\n");
    for (int n = 2; n < 100; n++)
        if (is_prime(n)) {
            print_int(n);
            put_char(++count % 10 == 0 ? '\n' : ' ');
        }
    print("\ncount = ");
    print_int(count);
    print("\n");
    return 0;
}
