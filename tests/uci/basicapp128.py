#!/usr/bin/env python3
"""A program made with a later geoBASIC (1996) under GeoUltra128, 40 columns
(issue #158, Bruce Thomas's disk): its runtime reads the address of BitmapUp's
stores in a second way, with a test for the C128 behind it (docfold.s
BasicPat). CLICKSUBJ asks a name and then reads a part of itself; with GEOS
2.0's address left in it, it changed ReadFile's size check in the kernal and
stopped with "Error I:11, swap error".

Checked: it found BitmapUp's store, the kernal is as before, and it
goes on after the name. GEOS_BASICGAMES: the disk (128-BASIC-Games.d81;
according to Bruce Thomas it is available at Commodore.Software; not in this
repository; skipped when missing).
Usage: tests/uci/basicapp128.py
"""
import importlib.util
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import APP, DOWN, HOME, RETURN  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)
GAMES = os.environ.get("GEOS_BASICGAMES", os.path.join(ROOT, "private", "incoming", "bruce-2026-12-28",
                                                       "128-BASIC-Games.d81"))
STORES = 0x0A55                 # its runtime: the address of BitmapUp's stores


def main():
    if not os.path.exists(GAMES):
        print("skip: no %s (GEOS_BASICGAMES)" % GAMES)
        return
    root = vicestick.stick("basicapp128")
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    shutil.copy(GAMES, os.path.join(home, "a.d81"))
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with _h1.start(root, 40) as v:
        d = t1.Tasks(v, 40)

        def kernal():                   # $E45C: GEOS 2.0's stores, ReadFile here
            return bytes(v.mem_get(0xE400, 0xE4FF, "ram00")) + bytes(v.mem_get(0xE400, 0xE4FF, APP))
        d.check("the desktop", _h1.desktop(d), True)
        before = kernal()
        for key, n in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.4), (DOWN, 0.4), (RETURN, 5)):   # CLICKSUBJ
            d.key(key, n)
        for c in "ANN":
            d.press(ord(c), s=0.3)
        d.press(RETURN, s=3)
        v.display(os.path.join(ROOT, "build", "uci", "basicapp128.png"))
        d.check("it found BitmapUp's store in block 0 (it knows the C128)", hex(int.from_bytes(bytes(v.mem_get(STORES, STORES + 1, APP)), "little")),
                hex(d.kernal["bmStore1"]))
        d.check("the kernal as before", kernal() == before, True)
        w, _, pix = v.screen_pixels()       # "MENU" in its menu bar: only after that part is loaded
        bar = [pix[(35 + y) * w + 32 + x] for y in range(2, 11) for x in range(35, 60)]
        d.check("it goes on: its menu bar is there", len(set(bar)) > 1, True)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
