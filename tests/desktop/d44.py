#!/usr/bin/env python3
"""GeoUltra's desktop in VICE: a document opens with its application when
the application lies in a folder above the document's (the user's hand
test, 2026-12-04: geoPaint in Graphics/, a picture in Graphics/Samples/,
geoPaint showed its open dialog). Drive B is a native image made here:
Graphics/GEOPAINT and Graphics/Samples/PCJoy_schem, taken from the user's
applications DNP (GEOS_MP_DISK, default private/geoultra-apps.dnp; skipped
when missing, never committed). The desktop goes into /b/Graphics/Samples
and opens the picture: the document's folder stays current (appfind.s
Above), geoPaint finds itself in the folder above (rootmerge.s:
FindFTypes and FindFile for applications) and opens the picture: its name
in dataFileName, the disk's name in dataDiskName (not the folder
"Graphics"), and no dialog box (before: its open dialog, then "Disk error
encountered" while it looked for itself).
With --palette: the same with a theme that carries a palette in use
(hasPal; VICE has no theme files): the start sends the Ultimate's own
palette first (desktop.s Leave), which destroyed the document's names in
r2 and r3 (the user's hand test 2026-12-05, issue #19: geoPaint did not
start, and the desktop's task kept geoPaint's name).
Screen: build/harness/gush/desktop-d44.png (desktop-d44p.png).
Usage: tests/desktop/d44.py [--palette]
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

SOURCE = os.environ.get("GEOS_MP_DISK", os.path.join(ROOT, "private", "geoultra-apps.dnp"))
GEOSDISK = [sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")]
KEY_DOWN, KEY_HOME, CR = 17, 18, 13
DOC = "PCJoy_schem"


def disk():
    """The test DNP: Graphics/GEOPAINT, Graphics/Samples/PCJoy_schem."""
    tmp = os.path.join(OUT, "d44")
    os.makedirs(tmp, exist_ok=True)
    img = os.path.join(tmp, "d44.dnp")
    if os.path.exists(img):
        os.remove(img)
    run = lambda *a: subprocess.run(GEOSDISK + list(a), check=True, capture_output=True)
    run("extract", SOURCE, "Graphics/GEOPAINT", "Graphics/Clip Art/" + DOC, "--out=" + tmp)
    run("new", img, "--name=D44TEST", "--tracks=8")
    run("mkdir", img, "Graphics")
    run("mkdir", img, "Graphics/Samples")
    run("add", img, os.path.join(tmp, "Graphics_GEOPAINT.cvt"), "--folder=Graphics")
    run("add", img, os.path.join(tmp, "Graphics_Clip Art_" + DOC + ".cvt"), "--folder=Graphics/Samples")
    return img


def main():
    if not os.path.exists(SOURCE):
        print("skip: no %s (the user's own applications disk)" % SOURCE)
        sys.exit(0)
    k = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    palette = "--palette" in sys.argv
    tag = "desktop-d44p" if palette else "desktop-d44"
    g = Gush(tag, 6642, disk=disk())
    check, v = g.check, g.v

    def path():
        v.ping()
        return bytes(v.mem_get(k["path"], k["path"] + 31)).split(b"\0")[0].decode("latin1")
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        if palette:
            v.ping()
            v.mem_set(k["hasPal"], b"\x01")                    # (a theme with one)
        g.keys([KEY_HOME, KEY_DOWN, CR], settle=1)             # "/": a, b ...: b
        time.sleep(4)
        for _ in ("Graphics", "Samples"):                     # (.., then the folder)
            g.keys([KEY_HOME, KEY_DOWN, CR], settle=1)
            time.sleep(4)
        check("in /b/Graphics/Samples", path(), "/b/Graphics/Samples")
        kl = {}
        for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
            p = line.split()
            kl.setdefault(p[2].lstrip("."), int(p[1], 16))
        g.keys([KEY_HOME, KEY_DOWN], settle=0.5)               # the picture,
        v.checkpoint(kl["DoDlgBox"])                            # a dialog watched
        g.keys([CR], settle=0.2)
        dialog = True
        try:
            v.wait_event(RESP_CHECKPOINT, timeout=60)           # (warp: geoPaint
        except Exception:                                       # is up well before)
            dialog = False
        v.ping()
        name = bytes(v.mem_get(0x8442, 0x8451)).split(b"\0")[0]
        dname = bytes(v.mem_get(0x8453, 0x8462)).split(b"\xa0")[0]
        check("geoPaint started with the picture (dataFileName, dataDiskName)",
              (name, dname), (DOC.encode(), b"D44TEST"))
        check("no dialog box (its open dialog, a disk error)", dialog, False)
        g.png(tag)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
