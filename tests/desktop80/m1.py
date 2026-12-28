#!/usr/bin/env python3
"""geos > switch to 80 (40) columns, by the mouse in x128: the other desktop
comes up on its screen, with the same folder; back again: the first one's
picture as it was; then there and back with C=8. The pointer from the far right of 80 columns is inside 40.
Usage: tests/desktop80/m1.py 40|80 [folder for pictures]
"""
import os
import sys

import w1
from t1 import Tasks
from w1 import APP, VAR, start128, table

TITLES = {40: "desktop", 80: "desktop80"}


def main():
    first = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    out = sys.argv[2] if len(sys.argv) > 2 else None
    with start128.system128(options=["-VDC64KB"], columns=first) as v:
        d = Tasks(v, first)
        d.at_mainloop()                 # (before it $3F may not be set yet: a 40-column picture)
        before = d.picture()

        def switch(now):
            """The item clicked on the screen of NOW columns; the new mode."""
            d.lbl = table(TITLES[now], "desktop.lbl")
            menu = d.lbl["geosMenu"]
            d.mouse(12, 6, s=2)         # (it moves the pointer into the menu: no release here)
            n = v.mem_get(menu + 6, menu + 6, APP)[0] & 0x1F
            top, bottom = v.mem_get(menu, menu + 1, APP)
            d.check("%d columns: the menu's height" % now, bottom - top, 14 * n)
            if out:
                v.display(os.path.join(out, "m1-%d.png" % now)) if now == 40 else w1.screen128.save_png(
                    v.screen_pixels(vdc=True), os.path.join(out, "m1-%d.png" % now), True)
            d.mouse(60, bottom - 7, s=8)
            return 80 if v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80 else 40

        other = 120 - first
        if first == 80:
            d.move(600, 100)
        d.check("%d columns: the other mode" % first, switch(first), other)
        d.lbl = table(TITLES[other], "desktop.lbl")
        there = d.picture()
        d.check("%d columns: a desktop there" % other, len(set(there)) > 2 and d.byte("count") > 0, True)
        x = int.from_bytes(v.mem_get(0x3A, 0x3B, VAR), "little")
        d.check("%d columns: the pointer on the screen" % other, x < other * 8, True)
        if out:
            v.display(os.path.join(out, "m1-there40.png")) if other == 40 else w1.screen128.save_png(
                v.screen_pixels(vdc=True), os.path.join(out, "m1-there80.png"), True)
        d.check("%d columns: back" % other, switch(other), first)
        d.lbl = table(TITLES[first], "desktop.lbl")
        after = d.picture()
        wide = first * 8
        other = [n for n in range(len(before)) if before[n] != after[n]]
        d.check("%d columns: dots that are not as before (the first: x %d, y %d)"
                % (first, *(divmod(other[0], wide)[::-1] if other else (0, 0))), len(other), 0)
        for now, then in ((first, 120 - first), (120 - first, first)):      # C=8, there and back
            d.lbl = table(TITLES[now], "desktop.lbl")
            d.key(0x80 | ord("8"), 8)
            d.check("%d columns: C=8, the other mode" % now, 80 if v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80 else 40, then)
        if other and out:
            v.display(os.path.join(out, "m1-back.png")) if first == 40 else w1.screen128.save_png(
                v.screen_pixels(vdc=True), os.path.join(out, "m1-back.png"), True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
