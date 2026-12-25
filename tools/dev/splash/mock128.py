#!/usr/bin/env python3
"""Mock-ups of GeoUltra128's start picture in 80 columns (640 x 200), for the
user to choose from. Three designs, each as the VDC can show it: with 64 KB of
its own memory two colours for every 8 x 8 cell, with 16 KB two colours for
the whole screen. The parts are the C64 splash's (mksplash.py).

Usage: mock128.py FOLDER
"""
import importlib.util
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "fonts")
BLACK, DGREY, BLUE, LBLUE, GREEN, LGREEN, CYAN, LCYAN, RED, LRED, PURPLE, LPURPLE, BROWN, YELLOW, LGREY, WHITE = range(16)
RGBI = [(0, 0, 0), (85, 85, 85), (0, 0, 170), (85, 85, 255), (0, 170, 0), (85, 255, 85), (0, 170, 170), (85, 255, 255),
        (170, 0, 0), (255, 85, 85), (170, 0, 170), (255, 85, 255), (170, 85, 0), (255, 255, 85), (170, 170, 170), (255, 255, 255)]


def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


argv, sys.argv = sys.argv, ["mksplash.py"]
S = load(os.path.join(HERE, "mksplash.py"), "mksplash")
sys.argv = argv
sys.path.insert(0, FONTS)
FONT = load(os.path.join(FONTS, "system9.py"), "system9")
FONT80 = load(os.path.join(FONTS, "system9w.py"), "system9w")       # the 80 columns' own
DIGITS = {
    "1": ["..##..", ".###..", "####..", "..##..", "..##..", "..##..", "..##..", "..##..", "..##..", "..##..", "######", "######"],
    "2": [".######.", "########", "##....##", "......##", "......##", ".....##.", "....##..", "...##...", "..##....", ".##.....",
          "########", "########"],
    "8": [".######.", "########", "##....##", "##....##", "##....##", ".######.", ".######.", "##....##", "##....##", "##....##",
          "########", ".######."],
}
VERSION = "v0.9.5-20261225-1950"
STATUS = "Copying the system to the REU ..."


