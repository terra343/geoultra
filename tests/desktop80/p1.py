#!/usr/bin/env python3
"""The pointer's hourglass goes away again (src/desktop/icons.s Busy, Idle,
IdleKeep) in x128, 40 or 80 columns: after a folder, two panes (until
2026-12-25 it stayed there: panes.s Sorted took the list's sort without
giving the pointer back), one list again. The 40-column desktop is the
C64's. The pointer is compared with the arrow at the same place.
Usage: tests/desktop80/p1.py 40|80
"""
import sys

from t1 import Tasks, start128
from w1 import APP, DOWN, LEFT, PANES, RETURN, TOP, VAR

AT = (300, 170)                                     # over an empty part of every view


def main():
    columns = int(sys.argv[1])
    with start128.system128(options=["-VDC64KB"], columns=columns) as v:
        d = Tasks(v, columns)
        d.at_mainloop()
        d.picture()

        def pointer():
            """The dots that are not the background's (16 x 16 around AT)."""
            d.move(*AT)
            d.on(1.5)
            if not d.wide:
                return bytes(v.mem_get(0x31, 0x32, VAR))    # (sprite 0's picture: msePicPtr)
            w, _, pix = v.screen_pixels(vdc=True)
            rows = [pix[(TOP + y) * w + LEFT + AT[0]:(TOP + y) * w + LEFT + AT[0] + 24] for y in range(AT[1], AT[1] + 14)]
            return [[c != rows[-1][-1] for c in r] for r in rows]

        def quiet():
            """Nothing being read or drawn."""
            d.picture()
            return d.byte("busyDepth"), d.byte("sortPending")
        quiet()
        arrow = pointer()
        for title, act in (("a folder", lambda: d.key(RETURN, 3)), ("two panes", lambda: d.key(PANES, 3)),
                           ("the other pane's cursor", lambda: d.key(DOWN)), ("one list again", lambda: d.key(PANES, 3))):
            act()
            idle = quiet()
            d.check("%d: %s: the arrow back" % (columns, title), (idle, pointer() == arrow), ((0, 0), True))
        v.mem_set(d.lbl["busyDepth"], b"\0", APP)
        d.call("Busy")
        d.check("%d: busy: another pointer" % columns, pointer() == arrow, False)
        d.call("Idle")
        d.check("%d: idle: the arrow" % columns, pointer() == arrow, True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
