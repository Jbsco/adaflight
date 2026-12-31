#!/usr/bin/env python3
"""Check that the board sources name every field the MSP processor and the command line exchange with a board.

usage: boardreads.py

The processor's Views record is what a board fills for the replies, its Effects record is what a board acts on
after a message, and its Context record is what a board reports for a request. The task setup's Inputs record is
what a board reports at its start. The command line's Environment record is what it reports for a command, and its
Effects record is what a board acts on after one. A field of any that no source under targets/ names is a reply or a
decision that reads a default, or a write that does nothing.

A field counts as named when its path under Out_Views, Effects, Ctx, Inputs, Env or Changes appears in a target source
outside a comment, directly or through a renaming of a record on that path in that source. It also counts when
such a record is assigned or passed whole, or when the aggregate that Env starts with gives it a value other than
a box or its declared default. A record or a field given to a call in READERS does not count: that call reads
board values from it.

A record that is the one argument of a procedure in the same source counts as the fields that this procedure names.
An array of records counts as its elements' fields.

A source that only reads a field names it too, so the check does not show a field that a board reads and no
longer fills.

The fields in OPEN are known to have no reader, each with its reason. The check fails on a field without a reader
that OPEN does not list, and on a listed field that has gained one. Run from the repository root.
"""
import pathlib
import re
import sys

CORE = pathlib.Path("core/src")
PROCESSOR = CORE / "adaflight-msp_processor.ads"
TASK_INIT = CORE / "adaflight-task_init.ads"
COMMAND_LINE = CORE / "adaflight-command_line.ads"
#: An array element's index, the components after a name, and what follows a record assigned or passed whole.
INDEX = r"\s*\([^()]*(?:\([^()]*\)[^()]*)*\)"
COMPONENTS = re.compile(rf"(?:(?:{INDEX})?\.\w+)*")
WHOLE = re.compile(rf"(?:{INDEX})?\s*(?::=|\)|,|;)")
#: Calls that read board values from their arguments, up to the start of one argument.
READERS = re.compile(r"\b(?:State_Reply|Tuning_Reply|OSD_Reply|Common_Reply)\s*\((?:[^();]*,)?\s*(?:Ctx\.)?$")

ALWAYS = "every board build contains it, as the default says"
FOLDED = "the processor folds it into an effect the boards read"
OPEN = {
    "Out_Views.Receiver.RC_Smoothing": ALWAYS,
    "Out_Views.Receiver.USB_HID": ALWAYS,
    "Out_Views.Hardware.DShot_Telemetry": ALWAYS,
    "Out_Views.Hardware.ESC_Sensor": ALWAYS,
    "Out_Views.Peripheral.Servo_Count": "the boards serve the default count",
    "Out_Views.Peripheral.VTX_Built": ALWAYS,
    "Out_Views.Peripheral.VTX_Table": ALWAYS,
    "Out_Views.Text.Table": ALWAYS,
    "Out_Views.Text.Build_Key.Present": "no board build has a build key",
    "Out_Views.Text.Build_Key.Value.Length": "no board build has a build key",
    "Out_Views.Text.Build_Key.Value.Data": "no board build has a build key",
    "Out_Views.Text.Release_Name.Present": "no board build has a release name",
    "Out_Views.Text.Release_Name.Value.Length": "no board build has a release name",
    "Out_Views.Text.Release_Name.Value.Data": "no board build has a release name",
    "Out_Views.OSD.OSD": ALWAYS,
    "Out_Views.OSD.Video_System_Option": ALWAYS,
    "Out_Views.OSD.Profiles": ALWAYS,
    "Out_Views.OSD.Stick_Overlay": ALWAYS,
    "Out_Views.OSD.Display_Port_Font": ALWAYS,
    "Out_Views.OSD.Frame_Buffer_OSD": ALWAYS,
    "Effects.Handled": "the caller reads the result instead",
    "Effects.Receiver.Adjustments_Reset": "the adjustment pass rebuilds its lists when the stored ranges change",
    "Effects.Text.OSD_Elements": "the boards analyze elements again with every OSD setting on OSD_Settings",
    "Effects.OSD.OSD_Elements": FOLDED,
    "Effects.OSD.Profile_Change": "the boards take the stored profile with every OSD setting on OSD_Settings",
    "Effects.OSD.Profile": "the boards take the stored profile with every OSD setting on OSD_Settings",
    "Effects.Control.Ignore_Task_Time": "the boards ignore a run's time with each save that a message asks for",
    "Effects.Control.Save": FOLDED,
    "Effects.Control.Reboot": FOLDED,
    "Effects.Control.Reply": "the processor writes the reply bytes itself",
    "Effects.Control.Reply_Length": "the processor writes the reply bytes itself",
    "Effects.OSD.Save": FOLDED,
    "Effects.OSD.Reboot": FOLDED,
    "Effects.Profile.Rate_Profile": FOLDED,
    "Effects.VTX.VTX_Ready": FOLDED,
    "Effects.Board.Save": FOLDED,
    "Effects.Board.Reboot": FOLDED,
    "Effects.Board.Reply": "the processor writes the reply byte itself",
    "Effects.Board.Reply_Value": "the processor writes the reply byte itself",
    "Effects.Font.Size": "the boards write whole characters",
    "Inputs.DroneCAN_Initialised": "no board build has DroneCAN",
    "Changes.Adjustments": "the boards check the stored adjustment ranges again after every command",
    "Changes.Leave": "the command line's terminal closes its session",
    "Changes.Prompt": "the command line writes its own line ends",
    "Changes.Saving_Line": "the command line writes its own line ends",
    "Env.Acc_Revision": "no board builds the MPU-6050 driver, the one that knows a revision",
    "Env.Status.Has_Build_Key": "no board build has a build key",
    "Env.Status.Build_Key": "no board build has a build key",
    "Env.Status.Has_Release_Name": "no board build has a release name",
    "Env.Status.Release_Name": "no board build has a release name",
}


