#!/usr/bin/env python3
"""Programs' file boxes with more than 15 names, in VICE (issue #62;
docs/design/FILEBOX.md, stages 1-3; src/kernal/filebox.s).

Drive B: a D81 with gush and 40 plain SEQ files (GEOS type 0, written
F40 first down to F01: the box sorts them, F01 on top).
A DBGETFILES box for type 0 is opened from appMain (DoDlgBox runs
MainLoop until the box closes). Checked: all 40 names in the list
(GEOS 2.0 stopped at 15), the first five rows and fileTrScTab's 15
names; the arrows' six parts (top, page up, up, down, page down, the
end) move the window; typed letters select the first name that starts
with them, cursor up and down a row,
the selection kept in view (moves inside the window invert only the
old and the new row); held down, the down part repeats; a click
on a row selects its name into the caller's buffer; Cancel closes. Then
a box for applications (FindFTypes' list copied in): gush; with
boxOpts bit 7 (boxsort=off), the directory's order: F40 on top.
The taller box (stage 3): 8 rows and the info line ("1 block": the
files have no date), the screen under the dialog the same after Cancel
as before it; with boxOpts bit 6 (boxrows=5) and with a text below the
list's fifth row, GEOS 2.0's 5 rows. RETURN in a box with OPEN and no
OK (geoWrite's) presses OPEN.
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
OWN = 0x02E0
KEYS = 0x0200                                           # keys(): the stub
FILE_TAB = 0x8300
APP_MAIN = 0x849B
BOX_LEFT, BOX_TOP = 64 + 4, 32 + 4                   # DEF_DB_POS + the offsets
ICON_X = (BOX_LEFT // 8 + 7) * 8                      # filebox.s ARROW_CARD
PART = lambda i: ICON_X + 10 * i + 5                  # the middle of part i (10 px)
GROW = 56                                             # filebox.inc GF_GROW
ICON_Y = BOX_TOP + 88 + GROW - 14 + 5                 # the taller box's strip
ROWS = 8


def main():
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    src = os.path.join(OUT, "filebox-files")
    os.makedirs(src, exist_ok=True)
    names = ["F%02d" % (i + 1) for i in range(FILES)]
    for n in names:                                 # (lower case on the PC:
        with open(os.path.join(src, n.lower()), "w") as f:     # c1541 makes it
            f.write(n + "\n")                       # upper-case PETSCII)
    g = Gush("filebox", 6731, files=[os.path.join(src, n.lower()) + ",s" for n in reversed(names)],
             extra=["-controlport1device", "37"])           # (lines set by the test: the wheel)
    v = g.v
    check = g.check

    def word(name):
        b = v.mem_get(kern[name], kern[name] + 1)
        return b[0] | b[1] << 8

    def tab():
        data = v.mem_get(FILE_TAB, FILE_TAB + 15 * 17 - 1)
        return [bytes(data[i * 17:(i + 1) * 17]).split(b"\0")[0].decode("latin1") for i in range(15)]

    def screen():
        """The bitmap under the default dialog and its grown shadow:
        lines 32-199, cards 8-33."""
        out = []
        for row in range(4, 25):
            a = 0xA000 + row * 320 + 8 * 8
            out.append(bytes(v.mem_get(a, a + 26 * 8 - 1)))
        return out

    def inverted():
        """The rows shown inverted: a byte at a row's second line, in
        a card right of the names, is $FF (the rows are 14 lines)."""
        rows = []
        for r in range(ROWS):
            y = BOX_TOP + r * 14 + 1
            a = 0xA000 + (y // 8) * 320 + (BOX_LEFT // 8 + 6) * 8 + (y & 7)
            if v.mem_get(a, a)[0] == 0xFF:
                rows.append(r)
        return rows

    def info_ink():
        """Ink in the info line's left part (lines BOX_TOP + 113-125)."""
        ink = 0
        for y in range(BOX_TOP + 113, BOX_TOP + 126):
            for cx in range(BOX_LEFT // 8, BOX_LEFT // 8 + 7):
                ink |= v.mem_get(0xA000 + (y // 8) * 320 + cx * 8 + (y & 7),
                                 0xA000 + (y // 8) * 320 + cx * 8 + (y & 7))[0]
        return ink != 0

    def name():
        return bytes(v.mem_get(BUF, BUF + 16)).split(b"\0")[0].decode("latin1")

    def keys(*codes, new=True):
        """Keys through keyVector, all in one MainLoop pass (appMain: a
        one-shot stub at KEYS), so they count as typed within a second.
        NEW: no letters typed before (gfTypeN = 0): how many frames pass
        between two calls depends on VICE's speed, so the test never
        relies on that (the second's end has its own check)."""
        if new:
            v.mem_set(kern["gfTypeN"], b"\x00")
        old = v.mem_get(APP_MAIN, APP_MAIN + 1)
        code = []
        for c in codes:
            code += [0xA9, c, 0x8D, 0x04, 0x85, 0x20, (KEYS + 0x3D) & 0xFF, (KEYS + 0x3D) >> 8]
        code += [0xA9, old[0], 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8,
                 0xA9, old[1], 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8, 0x60]
        assert len(code) <= 0x3D
        v.mem_set(KEYS, bytes(code))
        v.mem_set(KEYS + 0x3D, bytes([0x6C, 0xA3, 0x84]))     # jmp (keyVector)
        v.mem_set(APP_MAIN, bytes([KEYS & 0xFF, KEYS >> 8]))
        v.resume()
        time.sleep(1.0)
        v.ping()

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

    def wheel(line):
        """A click of the mouse's wheel: port 1's line low for a moment
        (the MicroMys protocol: bit 2 up, bit 3 down)."""
        for value in (0xFF - line, 0xFF):
            v.joyport_set(0, value)
            v.resume()
            time.sleep(0.6)
            v.ping()

    UP, DOWN, MOUSE2 = 0x04, 0x08, 0xC0E6
    try:
        g.start()
        v.joyport_set(0, 0xFF)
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
        v.ping()
        before = screen()
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        g.png("filebox-1")
        check("the taller box: 8 rows, the dialog 56 lower",
              (v.mem_get(kern["gfRows"], kern["gfRows"])[0],
               v.mem_get(kern["dbGrow"], kern["dbGrow"])[0]), (ROWS, GROW))
        check("the info line drawn (the selected file's size)", info_ink(), True)
        check("all %d names listed (GEOS 2.0: 15)" % FILES, word("gfFound"), FILES)
        check("fileTrScTab: the 15 names from the first row", tab(), names[:15])
        check("the first name selected, in the caller's buffer",
              (word("gfSel"), name()), (0, "F01"))
        press(PART(3), ICON_Y, arrow=True)                          # down
        check("down: one row on", word("gfFirst"), 1)
        check("the selection kept in view", word("gfSel"), 1)
        check("fileTrScTab follows the window", tab()[:3], names[1:4])
        press(PART(5), ICON_Y, arrow=True)                          # the end
        g.png("filebox-2")
        check("the end: the last eight names", (word("gfFirst"), tab()[:ROWS]),
              (FILES - ROWS, names[-ROWS:]))
        check("the selection in the last rows' window", word("gfSel"), FILES - ROWS)
        press(PART(2), ICON_Y, arrow=True)                          # up
        check("up: one row back", word("gfFirst"), FILES - ROWS - 1)
        press(PART(4), ICON_Y, arrow=True)                          # page down
        check("page down at the end: no further", word("gfFirst"), FILES - ROWS)
        press(PART(0), ICON_Y, arrow=True)                          # top
        check("top: the first row", word("gfFirst"), 0)
        press(PART(4), ICON_Y, arrow=True)                          # page down
        check("page down: one page (the rows shown) on", word("gfFirst"), ROWS)
        press(PART(1), ICON_Y, arrow=True)                          # page up
        check("page up: one page back", word("gfFirst"), 0)
        press(PART(1), ICON_Y, arrow=True)                          # page up
        check("page up at the top: stays", word("gfFirst"), 0)
        wheel(DOWN)
        check("the wheel a click down: one row on", (word("gfFirst"), tab()[:3]), (1, names[1:4]))
        wheel(DOWN)
        check("another: one more", word("gfFirst"), 2)
        wheel(UP)
        wheel(UP)
        check("two up: the first row", word("gfFirst"), 0)
        wheel(UP)
        check("up at the top: stays, and no click left over",
              (word("gfFirst"), v.mem_get(MOUSE2, MOUSE2)[0]), (0, 0x80))
        press(PART(3), ICON_Y, hold=3.0, arrow=True)                # down, held
        held = word("gfFirst")
        check("down held: it repeats (more than one row)", held > 1, True)
        press(BOX_LEFT + 20, BOX_TOP + 2 * 14 + 5)      # the third row
        g.png("filebox-3")
        want = names[held + 2]
        check("a row clicked: its name in the caller's buffer",
              name(), want)
        keys(ord("f"), ord("3"))                        # typed: F3 (case ignored)
        first = word("gfFirst")
        check("typing f3: the first name that starts with it, in view",
              (name(), first <= 29 < first + ROWS), ("F30", True))
        keys(ord("F"), ord("1"), ord("5"))              # three letters: F15
        check("typing F15 (three letters)", name(), "F15")
        fc = v.mem_get(kern["frameCount"], kern["frameCount"])[0]
        v.mem_set(kern["gfTyped"], b"F1\x00")           # "F1" typed, just now:
        v.mem_set(kern["gfTypeN"], b"\x02")             # "3" adds to it
        v.mem_set(kern["gfTypeT"], bytes([fc]))
        keys(ord("3"), new=False)
        check("a letter within a second adds to the ones before (F13)", name(), "F13")
        fc = v.mem_get(kern["frameCount"], kern["frameCount"])[0]
        v.mem_set(kern["gfTyped"], b"F1\x00")           # "F1" typed 60 frames
        v.mem_set(kern["gfTypeN"], b"\x02")             # ago: "3" starts anew,
        v.mem_set(kern["gfTypeT"], bytes([(fc - 60) & 0xFF]))   # no name starts
        keys(ord("3"), new=False)                       # with 3
        check("a letter after a second starts anew (no name starts with 3)", name(), "F13")
        keys(ord("f"), ord("1"), ord("5"))
        keys(17)                                        # cursor down
        check("cursor down: a row on", name(), "F16")
        first = word("gfFirst")
        check("cursor down in the window: only the new row inverted, none"
              " drawn again (2026-12-18)", inverted(), [15 - first])
        keys(16, 16)                                    # cursor up twice
        check("cursor up: a row back", name(), "F14")
        check("cursor up: the old rows inverted back, the new one inverted",
              inverted(), [13 - word("gfFirst")])
        keys(ord("4"))                                  # no name starts with 4
        check("a letter no name starts with: the selection stays", name(), "F14")
        keys(ord("f"), ord("4"), ord("0"))              # the last name
        first = word("gfFirst")
        check("typing f40: the last name, the window at the end",
              (name(), first), ("F40", FILES - ROWS))
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
        check("Cancel closes the box", v.mem_get(DONE, DONE)[0], 2)
        after = screen()
        diff = [r for r in range(12, len(before)) if before[r] != after[r]]
        check("the screen under the grown part as before it (lines 128-199;"
              " the dialog's own area is the program's recovery)", diff, [])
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
        # a program's own FindFTypes in the jump table (geoBASIC, P/S-Editor): "OWN"
        # to (r6), one name less in r7H, X = 0
        v.mem_set(OWN, bytes([0xA0, 3, 0xB9, (OWN + 16) & 0xFF, OWN >> 8, 0x91, 0x0E, 0x88, 0x10, 0xF8,
                              0xC6, 0x11, 0xA2, 0, 0x60, 0]) + b"OWN\0")
        entry = bytes(v.mem_get(0xC23C, 0xC23D))
        v.mem_set(0xC23C, bytes([OWN & 0xFF, OWN >> 8]))
        v.mem_set(STUB + 9, b"\x00")
        v.mem_set(DONE, b"\x00")
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        check("the program's own FindFTypes called: its list, not the 40 files (#147)",
              (word("gfFound"), tab()[0], name()), (1, "OWN", "OWN"))
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
        v.mem_set(0xC23C, entry)
        v.mem_set(STUB + 9, b"\x00")                    # type 0 again, with
        v.mem_set(kern["boxOpts"], b"\x80")             # boxsort=off: the
        v.mem_set(BUF, bytes(17))                       # directory's order
        colours = bytes(v.mem_get(0x8C00, 0x8C00 + 999))
        cells = bytes((i * 7 + i // 40 * 3) & 0xFF for i in range(1000))  # a program in colour
        v.mem_set(0x8C00, cells)
        v.mem_set(DONE, b"\x00")
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        check("boxsort=off: the directory's order (written F40 first)", tab()[:3], ["F40", "F39", "F38"])
        got = v.mem_get(0x8C00, 0x8C00 + 999)
        # rows 16-23, below the dialog asked for; cards 8-32: the box and its shadow
        check("a program's colours under the box's extra rows: as the row above (#135)",
              [bytes(got[r * 40 + 8:r * 40 + 33]) == bytes(got[15 * 40 + 8:15 * 40 + 33]) for r in range(16, 24)],
              [True] * 8)
        check("beside and below the box they stay",
              all(got[i] == cells[i] for i in range(1000) if i % 40 not in range(8, 33) or i // 40 not in range(16, 24)),
              True)
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
        check("after Cancel the program's colours are back", bytes(v.mem_get(0x8C00, 0x8C00 + 999)) == cells, True)
        v.mem_set(0x8C00, colours)
        v.mem_set(kern["boxOpts"], b"\xC0")            # and boxrows=5
        v.mem_set(BUF, bytes(17))
        v.mem_set(DONE, b"\x00")
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        check("boxrows=5: GEOS 2.0's 5 rows, the dialog not grown",
              (v.mem_get(kern["gfRows"], kern["gfRows"])[0],
               v.mem_get(kern["dbGrow"], kern["dbGrow"])[0]), (5, 0))
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
        v.mem_set(kern["boxOpts"], b"\x00")
        v.mem_set(TABLE, table[:-1] + bytes([11, 4, 80, 0x00, 0x03, 0]))  # + DBTXTSTR
        v.mem_set(0x0300, b"x\x00")                    # at 4, 80: below row 5
        v.mem_set(BUF, bytes(17))
        v.mem_set(DONE, b"\x00")
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        g.png("filebox-5")
        check("a text below the list's fifth row: 5 rows, the dialog not grown",
              (v.mem_get(kern["gfRows"], kern["gfRows"])[0],
               v.mem_get(kern["dbGrow"], kern["dbGrow"])[0]), (5, 0))
        press(8 * (8 + 0x11) + 8, 32 + 0x4C + 6)        # Cancel
        v.mem_set(TABLE, bytes([0x81, 16, 4, 4, 5, 0x11, 0x10, 2, 0x11, 0x4C, 0]))  # OPEN, no OK
        v.mem_set(BUF, bytes(17))                       # (as geoWrite's box)
        v.mem_set(DONE, b"\x00")
        v.mem_set(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(4)
        v.ping()
        keys(17)                                        # F02, then RETURN
        keys(13)
        check("RETURN in a box with OPEN and no OK: OPEN, the name in the buffer"
              " (2026-12-18)", (v.mem_get(DONE, DONE)[0], name()), (5, "F02"))
    finally:
        g.stop()
    print("filebox: %s" % ("all passed" if g.ok else "FAILED"))
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
