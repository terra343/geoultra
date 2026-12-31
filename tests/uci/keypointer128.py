#!/usr/bin/env python3
"""CTRL with a cursor key or RETURN on GeoUltra128 (task.s KeyPointer; the C64 and the keys themselves:
tests/kernal/keypointer.py): the request that KeyPost leaves is put into taskReq, and the pointer
and the button looked at. In 80 columns the steps to the sides are twice as wide.
Usage: tests/uci/keypointer128.py 40|80
"""
import importlib.util
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import APP, VAR  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_h1)


def main():
    columns = int(sys.argv[1])
    tag, wide = "%d: " % columns, 2 if columns == 80 else 1
    root = vicestick.stick("keypointer-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with _h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)

        def ask(key):
            v.mem_set(0x3A, bytes((200, 0, 100)), VAR)
            v.mem_set(d.kernal["repeatCount"], b"\x10", APP)
            v.mem_set(d.kernal["taskReq"], bytes([0x40 | key]), APP)
            d.on(0.6)
            x = v.mem_get(0x3A, 0x3C, VAR)
            return x[0] | x[1] << 8, x[2]
        d.check(tag + "the desktop", _h1.desktop(d), True)
        for name, key, dx, dy in (("right", 30, 2, 0), ("left", 8, -2, 0), ("up", 16, 0, -2), ("down", 17, 0, 2)):
            d.check(tag + name, ask(key), (200 + dx * wide, 100 + dy))
        v.mem_set(d.kernal["keyClick"], b"\0", APP)
        ask(13)
        d.check(tag + "RETURN: pressed and, with no key held, let go", (v.mem_get(d.kernal["keyClick"], d.kernal["keyClick"], APP)[0],
                v.mem_get(0x8505, 0x8505, APP)[0]), (0, 0x80))
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
