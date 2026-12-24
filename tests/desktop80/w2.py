#!/usr/bin/env python3
"""The 80-column desktop draws only what changes (src/desktop/listshow.s; on
the C64: tests/desktop/d65.py): the cursor past the last row and back, the
scroll strip's arrow and page, a selection, the wide list, the information
panel's and two panes. After each step the picture must be the one a whole
new drawing (ListDraw) gives, and the step must do without ListDraw.
Usage: tests/desktop80/w2.py wide|panel|panes [folder for pictures]
"""
import sys

import w1
from w1 import APP, DOWN, RETURN, Desk, differ, start128

UP = 16


def main():
    view = sys.argv.pop(1)
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Desk(v)
        for _ in range(60):
            d.on(1)
            if int.from_bytes(bytes(v.mem_get(0x849B, 0x849C, APP)), "little") == d.lbl["ClockTick"]:
                break
        d.key(RETURN)

        def step(title, act, top=None):
            """act(); listSeen made 2 before it: ListDraw writes 1 there."""
            d.picture()
            v.mem_set(d.lbl["listSeen"], bytes([2]), APP)
            act()
            now = d.picture()
            d.save("w2-" + title.split(":")[0].replace(" ", "-"))
            alone = d.byte("listSeen") == 2
            d.call("ListDraw")
            d.check(title, (alone, differ(now, d.picture()), d.byte("top") if top is not None else None),
                    (True, None, top))

        def keys(code, n):
            for _ in range(n):
                d.key(code, 0.6)

        if view == "panel":
            d.click(254, 22)
        if view == "panes":
            d.click(286, 22)
        d.key(18)                                   # HOME
        n = d.byte("rows")
        step(view + " cursor down: two rows drawn", lambda: keys(DOWN, 2), 0)
        step(view + " past the last row: moved up", lambda: keys(DOWN, n), 3)
        step(view + " three more", lambda: keys(DOWN, 3), 6)
        step(view + " back over the first row: moved down", lambda: keys(UP, n + 1), 4)
        x = {"wide": 625, "panel": 455, "panes": 375}[view]
        step(view + " the strip's lower arrow", lambda: d.click(x, 186), 5)
        step(view + " a row selected", lambda: d.click(300, 96), 5)
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
