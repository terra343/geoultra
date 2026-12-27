#!/usr/bin/env python3
"""GeoUltra Settings in 80 columns (src/settings/wide.s, help.s), started from
the 80-column desktop as "GU Settings" from drive E. The
page over the whole width, a click on an option, a list, the help panel (the
page's text, a row's after half a second, kept beside the rows), a colour's
swatch on its cells, the REU page without the panel, the question at Cancel
in one colour, and the way back to the desktop.
Usage: tests/desktop80/s2.py [folder for pictures]
"""
import sys

from t1 import Tasks
from w1 import APP, colours, table
import start128

NONE = 0xFF
VIEW, EXISTING = 0, 5                   # help.s RowHelp's order (less the page texts)


class Set(Tasks):
    def settings(self):
        self.lbl = table("settings80", "settings.lbl")

    def bytes(self, name, n):
        return bytes(self.v.mem_get(self.lbl[name], self.lbl[name] + n - 1, APP))

    def tab(self, n):
        """A click on the open group's tab N."""
        lo, hi = self.bytes("tabX", 5), self.bytes("tabXH", 5)
        self.click((lo[n] + 256 * hi[n] + 8) * 3 // 2, 8)
        self.on(1)

    def group(self, n):
        self.click(40, 16 * n + 24)
        self.on(1)

    def rest(self, x=100, y=187):
        """The picture with the pointer at x, y."""
        last = None
        for _ in range(20):
            self.move(x, y)
            self.on(0.8)
            w, _, pix = self.v.screen_pixels(vdc=True)
            now = b"".join(bytes(pix[(39 + r) * w + 112:(39 + r) * w + 752]) for r in range(200))
            if now == last:
                return now
            last = now
        return last


def part(pic, x0, y0, x1, y1):
    return b"".join(pic[y * 640 + x0:y * 640 + x1] for y in range(y0, y1))


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Set(v, 80)
        d.picture()
        d.call("Settings", s=6)
        d.settings()
        d.tab(1)
        page = d.rest()
        d.save("s2-desktop")
        d.check("the Desktop page, its own text", (d.byte("page"), d.byte("shown")), (1, NONE))
        d.check("the panel: text in it", len(colours(page, 492, 50, 630, 120)), 2)
        d.check("the frame at the screen's edges", (len(set(part(page, 0, 0, 1, 200))), len(set(part(page, 639, 0, 640, 200)))), (1, 1))
        d.rest(170, 36)
        d.on(2)
        row = d.rest(170, 36)
        d.save("s2-view")
        d.check("the pointer on View: its text", d.byte("shown"), VIEW)
        d.check("the panel is another", part(row, 482, 20, 636, 172) != part(page, 482, 20, 636, 172), True)
        d.check("beside the rows: it stays", (d.rest(560, 100) and d.byte("shown")), VIEW)
        d.rest(170, 122)
        d.on(2)
        d.check("on Existing: that one's", d.byte("shown"), EXISTING)
        d.check("the wide list marked: the default", d.bytes("sel", 1)[0], 0)
        d.click(300, 32)                                # the information panel
        d.check("a click on an option: set, changed", (d.bytes("sel", 1)[0], d.byte("dirty")), (1, 1))
        d.click(454, 32)
        d.check("icons", d.bytes("sel", 1)[0], 2)
        d.click(222, 32)
        d.check("and back", d.bytes("sel", 1)[0], 0)

        d.group(1)
        d.tab(3)
        before = d.rest()
        d.click(320, 54)                                # Programs: a list
        d.check("a list: open", d.byte("openRow") < 8, True)
        opened = d.rest()
        d.check("the list over the rows", part(opened, 300, 60, 400, 80) != part(before, 300, 60, 400, 80), True)
        d.click(600, 100)
        d.check("a click elsewhere: closed, the page as before", (d.byte("openRow"), d.rest() == before), (NONE, True))

        d.tab(2)                                        # Time: the servers' list, its own loop
        first = d.rest()
        d.click(300, 34)
        listed = d.rest(300, 65)
        d.check("the servers' list: open", part(listed, 230, 45, 450, 98) != part(first, 230, 45, 450, 98), True)
        d.check("the line under the pointer marked", part(d.rest(300, 77), 380, 42, 450, 98) != part(listed, 380, 42, 450, 98), True)
        d.mouse(600, 77)                                # the first loop to see the pointer there
        d.mouse(600, 77, up=True)
        d.check("a click beside it: nothing chosen, the page (above its clock) as before", (b"ntp=" in d.bytes("iniText", 200), part(d.rest(), 0, 0, 640, 110) == part(first, 0, 0, 640, 110)), (False, True))
        d.click(300, 34)
        d.click(300, 94)                                # "custom...": typed into a box
        d.press(*b"abc.de", 13)
        d.on(2)
        d.check("a server typed: in the settings", d.bytes("iniText", 200).split(b"\0")[0].count(b"ntp=abc.de"), 1)

        d.group(4)
        d.tab(1)                                        # Serials
        d.call("DoSave", s=3)
        d.rest(170, 31)
        d.on(2)
        d.check("the help goes on after Save", d.byte("shown") != NONE, True)

        d.group(0)
        theme = d.rest()
        d.save("s2-theme")
        first = 2 * 152 - 40
        found = [theme[100 * 640 + first + 16 * c + 8] for c in range(16)]
        d.check("the swatches on their cells: twelve colours or more", len(set(found)) >= 12, True)
        d.check("each of one colour", all(len(set(part(theme, first + 16 * c, 97, first + 16 * c + 16, 103))) == 1 for c in range(1, 14)), True)
        d.click(first + 16 * 6 + 8, 100)
        now = d.rest()
        d.check("a click on the seventh: the mark there", part(now, first + 90, 90, first + 114, 110) != part(theme, first + 90, 90, first + 114, 110), True)

        d.group(2)
        d.tab(1)
        reu = d.rest()
        d.save("s2-reu")
        d.check("the REU page: more than two colours, no panel", (len(colours(reu, 200, 20, 440, 130)) > 2, part(reu, 560, 60, 636, 170) == bytes([reu[60 * 640 + 560]]) * (76 * 110)), (True, True))
        d.click(480, 188)                               # Cancel: it asks
        d.on(2)
        box = d.rest(600, 150)
        d.save("s2-ask")
        d.check("the question: two colours", len(colours(box, 132, 36, 520, 124)), 2)
        d.lbl = dict(d.lbl)
        d.mouse(180, 113)                               # YES
        d.mouse(180, 113, up=True, s=6)
        d.lbl = table("desktop80", "desktop.lbl")
        d.check("YES: the desktop", d.text("path") != "", True)
        d.picture()
        d.save("s2-back")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
