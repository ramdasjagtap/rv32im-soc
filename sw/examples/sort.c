/* sort.c - bubble sort: arrays, pointers, nested loops. */
#include "runtime.h"

int data[12] = {42, 7, 19, 3, 88, -5, 23, 61, 0, 15, 99, 34};

static void bubble_sort(int *a, int n)
{
    for (int i = 0; i < n - 1; i++)
        for (int j = 0; j < n - 1 - i; j++)
            if (a[j] > a[j + 1]) {
                int t = a[j];
                a[j] = a[j + 1];
                a[j + 1] = t;
            }
}

static void show(const char *label, const int *a, int n)
{
    print(label);
    for (int i = 0; i < n; i++) {
        print_int(a[i]);
        put_char(i == n - 1 ? '\n' : ' ');
    }
}

int main(void)
{
    show("before: ", data, 12);
    bubble_sort(data, 12);
    show("after:  ", data, 12);
    return 0;
}
