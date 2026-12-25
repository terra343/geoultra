#!/usr/bin/env python3
"""The picture a task leaves in the VDC's colour mode 1 (640 x 176, its
colours at VDC $3880-$3F5F) on GeoUltra128: put away and fetched back
(task128.s, module 176, PicOut and PicIn, called from MainLoop: the desktop
itself draws 200 lines, over these colours), the last rows' colours too
(until 2026-12-25 the last 96 cells were left out). x128, 80 columns.
Usage: tests/desktop80/t2.py [folder for pictures]
"""
import sys

from t1 import Tasks, start128
from w1 import APP, STUB, TOP

SETCOLORMODE, COLORRECTANGLE = 0xC2F5, 0xC2FB
COLOUR = 0x8E                           # (the last two rows' cells: red pixels on light grey)


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Tasks(v, 80)
        d.at_mainloop()
        d.on(3)
        ovl = d.kernal["OvlCall"]
        mode1 = [0xA9, 1, 0x20, SETCOLORMODE & 0xFF, SETCOLORMODE >> 8]
        d.call(None, mode1 + [0xA9, 160, 0x85, 6, 0xA9, 175, 0x85, 7, 0xA9, 0, 0x85, 8, 0x85, 9,    # r2, r3
                              0xA9, 639 & 0xFF, 0x85, 10, 0xA9, 639 >> 8, 0x85, 11,                 # r4: 0-639, 160-175
                              0xA9, COLOUR, 0x20, COLORRECTANGLE & 0xFF, COLORRECTANGLE >> 8], 3)

        def picture(name):
            d.save(name)
            w, h, pix = v.screen_pixels(vdc=True)
            return [bytes(pix[y * w:y * w + w]) for y in range(TOP + 16, h)]     # (without the clock's lines)
        before = picture("t2-before")
        d.check("the colour is there", 8 in set(b"".join(before)), True)
        sub = STUB + 0x40                               # (OvlCall takes its stub's return address)

        def module(entry):
            """jsr to a stub for module 176's ENTRY, written just before: the
            desktop's overlays do not come here."""
            v.mem_set(sub, bytes([0x20, ovl & 0xFF, ovl >> 8, 176, entry]), APP)
            return [0x20, sub & 0xFF, sub >> 8]
        d.call(None, [*module(0), *mode1], 3)       # out, then all cells as they start
        d.check("gone", 8 in set(b"".join(picture("t2-gone"))), False)
        d.call(None, module(3), 3)           # in
        after = picture("t2-after")
        d.check("back: the lines that differ", [y for y in range(len(before)) if before[y] != after[y]], [])
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
