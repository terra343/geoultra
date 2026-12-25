#!/usr/bin/env python3
"""gush in 40 columns on the C128: the same program as in 80 (s1.py), with its
other screen part (src/gush/gush128.cfg PART40). Letters typed, a long line,
scrolling, clear, the way back to the desktop.
Usage: tests/desktop80/gush40.py [folder for pictures]
"""
import os
import sys

from t1 import Tasks
from w1 import APP, table
import screen128
import start128

COLS, TEXT = 53, 24


class Shell(Tasks):
    def rows(self):
        at = self.lbl["shadow"]
        data = bytes(self.v.mem_get(at, at + TEXT * COLS - 1, APP))
        return [data[i:i + COLS].decode("latin1").replace("\0", " ").rstrip() for i in range(0, len(data), COLS)]

    def type(self, text, s=2.0):
        for ch in text + "\r":
            self.press(ord(ch), s=0.3)
        self.on(s)

    def shot(self, name):
        if len(sys.argv) > 1:
            screen128.save_png(self.v.screen_pixels(vdc=False), os.path.join(sys.argv[1], "gush40-%s.png" % name), False)


def main():
    with start128.system128(columns=40) as v:
        d = Shell(v, 40)
        d.call("Gush", s=6)
        d.lbl = table("gush128", "gush.lbl")
        rows = d.rows()
        d.check("the prompt", any(r.startswith("$") for r in rows), True)
        d.shot("start")
        d.type("echo " + "0123456789" * 6)
        rows = d.rows()
        d.check("53 letters, the rest below", ("0123456789" * 5 + "012" in rows, "3456789" in rows), (True, True))
        for _ in range(3):
            d.type("help", s=4)
        d.check("scrolled: at the last row", d.byte("conRow") >= TEXT - 1, True)
        d.shot("scroll")
        d.type("clear")
        d.check("clear: only the prompt", [r for r in d.rows() if r], ["$"])
        d.type("exit", s=6)
        d.lbl = table("desktop", "desktop.lbl")
        d.check("exit: the desktop", d.text("path") != "", True)
        d.shot("desktop")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
