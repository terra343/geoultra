"""The C64's conformance cases (tests/conformance/*.py) on GEOS 128 2.0, in
40 and in 80 columns (tools/dev/harness/harness128.py). Only what has to
differ is changed here:

- memory is RAM block 1 ("front"), zero page is block 0; "fore" and "back"
  become the current mode's screen and background screen;
- the files of the C128 boot disk have other names;
- $01 does not switch memory on a C128: the writes to it are left out;
- in 80 columns a dialog at the default position is twice as wide, so the
  presses on it have twice the x.

ToBASIC is left out (it leaves GEOS), and the cases of LEFT_OUT."""
import importlib.util
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OLD = os.path.join(HERE, "..", "conformance")
FILES = ("disk", "files", "filewrite", "vlir", "load", "misc", "graphics", "gstring",
         "text", "menu", "icon", "dialog", "getstring")
NAMES = {"DESK TOP": "128 DESKTOP", "CONFIGURE": "128 CONFIGURE", "JOYSTICK": "128 JOYSTICK",
         "Input Drvr  V1.1": "Input Drvr  V2.0"}
PASS = ("routine", "a", "x", "y", "r", "flags", "pattern", "disp", "fill", "fillfore",
        "fillback", "inline", "after", "events", "noreturn", "poke", "writes", "pre")
INPUT_DEVICE, INPUT_128 = 10, 15
NOP = 0xEA
# BRK: another stack on the C128 (input.py). The boot disk's programs loaded
# at an own address are started at their header's address all the same and
# crash (disk128.py has cases with programs of their own).
LEFT_OUT = ("BRK ", "GetFile application at", "GetFile VLIR")


def load(name):
    spec = importlib.util.spec_from_file_location("c64_" + name, os.path.join(OLD, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.CASES


def renamed(data):
    data = list(data)
    for old, new in NAMES.items():
        head = [ord(c) for c in old] + [0]
        if data[:len(head)] == head:
            return [ord(c) for c in new] + [0] + data[len(head):]
    return data


def no_port(code):
    """lda #$35 / #$30, sta $01: replaced by NOPs."""
    code = list(code)
    for i in range(len(code) - 3):
        if code[i] == 0xA9 and code[i + 1] in (0x30, 0x35) and code[i + 2:i + 4] == [0x85, 0x01]:
            code[i:i + 4] = [NOP] * 4
    return code


def compare_item(item):
    if item == "fore":
        return "screen"
    if item == "back":
        return "bg"
    if item.startswith("mem:"):
        rng = item[4:]
        hi = int(rng.replace("$", "").split("-")[1], 16)
        return ("zp:" if hi < 0x100 else "front:") + rng
    return item


def convert(case, source):
    out = {k: case[k] for k in PASS if k in case}
    out["name"] = "64 %s: %s" % (source, case["name"])
    zp, front = {}, {}
    for a, data in case.get("mem", {}).items():
        if a < 0x100:
            zp.update({a + i: byte for i, byte in enumerate(data)})
        else:
            front[a] = no_port(renamed(data))
    out["front"], out["zp0"] = front, zp
    out["compare"] = [compare_item(i) for i in case["compare"]]
    if "screen" in out["compare"] and ("events" in out or source in ("menu", "dialog", "icon")):
        out["png"] = True
    patch(case["name"], out)
    return out


def patch(name, c):
    """The single cases that name something of the C64's disk or driver."""
    if name == "StartAppl warm state":
        # without $4EED ($D01E, sprite collisions): what was on the screen
        # before decides it, so it depends on the cases before
        c["compare"] = ["front:$4EE9-$4EEC" if i == "front:$4EE9-$4EED" else i
                        for i in c["compare"]]
    if name == "FindFTypes input drivers V1.1":
        c["r"] = dict(c["r"], r7L=INPUT_128)
    if name.startswith("DBGETFILES filters"):
        c["r"] = dict(c["r"], r7L=INPUT_128)
    if name == "FastDelFile pad color mgr":         # its blocks on this disk
        c["front"][0x4000] = [2, 16]
        c["r"] = dict(c["r"], r1L=2, r1H=3)


def doubled(events):
    return [dict(e, x=2 * e["x"]) if "x" in e else dict(e) for e in events]


CASES = []
for source in FILES:
    for case in load(source):
        if case["routine"] == "ToBASIC" or case["name"].startswith(LEFT_OUT):
            continue
        new = convert(case, source)
        front = new["front"]
        default_box = (case["routine"] == "DoDlgBox" and "events" in case
                       and front.get(case["r"]["r0"], [0])[0] & 0x80)
        if default_box:
            CASES.append(dict(new, modes=("40",)))
            CASES.append(dict(new, modes=("80",), events=doubled(new["events"])))
        else:
            CASES.append(new)
