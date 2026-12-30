#!/usr/bin/env python3
"""The desktop with the Ultimate's devices as it names them behind a USB hub
and in a card reader (GeoUltra128, x128 with an emulated Ultimate): a line for
each in the sidebar, a click opens the right one, the arrow is at it, and
the way back with a drive's line.
"many": the most the sidebar takes, three sticks, four behind a hub and the SD
card, whose line was missing in Beta 7.
Usage: tests/uci/devices128.py 40|80 [many] [folder for pictures]
"""
import importlib.util
import os
import shutil
import sys

import vicestick
import t1
from t1 import APP

ROOT = vicestick.ROOT
_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_h1)
TOPS = ("Usb0", "Usb12", "Usb2L1", "SD")
MANY = ("Usb0", "Usb1", "Usb11", "Usb12", "Usb13", "Usb14", "Usb2", "SD")   # (in the order they are listed)


def main():
    columns = int(sys.argv.pop(1))
    many = sys.argv[1:2] == ["many"]
    if many:
        sys.argv.pop(1)
    devices = MANY if many else TOPS
    name = "devices128-%d%s" % (columns, "-many" if many else "")
    root = vicestick.stick(name, devices)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    for top in devices:
        os.makedirs(os.path.join(root, top, "On " + top))
    shutil.copy(os.path.join(ROOT, "build", "samples", "geoultra-samples.d81"), os.path.join(home, "a.d81"))
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\n")
    lbl = {}
    for line in open(os.path.join(ROOT, "build", "desktop128", "core%d.lbl" % columns)):
        parts = line.split()
        if int(parts[1], 16) < 0x5000:                  # (the overlays have names of the same kind)
            lbl[parts[2].lstrip(".")] = int(parts[1], 16)
    vicestick.use128()
    with _h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)
        t = "%d: " % columns

        def mem(name, n=1):
            return bytes(v.mem_get(lbl[name], lbl[name] + n - 1, APP))

        def path():
            return mem("path", 64).split(b"\0")[0].decode("latin1")

        d.check(t + "the desktop", _h1.desktop(d), True)
        d.on(3)
        n = mem("sideCount")[0]
        codes, tops = mem("sideLetters", n), mem("sideTops", n)
        d.check(t + "the lines: A, E and the devices", (codes[:2], len([c for c in codes if c < 0x61])), (b"ae", len(devices)))
        d.save(name)
        for row, want in enumerate(["/a", "/e"] + ["/" + top.lower() for top in devices]):
            d.click(30, tops[row] + 4)
            d.on(3)
            d.check(t + "a click on line %d" % (row + 1), (path(), mem("openCode")[0]), (want, codes[row]))
        d.save(name + "-sd")
        d.click(30, tops[3] + 4)
        d.on(3)
        d.save(name + "-hub")
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
