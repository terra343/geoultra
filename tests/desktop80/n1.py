#!/usr/bin/env python3
"""The name boxes of the desktop for 80 columns (the user's C128, 2026-12-25:
New folder began with an old path, and deleting left marks): New folder
begins empty, its line is the desktop's own, typed letters all deleted leave
the picture as it was (but for the blinking prompt, one column), and RETURN
hands the name on.
Usage: tests/desktop80/n1.py [folder for pictures]
"""
import sys

from t1 import Tasks
from w1 import APP, LEFT, TOP, VAR
import screen128
import start128

STRING = 0x24                           # GetString's buffer pointer
RETURN, BACKSPACE = 13, 8
RUBOUT = 29


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Tasks(v, 80)
        d.picture()

        def shot(name):
            w, h, pix = v.screen_pixels(vdc=True)
            if len(sys.argv) > 1:
                screen128.save_png((w, h, pix), "%s/n1-%s.png" % (sys.argv[1], name), True)
            return [bytes(pix[(TOP + y) * w + LEFT + 160:(TOP + y) * w + LEFT + 460]) for y in range(32, 128)]

        def line():
            at = v.mem_get(STRING, STRING + 1, VAR)
            return at[0] | at[1] << 8

        def typed():
            return d.text("input")

        def columns(a, b):
            return sorted({x for p, q in zip(a, b) for x in range(len(p)) if p[x] != q[x]})

        d.move(620, 185)
        d.call("NewFolder", s=3)
        d.check("New folder: the line is the desktop's", line(), d.lbl["input"])
        d.check("it begins empty", typed(), "")
        empty = shot("empty")
        d.press(*b"asdfwm", s=.3)
        d.check("six letters are on the screen", len(columns(empty, shot("typed"))) > 20, True)
        d.press(*[RUBOUT] * 3 + [BACKSPACE] * 3, s=.3)
        d.check("all deleted: at most the prompt differs", len(columns(empty, shot("deleted"))) <= 1, True)
        d.press(*b"new one", RETURN, s=.3)
        d.on(2)
        d.check("RETURN: the name", typed(), "new one")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
