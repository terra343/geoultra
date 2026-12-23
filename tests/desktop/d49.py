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
The menu bar is there before anything that waits (the user, 2026-12-23:
missing behind this note): at the start when StartNote is reached, and
after Redraw (Back) when the list is read.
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

    def bar():
        """The menu's words on the screen: pixels in rows 3-11, x 8-143."""
        rows = [bytes(v.mem_get(0xA000 + (y >> 3) * 320 + 8 + (y & 7) + 8 * c,
                                0xA000 + (y >> 3) * 320 + 8 + (y & 7) + 8 * c))[0]
                for y in range(3, 12) for c in range(17)]
        return sum(b != 0 for b in rows) > 40

    def stopped():
        v.ping()
        return v.regs_get()["PC"]

    regs_set = v.regs_set

    def go(regs):                       # (runsys' last step: stop at StartNote)
        v.checkpoint(k["StartNote"], temporary=True)
        regs_set(regs)

    try:
        v.regs_set = go
        g.runsys("GeoUltra Desktop", wait=6)
        v.regs_set = regs_set
        check("the start stops at its note, the menu bar drawn", (stopped() == k["StartNote"], bar()),
              (True, True))
        v.resume()
        time.sleep(4)
        v.ping()
        check("the desktop started", v.mem_get(k["count"], k["count"])[0] > 0, True)
        v.checkpoint(k["ListRead"], temporary=True)
        call(k["Back"])
        check("Back: the list read with the menu bar drawn", (stopped() == k["ListRead"], bar()),
              (True, True))
        v.resume()
        time.sleep(3)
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
