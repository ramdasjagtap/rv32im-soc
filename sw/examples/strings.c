/* strings.c - text: string constants (.rodata), a global buffer (.data),
 * and walking through characters with pointers. */
#include "runtime.h"

char message[] = "pipelined risc-v";       /* .data: can be changed */

static int length(const char *s)
{
    int n = 0;
    while (s[n])
        n++;
    return n;
}

static void to_upper(char *s)
{
    for (; *s; s++)
        if (*s >= 'a' && *s <= 'z')
            *s -= 'a' - 'A';
}

static void reverse(char *s)
{
    for (int i = 0, j = length(s) - 1; i < j; i++, j--) {
        char t = s[i];
        s[i] = s[j];
        s[j] = t;
    }
}

int main(void)
{
    print("text:     ");  print(message);  print("\n");
    print("length:   ");  print_int(length(message));  print("\n");
    to_upper(message);
    print("upper:    ");  print(message);  print("\n");
    reverse(message);
    print("reversed: ");  print(message);  print("\n");
    return 0;
}