class Screen:
    def __init__(self, ink, paper):
        self.pix = [[0] * 640 for _ in range(200)]
        self.ink = [[ink] * 80 for _ in range(25)]
        self.paper = [[paper] * 80 for _ in range(25)]

    def put(self, x, y, v=1):
        if 0 <= x < 640 and 0 <= y < 200:
            self.pix[y][x] = v

    def rect(self, x, y, w, h, v=1):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.put(xx, yy, v)

    def frame(self, x, y, w, h):
        self.rect(x, y, w, 1)
        self.rect(x, y + h - 1, w, 1)
        self.rect(x, y, 2, h)
        self.rect(x + w - 2, y, 2, h)

    def art(self, x, y, rows, sx=2, sy=1):
        for r, line in enumerate(rows):
            for c, ch in enumerate(line):
                if ch in "#.":
                    self.rect(x + c * sx, y + r * sy, sx, sy, ch == "#")

    def colour(self, cx, cy, cw, ch, ink=None, paper=None):
        for yy in range(cy, cy + ch):
            for xx in range(cx, cx + cw):
                if ink is not None:
                    self.ink[yy][xx] = ink
                if paper is not None:
                    self.paper[yy][xx] = paper

    @staticmethod
    def font(wide):
        return (FONT80, 1) if wide == 1 else (FONT, wide)

    @classmethod
    def width(cls, s, wide=1, bold=False):
        font, wide = cls.font(wide)
        return sum((font.WIDTHS[ord(c) - 32] + bold) * wide for c in s)

    def text(self, s, x, base, wide=1, bold=False):
        """WIDE 1: the 80-column system font, 2: the 40-column one doubled."""
        font, wide = self.font(wide)
        for c in s:
            for row, line in font.GLYPHS[c].items():
                for col, ch in enumerate(line):
                    if ch == "#":
                        self.rect(x + (1 + col) * wide, base - font.BASELINE + row, wide * (1 + bold), 1)
            x += (font.WIDTHS[ord(c) - 32] + bold) * wide
        return x

    def number(self, x, y, sx, sy, gap):
        for c in "128":
            self.art(x, y, DIGITS[c], sx, sy)
            x += len(DIGITS[c][0]) * sx + gap

    def word(self, x, y, sx, sy, gap):
        for c in S.WORD:
            self.art(x, y, S.LETTERS[c], sx, sy)
            x += max(len(r) for r in S.LETTERS[c]) * sx + gap
        return x - gap

    def u(self, x, y, shadow=True):
        solid = {(px * 2 + dx, py) for px, py in S.u_shape(0, 0) for dx in (0, 1)}
        for px, py in solid:
            if shadow and (px - 12, py + 4) not in solid and (px // 2 + py) % 2 == 0:
                self.put(x + px - 12, y + py + 4)
        for px, py in solid:
            if shadow:
                for d in ((-2, 0), (0, 1), (-2, 1)):
                    if (px + d[0], py + d[1]) not in solid:
                        self.put(x + px + d[0], y + py + d[1], 0)
        for px, py in solid:
            self.put(x + px, y + py)

    def window(self, x, y, w, h):
        self.frame(x, y, w, h)
        self.rect(x + 2, y + 1, w - 4, 6)
        self.rect(x + 6, y + 3, w - 12, 1, 0)
        self.rect(x, y + 7, w, 1)
        sb = x + w - 18
        self.rect(sb, y + 7, 2, h - 7)
        self.art(sb + 4, y + 10, ["...#...", "..###..", ".#####."], 2)
        self.rect(sb + 8, y + 15, 2, h - 26)
        self.rect(sb + 4, y + 22, 10, 12)
        self.art(sb + 4, y + h - 7, [".#####.", "..###..", "...#..."], 2)
        self.art(x + 32, y + 16, S.POINTER, 4, 2)

    def logo(self, cx, y, colours):
        letters, units = S.logo()
        for (c, width, pts), ink in zip(letters, colours):
            cells = (width * 2 + 7) // 8
            x = cx * 8 + (cells * 8 - width * 2) // 2
            for px, py in pts:
                self.rect(x + px * 2, y + py, 2, 1)
            self.colour(cx, y // 8, cells, (y + units - 1) // 8 - y // 8 + 1, ink)
            cx += cells
        return cx

    def image(self):
        im = Image.new("RGB", (640, 400))
        for y in range(200):
            for x in range(640):
                c = RGBI[(self.ink if self.pix[y][x] else self.paper)[y // 8][x // 8]]
                im.putpixel((x, 2 * y), c)
                im.putpixel((x, 2 * y + 1), c)
        return im


LOGO = {c: v for c, v in ((S.LGREEN, LGREEN), (S.CYAN, LCYAN), (S.LBLUE, LBLUE), (S.LRED, LRED), (S.PURPLE, LPURPLE))}


def logo_colours(mono=None):
    return [mono if mono is not None else LOGO[c] for c, _, _ in S.logo()[0]]


def band(s, colour, row=22):
    """The black band with the idi8b logo, the version and the status."""
    if colour:
        s.colour(0, row, 80, 3, LGREY, BLACK)
        end = s.logo(2, row * 8 + 2, logo_colours())
    else:                               # one paper for the whole screen: a line instead of the band
        s.rect(0, row * 8 - 2, 640, 1)
        end = s.logo(2, row * 8 + 2, logo_colours(s.ink[0][0]))
    x = (end + 2) * 8
    s.text(VERSION + "   (C) 2026 Xander Mol", x, row * 8 + 9)
    s.text(STATUS, x, row * 8 + 20)


def design_a(colour):
    """A: the C64's start picture, over the whole width."""
    s = Screen(DGREY if colour else BLACK, LGREY)
    s.u(192, 8)
    s.window(304, 8, 128, 60)
    for x, icon in ((192, S.FOLDER), (288, S.FLOPPY), (384, S.PRINTER)):
        s.art(x, 80, icon, 4, 2)
    total = sum(max(len(r) for r in S.LETTERS[c]) for c in S.WORD) * 4 + 8 * 7
    s.word((640 - total) // 2, 116, 4, 2, 8)
    t = "Graphical desktop for the Ultimate"
    s.text(t, (640 - s.width(t, 2, True)) // 2, 158, 2, True)
    if colour:
        s.colour(22, 1, 14, 8, BLUE)
        s.colour(38, 1, 16, 1, PURPLE)
        s.colour(42, 3, 6, 4, PURPLE)
        for cx, c in ((24, RED), (36, BLUE), (48, PURPLE)):
            s.colour(cx, 10, 8, 3, c)
    band(s, colour)
    return s


def design_b(colour):
    """B: side by side: picture left, the name and what it is right."""
    s = Screen(DGREY if colour else BLACK, LGREY)
    s.u(32, 24)
    s.window(136, 24, 128, 60)
    for x, icon in ((32, S.FOLDER), (120, S.FLOPPY), (208, S.PRINTER)):
        s.art(x, 104, icon, 4, 2)
    s.word(304, 40, 3, 2, 6)
    s.number(536, 40, 3, 2, 6)
    s.rect(304, 74, 312, 1)
    s.text("Graphical desktop for the Ultimate", 304, 88, 1, True)
    s.text("40 and 80 columns", 304, 102)
    if colour:
        s.colour(2, 3, 14, 8, BLUE)
        s.colour(17, 3, 16, 1, PURPLE)
        s.colour(21, 5, 6, 4, PURPLE)
        for cx, c in ((4, RED), (15, BLUE), (26, PURPLE)):
            s.colour(cx, 13, 8, 3, c)
        s.colour(66, 5, 14, 3, BLUE)
    band(s, colour)
    return s


def design_c(colour):
    """C: dark, as the C128's own 80-column screen: bright on black."""
    s = Screen(LCYAN if colour else WHITE, BLACK)
    s.u(56, 24, shadow=False)
    s.word(184, 32, 4, 2, 6)
    s.number(504, 32, 3, 2, 6)
    s.text("Graphical desktop for the Ultimate", 184, 78, 2, True)
    s.rect(56, 96, 528, 1)
    for x, icon, t in ((56, S.FOLDER, "Drives, folders"), (232, S.FLOPPY, "Disk images"), (408, S.PRINTER, "Printing")):
        s.art(x, 112, icon, 3, 2)
        s.text(t, x + 60, 127)
    if colour:
        s.colour(6, 3, 13, 8, LBLUE)
        s.colour(62, 4, 18, 3, YELLOW)
        s.colour(20, 8, 60, 3, WHITE)
        s.colour(0, 12, 80, 1, DGREY)
        for cx, c in ((7, YELLOW), (29, LRED), (51, LGREEN)):
            s.colour(cx, 14, 6, 3, c)
            s.colour(cx + 6, 14, 15, 3, LGREY)
    band(s, colour)
    return s


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    sheet = Image.new("RGB", (640 * 2 + 30, 3 * 410 + 10), (40, 40, 40))
    for row, (name, make) in enumerate((("a", design_a), ("b", design_b), ("c", design_c))):
        for col, colour in enumerate((True, False)):
            im = make(colour).image()
            im.save(os.path.join(out, "start128-%s-%s.png" % (name, "64k" if colour else "16k")))
            sheet.paste(im, (10 + col * 650, 10 + row * 410))
    sheet.save(os.path.join(out, "start128-all.png"))


if __name__ == "__main__":
    main()
