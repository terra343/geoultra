#!/usr/bin/env python3
"""GeoUltra info's button for the start picture in 80 columns (about.s
ShowSplash) in x128, with 64 KB (colours) and 16 KB of VDC memory
(monochrome, a line for the black band): the picture on the screen dot by dot
as in its file, kept until a click, then the desktop as before.
Usage: tests/desktop80/a1.py 64|16 [folder for pictures]
"""
import os
import sys

KB = int(sys.argv.pop(1))

from t1 import Tasks, start128  # noqa: E402
from w1 import CLOCK, ROOT  # noqa: E402

LINE, LINES, BAND = 80, 200, 174            # about.s SP_LINE, SP_LINES, SP_BAND


def main():
    data = open(os.path.join(ROOT, "build", "tools", "splash80.bin"), "rb").read()
    bits, areas, at = bytearray(data[:LINE * LINES]), [], LINE * LINES
    while data[at + 1] != 0xFF:
        areas.append(data[at:at + 5])
        at += 5
    if KB == 16:
        bits[LINE * BAND:LINE * (BAND + 1)] = b"\xff" * LINE
        areas = []
    with start128.system128(options=["-VDC%dKB" % KB], columns=80) as v:
        d = Tasks(v, 80)
        d.at_mainloop()
        before = d.picture()
        ink, paper = 0, before[640 * 150 + 400]
        d.mouse(15, 6, s=2)                         # geos > GeoUltra > GeoUltra info
        d.mouse(20, 20, s=2)
        d.mouse(140, 20, s=4)
        d.save("a1-%d-info" % KB)
        table = d.kernal["dbIconTab"]
        d.check("%d KB: OK's and the picture button's width" % KB, [d.v.mem_get(a, a, "ram01")[0] for a in (table + 8, table + 16)],
                [6 | 0x80, 6 | 0x80])
        d.click(423, 111)
        d.on(12)
        d.save("a1-%d" % KB)
        want = bytearray((ink if bits[i >> 3] & 0x80 >> (i & 7) else paper) for i in range(640 * LINES))
        for colour, y0, y1, x0, x1 in areas:
            for y in range(y0, y1 + 1):
                for x in range(x0 * 8, x1 * 8 + 8):
                    want[y * 640 + x] = colour >> 4 if bits[y * LINE + (x >> 3)] & 0x80 >> (x & 7) else colour & 15
        got = d.picture()
        wrong = [i for i in range(640 * LINES) if got[i] != want[i]
                 and not (i // 640 < CLOCK[1] and i % 640 >= CLOCK[0])]
        d.check("%d KB: the start picture as in its file: other dots" % KB, len(wrong), 0)
        if wrong:
            print("  first at", wrong[0] % 640, wrong[0] // 640, "screen", got[wrong[0]], "file", want[wrong[0]],
                  "ground", ink, paper)
        d.click(300, 150)                           # (MainLoop stands still: no d.key)
        d.on(4)
        d.check("%d KB: a click: the desktop as before" % KB, d.picture() == before, True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
