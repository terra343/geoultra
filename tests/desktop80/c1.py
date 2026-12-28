#!/usr/bin/env python3
"""The desktop's clock in 80 columns: a new minute is written over the old one
without a wipe (it flickered, the user's C128, 2026-12-25). After each change
the menu bar is what a full redraw gives, and the date has not moved.
Usage: tests/desktop80/c1.py
"""
import sys

from t1 import Tasks
from w1 import APP, LEFT, TOP
import start128

GU_HOURS = 0xC0F0                       # guHours: 0 21:42, $80 9:42 pm
HOUR = 0x8519                           # GEOS: year, month, day, hour, minutes
TIME = 260 - 8 - 2 * 48                 # the time's place: 48 of the layout's pixels at most
TIMES = [(9, 59), (10, 0), (11, 11), (11, 12), (20, 48), (21, 11), (23, 59), (0, 0)]


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Tasks(v, 80)
        d.picture()

        def bar():
            w, h, pix = v.screen_pixels(vdc=True)
            return [bytes(pix[(TOP + y) * w + LEFT + 380:(TOP + y) * w + LEFT + 640]) for y in range(14)]

        d.move(620, 185)
        v.mem_set(d.kernal["TimeUpdate"], b"\x60", APP)      # (the time is the test's)

        def settled(m, old=None):
            for _ in range(40):
                d.on(0.25)
                if d.byte("lastMin") == m:
                    break
            for _ in range(40):         # (lastMin comes before the drawing: until the
                if bar() != old:        # bar is another one than OLD, and has stopped
                    break               # changing, also on a busy PC)
                d.on(0.25)
            seen = None
            for _ in range(20):
                d.on(0.25)
                before, seen = seen, bar()
                if seen == before:
                    break

        for hours in (0, 0x80):
            v.mem_set(GU_HOURS, bytes([hours]), APP)
            v.mem_set(d.lbl["lastMin"], b"\xff", APP)
            old = None
            for h, m in TIMES:
                d.at_mainloop()         # (not between the clock's reads of the hour and the minute)
                v.mem_set(HOUR, bytes([h, m]), APP)
                settled(m, old)
                now = bar()
                v.mem_set(d.lbl["lastMin"], b"\xff", APP)        # as after the bar was painted
                settled(m)
                d.check("%02d:%02d%s as a full redraw" % (h, m, " pm" if hours else ""), now == bar(), True)
                if old:
                    first = min((x for x in range(260) if any(a[x] != b[x] for a, b in zip(old, now))), default=-1)
                    d.check("%02d:%02d%s: only the time changed" % (h, m, " pm" if hours else ""), first >= TIME, True)
                old = now
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
