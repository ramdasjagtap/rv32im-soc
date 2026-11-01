/* sum10.c - add 10 numbers and print the result on the console. */
#include "runtime.h"

int numbers[10] = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};

int main(void)
{
    int sum = 0;
    for (int i = 0; i < 10; i++)
        sum += numbers[i];

    print("sum of 1..10 = ");
    print_int(sum);
    print("\n");
    return 0;
}
