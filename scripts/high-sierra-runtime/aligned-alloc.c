/* SPDX-License-Identifier: Apache-2.0 */
#define _POSIX_C_SOURCE 200112L
#include <errno.h>
#include <stddef.h>
#include <stdlib.h>
#if defined(__APPLE__) && defined(__x86_64__)
__attribute__((visibility("hidden"))) void *ncode_aligned_alloc(size_t, size_t) __asm__("_aligned_alloc");
#elif !defined(NCODE_RUNTIME_TEST)
#error Only for Intel macOS or the test harness
#endif
void *ncode_aligned_alloc(size_t alignment, size_t size) {
    if (!alignment || (alignment & (alignment - 1)) || size % alignment) {
        errno = EINVAL;
        return NULL;
    }
    const int saved_errno = errno;
    size_t actual = alignment < sizeof(void *) ? sizeof(void *) : alignment;
    void *p = NULL;
    int error = posix_memalign(&p, actual, size);
    if (error) {
        errno = error;
        return NULL;
    }
    errno = saved_errno;
    return p;
}
