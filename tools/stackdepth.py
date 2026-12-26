#!/usr/bin/env python3
"""Check that an STM32 image's deepest call paths fit its main stack and its interrupt stack.

usage: stackdepth.py <elf> [--paths N]

Runs in the crate directory with the ARM toolchain on the path. A function's frame is the sum of its pushes and of
constants it subtracts from the stack pointer. A call is a branch to another function, through a long branch veneer
where the linker placed one. The run-time library's start calls each entry of .init_array.

Each path must leave MARGIN bytes for an interrupt's exception frame and frames sized at run time. Three paths are
checked in a packed image and the first of them in any other:

- start through main, within the whole stack
- unpacking, within the stack above its model
- elaboration, within the stack above the boot code

Calls through registers and frames sized at run time count as nothing and are listed with each path. A path stops at
a function it already passed through. With --paths N the start's check also lists up to N - 1 further paths, each one
the deepest path that avoids the largest frame of every path listed before it.

Interrupt handlers run on the run-time library's interrupt stack, one stack for every nested handler. The handlers
are procedures that board crates' sources attach in protected objects, at their objects' priorities. The worst case
is a context switch interrupted by a handler of each priority in turn and then by the library's alarm. Each level
costs its entry code and its deepest path. Each level above the first also costs an exception frame, extended where
the level below uses floating point. That sum must leave INTERRUPT_MARGIN bytes.

A handler's call through a register must be one the check can follow: a callback registered through a call that
REGISTRATIONS names. A callback with no function of its name in the image is never registered there, so it adds no
callee. The alarm calls a timing event's handler through a register too, so sources that use timing events fail.

External interrupt lines enter the image at LINE_ENTRY. It calls a direct line's callback itself and enters the
library for any other line, so it is a handler of its own and part of those lines' entry code. UARTs and the motors'
DMA streams enter the image at the entries of DIRECT. The library does not know that a direct callback or one of these
entries runs, so the check fails where one can reach library code.
"""
import re
import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from featuregen import UNPACK_SCRATCH  # noqa: E402

MARGIN = 1024
INTERRUPT_MARGIN = 256
# An exception frame with its alignment word, without and with floating point state.
BASIC_FRAME, EXTENDED_FRAME = 36, 108
# The run-time library's interrupt priorities, 241 to 255.
PRIORITIES = 15
SWITCH, ALARM = "__gnat_pend_sv_trap", "system__bb__time__alarm_handler"
WRAPPER = "system__bb__interrupts__interrupt_wrapper"
IRQ_ENTRY = ("__gnat_irq_trap", "system__bb__board_support__interrupt_handler", WRAPPER)
TICK_ENTRY = ("__gnat_sys_tick_trap", "system__bb__board_support__timer_interrupt_handler", WRAPPER)
# The external interrupt lines' entry, and the package whose handlers and callbacks it serves.
LINE_ENTRY, LINE_PACKAGE = "adaflight_exti_trap", "adaflight__stm32__exti_dispatch__"
LINE_REGISTRATION = "EXTI_Dispatch.Register"
# Each package whose interrupts enter the image itself, with its entries. They run at its protected object's priority.
DIRECT = {"adaflight__stm32__usart__": tuple(f"adaflight_uart{n}_trap" for n in range(1, 7)),
          "adaflight__stm32__motors__": ("adaflight_motor_trap",)}
DIRECT_ENTRIES = tuple(entry for entries in DIRECT.values() for entry in entries)
LAST_CHANCE = "__gnat_last_chance_handler"
# A registration call in the sources, and the prefix of the functions that call what it registered.
REGISTRATIONS = ((LINE_REGISTRATION, (LINE_PACKAGE, LINE_ENTRY)),
                 ("ELRS_Timer.Init", "adaflight__stm32__elrs_timer__"),
                 ("RX_SPI_Device.Set_Edge_Handler", "adaflight__stm32__rx_spi_device__"),
                 ("Timer_Dispatch.Register", "adaflight__stm32__timer_dispatch__"))
