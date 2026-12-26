#!/usr/bin/env python3
"""GeoUltra's desktop in VICE: only what changes is drawn (issues #12, #20;
src/desktop/listshow.s). Drive B is a DNP with a folder of 48 files, their
names with letters that hang below the line. The cursor goes down past
the last row and up again, the scroll strip's arrows and pages are
pressed, entries selected with the mouse, two panes switched on and the
other pane made active by key and by click, in the list and the detailed
view and in other themes: after each step the screen (both bitmaps, the
colours) must be the one a whole new drawing gives, ListDraw not called
where a step should do without, and at most so many rows drawn.
With a file name: the screens after each step written there, to compare
two builds.
Usage: tests/desktop/d65.py [file]
"""
import importlib.util
import os
import pickle
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
spec = importlib.util.spec_from_file_location("speed", os.path.join(ROOT, "tools", "dev", "profile.py"))
speed = importlib.util.module_from_spec(spec)
spec.loader.exec_module(speed)
from vicemon import RESP_CHECKPOINT  # noqa: E402

DOWN, UP, HOME, CR, CBM = 17, 16, 18, 13, 0x80
SEL_KEY = CBM                           # C= with a cursor key: selects on
WHEEL_UP, WHEEL_DOWN = 0xFE, 0xFF
STYLES = ("tSel", "tCur", "tScroll", "tIcons")


