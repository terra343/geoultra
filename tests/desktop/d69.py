#!/usr/bin/env python3
"""The sidebar's lines stay whole (#137), in VICE: from under the toolbar to
the status line, at the screen's left edge and at the sidebar's right one, each
row's dot is set and its cell has the sidebar's own colours: beside the
headings and the open drive's arrow too, at the start, after going into a
drive and back, and for each heading style.
Usage: tests/desktop/d69.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, KEY_STUB, OUT  # noqa: E402

KEY_DOWN, CR = 17, 13
STYLES = ("inverted", "band", "underlined", "plain")


def main():
    k = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    os.makedirs(OUT, exist_ok=True)      # a fresh tree does not have it yet
    one = os.path.join(OUT, "d69-file")
    open(one, "w").write("x\n")
    g = Gush("desktop-d69", 6869, [one + ",s"])
    v, check = g.v, g.check

    def byte(name):
        return v.mem_get(k[name], k[name])[0]

    def call(routine, a):
        """A core routine of the desktop once from MainLoop."""
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                   0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        time.sleep(5)
        v.ping()

    def broken(x):
        """The rows where the line at x has no dot or another colour."""
        bits, cells = bytes(v.mem_get(0xA000, 0xBF3F)), bytes(v.mem_get(0x8C00, 0x8FE7))
        rows = range(byte("topY"), byte("bottom"))
        ink = cells[(byte("bottom") // 8 - 1) * 40 + x // 8]
        return [y for y in rows if not bits[y // 8 * 320 + x // 8 * 8 + y % 8] & 0x80 >> x % 8
                or cells[y // 8 * 40 + x // 8] != ink]

    def lines(what):
        check(what + ": the left line whole", broken(0), [])
        check(what + ": the right line whole", broken(byte("sideW") - 1), [])

    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        lines("at the start")
        g.png("desktop-d69")
        g.keys([KEY_DOWN, CR], settle=0.5)
        time.sleep(4)
        v.ping()
        check("in /b", bytes(v.mem_get(k["path"], k["path"] + 2)), b"/b\0")
        lines("in /b")
        for n, name in enumerate(STYLES):
            v.mem_set(k["tHead"], bytes([n]))
            call(k["Redraw"], 0)
            lines(name)
            g.png("desktop-d69-" + name)
    finally:
        g.stop()
    print("d69: all passed" if g.ok else "d69: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
