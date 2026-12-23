#!/usr/bin/env python3
"""gush's free, turbo, date and resize's -t check in VICE (docs/design/GUSH.md): VICE has
no Ultimate, so turbo finds no turbo registers and date sets GEOS's clock
but not the Ultimate's (on the U64: gu64.py).
Usage: tests/gush/g10.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush  # noqa: E402


def main():
    g = Gush("g10", 6575)
    check = g.check
    try:
        g.start()
        g.run("free")
        rows = g.lines()
        check("free: the drives' banks", (rows[-4].split()[:2], rows[-3].split()[:2], rows[-2][:8]),
              (["/a", "3"], ["/b", "13"], "drives: "))      # (A: a 1541 image in VICE)
        check("free: the drive area's real size (reu= 6 MB: banks 43-159, #88)", rows[-2],
              "drives: 16 of 117 banks used, 101 free")
        g.run("turbo")
        check("turbo without turbo registers", g.lines()[-2], "gush: turbo: no turbo (an Ultimate 64 has it)")
        g.run("turbo 16")
        check("turbo 16", g.lines()[-2], "gush: turbo: wrong words (see help)")
        g.run("date 2026-11-05 14:30:15")
        check("date set: no complaint (GEOS's and the CIA's clock only, since 2026-11-13)",
              g.lines()[-2].startswith("gush:"), False)
        g.run("date")
        check("date shown", g.lines()[-2][:16], "2026-11-05 14:30")
        g.run("ntp", settle=3)
        check("ntp without an Ultimate", g.lines()[-2], "gush: ntp: no such drive")
        g.run("date 2026-13-05 14:30")
        check("date: no month 13", g.lines()[-2], "gush: date: bad path")
        g.run("resize -t 256 /b")              # (the sweep of the DNP resize: 256
        check("resize -t 256: refused, not 0 (fit)", g.lines()[-2], "gush: resize: bad path")   # wrapped to 0)
        g.run("resize -t 300 /b")
        check("resize -t 300: refused, not 44", g.lines()[-2], "gush: resize: bad path")
        g.run("resize -t 1 /a", settle=3)      # (a 1541, gush itself runs from b: the range and the kind said, #90)
        check("resize -t 1: said in words", g.lines()[-2],
              "gush: resize: /a: a DNP: 2-255, its files must fit")
        g.png("g10")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
