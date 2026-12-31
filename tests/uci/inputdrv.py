#!/usr/bin/env python3
"""The input drivers (docs/design/DRIVERS.md; input.s, inputset.s, taskcwd.s): SETTINGS.INI's input= at
the start - one of the kernal's own, a file of GEOULTRA128/drivers, one that is damaged, for another
interface, too short or not there, and a NEOS mouse that does not answer - and a change in one task that
the others get. The drivers' own work: tests/input/drivers.py. x128 with an emulated Ultimate.
Usage: tests/uci/inputdrv.py ini1|ini2|ini3|tasks 40|80
"""
import importlib.util
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import APP, DOWN, HOME, RETURN, UP, VAR  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_h1)

BASE, FE_INPUT, FE_VERSION = 0xFD00, 46, 0


def driver(name):
    return open(os.path.join(ROOT, "build", "input128", name + ".bin"), "rb").read()


def gud(code128, code64=b"\x60" * 20, sign=b"GUDR", kind=1, major=1, minor=0, needs=0, name=b"test"):
    """A driver's file."""
    return (sign + bytes((kind, major, minor, needs, 0)) + struct.pack("<HH", len(code64), len(code128)) + bytes(3)
            + name.ljust(16, b"\0") + code64 + code128)


OWN = driver("joystick")[:-1] + b"\x5A"                # (a last byte of its own tells the file's from the kernal's)
FILES = {"mine": gud(OWN), "sign": gud(OWN, sign=b"GUDX"), "drive": gud(OWN, kind=2), "newer": gud(OWN, minor=1),
         "major": gud(OWN, major=2), "needs": gud(OWN, needs=1), "short": gud(OWN)[:-1], "long": gud(OWN + b"\0"),
         "none": gud(b""), "empty": b""}
CASES = {"ini1": (None, "1351", "joystick", "mine", "neos"), "ini2": ("sign", "drive", "newer", "major", "needs"),
         "ini3": ("short", "long", "none", "empty", "notthere")}


def boot(tag, columns, value):
    root = vicestick.stick(tag)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(os.path.join(home, "drivers"))
    for name, data in FILES.items():
        open(os.path.join(home, "drivers", name + ".gud"), "wb").write(data)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n"
        + ("input=%s\r\n" % value if value else "") + "[desktop]\r\n")
    return _h1.start(root, columns)


def which(v):
    """The driver at its place: by its code, not its variables."""
    now = bytes(v.mem_get(BASE, BASE + 0x17F, APP))
    for name in ("mouse1351", "joystick", "neos"):
        if sum(a != b for a, b in zip(now, driver(name))) <= 12 and now[-1] == driver(name)[-1]:
            return name
    return "mine" if now[-1] == 0x5A and sum(a != b for a, b in zip(now, OWN)) <= 12 else "?"


def main():
    part, columns = sys.argv[1], int(sys.argv[2])
    vicestick.use128()
    ok = True
    if part in CASES:
        for value in CASES[part]:
            with boot("inputdrv-%s-%d" % (part, columns), columns, value) as v:
                d = t1.Tasks(v, columns)
                t = "%d: input=%s: " % (columns, value)
                d.check(t + "the desktop", _h1.desktop(d), True)
                d.check(t + "the driver", which(v), value if value in ("joystick", "mine") else "mouse1351")
                x = tuple(v.mem_get(0x3A, 0x3C, VAR))
                d.check(t + "the pointer on the screen", x[0] | x[1] << 8 < (640 if columns == 80 else 320) and x[2] < 200, True)
                ok = ok and d.ok
    else:
        with boot("inputdrv-tasks-%d" % columns, columns, None) as v:
            d = t1.Tasks(v, columns)
            t = "%d: tasks: " % columns
            d.check(t + "the desktop", _h1.desktop(d), True)

            def choose(n):
                """FE_INPUT with r2L = n; (r2L, X) after it."""
                d.call(None, [0xA9, n, 0x85, 0x06, 0xA9, FE_INPUT, 0x20, d.lbl["FileEngine"] & 255, d.lbl["FileEngine"] >> 8, 0x8E, 0x48, 0x7F, 0xA5, 0x06, 0x8D, 0x49, 0x7F], 1)
                return tuple(v.mem_get(0x7F48, 0x7F49, APP))

            def go(*codes):
                d.popup()
                d.press(*codes[:-1])
                d.press(codes[-1], s=6)
            d.check(t + "at the start", which(v), "mouse1351")
            d.on(3)
            d.key(HOME)
            d.popup()
            d.check(t + "the popup", d.items()[:2], [0, t1.NEW])
            d.press(DOWN)
            d.press(RETURN, s=8)
            d.check(t + "a new task: its driver", (d.kbyte("taskCur"), which(v)), (1, "mouse1351"))
            d.check(t + "the joystick chosen there", (choose(1)[0], which(v)), (0, "joystick"))
            go(UP, RETURN)
            d.check(t + "task 0 gets it too", (d.kbyte("taskCur"), which(v)), (0, "joystick"))
            d.check(t + "a NEOS mouse that is not there: the 1351's, and an error", (choose(2)[0], which(v)), (0x0D, "mouse1351"))
            go(DOWN, RETURN)
            d.check(t + "and task 1", (d.kbyte("taskCur"), which(v)), (1, "mouse1351"))
            d.check(t + "a number that does not exist: refused, nothing changed", (choose(7)[0], which(v)), (0x49, "mouse1351"))
        ok = d.ok
    print("all pass" if ok else "FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
