// Minimal runtime for the bare-metal run (no OS, no CSRs, no I/O).
#include <stddef.h>
#define MARKER (*(volatile int *)0x001FFF00)   /* testbench watches stores here */
void setStats(int enable) { MARKER = enable ? 1 : 2; }
int printf(const char *f, ...) { (void)f; return 0; }
char *strcpy(char *d, const char *s) { char *r = d; while ((*d++ = *s++)) ; return r; }
int strcmp(const char *a, const char *b) { while (*a && *a == *b) { a++; b++; } return (unsigned char)*a - (unsigned char)*b; }
void *memcpy(void *d, const void *s, size_t n) { char *p = d; const char *q = s; while (n--) *p++ = *q++; return d; }
void *memset(void *d, int c, size_t n) { char *p = d; while (n--) *p++ = (char)c; return d; }
