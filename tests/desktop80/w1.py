#!/usr/bin/env python3
"""The desktop for 80 columns (src/desktop/wide.s) in x128: the wide list's
colours, a heading click sorts and a second one reverses, a selection, a
menu, the Info box, the context menu, two panes beside the sidebar,
the information panel and the icon view. Whatever
opens is closed again, and the picture must then be as before: all 640 x 200
pixels in the VDC's colours, but for the clock.
Usage: tests/desktop80/w1.py [folder for pictures]
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools", "dev", "harness"), os.path.join(ROOT, "tools")]
import screen128  # noqa: E402
import start128  # noqa: E402

LEFT, TOP = 112, 39                     # the picture's corner in VICE's 856 x 288
CLOCK = (470, 13)                       # the clock: right of x, above y
REST = (620, 185)                       # the pointer's place for a picture
STUB = 0x02D0                           # block 1's pages 2 and 3 are free (as gushvice.py;
                                        # the information page has code: INFOCODE)
VAR, APP = "ram00", "ram01"             # GEOS's zero page; its variables, the program
RETURN, DOWN, HOME, INFO, PANES = 13, 17, 18, 0x80 + ord("i"), 0x80 + ord("p")


def table(*path):
    out = {}
    for line in open(os.path.join(ROOT, "build", *path)):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


class Desk:
    def __init__(self, v):
        self.v, self.ok, self.lbl = v, True, table("desktop80", "desktop.lbl")
        self.kernal = table("kernal128.lbl")

    def check(self, title, got, want):
        good = got == want
        self.ok = self.ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title,
                             got if good else "%s, expected %s" % (got, want)), flush=True)

    def byte(self, name):
        return self.v.mem_get(self.lbl[name], self.lbl[name], APP)[0]

    def text(self, name):
        return bytes(self.v.mem_get(self.lbl[name], self.lbl[name] + 60, APP)).split(b"\0")[0].decode("latin1")

    def on(self, s=1.0):
        self.v.resume()
        time.sleep(s)
        self.v.ping()

    def move(self, x, y):
        self.v.mem_set(0x3A, bytes([x & 255, x >> 8, y]), VAR)

    def mouse(self, x, y, up=False, s=1.0):
        self.move(x, y)
        self.v.mem_set(0x8505, bytes([0x80 if up else 0]), APP)
        self.v.mem_set(0x39, bytes([self.v.mem_get(0x39, 0x39, VAR)[0] | 0x20]), VAR)
        self.on(s)

    def click(self, x, y):
        self.mouse(x, y)
        self.mouse(x, y, up=True)

    def key(self, code, s=1.5):
        """The desktop's key routine once from MainLoop."""
        self.call("Key", [0xA9, code, 0x8D, 0x04, 0x85], s)

    def at_mainloop(self):
        """The CPU stopped at the start of MainLoop. The C128's kernal reads
        appMain in two instructions (gate128.s CallOut): written between
        them, it jumped to the old low byte with the new high one, and a
        System error box came up (about 1 run of w2 in 6, 2026-12-24).
        MainLoop's address is also one of the drawing code in block 0
        (graphics.s), seen while the RAM at the top is common: such a stop
        is not MainLoop: VICE leaves it out (2026-12-30: 100 of them, all
        while the desktop was drawn, and the wait was over)."""
        main = self.kernal["MainLoop"]
        cid = self.v.checkpoint(main, temporary=False)
        self.v.condition(cid, "@io:$d506 != $4a")
        for _ in range(300):
            self.v.resume()
            time.sleep(0.02)
            self.v.ping()
            if self.v.regs_get()["PC"] == main and not self.v.mem_get(0xD506, 0xD506, "io")[0] & 0x08:
                break
        else:
            self.check("MainLoop reached", False, True)
        self.v.delete_checkpoint(cid)

    def call(self, name, before=(), s=1.5):
        """A routine of the desktop's core once from MainLoop (NAME None: only
        BEFORE). Not a name that overlays use too (Unpress): the first of
        them would be called."""
        self.at_mainloop()
        old = self.v.mem_get(0x849B, 0x849C, APP)
        k = self.lbl[name] if name else 0
        self.v.mem_set(STUB, bytes([0xA9, old[0], 0x8D, 0x9B, 0x84, 0xA9, old[1], 0x8D, 0x9C, 0x84,
                                    *before, *([0x20, k & 255, k >> 8] if name else []), 0x60]), APP)
        self.v.mem_set(0x849B, bytes([STUB & 255, STUB >> 8]), APP)
        self.on(s)
        for _ in range(40):                     # (still busy with the one before)
            if self.v.mem_get(0x849B, 0x849C, APP) != bytes([STUB & 255, STUB >> 8]):
                break
            self.on(0.3)

    def picture(self):
        """The 640 x 200 colours, the clock left out; twice the same, so
        nothing is being drawn."""
        last = None
        for _ in range(30):
            self.move(*REST)
            self.on(0.7)
            w, _, pix = self.v.screen_pixels(vdc=True)
            rows = [bytearray(pix[(TOP + y) * w + LEFT:(TOP + y) * w + LEFT + 640]) for y in range(200)]
            for y in range(CLOCK[1]):
                rows[y][CLOCK[0]:] = bytes(640 - CLOCK[0])
            now = b"".join(rows)
            if now == last:
                return now
            last = now
        return last

    def save(self, name):
        if len(sys.argv) > 1:
            screen128.save_png(self.v.screen_pixels(vdc=True), os.path.join(sys.argv[1], name + ".png"), True)


