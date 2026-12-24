"""shapes.py FILE.dg...: aliased copies in expanded sources that are read through an access value, with their types' sizes."""
import pathlib, re, sys
sizes = {}
for dg in map(pathlib.Path, sys.argv[1:]):
    for rep in dg.parent.glob("*.rep"):
        if rep in sizes:
            continue
        sizes[rep] = dict((m.group(1).lower(), m.group(2)) for m in
                          re.finditer(r"for (\S+)'(?:Object_)?Size use (\S+);", rep.read_text(errors="replace")))
every = {}
for table in sizes.values():
    every.update(table)
found = 0
for dg in map(pathlib.Path, sys.argv[1:]):
    text = dg.read_text(errors="replace")
    for m in re.finditer(r"^\s*(\w+) : aliased (constant )?([\w.]+)([^;]*);", text, re.M):
        name, constant, kind = m.group(1), m.group(2) or "", m.group(3)
        generated = re.fullmatch(r"[A-Z]\d+\w*", name) is not None
        if not generated and not constant:
            continue
        reads = len(re.findall(r"\b%s'(?:unrestricted_access|unchecked_access|access|reference)" % re.escape(name), text))
        if not reads:
            continue
        low = kind.lower().replace(".", "__")
        size = next((s for k, s in every.items() if k.replace(".", "__").endswith(low) or k.split(".")[-1] == low.split("__")[-1]), "?")
        line = text.count("\n", 0, m.start()) + 1
        print("COPY %s %s : %s%s size %s, %s reads" % (dg.name, name, constant, kind, size, reads))
        found += 1
print("%d copies in %d files" % (found, len(sys.argv) - 1))
