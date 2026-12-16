#!/usr/bin/env python3
"""GeoUltra's desktop in VICE: no print-queue note from what a program
left in memory (issue #57).

After geoFile, geoPublish, geoCalc or geoWrite ended, the desktop showed
"printing 4/169" or "print paused" left of the clock, with nothing
printed, until both panes were drawn. The clock's first drawing
(tooldraw.s) draws the indicator from spState (spool.s) before SpoolTick
has asked the spooler; spState was in BSS, which a desktop start does
not clear, so it held the program's bytes. Now spState, spSec and
spShown are in DATA, loaded with the desktop.

Checked: the desktop running, its indicator bytes filled with $A5 (as a
program would leave them), EnterDeskTop; at the desktop's Start the
bytes are 0 again, and once it is drawn no indicator is shown (the queue
is empty). Usage: tests/desktop/d58.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
ENTER_DESKTOP = 0xC22C


def main():
    from gushvice import Gush
    from vicemon import RESP_CHECKPOINT
    k = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    lo, hi = k["spState"], k["spShown"]
    g = Gush("desktop-d58", 6658)
    check = g.check
    v = g.v
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        v.ping()
        v.mem_set(lo, b"\xA5" * (hi - lo + 1))     # a program's leftovers
        cid = v.checkpoint(0x0400)                  # desktop.s Start
        v.regs_set({"PC": ENTER_DESKTOP})
        v.resume()
        v.wait_event(RESP_CHECKPOINT, timeout=60)
        v.delete_checkpoint(cid)
        got = bytes(v.mem_get(lo, hi))
        check("at Start: the indicator's state is 0 (DATA, not the program's bytes)",
              got, bytes(hi - lo + 1))
        v.resume()
        time.sleep(8)
        v.ping()
        check("drawn: no print-queue indicator (empty queue)", v.mem_get(hi, hi)[0], 0)
        g.png("desktop-d58")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