def fields(text, type_name):
    """The components of a record type in a specification's text, as (name, type) pairs."""
    m = re.search(r"type " + re.escape(type_name) + r" is record(.*?)end record", text, re.S)
    if not m:
        return []
    found = []
    for line in m.group(1).split("\n"):
        component = re.match(r"\s+(\w+)\s*:\s*([\w.]+)", line)
        if component:
            found.append((component.group(1), component.group(2)))
    return found


def defaults(text, type_name):
    """The declared default of each component of a record type that has one."""
    m = re.search(r"type " + re.escape(type_name) + r" is record(.*?)end record", text, re.S)
    found = re.findall(r"^\s+(\w+)\s*:[^;:]*:=\s*([^;]+);", m.group(1) if m else "", re.M)
    return {name: " ".join(value.split()) for name, value in found}


def spec_of(type_ref, home):
    """The specification text a type reference names, and its bare type name."""
    if "." not in type_ref:
        return home, type_ref
    unit, name = type_ref.rsplit(".", 1)
    path = CORE / ("adaflight-" + unit.replace("Adaflight.", "").lower().replace(".", "-") + ".ads")
    return (path.read_text() if path.exists() else ""), name


def record_of(type_ref, home):
    """The specification text and the name of a type, or of its elements' type for an array."""
    text, name = spec_of(type_ref, home)
    array = re.search(r"type " + re.escape(name) + r" is array \([^)]*\) of ([\w.]+)", text)
    return spec_of(array.group(1), text) if array else (text, name)


def leaves(path, type_ref, home, depth=0):
    """The scalar fields under a field, each as its path of names."""
    text, name = record_of(type_ref, home)
    components = fields(text, name) if text else []
    if not components or depth > 2:
        return [path]
    found = []
    for field, field_type in components:
        found += leaves(path + [field], field_type, text, depth + 1)
    return found


def aggregate(text, opened):
    """The associations of the aggregate whose parenthesis ends at an index, each with its value's text or, for a
    nested aggregate, that one's associations."""
    found, depth, start, k = {}, 1, opened, opened
    while depth:
        c = text[k]
        depth += {"(": 1, ")": -1}.get(c, 0)
        if (c == "," and depth == 1) or not depth:
            name, arrow, value = text[start:k].partition("=>")
            nested = re.match(r"\s*\((?=\s*\w+\s*=>)", value)
            if arrow:
                found[name.strip()] = aggregate(value, nested.end()) if nested else " ".join(value.split())
            start = k + 1
        k += 1
    return found


def bare(value):
    """A value's text, without its packages when it is a name."""
    return value.rsplit(".", 1)[-1] if re.fullmatch(r"[A-Za-z][\w.]*", value) else value