PROTECTED = re.compile(r"^[ \t]*protected (?:type )?(\w+)\s+with\s+Interrupt_Priority\s*=>\s*([^,\n]+?)\s*"
                       r"(?:,[^\n]*)?\s+is\n"
                       r"(.*?)^[ \t]*end \1;", re.M | re.S)
ATTACH = re.compile(r"procedure\s+(\w+)\s+with\s+Attach_Handler\s*=>")
START, INIT, ELABORATION = "_start_rom", "__libc_init_array", "adainit"
BRANCH = re.compile(r"(?:bl|blx|b)(?:eq|ne|cs|cc|hs|lo|mi|pl|vs|vc|hi|ls|ge|lt|gt|le)?(?:\.[wn])?|cbn?z")


def run(*args) -> str:
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def registers(text: str) -> tuple:
    """The number of registers a register list names, and their size in bytes."""
    n, size = 0, 4
    for part in text.strip("{} ").split(","):
        r = re.match(r"\s*([a-z]+)(\d+)-[a-z]+(\d+)", part)
        n += int(r.group(3)) - int(r.group(2)) + 1 if r else 1
        size = 8 if part.strip().startswith("d") else size
    return n, size


def graph(elf: Path) -> tuple:
    """Each function's frame, callees, calls through registers and frames sized at run time, and whether it has a
    floating point instruction."""
    frame, calls, indirect, dynamic, floating, at = {}, {}, {}, {}, {}, {}
    name, veneer = None, False
    for line in run("arm-eabi-objdump", "-d", str(elf)).splitlines():
        m = re.match(r"([0-9a-f]{8}) <(.+)>:$", line)
        if m:
            name, veneer = m.group(2), False
            at[int(m.group(1), 16)] = name
            frame[name], calls[name], indirect[name], dynamic[name], floating[name] = 0, set(), 0, 0, False
            continue
        m = re.match(r"\s*[0-9a-f]+:\t[0-9a-f ]+\t(\S+)\t?([^@]*)", line)
        if name is None or not m:
            continue
        op, args = m.group(1), m.group(2).strip()
        floating[name] = floating[name] or op.startswith("v")
        if op in ("push", "push.w") or op in ("stmdb", "stmdb.w") and args.startswith("sp!"):
            frame[name] += 4 * registers(args.split(",", 1)[1] if op.startswith("stmdb") else args)[0]
        elif op in ("vpush", "vstmdb") and (op == "vpush" or args.startswith("sp!")):
            n, size = registers(args.split(",", 1)[1] if op == "vstmdb" else args)
            frame[name] += n * size
        elif re.fullmatch(r"str(?:\.w)?", op) and re.search(r"\[sp, #-(\d+)\]!$", args):
            frame[name] += int(re.search(r"#-(\d+)", args).group(1))
        elif re.fullmatch(r"sub(?:\.w|w)?", op) and re.match(r"sp, (?:sp, )?#\d+", args):
            frame[name] += int(re.search(r"#(\d+)", args).group(1))
        elif re.fullmatch(r"sub(?:\.w)?", op) and re.match(r"sp, (?:sp, )?(?:r\d+|ip|sl|fp)$", args):
            dynamic[name] += 1
        elif op == "ldr.w" and args == "pc, [pc]":
            veneer = True
        elif op == ".word" and veneer:
            calls[name].add(int(args, 16) & ~1)
            veneer = False
        elif op in ("blx", "bx") and re.fullmatch(r"r\d+|ip", args):
            indirect[name] += 1
        elif BRANCH.fullmatch(op):
            t = re.search(r"\b([0-9a-f]+) <([^>+]+)", args)
            if t and t.group(2) != name:
                calls[name].add(t.group(2))
    for f in calls:
        calls[f] = {at.get(c, "") if isinstance(c, int) else c for c in calls[f]} - {""}
    dump = run("arm-eabi-objdump", "-s", "-j", ".init_array", str(elf))
    for words in re.findall(r"^ [0-9a-f]+ ((?:[0-9a-f]{8} ?){1,4})", dump, re.M):
        for w in words.split():
            calls.setdefault(INIT, set()).add(at.get(int.from_bytes(bytes.fromhex(w), "little") & ~1, ""))
    calls.get(INIT, set()).discard("")
    return frame, calls, indirect, dynamic, floating


