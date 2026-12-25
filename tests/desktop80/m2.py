#!/usr/bin/env python3
"""The desktop's menus have the menu bar's colours: nothing of what lies under
them (blue icons, headings) shows in the letters, and closed again the
picture is as it was. Every menu of the bar and geos > GeoUltra, by the mouse
in x128, with the 80- or the 40-column desktop (the C64's). The user's hand
test of 2026-12-25: geos > GeoUltra had no routine for its colours.
Usage: tests/desktop80/m2.py 40|80 [folder for pictures]
"""
import os
import sys

import w1
from t1 import HOME, Tasks
from w1 import APP, VAR, start128

MENU_NUMBER = 0x84B7                                        # menuNumber
BAR = ("geosMenu", "fileMenu", "viewMenu", "goMenu", "clipMenu")


def main():
    columns = int(sys.argv.pop(1))
    wide, first = columns * 8, 0 if columns == 80 else 16       # (Tasks.picture: 40 columns from line 16)
    with start128.system128(options=["-VDC64KB"], columns=columns) as v:
        d = Tasks(v, columns)
        d.at_mainloop()
        d.key(HOME)
        before = d.picture()

        def rect(name):
            b = v.mem_get(d.lbl[name], d.lbl[name] + 5, APP)
            return b[0], b[1], b[2] | b[3] << 8, b[4] | b[5] << 8

        def pixels():
            """The whole screen's, the menu open: the pointer where it is."""
            w, h, pix = v.screen_pixels(vdc=True) if columns == 80 else v.screen_pixels()
            left, top = (w1.LEFT, w1.TOP) if columns == 80 else ((w - 320) // 2, (h - 200) // 2)
            return [bytes(pix[(top + y) * w + left:(top + y) * w + left + wide]) for y in range(200)]

        def colours(name):
            top, bottom, left, right = rect(name)
            rows = pixels()
            if len(sys.argv) > 1 and columns == 80:
                w1.screen128.save_png(v.screen_pixels(vdc=True), os.path.join(sys.argv[1], "m2-%s.png" % name), True)
            # (without the pointer and its frame)
            x0, y0 = int.from_bytes(v.mem_get(0x3A, 0x3B, VAR), "little"), v.mem_get(0x3C, 0x3C, VAR)[0]
            return len({rows[y][x] for y in range(top + 1, bottom) for x in range(left + 1, right)
                        if not (y0 - 3 <= y <= y0 + 22 and x0 - 3 <= x <= x0 + 26)})

        # What lies under the menus in a colour of its own (yellow on blue), as
        # icons are; else a menu that shows it looks right on the grey desk.
        # (py0-py1 by px0-px1: cells of the C64's layout, 40 a row)
        d.call("Paint", [x for n, value in (("px0", 0), ("px1", 39), ("py0", 2), ("py1", 22), ("pcol", 0x67))
                         for x in (0xA9, value, 0x8D, d.lbl[n] & 255, d.lbl[n] >> 8)])
        before = d.picture()

        for name in BAR:
            title = rect(name)[2] + 8                           # (each menu stands under its title)
            d.mouse(title, 6, s=2)
            d.check("%d: %s open" % (columns, name), v.mem_get(MENU_NUMBER, MENU_NUMBER, APP)[0], 1)
            d.check("%d: %s, its colours" % (columns, name), colours(name), 2)
            last = name
            if name == "geosMenu":
                d.mouse(40, rect(name)[0] + 7, s=2)
                last = "sysMenu"
                d.check("%d: geos > GeoUltra open" % columns,
                        v.mem_get(MENU_NUMBER, MENU_NUMBER, APP)[0], 2)
                d.check("%d: geos > GeoUltra, its colours" % columns, colours(last), 2)
                # back into the menu it came from: only the submenu closes
                # (the user's hand test D9: the desktop's colours at its edge)
                top, bottom, left, right = rect(name)
                d.move(left + 20, bottom - 5)
                d.on(1)
                d.check("%d: only the submenu closed" % columns,
                        v.mem_get(MENU_NUMBER, MENU_NUMBER, APP)[0], 1)
                d.check("%d: the geos menu's colours after it" % columns, colours(name), 2)
                d.move(right - 8, bottom - 5)               # (the pointer over the menu's other end)
                d.on(1)
                d.check("%d: at its left end too" % columns, colours(name), 2)
            d.move(wide - 20, 150)                              # off the menus: they close
            d.on(2)
            after = d.picture()
            other = [i for i in range(len(before)) if before[i] != after[i]]
            d.check("%d: closed, the picture as it was (line, dot)" % columns,
                    (divmod(other[0], wide)[0] + first, other[0] % wide) if other else None, None)
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
