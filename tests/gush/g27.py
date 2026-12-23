#!/usr/bin/env python3
"""Copying from drive E onto DNP drives in VICE: the target's block map
(the user's hand test of Beta 5, 2026-12-23: gush copied from E, its
blocks still free in the image's BAM, so the next files were written over
it). The driver kept every native BAM out of the working copy while E was
shown (reudrv.s, sysActive), the target's too: neither read nor written.

Onto an empty DNP on C (D empty: E is shown in it; with four drives in
use a copy from E is refused, sysenter.s module 119): files from E and B,
folders, a delete. At the end C's image from the REU: every chain
followed, the map compared (tests/drives/dnpmap.py).
Usage: tests/gush/g27.py
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT, ROOT, apprun  # noqa: E402

sys.path.insert(0, os.path.join(ROOT, "tests", "drives"))
from dnpmap import problems  # noqa: E402

GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
TRACKS = 4


def image():
    dnp = os.path.join(OUT, "g27-c.dnp")
    if os.path.exists(dnp):
        os.remove(dnp)
    subprocess.run([sys.executable, GEOSDISK, "new", dnp, "--name=g27", "--tracks=%d" % TRACKS],
                   check=True, capture_output=True)
    return dnp


def main():
    os.makedirs(OUT, exist_ok=True)
    os.environ["APPRUN_DRIVE_C"] = image()
    path = os.path.join(OUT, "words")
    open(path, "wb").write(b"alpha beta\r" * 200)
    g = Gush("g27", 6808, [path])
    try:
        g.start()
        for line, settle in (("cp /e/gush /c", 6), ("cp /b/WORDS /c", 3), ("mkdir /c/F", 2),
                             ("cp /e/bin/wc /c/F", 3), ("cp /b/WORDS /c/F/W2", 3),
                             ("rm -f /c/WORDS", 3), ("ls /c/F", 2)):
            g.run(line, settle=settle)
        g.check("the files are there", sorted(g.lines()[-2].split()), ["W2", "wc"])
        base = g.v.mem_get(0x88C9, 0x88C9)[0]           # ramBase of C
        g.png("g27")
    finally:
        g.stop()
    reu = open(apprun.REU_IMAGE, "rb").read()
    g.check("C's block map", problems(reu[base << 16:(base + TRACKS) << 16]), [])
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
