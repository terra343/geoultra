#!/usr/bin/env python3
"""The screen a session comes back on, in x128 with an emulated Ultimate
(vicestick.py): GeoUltra128 started in one width by the display key, switched to
the other in the geos menu, put away, started again with the key as at first: it
comes up in the width it was left in (the user, 2026-12-27).
Usage: tests/uci/hibmode.py 40|80 now|idle
  now   "hibernate now" from the task list
  idle  the automatic save, after a short time without input
"""
import importlib.util
import os
import sys

import vicestick
from vicestick import stick

import t1  # noqa: E402  (tests/desktop80)
from w1 import table  # noqa: E402
from t1 import DOWN, RETURN  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(os.path.dirname(os.path.abspath(__file__)), "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)
desktop, start = _h1.desktop, _h1.start


def main():
    columns, how = int(sys.argv[1]), sys.argv[2]
    vicestick.use128()
    root = stick("hibmode-%d-%s" % (columns, how))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\nhibernate=%d\r\n" % (0 if how == "now" else 10)
        + "columns=%d\r\n" % columns)             # (#167: not for a session that comes back)
    other = (1, 1, 0) if columns == 40 else (0, 0, 1)
    t = "%d, %s: " % (columns, how)
    with start(root, columns) as v:
        d = t1.Tasks(v, columns)
        d.check(t + "the desktop", desktop(d), True)
        d.on(3)
        d.call("ModeSwitch", s=6)
        for _ in range(10):
            if d.state() == other:
                break
            d.on(1)
        d.check(t + "switched", d.state(), other)
        d.on(3)
        at = d.kernal["hibState"]                 # input: the session changed (the harness's
        d.v.mem_set(at, bytes([0x80]), t1.APP)  # keys and clicks pass by HibTick)
        if how == "now":
            d.popup()
            for _ in range(2):                  # task, new, hibernate now
                d.press(DOWN)
            d.press(RETURN, s=5)
        size = None
        for _ in range(60):
            d.on(1)
            files = {f: os.path.getsize(os.path.join(home, f)) for f in os.listdir(home) if f.startswith("HIB")}
            if files and files == size:
                break
            size = files
        d.check(t + "HIBERNAT.BIN written", sorted(files), ["HIBERNAT.BIN"])
    with start(root, columns) as v:
        d.v = v
        d.lbl = table("desktop80" if other[0] else "desktop", "desktop.lbl")
        d.check(t + "started again: the desktop", desktop(d), True)
        d.on(5)
        d.check(t + "in the width it was left in", d.state(), other)
        d.check(t + "the file used", [f for f in os.listdir(home) if f.startswith("HIB")], [])
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
