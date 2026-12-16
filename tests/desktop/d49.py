#!/usr/bin/env python3
"""The note after an upgrade (issue #24; src/desktop/note.s StartNote).
In VICE, which reads no SETTINGS.INI: the state an upgrade leaves is set
up (verNew $80, oldVer "0.9.0-build1234": the longest VerCheck keeps,
VER_MAX = 15 characters, so upBuf is filled to its end; the
kernal's guHibOld $C0FD bit 7, as hibresume.s sets it for HIBERNAT.OLD),
then StartNote runs through appMain: a dialog opens with "GeoUltra was
updated", "from 0.9.0-build1234 to <this version>." and the HIBERNAT.OLD lines;
both flags are cleared, so it shows once. The pointer: the hourglass set
first, as ListRead's IdleKeep leaves it until SortNow at the start; the
dialog shows the arrow (issue #63: OK was clicked with the hourglass).
Screen: build/harness/gush/desktop-d49.png.
Usage: tests/desktop/d49.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, KEY_STUB  # noqa: E402

GU_HIB_OLD = 0xC0FD
MSE_PIC_PTR, MOUSE_PIC_DATA = 0x31, 0x84C1
APP_MAIN = 0x849B
OLD = b"0.9.0-build1234"                 # (VER_MAX: desktop.inc)


def main():
    k = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d49", 6796)
    check, v = g.check, g.v

    def call(routine, s=4):
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D,
                                   0x9C, 0x84, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(APP_MAIN, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        time.sleep(s)
        v.ping()

    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        v.ping()
        v.mem_set(k["verNew"], b"\x80")
        v.mem_set(k["oldVer"], OLD + b"\0")
        v.mem_set(GU_HIB_OLD, b"\x80")
        hg = k["Hourglass"]
        v.mem_set(MSE_PIC_PTR, bytes([hg & 0xFF, hg >> 8]))  # (IdleKeep's hourglass)
        call(k["StartNote"])
        pic = v.mem_get(MSE_PIC_PTR, MSE_PIC_PTR + 1)
        check("the dialog with the arrow, not the hourglass (#63)", pic[0] | pic[1] << 8, MOUSE_PIC_DATA)
        g.png("desktop-d49")
        box = bytes(v.mem_get(0xA000 + 6 * 320, 0xA000 + 13 * 320 - 1))
        check("a dialog drawn (its text rows not blank)", any(box), True)
        text = bytes(v.mem_get(k["upBuf"], k["upBuf"] + 40)).split(b"\0")[0]
        ver = bytes(v.mem_get(k["VerText"], k["VerText"] + 10)).split(b"\0")[0]
        check("its second line", text, b"from " + OLD + b" to " + ver + b".")
        check("the flags cleared (shown once)",
              (v.mem_get(k["verNew"], k["verNew"])[0], v.mem_get(GU_HIB_OLD, GU_HIB_OLD)[0] & 0x80),
              (0, 0))
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