def deepest(root: str, frame: dict, calls: dict, avoid: frozenset = frozenset()) -> list:
    """The deepest path from root, by the sum of its frames, through no function in avoid."""
    memo = {}

    def walk(f: str, path: frozenset) -> list:
        if f in memo:
            return memo[f]
        best = []
        for g in sorted(calls.get(f, ())):
            if g not in path and g not in avoid:
                p = walk(g, path | {g})
                if sum(frame.get(h, 0) for h in p) > sum(frame.get(h, 0) for h in best):
                    best = p
        memo[f] = [f] + best
        return memo[f]

    return walk(root, frozenset({root})) if root in frame else []


def symbols(elf: Path) -> dict:
    out = {}
    for line in run("arm-eabi-nm", str(elf)).splitlines():
        parts = line.split()
        if len(parts) == 3:
            out[parts[2]] = int(parts[0], 16)
    return out


def show(f: str, frame: dict, indirect: dict, dynamic: dict) -> None:
    notes = (f", {indirect[f]} calls through registers" if indirect.get(f) else "") + \
        (f", {dynamic[f]} frames sized at run time" if dynamic.get(f) else "")
    print(f"  {frame.get(f, 0):6d} {f}{notes}")


# The crates whose sources make an image, by the crate directory its file sits under: a package that a crate earlier
# in the list provides is read from that crate alone.
CRATES = {"stm32f4": ("stm32f4",), "stm32f7": ("stm32f7", "stm32f4"), "stm32h7": ("stm32h7", "stm32f7", "stm32f4"),
          "at32f4": ("at32f4", "stm32f7", "stm32f4")}
crates = ("stm32f4", "stm32f7")


def sources() -> list:
    """The image's board crates' sources: package name, text without comments, and file name."""
    out = []
    taken = set()
    targets = Path(__file__).resolve().parent.parent / "targets"
    for crate in crates:
        found = set()
        for path in sorted((targets / crate / "src").glob("*.ad[bs]")):
            text = re.sub(r"--[^\n]*", "", path.read_text())
            package = re.search(r"^package (body )?([\w.]+)", text, re.M)
            if package:
                key = (package.group(1) is not None, package.group(2).lower())
                if key in taken:
                    continue
                found.add(key)
                out.append((package.group(2).lower().replace(".", "__") + "__", text, path.name))
        taken |= found
    return out


def rank(priority: str, where: str) -> int:
    """A priority's place among the interrupt priorities, from their first one."""
    m = re.fullmatch(r"System\.Interrupt_Priority'(First|Last)(?:\s*([+-])\s*(\d+))?", priority)
    if not m or (m.group(2) or "+") != ("+" if m.group(1) == "First" else "-") and m.group(3):
        raise SystemExit(f"stackdepth: {where} has a priority this check does not read: {priority}")
    step = int(m.group(3) or 0)
    return step if m.group(1) == "First" else PRIORITIES - 1 - step


