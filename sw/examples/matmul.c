/* matmul.c - multiply two 8 x 8 integer matrices: C = A x B.
 *
 * 8 x 8 x 8 = 512 multiplications and as many additions: the kind of loop that
 * signal processing, graphics and neural networks are full of. Without the M
 * extension every one of those multiplications is a call to __mulsi3; with it,
 * one mul instruction.
 *
 * It prints the result matrix (compared on every CPU) and how many cycles the
 * multiplication took (a measurement, marked [cycles]). */
#include "runtime.h"

#define SIZE 8

int A[SIZE][SIZE], B[SIZE][SIZE], C[SIZE][SIZE];

__attribute__((noinline)) static void matmul(void)
{
    for (int i = 0; i < SIZE; i++)
        for (int j = 0; j < SIZE; j++) {
            int s = 0;
            for (int k = 0; k < SIZE; k++)
                s += A[i][k] * B[k][j];
            C[i][j] = s;
        }
}

int main(void)
{
    /* fill A and B with small, mixed-sign numbers (made with + and - only, so
     * that setting them up costs the same with and without M) */
    int x = 3;
    for (int i = 0; i < SIZE; i++)
        for (int j = 0; j < SIZE; j++) {
            x = x + 7;
            if (x > 20) x = x - 37;
            A[i][j] = x;
            B[j][i] = 10 - x;
        }

    unsigned int t0 = CYCLES;
    matmul();
    unsigned int t = CYCLES - t0;

    int sum = 0;
    for (int i = 0; i < SIZE; i++) {
        for (int j = 0; j < SIZE; j++) {
            print_int(C[i][j]);
            put_char(j == SIZE - 1 ? '\n' : ' ');
            sum += C[i][j];
        }
    }
    print("sum of all elements = "); print_int(sum); print("\n");
    print("matmul: "); print_int((int)t); print(" cycles for 512 multiply-adds  [cycles]\n");
    return 0;
}
