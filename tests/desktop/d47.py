#!/usr/bin/env python3
"""The pointer's picture from msePicPtr, as GEOS 2.0 draws it on every
MainLoop pass (issue #15: the pointer chosen in the Preference Manager
never showed; irq.s PtrPic). In VICE, with GeoUltra's desktop running:
- sprite 0 and mousePicData hold the design (pointerPic) after the start;
- a picture written into mousePicData (what the Preference Manager does)
  is in sprite 0 a moment later, with the GEOS 2.0 offsets (24, 50);
- msePicPtr pointed at another picture: that one;
- msePicPtr back and the design in mousePicData: the design's offsets.
Usage: tests/desktop/d47.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush  # noqa: E402

SPRITE_PICS = 0x8A00
MOUSE_PIC = 0x84C1
MSE_PIC_PTR = 0x31
OTHER = 0x0340                  # (the cassette buffer: free under GEOS)


def main():
    k = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d47", 6794)
    check, v = g.check, g.v

    def sprite():
        return bytes(v.mem_get(SPRITE_PICS, SPRITE_PICS + 62))

    def offsets():
        return (v.mem_get(k["PtrDX"], k["PtrDX"])[0], v.mem_get(k["PtrDY"], k["PtrDY"])[0])

    def settle():
        v.resume()
        time.sleep(1.5)
        v.ping()

    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        design = bytes(v.mem_get(k["pointerPic"], k["pointerPic"] + 62))
        check("mousePicData holds the design", bytes(v.mem_get(MOUSE_PIC, MOUSE_PIC + 62)), design)
        check("sprite 0 the design", sprite(), design)
        check("msePicPtr: mousePicData", bytes(v.mem_get(MSE_PIC_PTR, MSE_PIC_PTR + 1)),
              bytes([MOUSE_PIC & 0xFF, MOUSE_PIC >> 8]))
        mine = bytes((0xFF if i % 3 == 0 else 0x81) for i in range(63))
        v.mem_set(MOUSE_PIC, mine)
        settle()
        check("a picture in mousePicData (the Preference Manager's): in sprite 0", sprite(), mine)
        check("with the GEOS 2.0 offsets", offsets(), (24, 50))
        other = bytes((i * 7) & 0xFF for i in range(63))
        v.mem_set(OTHER, other)
        v.mem_set(MSE_PIC_PTR, bytes([OTHER & 0xFF, OTHER >> 8]))
        settle()
        check("msePicPtr at another picture: that one", sprite(), other)
        v.mem_set(MSE_PIC_PTR, bytes([MOUSE_PIC & 0xFF, MOUSE_PIC >> 8]))
        v.mem_set(MOUSE_PIC, design)
        settle()
        check("back: the design", sprite(), design)
        check("with the design's offsets", offsets(),
              (v.mem_get(k["ptrOffX"] + 1, k["ptrOffX"] + 1)[0],
               v.mem_get(k["ptrOffY"] + 1, k["ptrOffY"] + 1)[0]))
        g.png("desktop-d47")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
