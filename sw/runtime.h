/* runtime.h - the smallest possible "C library" for the RV32I CPU.
 *
 * There is no operating system and no printf. The CPU talks to the outside
 * world through memory-mapped I/O (MMIO): three addresses that are not memory.
 */
#ifndef RUNTIME_H
#define RUNTIME_H

#define CONSOLE (*(volatile unsigned int *)0x10000000)   /* write a character      */
#define EXIT    (*(volatile unsigned int *)0x10000004)   /* write: stop, with code */
#define CYCLES  (*(volatile unsigned int *)0x10000008)   /* read: clock cycles     */

static inline void put_char(char c) { CONSOLE = (unsigned char)c; }

void print(const char *s);          /* a string                 */
void print_int(int n);              /* a signed decimal number  */
void print_hex(unsigned int n);     /* 8 hex digits             */

#endif
