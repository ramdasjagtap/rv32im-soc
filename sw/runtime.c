/* runtime.c - print helpers, plus memset/memcpy (GCC may call these itself). */
#include "runtime.h"

void print(const char *s)
{
    while (*s)
        put_char(*s++);
}

void print_int(int n)
{
    char buf[12];
    int i = 0;
    unsigned int u = n < 0 ? -(unsigned int)n : (unsigned int)n;

    if (n < 0)
        put_char('-');
    do {                                  /* RV32I has no divide instruction: */
        buf[i++] = '0' + u % 10;          /* GCC calls __umodsi3 / __udivsi3   */
        u /= 10;                          /* from libgcc here                  */
    } while (u);
    while (i)
        put_char(buf[--i]);
}

void print_hex(unsigned int n)
{
    for (int shift = 28; shift >= 0; shift -= 4)
        put_char("0123456789abcdef"[(n >> shift) & 15]);
}

void *memset(void *dst, int c, unsigned int n)
{
    unsigned char *d = dst;
    while (n--)
        *d++ = (unsigned char)c;
    return dst;
}

void *memcpy(void *dst, const void *src, unsigned int n)
{
    unsigned char *d = dst;
    const unsigned char *s = src;
    while (n--)
        *d++ = *s++;
    return dst;
}
