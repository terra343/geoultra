#!/usr/bin/env python3
"""gush in 80 columns (src/gush/console80.inc), started from the 80-column
desktop's toolbar: the C128's gush, one program for both screens. Its letters, the
status line with the date, scrolling, clearing, a line of 80 letters, the
function keys' line, and the way back: the picture against the text shadow,
every dot, with the font of tools/fonts/gush6.py.
Usage: tests/desktop80/s1.py [folder for pictures]
"""
import os
import re
import sys

from t1 import Tasks
from w1 import APP, LEFT, ROOT, TOP, table
import screen128
import start128

COLS, ROWS, TEXT = 80, 25, 23
KEYDATA, KEYVECTOR = 0x8504, 0x84A3


def font():
    data = []
    for line in open(os.path.join(ROOT, "build", "gen", "gushfont80.inc")):
        data += [int(h, 16) for h in re.findall(r"\$([0-9A-F]{2})", line.split(";")[0])]
    return {32 + i: data[i * 8:i * 8 + 8] for i in range(len(data) // 8)}


class Shell(Tasks):
    def __init__(self, v):
        super().__init__(v, 80)
        self.glyphs = font()

    def gush(self):
        self.lbl = table("gush128", "gush.lbl")

    def type(self, text, s=2.0):
        """TEXT and RETURN through keyVector, as gush gets its keys."""
        for ch in text + "\r":
            self.press(ord(ch), s=0.3)
        self.on(s)

    def rows(self):
        at = self.lbl["shadow"]
        data = bytes(self.v.mem_get(at, at + TEXT * COLS - 1, APP))
        return [data[i:i + COLS].decode("latin1") for i in range(0, len(data), COLS)]

    def screen(self, name=None):
        """The bits of the picture, 80 bytes a line."""
        self.move(630, 150)
        self.on(1)
        w, h, pix = self.v.screen_pixels(vdc=True)
        if name and len(sys.argv) > 1:
            screen128.save_png((w, h, pix), os.path.join(sys.argv[1], "s1-%s.png" % name), True)
        self.dark = min(set(pix[(TOP + 100) * w + LEFT:(TOP + 108) * w + LEFT + 640]), key=lambda c: c)
        lines = [pix[(TOP + y) * w + LEFT:(TOP + y) * w + LEFT + 640] for y in range(200)]
        ground = max(set(lines[190 - 8]), key=bytes(lines[190 - 8]).count)
        return [bytes(sum((line[c * 8 + b] != ground) << 7 - b for b in range(8)) for c in range(COLS)) for line in lines]

    def read(self, bits, row, inverted=False):
        """A row of cells as text; "?" for a cell that is no letter."""
        out = ""
        for c in range(COLS):
            cell = [bits[row * 8 + y][c] ^ (0xFF if inverted else 0) for y in range(8)]
            out += next((chr(k) for k, g in self.glyphs.items() if g == cell), "?")
        return out

    def same(self, title, name=None):
        bits = self.screen(name)
        col, row = self.byte("conCol"), self.byte("conRow")
        wrong = []
        for r, want in enumerate(self.rows(), 1):
            got = self.read(bits, r)
            for c in range(COLS):
                if got[c] != want[c] and not (r == row and c == col) and not (r * 8 >= 140 and r * 8 < 168 and c >= 77):
                    wrong.append((r, c, got[c], want[c]))
        self.check("%s: the picture as the text" % title, wrong[:5], [])
        return bits


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Shell(v)
        d.picture()
        d.call("Gush", s=6)
        d.gush()
        bits = d.same("started", "start")
        top = d.read(bits, 0, True)
        d.check("the status line", bool(re.match(r" ?gush +/\S* .*\d+ [A-Z][a-z]+ 20\d\d  \d+:\d\d +x ", top)) or top, True)
        d.check("the keys' line: how to make one", d.read(bits, 24, True).strip(), "F1-F8: alias F1='ls -l'")
        d.type("alias F1='ls -l' F3='cd .. '")
        d.type("echo " + "0123456789" * 9)
        bits = d.same("a line longer than the screen", "keys")
        d.check("the keys' line", d.read(bits, 24, True).strip(), "F1 ls -l  F3 cd ..")
        d.check("80 letters, the rest below", "0123456789" * 8 in d.rows(), True)
        d.type("ls -l", s=4)
        for _ in range(3):
            d.type("help", s=4)
        before = d.same("scrolled", "scroll")
        d.check("scrolled: the text at the last row", (d.byte("conRow"), d.rows()[0].strip() != "gush, the GeoUltra shell"), (TEXT, True))
        d.call("ConRedraw", s=3)
        d.call("Status")
        d.check("drawn again from the text", d.same("drawn again")[8:150] == before[8:150], True)
        d.type("clear")
        d.same("clear", "clear")
        d.check("clear: only the prompt", [r.strip() for r in d.rows() if r.strip()], ["$"])
        for ch in "echo abcdef":
            d.press(ord(ch), s=0.3)
        d.click(8 * 9 + 3, 8 + 3)                       # on the "c", the prompt before the line
        d.check("a click in the line: the cursor there", (d.byte("linePos"), d.byte("conCol")), (7, 9))
        d.press(ord("X"))
        d.check("a letter there", d.rows()[0].rstrip(), "$ echo abXcdef")
        d.click(78 * 8 + 3, 3)
        d.on(6)
        d.lbl = table("desktop80", "desktop.lbl")
        d.check("the close button: the desktop", d.text("path") != "", True)
        d.picture()
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
