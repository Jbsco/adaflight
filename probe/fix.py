import sys

path = sys.argv[1]
text = open(path).read()
old = "  if (pid > 0) {\n    free(unix_argv);\n"
new = "  if (pid > 0) {\n    setpgid(pid, pid);\n    free(unix_argv);\n"
assert text.count(old) == 1, text.count(old)
open(path, "w").write(text.replace(old, new))