def grounds(pic, x0, y0, x1, y1):
    """The commonest colour in a part of the picture."""
    part = b"".join(pic[y * 640 + x0:y * 640 + x1] for y in range(y0, y1))
    return max(set(part), key=part.count)


def colours(pic, x0, y0, x1, y1):
    return set(b"".join(pic[y * 640 + x0:y * 640 + x1] for y in range(y0, y1)))


def ink(pic, *box):
    """Two colours in a part of the picture: something is drawn there."""
    return len(colours(pic, *box)) > 1


def differ(a, b):
    """Where two pictures differ: (left, top, right, bottom), or None."""
    at = [i for i in range(len(a)) if a[i] != b[i]]
    if not at:
        return None
    xs = [i % 640 for i in at]
    return min(xs), at[0] // 640, max(xs), at[-1] // 640


def alike(a, b):
    """The same but for the rows whose names have the same first seven letters
    (sort.s: they may change places): the two desktops, and from "GU PDF ..." on."""
    return all(a[y * 640:y * 640 + 640] == b[y * 640:y * 640 + 640] for y in range(151) if not 73 <= y <= 92)


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Desk(v)
        check = d.check
        for _ in range(60):
            d.on(1)
            if int.from_bytes(bytes(v.mem_get(0x849B, 0x849C, APP)), "little") == d.lbl["ClockTick"]:
                break
        d.key(RETURN)                                   # drive E opened
        first = d.picture()
        d.save("w1-list")
        check("the wide list: view", d.byte("viewMode"), 2)
        check("colours: menu bar, list, status bar, the sidebar's heading",
              [grounds(first, *a) for a in ((190, 2, 460, 12), (170, 55, 620, 185), (100, 192, 300, 199),
                                            (62, 33, 150, 38))], [14, 14, 1, 15])
        sort = d.byte("sortMode")

        d.click(475, 45)
        check("Size clicked: sorted by it", d.byte("sortMode") & 0x7F, 2)
        by_size = d.picture()
        check("the list in another order", by_size != first, True)
        way = d.byte("sortMode") & 0x80
        d.click(475, 45)
        check("clicked again: reversed", (d.byte("sortMode") & 0x7F, d.byte("sortMode") & 0x80 != way), (2, True))
        check("the list changed", d.picture() != by_size, True)
        d.click(344, 45)
        check("Type clicked", d.byte("sortMode") & 0x7F, 3)
        d.click(578, 45)
        check("Time clicked: by date", d.byte("sortMode") & 0x7F, 1)
        d.click(578, 45)
        d.click(578, 45)
        check("a third time: by name", d.byte("sortMode"), sort)
        again = d.picture()                             # (names alike: may change places)
        check("by name again: the picture as at first, but for names alike", alike(first, again), True)
        first = again

        d.mouse(80, 6)                                  # view, held where it opens
        d.on(1)
        w, _, pix = v.screen_pixels(vdc=True)
        d.save("w1-menu")
        inside = pix[(TOP + 60) * w + LEFT + 70:(TOP + 60) * w + LEFT + 150]
        check("a menu: open", inside != first[60 * 640 + 70:60 * 640 + 150], True)
        d.move(400, 150)
        d.on(1)
        check("left with the pointer: the picture as before", differ(first, d.picture()), None)

        d.click(300, 78)                                # the third row: GeoUltra Desktop
        chosen = d.picture()
        check("a row clicked: selected", chosen != first, True)
        d.key(INFO)
        box = d.picture()
        d.save("w1-info")
        check("Info: its box from x 64 to 591", differ(chosen, box)[0] in range(64, 72)
              and differ(chosen, box)[2] in range(584, 592), True)
        d.click(495, 160)
        check("OK: the picture as before", differ(chosen, d.picture()), None)

        v.mem_set(0xC0E6, b"\x40", APP)                 # the right button (guMouse2)
        d.move(400, 78)
        d.on(2)
        check("the right button: the context menu", d.picture() != chosen, True)
        d.save("w1-context")
        d.click(60, 150)                                # (beside "favourite")
        check("a click beside it: the picture as before", differ(chosen, d.picture()), None)

        d.mouse(300, 78)                                # the row dragged over the list and back
        for x, y in ((330, 90), (420, 120), (300, 22)):
            d.move(x, y)
            d.on(1)
        d.save("w1-drag")
        d.mouse(300, 22, up=True)                       # (the toolbar's edge: nothing done)
        check("a row held, the pointer moved, let go beside a target: as before", differ(chosen, d.picture()), None)

        d.click(286, 22)                                # the toolbar's two panes
        check("two panes", d.byte("panes"), 1)
        two = d.picture()
        d.save("w1-panes")
        check("the sidebar 128 pixels wide beside them", (d.byte("sideW"), d.byte("listL")), (64, 64))
        check("the drive letter E in both path lines, the left pane's inverted",
              [ink(two, x, 32, x + 10, 40) for x in (365, 621)], [True, True])
        d.click(600, 150)
        check("the right pane clicked: active", (d.byte("active"), d.byte("listL")), (1, 192))
        d.click(40, 43)                                 # drive E in the sidebar
        d.picture()
        check("a drive in the sidebar clicked: in the active pane", (d.byte("active"), d.text("path")), (1, "/e"))
        d.save("w1-panes-e")
        d.click(286, 22)
        check("one again", (d.byte("panes"), d.byte("sideW")), (0, 80))

        d.click(254, 22)                                # the toolbar's view: the panel
        d.click(300, 78)                                # GeoUltra Desktop
        d.on(1.5)
        panel = d.picture()
        d.save("w1-panel")
        check("the information panel: the list's right edge, the entry", (d.byte("viewMode"), d.byte("paneR"),
              d.byte("panelCur") == d.byte("cur")), (0, 231, True))
        rows = [any(ink(panel, 530, y, 636, y + 1) for y in range(top, top + 7)) for top in (70, 80, 90, 100, 110)]
        check("kind, size, date, author and class", rows, [True] * 5)
        check("one line of comment, nothing under it", (ink(panel, 474, 126, 630, 136), ink(panel, 474, 140, 612, 180)),
              (True, False))
        old = d.byte("panelCur")
        d.key(DOWN)
        d.on(1.5)
        check("the cursor down: the panel follows", (d.byte("panelCur"), d.picture() != panel), (old + 1, True))
        d.key(HOME)                                     # "..": the folder shown itself
        d.on(1.5)
        here = d.picture()
        d.save("w1-panel-dotdot")
        rows = [ink(here, 530, 70, 636, 77), ink(here, 474, 80, 636, 87)]
        check("on '../': the folder's kind and its entries", (d.byte("cur"), rows), (0, [True, True]))
        check("the cursor's entry in memory again", d.text("entryName"), "..")
        for _ in range(old + 1):
            d.key(DOWN)
        d.on(1.5)
        d.click(560, 150)
        check("a click in the panel: nothing", d.byte("cur"), old + 1)

        for _ in range(3):                              # the toolbar's view, to the icons
            if d.byte("viewMode") == 1:
                break
            d.click(254, 22)
        icons = d.picture()
        d.save("w1-icons")
        check("the icon view: five in a row, three rows", (d.byte("viewMode"), d.byte("gridCols"), d.byte("gridRows")),
              (1, 5, 3))
        check("no list icon's colour left in it", len(colours(icons, 162, 50, 620, 188)), 2)
        d.click(254, 22)
        d.click(300, 78)
        check("the wide list again, nothing of the panel left", alike(chosen, d.picture()), True)

        # a row dragged (a loop of the desktop's own): the pointer and the icon at it
        still = d.picture()
        d.mouse(300, 96, s=0.4)
        d.move(420, 100)
        d.on(0.5)
        d.move(440, 120)
        d.on(1.5)
        w, _, pix = v.screen_pixels(vdc=True)
        held = b"".join(pix[(TOP + y) * w + LEFT:(TOP + y) * w + LEFT + 640] for y in range(200))
        d.save("w1-drag")
        moved = [box for box in ((440, 120, 447, 127), (448, 128, 463, 135))
                 if any(held[y * 640 + x] != still[y * 640 + x] for y in range(box[1], box[3]) for x in range(box[0], box[2]))]
        check("dragging: the pointer and the entry's icon are drawn", len(moved), 2)
        d.move(300, 6)                                  # (let go on the menu bar: nothing done)
        d.mouse(300, 6, up=True)
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
