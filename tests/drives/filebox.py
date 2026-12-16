#!/usr/bin/env python3
"""Programs' file boxes with more than 15 names, in VICE (issue #62;
docs/design/FILEBOX.md, stage 1; src/kernal/filebox.s).

Drive B: a D81 with gush and 40 plain SEQ files (GEOS type 0, written
F40 first down to F01: the box sorts them, F01 on top).
A DBGETFILES box for type 0 is opened from appMain (DoDlgBox runs
MainLoop until the box closes). Checked: all 40 names in the list
(GEOS 2.0 stopped at 15), the first five rows and fileTrScTab's 15
names; the arrows' four parts (top, up, down, the end) move the window,
the selection kept in view; held down, the down part repeats; a click
on a row selects its name into the caller's buffer; Cancel closes. Then
a box for applications (FindFTypes' list copied in): gush; with
boxSortOff set (boxsort=off), the directory's order: F40 on top.
Screens: build/harness/gush/filebox-N.png.
Usage: tests/drives/filebox.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
from vicemon import RESP_CHECKPOINT  # noqa: E402

FILES = 40
TABLE, BUF, DONE, STUB = 0x03A0, 0x03C0, 0x03FF, 0x0340
FILE_TAB = 0x8300
APP_MAIN = 0x849B
BOX_LEFT, BOX_TOP = 64 + 4, 32 + 4                   # DEF_DB_POS + the offsets
ICON_X = (BOX_LEFT // 8 + 9) * 8                      # filebox.s ARROW_CARD
ICON_Y = BOX_TOP + 88 - 14 + 5


def main():
    kern = {}
    for line in open(os.path.join(ROOT, "build", "kernal64.lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    src = os.path.join(OUT, "filebox-files")
    os.makedirs(src, exist_ok=True)
    names = ["F%02d" % (i + 1) for i in range(FILES)]
    for n in names:                                 # (lower case on the PC:
        with open(os.path.join(src, n.lower()), "w") as f:     # c1541 makes it
            f.write(n + "\n")                       # upper-case PETSCII)
    g = Gush("filebox", 6731, files=[os.path.join(src, n.lower()) + ",s" for n in reversed(names)])
    v = g.v
    check = g.check

    def word(name):
        b = v.mem_get(kern[name], kern[name] + 1)
        return b[0] | b[1] << 8

    def tab():
        data = v.mem_get(FILE_TAB, FILE_TAB + 15 * 17 - 1)
        return [bytes(data[i * 17:(i + 1) * 17]).split(b"\0")[0].decode("latin1") for i in range(15)]

    def name():
        return bytes(v.mem_get(BUF, BUF + 16)).split(b"\0")[0].decode("latin1")

    def press(x, y, hold=0.0, arrow=False):
        """A press and a release. VICE runs in warp: a press held for real
        time lasts hundreds of frames, which the arrows take as held. So an
        ARROW press is released when the arrows' routine starts (a
        checkpoint on the resident GfArrow stub); HOLD: the button kept
        down that long (the input driver's UpdateMouse, $FE86, made an
        RTS meanwhile, as it would report the real button, which is up)."""
        keep = v.mem_get(0xFE86, 0xFE86)
        if hold:
            v.mem_set(0xFE86, b"\x60")
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00")
        v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
        if arrow and not hold:
            cid = v.checkpoint(kern["GfArrow"], temporary=False)
            v.resume()
            v.wait_event(RESP_CHECKPOINT)
            v.delete_checkpoint(cid)
        else:
            v.resume()
            time.sleep(0.4 + hold)
            v.ping()
        v.mem_set(0xFE86, bytes(keep))
        v.mem_set(0x8505, b"\x80")
        v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
        v.resume()
        time.sleep(1.0)
        v.ping()

    try:
        g.start()
        dd = 0xC256                                     # DoDlgBox
        table = bytes([0x81, 16, 4, 4, 2, 0x11, 0x4C, 0])  # DBGETFILES, CANCEL
        code = [0xA9, 0, 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8, 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8,
                0xA9, 0, 0x85, 0x10,                            # r7L: GEOS type (STUB + 9)
                0xA9, 0, 0x85, 0x16, 0x85, 0x17,                # r10: any
                0xA9, BUF & 0xFF, 0x85, 0x0C, 0xA9, BUF >> 8, 0x85, 0x0D,   # r5
                0xA9, TABLE & 0xFF, 0x85, 0x02, 0xA9, TABLE >> 8, 0x85, 0x03,
                0x20, dd & 0xFF, dd >> 8,
                0xA5, 0x02, 0x8D, DONE & 0xFF, DONE >> 8, 0x60]
        v.mem_set(TABLE, table)
        v.mem_set(BUF, bytes(17))
        v.mem_set(DONE, b"\x00")
        v.mem_set(STUB, bytes(code))
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        g.png("filebox-1")
        check("all %d names listed (GEOS 2.0: 15)" % FILES, word("gfFound"), FILES)
        check("fileTrScTab: the 15 names from the first row", tab(), names[:15])
        check("the first name selected, in the caller's buffer",
              (word("gfSel"), name()), (0, "F01"))
        press(ICON_X + 18 + 12, ICON_Y, arrow=True)                 # down
        check("down: one row on", word("gfFirst"), 1)
        check("the selection kept in view", word("gfSel"), 1)
        check("fileTrScTab follows the window", tab()[:3], names[1:4])
        press(ICON_X + 42, ICON_Y, arrow=True)                      # the end
        g.png("filebox-2")
        check("the end: the last five names", (word("gfFirst"), tab()[:5]), (FILES - 5, names[-5:]))
        check("the selection in the last rows' window", word("gfSel"), FILES - 5)
        press(ICON_X + 18, ICON_Y, arrow=True)                      # up
        check("up: one row back", word("gfFirst"), FILES - 6)
        press(ICON_X + 6, ICON_Y, arrow=True)                       # top
        check("top: the first row", word("gfFirst"), 0)
        press(ICON_X + 30, ICON_Y, hold=3.0, arrow=True)            # down, held
        held = word("gfFirst")
        check("down held: it repeats (more than one row)", held > 1, True)
        press(BOX_LEFT + 20, BOX_TOP + 2 * 14 + 5)      # the third row
        g.png("filebox-3")
        want = names[held + 2]
        check("a row clicked: its name in the caller's buffer",
              name(), want)
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
        check("Cancel closes the box", v.mem_get(DONE, DONE)[0], 2)
        v.mem_set(STUB + 9, b"\x06")                    # APPLICATION: FindFTypes'
        v.mem_set(BUF, bytes(17))                       # list (drive B: gush)
        v.mem_set(DONE, b"\x00")
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        g.png("filebox-4")
        check("applications (FindFTypes' list copied): gush, selected",
              (word("gfFound"), tab()[0], name()), (1, "gush", "gush"))
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
        v.mem_set(STUB + 9, b"\x00")                    # type 0 again, with
        v.mem_set(kern["boxSortOff"], b"\x80")          # boxsort=off: the
        v.mem_set(BUF, bytes(17))                       # directory's order
        v.mem_set(DONE, b"\x00")
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        check("boxsort=off: the directory's order (written F40 first)", tab()[:3], ["F40", "F39", "F38"])
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
    finally:
        g.stop()
    print("filebox: %s" % ("all passed" if g.ok else "FAILED"))
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