def given(associations, path, text, record):
    """Whether an aggregate's associations give a field, or a record on its path, a value other than a box and
    other than its declared default."""
    for name in path:
        value = associations.get(name)
        if not isinstance(value, dict):
            return value not in (None, "<>") and bare(value) != bare(defaults(text, record).get(name, ""))
        associations = value
        text, record = record_of(dict(fields(text, record))[name], text)
    return True


def code_of(text):
    """A source's text without its comments."""
    return re.sub(r'''^((?:'"'|(?!'"')[^"\n-]|"[^"\n]*"|-(?!-))*)--.*$''', r"\1", text, flags=re.M)


def uses(targets, names):
    """Each use of one of these names in the board sources, as its start, the name with the components after it,
    and their end."""
    for use in re.finditer(r"\b(" + "|".join(names) + r")\b", targets):
        components = COMPONENTS.match(targets, use.end())
        yield use.start(), (use.group(1), *re.sub(INDEX, "", components.group()).split(".")[1:]), components.end()


def parameter_paths(targets, start):
    """The fields that a procedure reads from its only parameter, for the call that ends at an index. None if this
    source does not have that procedure's body."""
    call = re.search(r"\b(\w+) \($", targets[:start][-80:])
    body = call and re.search(rf"\bprocedure {call.group(1)} \((\w+) : [\w.]+\) is\b(.*?)\bend {call.group(1)};",
                              targets, re.S)
    return body and [path[1:] for _, path, _ in uses(body.group(2), [body.group(1)])]


def read(targets, roots):
    """The paths that one board source names, directly or through a renaming of a record on them, and the paths
    of the records that it assigns or passes whole."""
    named, whole, renamed = set(), set(), {}
    for start, path, end in uses(targets, roots):
        if READERS.search(targets, max(0, start - 200), start):
            continue
        named.update(path[:k] for k in range(2, len(path) + 1))
        if WHOLE.match(targets, end) and not targets.endswith(("renames ", "renames Ctx."), 0, start):
            parameter = parameter_paths(targets, start) if targets[end] == ")" else None
            if parameter:
                named.update(path + names[:k] for names in parameter for k in range(1, len(names) + 1))
            else:
                whole.add(path)
    renaming = r"\b(\w+)\s*:\s*[\w.]+\s+renames\s+(?:Ctx\.)?(?=(?:" + "|".join(roots) + r")\.)"
    for found in re.finditer(renaming, targets):
        path = next(uses(targets[found.end():found.end() + 200], roots))[1]
        renamed.setdefault(found.group(1), set()).add(path)
    for _, (name, *rest), end in uses(targets, renamed) if renamed else ():
        for path in renamed[name]:
            named.update(path + tuple(rest[:k]) for k in range(1, len(rest) + 1))
            if rest and WHOLE.match(targets, end):
                whole.add(path + tuple(rest))
    return named, whole


def main():
    if len(sys.argv) != 1 or not PROCESSOR.exists():
        raise SystemExit(__doc__)
    processor = PROCESSOR.read_text()
    sources = [code_of(p.read_text()) for p in sorted(pathlib.Path("targets").glob("*/src/*.ad[sb]"))]
    targets = "\n".join(sources)
    without = set()
    task_init = TASK_INIT.read_text()
    command_line = COMMAND_LINE.read_text()
    start = re.search(r"\bEnv : [\w.]+ :=\s*\(", targets)
    first = aggregate(targets, start.end()) if start else {}
    records = {"Out_Views": ("Views", processor), "Effects": ("Effects", processor), "Ctx": ("Context", processor),
               "Inputs": ("Inputs", task_init), "Env": ("Environment", command_line),
               "Changes": ("Effects", command_line)}
    named, whole = set(), set()
    for source in sources:
        found = read(source, records)
        named |= found[0]
        whole |= found[1]
    for root, (record, text) in records.items():
        for field, field_type in fields(text, record):
            if (root, field) == ("Ctx", "Out_Views"):
                continue
            for path in leaves([field], field_type, text):
                full = (root, *path)
                if not (full in named or any(full[:k] in whole for k in range(2, len(full)))
                        or (root == "Env" and given(first, path, text, record))):
                    without.add(".".join(full))
    problems = [f"{name}: no board source names it" for name in sorted(without - set(OPEN))]
    problems += [f"{name}: listed as open, and a board source names it now" for name in sorted(set(OPEN) - without)]
    for line in problems:
        print("  " + line)
    if problems:
        return 1
    print("  clean")
    return 0


if __name__ == "__main__":
    sys.exit(main())
