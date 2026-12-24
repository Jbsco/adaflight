/* Preloaded into a proof run. In the prover server, each new prover has a process group of its own when fork
   returns, so the group exists before the server can signal it. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <string.h>
#include <sys/types.h>
#include <unistd.h>

pid_t fork(void)
{
    static pid_t (*next_fork)(void);
    pid_t pid;

    if (next_fork == NULL) {
        next_fork = (pid_t (*)(void)) dlsym(RTLD_NEXT, "fork");
    }
    pid = next_fork();
    if (pid > 0 && strcmp(program_invocation_short_name, "why3server") == 0) {
        int saved = errno;

        setpgid(pid, pid);
        errno = saved;
    }
    return pid;
}