def attached(frame: dict) -> dict:
    """The image's attached handlers by their priority's rank."""
    levels = {}
    for prefix, text, name in sources():
        if re.search(r"\bTiming_Events?\b", text):
            raise SystemExit(f"stackdepth: {name} uses timing events, whose handlers this check does not follow")
        found = 0
        for obj in PROTECTED.finditer(text):
            if prefix in DIRECT:
                levels.setdefault(rank(obj.group(2), name), set()).add(prefix)
            for proc in ATTACH.finditer(obj.group(3)):
                found += 1
                symbol = f"{prefix}{obj.group(1).lower()}__{proc.group(1).lower()}P"
                if symbol in frame:
                    levels.setdefault(rank(obj.group(2), name), set()).add(symbol)
                elif any(f.startswith(f"{prefix}{obj.group(1).lower()}__") for f in frame):
                    raise SystemExit(f"stackdepth: {name} attaches {proc.group(1)}, which the image lacks as {symbol}")
        if found != len(re.findall(r"\bAttach_Handler\b", text)):
            raise SystemExit(f"stackdepth: {name} attaches a handler in a form this check does not read")
    return levels


def registered(frame: dict, calls: dict, indirect: dict) -> tuple:
    """Adds each registered callback as a callee of its dispatcher's functions that call through a register, and
    returns those functions and the external interrupt lines' direct callbacks."""
    dispatchers, direct = set(), set()
    for call, dispatcher in REGISTRATIONS:
        callbacks = set()
        for prefix, text, name in sources():
            for m in re.finditer(re.escape(call) + r"\s*\(([^;]*?)(\w+)'Access([^;]*)\)\s*;", text, re.S):
                base = prefix + m.group(2).lower()
                names = {f for f in frame
                         if f == base or f.startswith(base + ".") or re.fullmatch(re.escape(base) + r"__\d+", f)}
                if not names and any(f.startswith(base) for f in frame):
                    raise SystemExit(f"stackdepth: {name} registers {m.group(2)}, which the image lacks as {base}")
                callbacks |= names
                rest = re.sub(r"\s+", "", m.group(1) + m.group(3))
                named = re.search(r"\bDirect=>(\w+)", rest, re.I)
                given = named.group(1) if named else "False" if "=>" in rest or "," not in m.group(3) else "True"
                if call == LINE_REGISTRATION and given.lower() != "false":
                    direct |= names
        for f in frame:
            if f.startswith(dispatcher) and indirect.get(f):
                calls[f] = calls[f] | callbacks
                dispatchers.add(f)
    return dispatchers, direct


def reach(roots: list, calls: dict, frame: dict, avoid: tuple = ()) -> set:
    seen, todo = set(roots), list(roots)
    while todo:
        for g in calls.get(todo.pop(), ()):
            if g not in seen and g in frame and g not in avoid:
                seen.add(g)
                todo.append(g)
    return seen


