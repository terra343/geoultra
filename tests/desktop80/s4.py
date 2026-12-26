#!/usr/bin/env python3
"""Scrolling back in GeoUltra128's gush (#69; src/gush/back.s), 40 or 80 columns:
72 lines written, then C= with cursor up and down, the wheel's codes and the
way back. In 80 columns the picture is read dot by dot from the VDC, in 40
from the bitmap.
Usage: tests/desktop80/s4.py 40|80 [folder for pictures]
"""
import sys

WIDTH = int(sys.argv.pop(1))

import os                                       # noqa: E402
from w1 import APP                              # noqa: E402
import gush40                                   # noqa: E402
import s1                                       # noqa: E402
import start128                                 # noqa: E402

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "gush"))
UP, DOWN, WHEEL_UP, WHEEL_DOWN = 0x90, 0x91, 0xFE, 0xFF


def main():
    text = s1.TEXT if WIDTH == 80 else gush40.TEXT
    with start128.system128(options=["-VDC64KB"] if WIDTH == 80 else [], columns=WIDTH) as v:
        d = s1.Shell(v) if WIDTH == 80 else gush40.Shell(v, 40)
        if WIDTH == 80:
            d.picture()
        else:
            import g35
            glyphs = g35.font()
        d.call("Gush", s=6)
        d.lbl = s1.table("gush128", "gush.lbl")

        def picture(name=None):
            """The text's rows as they are on the screen, and the dots."""
            if WIDTH == 80:
                bits = d.screen(name)
                return [d.read(bits, r).rstrip() for r in range(1, text + 1)], bits[8:140]
            bits = bytes(v.mem_get(0xA000, 0xBF3F, APP))
            rows = []
            for r in range(1, text + 1):
                out = ""
                for c in range(gush40.COLS):
                    at, bit = r * 320 + (c * 6 // 8) * 8, c * 6 % 8
                    out += glyphs.get(bytes((bits[at + y] << 8 | (bits + bytes(8))[at + y + 8]) >> (8 - bit) & 0xFC
                                            for y in range(8)), "?")
                rows.append(out.rstrip())
            return rows, bits[320:]

        def key(code, times=1):
            for _ in range(times):
                d.press(code, s=0.5)
            d.on(1)

        def same(title, back):
            got = picture("%s" % title.replace(" ", "-"))[0]
            first = len(whole) - text - back
            want = whole[first:first + text]
            # (80 columns: the pointer stands on some cells at the right)
            d.check(title, (d.byte("backAt"), [a.rstrip("? ") for a in got]), (back, want))

        d.type("for a in 1 2 3 4 5 6 7 8;do for b in 1 2 3 4 5 6 7 8 9;do echo line $a$b;done;done", s=6)
        whole = ["line %d%d" % (a, b) for a in range(1, 9) for b in range(1, 10)] + ["$"]
        d.check("the lines are there", [r.rstrip() for r in d.rows()][-3:], ["line 88", "line 89", "$"])
        before = picture()[1]
        key(WHEEL_UP)
        same("a click", 1)
        key(UP, 2)
        same("two keys", 25)
        key(DOWN)
        same("a key on", 13)
        key(UP, 2)
        same("up again", 37)
        d.press(ord("e"), s=0.5)
        d.on(1)
        d.check("a letter: the present", (d.byte("backAt"), d.rows()[-1].rstrip()), (0, "$ e"))
        key(DOWN)
        d.check("the same dots as before", picture()[1][:len(before) - 320] == before[:len(before) - 320], True)
        key(WHEEL_UP, 2)
        key(WHEEL_DOWN, 3)
        d.check("moved there and back: the same dots", (d.byte("backAt"),
                picture()[1][:len(before) - 320] == before[:len(before) - 320]), (0, True))
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
