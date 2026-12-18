#!/usr/bin/env python3
"""The 1351 driver at the screen's top and bottom (issue #4: a fast move
down from near the bottom put the pointer at the top, a fast move up from
near the top at the bottom). In VICE, with GeoUltra's desktop running: no
mouse is on the port, so the pot values stay the same; the driver's
previous Y value (oldY) is set so that the next interrupt computes a move
of 31 (the most Delta gives), down or up, from a set mouseYPos:
- down from y 197: the pointer at the bottom limit (8 bits gave 228, which
  the kernal reads as above line 0);
- up from y 1: at the top limit (8 bits gave 226: past the bottom);
- up 10 from y 100: y 90 (an ordinary move).
And a release held back while MainLoop has not taken the press (#7) is
held at most RELEASE_WAIT interrupts (the user's hand test at 1 MHz,
2026-12-18: the desktop's drag loop waited for a release that waited for
MainLoop, for ever): MainLoop kept busy (appMain a jmp to itself), the
press pending (MOUSE_BIT, mouseData $00, lastBtn $00), the port released:
after one update still held, the wait counted; a wait at its end: the
release in mouseData.
Usage: tests/desktop/d43.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))

OLD_Y = 0xFE8A          # the 1351 driver's oldY (src/input/mouse1351.s: after
                        # its three jumps, oldX at $FE89)
LAST_BTN, REL_WAIT = 0xFE8E, 0xFE90       # (lastBtn, lastBtn2, relWait follow)
RELEASE_WAIT = 60
UPDATE = 0xFE86                                  # UpdateMouse: jmp DrvUpdate
APP_MAIN, BUSY = 0x849B, 0x0340
MOUSE_DATA, PRESS_FLAG = 0x8505, 0x39
MOUSE_Y = 0x3C
MOUSE_TOP, MOUSE_BOTTOM = 0x84B8, 0x84B9


def main():
    g = Gush("desktop-d43", 6697)
    check = g.check
    v = g.v
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        top, bottom = v.mem_get(MOUSE_TOP, MOUSE_BOTTOM)
        pot = v.mem_get(OLD_Y, OLD_Y)[0]                # (the pot's value now)

        def move(y, steps):
            """mouseYPos = y, oldY so that the next update moves STEPS (+ up)."""
            v.mem_set(MOUSE_Y, bytes([y]))
            v.mem_set(OLD_Y, bytes([(pot - 2 * steps) & 0xFF]))
            v.resume()
            time.sleep(0.3)
            v.ping()
            return v.mem_get(MOUSE_Y, MOUSE_Y)[0]
        check("down 31 from y 197: at the bottom", move(197, -31), bottom)
        check("up 31 from y 1: at the top", move(1, 31), top)
        check("up 10 from y 100: y 90", move(100, 10), 90)
        from vicemon import RESP_CHECKPOINT
        upd = v.mem_get(UPDATE + 1, UPDATE + 2)
        upd = upd[0] | upd[1] << 8                      # DrvUpdate
        keep = v.mem_get(APP_MAIN, APP_MAIN + 1)
        v.mem_set(BUSY, bytes([0x4C, BUSY & 0xFF, BUSY >> 8]))     # jmp *
        v.mem_set(APP_MAIN, bytes([BUSY & 0xFF, BUSY >> 8]))
        v.resume()
        time.sleep(0.3)
        v.ping()

        def update():
            """One whole driver update: to the next one's start."""
            cid = v.checkpoint(upd, temporary=False)
            for _ in range(2):
                v.resume()
                v.wait_event(RESP_CHECKPOINT)
            v.delete_checkpoint(cid)

        v.mem_set(LAST_BTN, b"\x00")
        v.mem_set(REL_WAIT, b"\x00")
        v.mem_set(MOUSE_DATA, b"\x00")
        v.mem_set(PRESS_FLAG, bytes([v.mem_get(PRESS_FLAG, PRESS_FLAG)[0] | 0x20]))
        update()
        check("a release while the press waits for MainLoop: held, the wait counted",
              (v.mem_get(MOUSE_DATA, MOUSE_DATA)[0], v.mem_get(REL_WAIT, REL_WAIT)[0] > 0), (0, True))
        v.mem_set(REL_WAIT, bytes([RELEASE_WAIT - 1]))
        update()
        check("the wait at its end: the release in mouseData (no endless drag)",
              (v.mem_get(MOUSE_DATA, MOUSE_DATA)[0], v.mem_get(REL_WAIT, REL_WAIT)[0]), (0x80, 0))
        v.mem_set(APP_MAIN, bytes(keep))
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
