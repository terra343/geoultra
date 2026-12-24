#!/usr/bin/env python3
"""The hourglass in 80 columns (the user's C128, 2026-12-25: it never showed;
the soft pointer has a picture of its own, SetMsePic): Busy shows it at once
and through MainLoop, Idle brings the program's own pointer back; the kernal's
KGlass shows it until MainLoop runs again; what lies under it stays as it was.
Usage: tests/desktop80/g1.py [folder for pictures]
"""
import sys

from t1 import Tasks
from w1 import APP, LEFT, TOP, VAR
import screen128
import start128

X, Y = 400, 120                         # the pointer, in the list
WAIT = 0xC0A0                           # (as Tasks.call's stub)
GLASS = [0xFFFF, 0x300C, 0x0E70, 0x03C0, 0x0240, 0x0990, 0x37EC, 0xFFFF]   # sprites.s glass


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Tasks(v, 80)
        d.picture()
        d.move(X, Y)
        d.on(1)

        def shot(name):
            w, h, pix = v.screen_pixels(vdc=True)
            if len(sys.argv) > 1:
                screen128.save_png((w, h, pix), "%s/g1-%s.png" % (sys.argv[1], name), True)
            return [bytes(pix[(TOP + Y + y) * w + LEFT + X:(TOP + Y + y) * w + LEFT + X + 24]) for y in range(-2, 12)]

        def is_glass(area):
            dark = area[2][1]
            rows = [sum((area[2 + y][x] == dark) << 15 - x for x in range(16)) for y in range(8)]
            return rows == GLASS

        arrow = shot("arrow")
        d.check("at rest: the arrow", is_glass(arrow), False)
        d.call("Busy", s=1)
        d.check("Busy: the hourglass, through MainLoop too", is_glass(shot("busy")), True)
        d.call("Idle", s=1)
        d.check("Idle: the arrow, and the picture under it", shot("idle") == arrow, True)

        at = d.kernal["KGlass"]
        d.at_mainloop()
        back = v.regs_get()
        code = [0x20, at & 255, at >> 8, 0x4C, WAIT + 3 & 255, WAIT + 3 >> 8]
        old = v.mem_get(WAIT, WAIT + len(code) - 1, APP)
        v.mem_set(WAIT, bytes(code), APP)
        v.regs_set({"PC": WAIT})
        d.on(1)
        d.check("KGlass: the hourglass while the kernal works", is_glass(shot("kernal")), True)
        v.mem_set(WAIT, old, APP)
        v.regs_set({k: back[k] for k in ("PC", "SP", "FL", "A", "X", "Y") if k in back})
        d.on(1)
        d.check("MainLoop: the arrow again", shot("after") == arrow, True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
