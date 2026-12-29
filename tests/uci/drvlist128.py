#!/usr/bin/env python3
"""Settings > Drives > choose with more images than the list shows, in x128
with an emulated Ultimate: a mouse click on the scroll bar moves the list
(its arrows a line, the track a page) and selects or mounts nothing. In Beta 6
such a click counted as one on the row beside it (Werner on forum64.de,
2026-12-27; only the wheel was tested then).
Usage: tests/uci/drvlist128.py 40|80
"""
import importlib.util
import os
import shutil
import subprocess
import sys

import vicestick
import t1
from t1 import APP

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(HERE, "h1.py"))
h1 = importlib.util.module_from_spec(spec)          # (tests/desktop80 has another h1)
spec.loader.exec_module(h1)

IMAGES, ROWS = 25, 10                   # (pdrives.s LIST_ROWS)
PAGE_DRIVES, STORAGE = 4, 2             # (settings.inc; the side list's third group)
BAR_X, UP_Y, DOWN_Y, TRACK_Y = 300, 46, 149, 135    # (pdrives.s LIST_R, LIST_TOP)


def overlay(lbl, name):
    """A label of pdrives.s: the overlays' clash, so the one next after BrowseBar."""
    lines = [x.split() for x in open(lbl)]
    at = [n for n, x in enumerate(lines) if x[2] == ".BrowseBar"][0]
    return int(min((x for x in enumerate(lines) if x[1][2] == "." + name), key=lambda x: abs(x[0] - at))[1][1], 16)


def main():
    columns = int(sys.argv.pop(1))
    root = vicestick.stick("drvlist128-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    first = os.path.join(home, "disk00.d64")
    subprocess.run([sys.executable, os.path.join(HERE, "..", "..", "tools", "geosdisk.py"), "new", first],
                   check=True, stdout=subprocess.DEVNULL)
    for n in range(1, IMAGES):
        shutil.copy(first, os.path.join(home, "disk%02d.d64" % n))
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/disk00.d64\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)
        t = "%d: " % columns
        d.check(t + "the desktop", h1.desktop(d), True)
        d.call("Settings", s=6)
        name = "settings80" if d.wide else "settings"
        d.lbl = t1.table(name, "settings.lbl")
        lbl = os.path.join(vicestick.ROOT, "build", name, "settings.lbl")
        at = {n: overlay(lbl, n) for n in ("top", "count", "selRow", "mode")}

        def byte(n):
            return v.mem_get(at[n], at[n], APP)[0]

        def click(x, y):
            d.click(x * 3 // 2 if d.wide else x, y)
            return byte("top")
        d.click(40, 16 * STORAGE + 24)
        d.on(1)
        d.check(t + "the Drives page", d.byte("page"), PAGE_DRIVES)
        click(240, 27)                                  # choose, drive A
        d.on(3)
        last = byte("count") - ROWS
        d.check(t + "more entries than rows", last > ROWS, True)
        d.check(t + "the down arrow: a line each", [click(BAR_X, DOWN_Y) for _ in range(3)], [1, 2, 3])
        d.check(t + "the track below the thumb: a page, to the end", [click(BAR_X, TRACK_Y) for _ in range(2)],
                [min(3 + ROWS, last), min(3 + 2 * ROWS, last)])
        d.check(t + "the up arrow", click(BAR_X, UP_Y), last - 1)
        d.check(t + "nothing selected, the list still open", (byte("selRow"), byte("mode")), (0xFF, 1))
        click(170, 60)
        d.check(t + "a click in the list selects its row", byte("selRow"), last)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
