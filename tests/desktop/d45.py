#!/usr/bin/env python3
"""The kernal's own boxes over the desktop get the programs' colours
under them (issue #18, the user's hand test of Beta 2: the desktop's
coloured headings showed through the System error box). In VICE, with
GeoUltra's desktop running: appMain is pointed at a BRK, so MainLoop
runs into it and the kernal shows "System error near $xxxx" (PanicMsg,
load.s). The colour cells under a DEF_DB_POS box and its shadow (card
rows 4-16, cards 8-32) must all be progColours ($C0F4), and the box's
text drawn (the bitmap there not blank). The I/O area is mapped at the
BRK, as in a driver: the text comes from a routine under it (sweep 28).
Usage: tests/desktop/d45.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush  # noqa: E402

APP_MAIN = 0x849B
PROG_COLOURS = 0xC0F4
BRK_AT = 0x033C                 # (the cassette buffer: free under GEOS)
COLOR_MATRIX = 0x8C00
with open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")) as f:
    TEXT_LINE = next(int(p[1], 16) for p in map(str.split, f) if p[2] == ".textLine")


def main():
    g = Gush("desktop-d45", 6792)
    check = g.check
    v = g.v
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        rows = [bytes(v.mem_get(COLOR_MATRIX + r * 40 + 8, COLOR_MATRIX + r * 40 + 32))
                for r in range(4, 17)]
        want = v.mem_get(PROG_COLOURS, PROG_COLOURS)[0]
        check("before: the desktop's own colours somewhere under the box",
              any(c != want for row in rows for c in row), True)
        v.mem_set(BRK_AT, b"\xA9\x35\x85\x01\x00\x00")      # lda #$35, sta $01, brk
        v.mem_set(APP_MAIN, bytes([BRK_AT & 0xFF, BRK_AT >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        g.png("desktop-d45")
        rows = [bytes(v.mem_get(COLOR_MATRIX + r * 40 + 8, COLOR_MATRIX + r * 40 + 32))
                for r in range(4, 17)]
        odd = sorted({(r + 4, c + 8) for r, row in enumerate(rows) for c, x in enumerate(row)
                      if x != want})
        check("the System error box: every cell under it in the programs' colours",
              odd[:6], [])
        text = bytes(v.mem_get(0xA000 + 5 * 320, 0xA000 + 9 * 320 - 1))
        check("the box drawn", any(text), True)
        line = bytes(v.mem_get(TEXT_LINE, TEXT_LINE + 63)).split(b"\0")[0]
        check("its text with the BRK's address", line.endswith(b"$%04x" % (BRK_AT + 4))
              or line.endswith(b"$%04X" % (BRK_AT + 4)), True)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
