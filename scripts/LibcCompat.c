/* Minimal libc symbol shims for EDK2 loongarch64 builds.
 * GCC lowers large zero-initializers to memset(); EDK2 has no libc.
 * Map them to EDK2 BaseMemoryLib equivalents. */
#include <Base.h>
#include <Library/BaseMemoryLib.h>

void *memset(void *s, int c, unsigned long n)
{
    return SetMem(s, (UINTN)n, (UINT8)c);
}

void *memcpy(void *d, const void *s, unsigned long n)
{
    return CopyMem(d, (void *)s, (UINTN)n);
}

void *memmove(void *d, const void *s, unsigned long n)
{
    return CopyMem(d, (void *)s, (UINTN)n);
}

int memcmp(const void *a, const void *b, unsigned long n)
{
    return CompareMem((void *)a, (void *)b, (UINTN)n);
}