def main():
    s = speed.Session(6665, "desktop-d65", exact=True)
    v, d = s.v, s.dl
    check = s.g.check
    shots = []
    counts = {}

    def screen():
        """Both bitmaps without the menu bar (its clock goes on) and the colours."""
        top = bytes(2 * 320)
        return [top + bytes(v.mem_get(0xA000 + len(top), 0xBF3F)),
                top + bytes(v.mem_get(0x6000 + len(top), 0x7F3F)), bytes(v.mem_get(0x8C00, 0x8FE7))]

    def counted(act):
        """act() run to its end; counts = how often ListDraw and DrawRow ran."""
        names = {d["ListDraw"]: "ListDraw", d["DrawRow"]: "DrawRow", d["DrawCell"]: "DrawCell"}
        cids = [v.checkpoint(a, temporary=False) for a in names]
        counts.update(ListDraw=0, DrawRow=0, DrawCell=0)
        hit = s.hit

        def hit_counted():
            while True:
                hit()
                name = names.get(v.regs_get()["PC"])
                if not name:
                    return
                counts[name] += 1
        s.hit = hit_counted
        s.do(act)
        s.hit = hit
        for c in cids:
            v.delete_checkpoint(c)

    def differ(a, b):
        out = []
        for name, x, y in zip(("screen", "background", "colours"), a, b):
            n = [i for i in range(len(x)) if x[i] != y[i]]
            if n:
                w = 40 if name == "colours" else 320
                out.append("%s: %d bytes, the first at line %d, byte %d" % (
                    name, len(n), n[0] // w * (1 if w == 40 else 8) + (0 if w == 40 else n[0] % 8),
                    n[0] % w // (1 if w == 40 else 8)))
        return "; ".join(out) or "the same"

    def step(title, act, rows=None, cells=None):
        """act, then the whole drawn again: no difference. ROWS: that many
        rows drawn at most, and no ListDraw; CELLS: of the icon view."""
        counted(act)
        a = screen()
        shots.append((title, a))
        got = dict(counts)
        if s.byte(d["panes"]):
            s.do(lambda: s.call(d["DrawOther"], d["ListDraw"]))
        else:
            s.do(lambda: s.call(d["ListDraw"]))
        b = screen()
        s.g.check(title + ": as drawn anew", differ(a, b), "the same")
        if a != b:
            s.g.png("desktop-d65-%d" % len(shots))
        if rows is not None:
            check(title + ": ListDraw not used, at most %d rows drawn (%d)" % (rows, got["DrawRow"]),
                  (got["ListDraw"], got["DrawRow"] <= rows), (0, True))
        if cells is not None:
            check(title + ": at most %d cells drawn (%d)" % (cells, got["DrawCell"]), got["DrawCell"] <= cells, True)

    def key(k):
        return lambda: s.call(key=k)

    def row(n, x=150):
        return lambda: s.press(x, s.lt + s.rh * n + 4)

    def arrow(down):
        x = s.word("stripL") + 3
        return lambda: s.press(x, s.byte(d["stY1"]) - 3 if down else s.byte(d["stY0"]) + 3)

    def geometry():
        s.lt, s.rh = s.byte(d["listTop"]), s.byte(d["rowH"])

    def round_trip(what, limits=True):
        """The steps in a folder of more files than fit."""
        def lim(n):
            return n if limits else None
        geometry()
        n = s.byte(d["rows"])
        s.key(HOME)
        step(what + ", the cursor down", key(DOWN), lim(2))
        for i in range(n - 2):
            s.key(DOWN)
        step(what + ", the cursor past the last row", key(DOWN), lim(4))
        step(what + ", selected on below it", key(SEL_KEY | DOWN), lim(4))
        step(what + ", the strip's lower arrow", arrow(True), lim(4))
        step(what + ", again", arrow(True), lim(4))
        step(what + ", its upper arrow", arrow(False), lim(5))
        step(what + ", a page on", lambda: s.press(s.word("stripL") + 3, s.byte(d["stY1"]) - 14), lim(n))
        step(what + ", a click", row(3), lim(3))
        step(what + ", a click on the next", row(4), lim(3))
        step(what + ", the cursor up", key(UP), lim(3))
        step(what + ", a page back", lambda: s.press(s.word("stripL") + 3, s.byte(d["stY0"]) + 11), lim(n))
        step(what + ", home", key(HOME), lim(n))

    try:
        s.many()
        round_trip("list")
        s.do(lambda: s.call(d["SelAll"]))
        step("all selected", lambda: s.call(d["SelAll"]), 0)
        step("all selected, a row on", arrow(True), 4)
        step("the end", lambda: s.call(d["ListEnd"]), s.byte(d["rows"]))
        s.do(lambda: s.press(s.word("listR") - 5, s.byte(d["pathY"]) - 3))
        step("sorted the other way, a row back", arrow(False), 5)

        def view(n):
            v.mem_set(d["viewMode"], bytes([n]))
            s.do(lambda: s.call(d["Derive"], d["ListDraw"]))
        view(2)
        round_trip("detailed")
        view(1)
        def icons(what):
            """The icon view: the cells drawn, not the title, path and header."""
            s.key(HOME)
            step(what + ", the cursor down", key(DOWN), 0, 2)
            left, top, across = s.byte(d["gridCard"]) * 8, s.byte(d["gridTop"]), s.byte(d["step"])

            def cell(n):
                return lambda: s.press(left + n % across * 40 + 20, top + n // across * 32 + 12)
            for n in (1, 1 + across, 1, across + 2, 2):         # (above and below each other: the names'
                step(what + ", a click on cell %d" % n, cell(n), 0, 3)      # last line lies in the cell below)
            step(what + ", selected on from there", key(SEL_KEY | DOWN), 0, 3)
            for i in range(3):
                step(what + ", the wheel down (%d)" % i, key(WHEEL_DOWN), 0)
            step(what + ", the wheel up", key(WHEEL_UP), 0)
            step(what + ", selected on", key(SEL_KEY | DOWN), 0)
            step(what + ", to the end", lambda: s.call(d["ListEnd"]), 0)
            step(what + ", home", key(HOME), 0)
        icons("icons")
        speed.both(s)
        v.mem_set(d["viewMode"], bytes([1]))
        s.do(lambda: s.call(d["Derive"], d["Back"]))
        s.do(lambda: s.call(d["DrawOther"], d["ListDraw"]))
        icons("icons in two panes")
        s.key(CBM | ord("p"))
        view(0)
        kept = [s.byte(d[x]) for x in STYLES]
        for styles in ((1, 0, 0, 0), (2, 2, 1, 0), (0, 1, 1, 1), (0, 2, 0, 1)):
            for name, b in zip(STYLES, styles):
                v.mem_set(d[name], bytes([b]))
            s.do(lambda: s.call(d["Back"]))
            round_trip("selection %d, cursor %d, strip %d, icons %d" % styles, False)
        for name, b in zip(STYLES, kept):
            v.mem_set(d[name], bytes([b]))
        s.do(lambda: s.call(d["Back"]))

        def message():
            """Another text on the status line (a copy's, a warning's)."""
            s.do(lambda: s.call(d["StatusShow"]))
            v.advance(1000)
        message()
        step("the status line's own text back after another", key(DOWN), 2)
        speed.both(s)                                   # /b/Many and /a
        geometry()
        rows = s.byte(d["rows"])
        for i in range(2):
            step("two panes, the other one active (%d)" % i, key(CBM | ord(" ")), 2)
            step("a click in it", row(5, 60 if not s.byte(d["active"]) else 220), 3)
            step("its strip's lower arrow", arrow(True), 4)
            step("a page", lambda: s.press(s.word("stripL") + 3, s.byte(d["stY1"]) - 14), rows)
        message()
        step("the other pane active after another text there", key(CBM | ord(" ")))
        s.key(CBM | ord(" "))
        for i in range(2):
            step("a click in the other pane (%d)" % i,
                 row(6 + i, 220 if not s.byte(d["active"]) else 60), 5)
        def reads(act):
            """act(); how often a folder was read (ReadList)."""
            c = v.checkpoint(d["ReadList"], temporary=False)
            hit, n = s.hit, [0]

            def hit_counted():
                while True:
                    hit()
                    if v.regs_get()["PC"] != d["ReadList"]:
                        return
                    n[0] += 1
            s.hit = hit_counted
            s.do(act)
            s.hit = hit
            v.delete_checkpoint(c)
            return n[0]
        for title, n in (("one pane again", 0), ("two panes", 1), ("one pane once more", 0)):
            before = s.word("count")
            check(title + ": folders read", reads(key(CBM | ord("p"))), n)
            check(title + ": from the first entry, the list as before",
                  (s.word("top"), s.word("cur"), s.word("count")), (0, 0, before))
            step(title + ", the cursor down", key(DOWN), 2)
        s.g.png("desktop-d65")
    finally:
        s.stop()
    if len(sys.argv) > 1:
        pickle.dump(shots, open(sys.argv[1], "wb"))
    sys.exit(0 if s.g.ok else 1)


if __name__ == "__main__":
    main()
