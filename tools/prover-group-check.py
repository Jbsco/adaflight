#!/usr/bin/env python3
"""Check the prover group library against a model of how the prover server starts and stops a prover: the
model forks a child that makes its own process group after a delay, and signals that group at once. Without the
library the signal finds no group and the child runs on. With it, under the server's program name, the child ends.
Under any other program name the library changes nothing. Linux only, since the library relies on LD_PRELOAD.
Usage: prover-group-check.py."""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

MODEL = r"""
#define _GNU_SOURCE
#include <signal.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    int delay_us = argc > 1 ? atoi(argv[1]) : 0;
    int status = 0;
    pid_t pid = fork();

    if (pid < 0) return 2;
    if (pid == 0) {
        if (delay_us > 0) usleep(delay_us);
        setpgid(0, 0);
        execlp("sleep", "sleep", "30", (char *) NULL);
        _exit(127);
    }
    kill(-pid, SIGKILL);
    for (int tries = 0; tries < 150; tries++) {
        if (waitpid(pid, &status, WNOHANG) == pid) return 0;
        usleep(10000);
    }
    kill(pid, SIGKILL);
    waitpid(pid, &status, 0);
    return 1;
}
"""

tools = pathlib.Path(__file__).resolve().parent
if not sys.platform.startswith("linux") or shutil.which("cc") is None:
    print("prover-group-check: no Linux host with a C compiler - skipped")
    sys.exit(0)
failures = 0
with tempfile.TemporaryDirectory() as folder:
    folder = pathlib.Path(folder)
    (folder / "model.c").write_text(MODEL)
    library = folder / "prover-group.so"
    subprocess.run(["cc", "-O2", "-shared", "-fPIC", "-o", library, tools / "prover-group.c", "-ldl"], check=True)
    for name in ("why3server", "other"):
        subprocess.run(["cc", "-O2", "-o", folder / name, folder / "model.c"], check=True)
    # Program, preloaded or not, the child's delay in microseconds, whether the child ends.
    cases = [("why3server", False, 1000000, False),
             ("why3server", True, 0, True),
             ("why3server", True, 1000000, True),
             ("other", True, 1000000, False)]
    for name, preload, delay, ends in cases:
        env = dict(os.environ)
        env.pop("LD_PRELOAD", None)
        if preload:
            env["LD_PRELOAD"] = str(library)
        status = subprocess.run([folder / name, str(delay)], env=env).returncode
        if status != (0 if ends else 1):
            failures += 1
            outcome = {0: "child ended", 1: "child ran on"}.get(status, f"model returned {status}")
            print(f"prover-group-check: {name}, library {'preloaded' if preload else 'absent'}, delay {delay} us: "
                  f"{outcome}, expected child {'ended' if ends else 'ran on'}")
if failures:
    sys.exit(1)
print("prover-group-check: ok")
