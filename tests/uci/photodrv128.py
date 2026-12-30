#!/usr/bin/env python3
"""Drive letters in Photo Manager's file box on GeoUltra128, 40 columns
(tests/desktop/photodrv.py is the C64's, with Text Manager): the accessory on
drive A with one album, two on drive B. File > close, Open: the letters; a
click on B: drive B's list in the same box; its second album opened; quit:
drive A current again.
The accessory and albums are the user's own (GEOS_MP_DISK, default
private/geoultra-apps.dnp; skipped when missing).
Screens: build/uci/photodrv128-*.png. Usage: tests/uci/photodrv128.py
"""
import importlib.util
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import APP, DOWN, HOME, RETURN  # noqa: E402


def module(name, *path):
    spec = importlib.util.spec_from_file_location(name, os.path.join(ROOT, *path))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


_h1 = module("uci_h1", "tests", "uci", "h1.py")
_pd = module("photodrv", "tests", "desktop", "photodrv.py")


def main():
    if not os.path.exists(_pd.APPS):
        print("skip: no %s (the user's own)" % _pd.APPS)
        return
    root = vicestick.stick("photodrv128")
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    _pd.disk(os.path.join(home, "a.d81"), "drva", ["photo manager", _pd.ALBUMS + "Holidays"])
    _pd.disk(os.path.join(home, "b.d64"), "drvb", [_pd.ALBUMS + "Emilio", _pd.ALBUMS + "Fantasy"])
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\nB=/usb0/GEOULTRA128/b.d64\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with _h1.start(root, 40) as v:
        d = t1.Tasks(v, 40)

        def state():
            return v.mem_get(_pd.CUR_DRIVE, _pd.CUR_DRIVE, APP)[0], d.kbyte("gfDrvOn"), d.kbyte("gfFound")

        def go(fn, want, what):
            for _ in range(20):
                if fn() == want:
                    break
                d.on(1)
            d.check(what, fn(), want)

        def shot(name):
            v.display(os.path.join(ROOT, "build", "uci", "photodrv128-%s.png" % name))
        d.check("the desktop", _h1.desktop(d), True)
        for key, n in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.5), (DOWN, 0.5), (RETURN, 5)):
            d.key(key, n)                                   # A; "..", Holidays, photo manager
        go(lambda: d.kbyte("drvAnswer"), 0x7F, "Photo Manager: known for the letters")
        d.on(3)
        d.mouse(45, 30, s=2)                                # file (a press only: a release there closes it)
        d.mouse(45, 43, s=3)                                # close
        d.click(105, 99)                                    # Open
        go(state, (8, 1, 1), "its box: drive A, the letters, one album")
        d.click(89, 177)                                    # B
        go(state, (9, 1, 2), "a click on B: drive B's two albums in the same box")
        shot("b")
        d.click(120, 68)                                    # Fantasy
        d.click(223, 53)                                    # Open
        d.on(3)
        d.check("the album opened from B", bytes(v.mem_get(0x4A98, 0x4A9F, APP)), b"Fantasy\0")
        shot("album")
        d.mouse(45, 30, s=2)
        d.mouse(45, 57, s=3)                                # quit
        go(lambda: (state()[0], d.kbyte("drvAnswer"), d.kbyte("daDrive")), (8, 0, 0), "quit: drive A again")
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
