/* SPDX-License-Identifier: Apache-2.0 */
#include <assert.h>
#include <errno.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>
extern void *ncode_aligned_alloc(size_t, size_t);
static void probe(size_t n) {
    uintptr_t ax = n, cx = 0x5123746512345678ULL;
    __asm__ volatile ("call ncode_test_stack_probe" : "+a"(ax), "+c"(cx) : : "cc", "memory");
    assert(ax == n && cx == 0x5123746512345678ULL);
}
int main(void) {
    const size_t sizes[] = {0, 1, 7, 4095, 4096, 4097, 8192, 12289, 65536};
    for (size_t i = 0; i < sizeof(sizes) / sizeof(*sizes); i++) probe(sizes[i]);
    for (size_t a = 1; a <= 65536; a *= 2) {
        errno = EDOM;
        void *p = ncode_aligned_alloc(a, a * 2); assert(p);
        assert(errno == EDOM && (uintptr_t)p % a == 0);
        ((unsigned char *)p)[a * 2 - 1] = 128; free(p);
    }
    errno = 0; assert(!ncode_aligned_alloc(0, 4) && errno == EINVAL);
    errno = 0; assert(!ncode_aligned_alloc(3, 12) && errno == EINVAL);
    errno = 0; assert(!ncode_aligned_alloc(16, 5) && errno == EINVAL);
    free(ncode_aligned_alloc(64, 0));
    pid_t pid = fork(); assert(pid >= 0);
    if (!pid) {
        struct rlimit zero = {0, 0}; assert(setrlimit(RLIMIT_CORE, &zero) == 0);
        struct rlimit stack = {262144, 262144}; assert(setrlimit(RLIMIT_STACK, &stack) == 0);
        probe(8 * 1024 * 1024); _exit(70);
    }
    int status=0; assert(waitpid(pid, &status, 0) == pid);
    assert(WIFSIGNALED(status) && WTERMSIG(status) == SIGSEGV);
    return 0;
}
