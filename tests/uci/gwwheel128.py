#!/usr/bin/env python3
"""The mouse wheel in geoWrite 128 (docs/design/WHEEL.md) on GeoUltra128 in 80
columns (it has no others): a long document opened from the desktop, port 1's lines set as
the wheel sets them: clicks down scroll the text, as many up bring the picture
back, the pointer's place and mouseOn are kept. With the user's own geoWrite
128 (private/, GEOULTRA128_SERIAL as in drives128.py); else skipped.
Usage: tests/uci/gwwheel128.py [folder for pictures]
"""
import importlib.util
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import localcfg  # noqa: E402
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import APP, DOWN, HOME, RETURN, VAR  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)

DOC = localcfg.get("GEOUTOOLS_MANUAL", os.path.join(localcfg.GEOUTOOLS, "docs", "geowrite-manual-en.cvt"))
APPS = os.path.join(ROOT, "private", "geoultra-apps128-unkeyed.dnp")
WHEEL_UP, WHEEL_DOWN, MOUSE2 = 0x04, 0x08, 0xC0E6
CLICKS = 4


def main():
    columns = 80
    serial = localcfg.get("GEOULTRA128_SERIAL", "")
    if not (os.path.exists(DOC) and os.path.exists(APPS) and serial):
        print("skip: no document, no geoWrite 128 or no GEOULTRA128_SERIAL (the user's own)")
        return
    tag = "%d: " % columns
    root = vicestick.stick("gwwheel-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    disk = os.path.join(home, "a.d81")
    tool = [sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")]
    for args in (("extract", APPS, "Office 128/GEOWRITE 128", "--out=" + root), ("new", disk, "--name=Letters")):
        subprocess.run([*tool, *args], check=True, capture_output=True)
    cvt = [os.path.join(p, f) for p, _, fs in os.walk(root) for f in fs if f.lower().endswith(".cvt")]
    subprocess.run([*tool, "add", disk, DOC, *cvt], check=True, capture_output=True)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\nserial=%s\r\n[desktop]\r\n" % serial)
    vicestick.use128()
    with _h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)

        def save(name):
            if len(sys.argv) > 1:
                shot = v.screen_pixels(vdc=True)
                t1.w1.screen128.save_png(shot, os.path.join(sys.argv[1], "gww-%d-%s.png" % (columns, name)), True)

        def again():
            """The first picture back? (The text cursor blinks: a few looks.)"""
            return any(d.same(first, d.picture()) is None for _ in range(8))

        def wheel(line, n=1):
            kept = True
            for _ in range(n):
                before = bytes(v.mem_get(0x3A, 0x3C, VAR))
                for value in (0xFF - line, 0xFF):
                    v.joyport_set(0, value)
                    d.on(0.3 if value != 0xFF else 1)
                kept = kept and bytes(v.mem_get(0x3A, 0x3C, VAR)) == before and v.mem_get(0x30, 0x30, VAR)[0] & 0x80 != 0
            return kept and v.mem_get(MOUSE2, MOUSE2, APP)[0] & 0x0C == 0

        d.check(tag + "the desktop", _h1.desktop(d), True)
        v.resource_set("JoyPort1Device", 37)
        v.joyport_set(0, 0xFF)
        d.key(HOME)
        d.key(RETURN, 3)                                # drive A
        d.key(HOME)
        d.key(DOWN)
        if d.text("entryName").upper().startswith("GEOWRITE"):
            d.key(DOWN)
        print("  opened:", d.text("entryName"))
        d.key(RETURN, 12)
        name = bytes(v.mem_get(d.kernal["taskName"], d.kernal["taskName"] + 7, APP))
        d.check(tag + "geoWrite runs", name, b"geoWrite")
        first = d.picture()
        save("first")
        ok = wheel(WHEEL_DOWN, CLICKS)
        down = d.picture()
        save("down")
        d.check(tag + "%d clicks down: the text moved" % CLICKS, d.same(first, down) is None, False)
        ok = wheel(WHEEL_UP, CLICKS) and ok
        d.check(tag + "as many up: the picture as before", again(), True)
        ok = wheel(WHEEL_UP) and ok
        d.check(tag + "at the top: nothing more", again(), True)
        d.check(tag + "the pointer's place and mouseOn kept, no click left", ok, True)
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
