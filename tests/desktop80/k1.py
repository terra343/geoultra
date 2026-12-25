#!/usr/bin/env python3
"""ENTER of the keypad and ESC in dialog boxes (the user, 2026-12-25; irq.s
BoxKey): in GeoUltra's own boxes ENTER is RETURN and ESC presses Cancel, a
name box, a question and an OK box; a program's own box (no text of GeoUltra)
does nothing with either, but RETURN presses its OK; no box: the keys go on
as they are.
Usage: tests/desktop80/k1.py 40|80
"""
import sys

from t1 import Tasks
from w1 import APP
import start128

RETURN, ENTER, ESC, HOME = 13, 11, 27, 18
OK, CANCEL = 1, 2
BOX, CODE, DONE = 0x7E00, 0x7E40, 0x7E7F
DO_DLG_BOX = 0xC256
SYS_DB_DATA = 0x851D


def main():
    columns = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    with start128.system128(options=["-VDC64KB"], columns=columns) as v:
        d = Tasks(v, columns)
        d.at_mainloop()
        d.picture()
        rest = d.picture()
        tag = "%d columns: " % columns

        def state():
            return v.mem_get(d.kernal["boxState"], d.kernal["boxState"], APP)[0]

        def result():
            return v.mem_get(SYS_DB_DATA, SYS_DB_DATA, APP)[0]

        d.check(tag + "no box: the state", state() & 0x81, 0)
        d.call("NewFolder", s=3)
        d.check(tag + "New folder: GeoUltra's own", state() & 0x81, 0x81)
        d.press(*b"abc", ENTER, s=.4)
        d.on(2)
        d.check(tag + "ENTER: the name taken", d.text("input"), "abc")
        d.picture()
        d.check(tag + "the message (no folders there): its own too", state() & 0x81, 0x81)
        d.press(ENTER, s=2)
        d.check(tag + "ENTER: the message gone", state() & 0x81, 0)
        d.call("NewFolder", s=3)
        d.press(*b"xy", ESC, s=.4)
        d.on(2)
        d.check(tag + "ESC in a name box: Cancel", (state() & 0x81, result()), (0, CANCEL))
        d.check(tag + "the picture as before", d.picture() == rest, True)

        # a program's box: default position, OK and Cancel, no text by number
        v.mem_set(BOX, bytes([0x81, OK, 2, 72, CANCEL, 16, 72, 0]), APP)
        v.mem_set(CODE, bytes([0xA9, BOX & 255, 0x85, 2, 0xA9, BOX >> 8, 0x85, 3,
                               0x20, DO_DLG_BOX & 255, DO_DLG_BOX >> 8, 0xA5, 2, 0x8D, DONE & 255, DONE >> 8, 0x60]), APP)
        for key, name, want in ((ENTER, "ENTER", 0), (ESC, "ESC", 0), (RETURN, "RETURN", OK)):
            v.mem_set(DONE, b"\0", APP)
            v.mem_set(d.kernal["boxState"], b"\0", APP)       # (as from a program's start)
            d.call(None, [0x20, CODE & 255, CODE >> 8], s=2)
            d.check(tag + "a program's box: the state", state() & 0x81, 1)
            d.press(key, s=1.5)
            d.check(tag + "a program's box: " + name, v.mem_get(DONE, DONE, APP)[0], want)
            if not want:
                d.press(RETURN, s=1.5)

        # the desktop's list: ENTER opens the entry, as RETURN
        d.call("Root", s=4)
        d.press(HOME, s=1)
        d.press(ENTER, s=6)
        d.check(tag + "ENTER in the list: the first entry (drive E here) opened", d.text("path"), "/e")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
