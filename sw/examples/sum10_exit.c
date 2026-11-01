/* sum10_exit.c - the smallest useful C program: add 10 numbers and hand the
 * answer back as the exit code (crt0.S writes it to the EXIT register). */
int numbers[10] = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10};

int main(void)
{
    int sum = 0;
    for (int i = 0; i < 10; i++)
        sum += numbers[i];
    return sum;                     /* exit code 55 */
}