def interrupts(frame: dict, calls: dict, indirect: dict, dynamic: dict, floating: dict, syms: dict) -> bool:
    """Prints the interrupt stack's worst case by level and returns whether it fails."""
    needed = (SWITCH, ALARM, WRAPPER, IRQ_ENTRY[0], TICK_ENTRY[0], LINE_ENTRY, *DIRECT_ENTRIES,
              "__interrupt_stack_start", "__interrupt_stack_end")
    for name in needed:
        if name not in frame and name not in syms:
            raise SystemExit(f"stackdepth: the image has no {name}")
    room = syms["__interrupt_stack_end"] - syms["__interrupt_stack_start"]
    dispatchers, direct = registered(frame, calls, indirect)
    levels = [("context switch", {SWITCH: ()})]
    for r, handlers in sorted(attached(frame).items()):
        entries = {h: (LINE_ENTRY,) + IRQ_ENTRY if h.startswith(LINE_PACKAGE) else IRQ_ENTRY for h in handlers
                   if not h.startswith(tuple(DIRECT))}
        if any(h.startswith(LINE_PACKAGE) for h in handlers):
            entries[LINE_ENTRY] = ()
        for package, own in DIRECT.items():
            if any(h.startswith(package) for h in handlers):
                entries.update(dict.fromkeys(own, ()))
        levels.append((f"handlers at priority rank {r}", entries))
    levels.append(("alarm", {ALARM: TICK_ENTRY}))
    total, extended, lines, unknown = 0, False, [], set()
    for k, (title, entries) in enumerate(levels):
        roots = sorted(entries)
        path = max(([f for f in entries[h] if f in frame] + deepest(h, frame, calls) for h in roots),
                   key=lambda p: sum(frame.get(f, 0) for f in p))
        between = 0 if k == 0 else EXTENDED_FRAME if extended else BASIC_FRAME
        cost = between + sum(frame.get(f, 0) for f in path)
        members = reach(roots, calls, frame)
        extended = any(floating.get(f) for f in members.union(*entries.values()))
        unknown |= {f for f in members if indirect.get(f) and f not in dispatchers
                    and not f.startswith(("system__", "ada__", "__gnat"))}
        total += cost
        lines.append((f"stackdepth: interrupt level {k + 1}, {title}: {cost} bytes with an exception frame of "
                      f"{between}, {len(roots)} at this level", path))
    print(f"stackdepth: interrupts {total} of {room} bytes, {room - total - INTERRUPT_MARGIN} to spare after a margin "
          f"of {INTERRUPT_MARGIN}")
    for line, path in lines:
        print(line)
        for f in path:
            show(f, frame, indirect, dynamic)
    for f in sorted(unknown):
        print(f"stackdepth: {f} calls through a register on a handler's path, and no registration names its callees")
    print(f"stackdepth: direct line callbacks: {', '.join(sorted(direct)) or 'none'}")
    library = {f for f in reach(sorted(direct) + list(DIRECT_ENTRIES), calls, frame, (LAST_CHANCE,))
               if f.startswith(("system__", "ada__"))}
    for f in sorted(library):
        print(f"stackdepth: a direct line callback or an entry of the image reaches {f}, which needs the run-time "
              "library's interrupt entry")
    return total + INTERRUPT_MARGIN > room or bool(unknown) or bool(library)


def main() -> None:
    if len(sys.argv) not in (2, 4) or len(sys.argv) == 4 and (sys.argv[2] != "--paths" or not sys.argv[3].isdigit()):
        raise SystemExit(__doc__)
    elf = Path(sys.argv[1])
    global crates
    crates = CRATES.get(elf.resolve().parent.parent.name, crates)
    more = int(sys.argv[3]) - 1 if len(sys.argv) == 4 else 0
    frame, calls, indirect, dynamic, floating = graph(elf)
    syms = symbols(elf)
    sys.setrecursionlimit(20000)
    top = syms["__stack_end"]
    checks = [("start", [START], top - syms["__stack_start"])]
    if syms.get("__boot_end", 0) > syms.get("__boot_start", 0):
        checks.append(("unpacking", [START, INIT], top - syms["__unpack_scratch"] - UNPACK_SCRATCH))
        checks.append(("elaboration", [START, "main", ELABORATION], top - syms["__boot_end"]))
    failed = False
    for phase, head, room in checks:
        path = head[:-1] + deepest(head[-1], frame, calls)
        depth = sum(frame.get(f, 0) for f in path)
        print(f"stackdepth: {phase} path {depth} of {room} bytes, {room - depth - MARGIN} to spare after a margin "
              f"of {MARGIN}")
        for f in path:
            show(f, frame, indirect, dynamic)
        failed = failed or depth + MARGIN > room
        avoid = frozenset()
        for k in range(more if phase == "start" else 0):
            avoid = avoid | {max(path[len(head) - 1:], key=lambda f: frame.get(f, 0))}
            path = head[:-1] + deepest(head[-1], frame, calls, avoid)
            print(f"stackdepth: start path {k + 2}, {sum(frame.get(f, 0) for f in path)} bytes")
            for f in path:
                show(f, frame, indirect, dynamic)
    failed = interrupts(frame, calls, indirect, dynamic, floating, syms) or failed
    if failed:
        raise SystemExit("stackdepth: a path does not fit its stack with the margin")


if __name__ == "__main__":
    main()
