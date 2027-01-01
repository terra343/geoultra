#!/usr/bin/env python3
"""A program's box for a document's name (docs/design/FILEBOX.md "The name box", #70) on GeoUltra128: the
letters of the drives and "folder" in it. 80: geoWrite 128, 40: the C64's geoPaint or
geoWrite. "Create", the drive with
the DNP by its letter, "folder", a folder, a name: is the document in that folder?
With the user's own programs (private/, GEOULTRA128_SERIAL as in gwwheel128.py; GEOS_DE_WRITE_DISK as in tests/drives/drvletters.py); else skipped. Screens: build/uci/namebox-*.png.
With "four" all drives are in use, A a DNP (the user's C128, 2027-01-01): only the box, on A, C and D.
With "empty" the DNP has no folders: Open in its list does nothing.
Usage: tests/uci/namebox.py 40|80 [write] [empty|four]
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
from t1 import APP, DOWN, HOME, RETURN  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)

PRIVATE = os.environ.get("GEOULTRA_PRIVATE", os.path.join(ROOT, "private"))
# columns: the disk, the program on it, its name as a task, the serial number it was installed under
SOURCE = {80: (os.path.join(PRIVATE, "geoultra-apps128-unkeyed.dnp"), "Office 128/GEOWRITE 128", b"geoWrite",
               localcfg.get("GEOULTRA128_SERIAL", "")),
          40: (localcfg.disk("GEOS_DE_WRITE_DISK", "d1b-installiert-4755.d64"), "GEOPAINT", b"geoPaint", "4755"),
          "write": (localcfg.disk("GEOS_DE_WRITE_DISK", "d1b-installiert-4755.d64"), "GEOWRITE", b"geoWrite", "4755")}


def main():
    columns = int(sys.argv[1])
    empty, four = "empty" in sys.argv[2:], "four" in sys.argv[2:]
    which = "write" if "write" in sys.argv[2:] else columns
    disk, program, task, serial = SOURCE[which]
    if not (os.path.exists(disk) and serial):
        print("skip: no program or no GEOULTRA128_SERIAL (the user's own)")
        return
    tag, scale = "%d: " % columns, 2 if columns == 80 else 1
    root = vicestick.stick("namebox-%s%s" % (which, "e" * empty + "4" * four))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    tool = [sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")]
    a, c = os.path.join(home, "a.dnp" if four else "a.d81"), os.path.join(home, "c.dnp")

    def run(*args):
        return subprocess.run([*tool, *args], check=True, capture_output=True, text=True).stdout
    run("extract", disk, program, "--out=" + root)
    run("new", a, "--name=Programs", *["--tracks=16"] * four)
    run("new", c, "--name=Papers", "--tracks=8")
    for name in () if empty else ("Letters", "Bills"):
        run("mkdir", c, name)
    run("add", a, *[os.path.join(p, f) for p, _, fs in os.walk(root) for f in fs if f.lower().endswith(".cvt")])
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\nC=/usb0/GEOULTRA128/c.dnp\r\n".replace("a.d81", os.path.basename(a)) +
        "B=/usb0/GEOULTRA128/b.d81\r\nD=/usb0/GEOULTRA128/d.d81\r\n" * four)
    for x in "bd" * four:
        run("new", os.path.join(home, x + ".d81"), "--name=Disk " + x)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\nserial=%s\r\n[desktop]\r\n" % serial)
    vicestick.use128()
    with _h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)

        def shot(name):
            t1.w1.screen128.save_png(v.screen_pixels(vdc=columns == 80), os.path.join(ROOT, "build", "uci", "namebox-%s%s-%s.png" % (which, "e" * empty + "4" * four, name)), columns == 80)

        def click(x, y, s=3):
            d.mouse(x * scale, y, s=s)
        d.check(tag + "the desktop", _h1.desktop(d), True)
        for key, s in ((HOME, 0.5), (RETURN, 3), (HOME, 0.5), (DOWN, 0.5), (RETURN, 12)):
            d.key(key, s)
        d.check(tag + "the program runs", bytes(v.mem_get(d.kernal["taskName"], d.kernal["taskName"] + 7, APP)), task)
        shot("start")
        click(102 if which == 80 else 187, 63)  # Create ("erstellen" is further right)
        shot("name")
        if four:
            for x, name in ((111, "D"), (98, "C"), (72, "A")):
                click(x, 96)
                shot("on" + name)
                d.check(tag + "drive " + name, v.mem_get(0x8489, 0x8489, APP)[0], ord(name) - 57)
            sys.exit(0 if d.ok else 1)
        click(98, 96)                           # C
        shot("letter")
        d.check(tag + "drive C", v.mem_get(0x8489, 0x8489, APP)[0], 10)
        click(132, 96)                          # folder
        shot("folders")
        click(100, 60, 1)                       # /Letters, the second
        click(210, 88)                          # Open: into it
        shot("opened")
        click(210, 110)                         # OK: back to the name
        shot("back")
        for ch in "NBTEST\r":
            old = v.mem_get(0x84A3, 0x84A4, APP)    # (keys go to whoever has keyVector now)
            d.lbl = dict(d.lbl, Key=old[0] | old[1] << 8)
            d.key(ord(ch), 0.5)
        d.on(8)
        shot("end")
    d.check(tag + "the document is in the folder", ("NBTEST" if empty else "Letters/NBTEST") in run("list", c), True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
