#!/usr/bin/env python3
"""GeoUltra128's start picture in 80 columns (640 x 200; the user's choice of
three designs, 2026-12-25): shown by the loader (src/boot/load128.s) while it
copies the system. The parts are the C64 splash's (mksplash.py). With 64 KB of
its own memory the VDC shows two colours for every 8 x 8 cell; with 16 KB two
for the whole screen, where a line takes the place of the black band.

Usage: mksplash128.py OUT.bin OUT.inc OUT.raw [FOLDER]
OUT.bin: the packed bitmap, then the packed colours, then the status messages;
OUT.inc: where these are, for the loader; OUT.raw: bitmap and colours as they
are to be in the VDC's RAM (for the tests); FOLDER: both pictures as PNG.
GU_KERNAL (the built kernal) and YEARS as mksplash.py.

Packed: n (1-127): n bytes follow; $80 + n (n 2-127): the next byte n times;
0: the end.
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
MESSAGES = [
    ("MSG_COPYING", "Copying the system to the REU ..."),
    ("MSG_STARTING", "Starting GeoUltra ..."),
    ("MSG_NO_REU", "No REU found: enable the REU (16 MB) in the Ultimate's menu."),
    ("MSG_SMALL_REU", "The REU is too small: set it to 16 MB in the Ultimate's menu."),
    ("MSG_BAD_REU", "The REU does not keep the system."),
    ("MSG_SKIPS", "REU copies skip bytes: turn on PHI2 edge recovery. Start with any key."),
]
BAND_ROW = 22                           # cell rows 22-24
STATUS_BASE = BAND_ROW * 8 + 20
BAND_LINE = BAND_ROW * 8 - 2            # the line in monochrome


class Screen:
    def __init__(self, ink, paper):
        self.pix = [[0] * 640 for _ in range(200)]
        self.ink = [[ink] * 80 for _ in range(25)]
        self.paper = [[paper] * 80 for _ in range(25)]
        self.areas = [(0, 0, 80, 25)]   # what was coloured, in this order

    def put(self, x, y, v=1):
        if 0 <= x < 640 and 0 <= y < 200:
            self.pix[y][x] = int(v)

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
        self.areas.append((cx, cy, cw, ch))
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


def band(s, colour, row=BAND_ROW, status=MESSAGES[0][1]):
    """The black band with the idi8b logo, the version and the status."""
    if colour:
        s.colour(0, row, 80, 3, LGREY, BLACK)
        end = s.logo(2, row * 8 + 2, logo_colours())
    else:                               # one paper for the whole screen: a line instead of the band
        s.rect(0, BAND_LINE, 640, 1)
        end = s.logo(2, row * 8 + 2, logo_colours(s.ink[0][0]))
    x = (end + 2) * 8
    s.text(S.VERSION, x, row * 8 + 9)
    s.text(status, x, STATUS_BASE)
    return x // 8


def design(colour, status=MESSAGES[0][1]):
    """Side by side: picture left, the name and what it is right."""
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
    s.status_col = band(s, colour, status=status)
    return s


def bitmap(s):
    return bytes(int("".join(map(str, s.pix[y][x:x + 8])), 2) for y in range(200) for x in range(0, 640, 8))


def pack(data):
    out, i, plain = bytearray(), 0, bytearray()

    def flush():
        for k in range(0, len(plain), 127):
            part = plain[k:k + 127]
            out.extend(bytes([len(part)]) + part)
        plain.clear()
    while i < len(data):
        n = 1
        while n < 127 and i + n < len(data) and data[i + n] == data[i]:
            n += 1
        if n > 2:
            flush()
            out.extend((0x80 + n, data[i]))
        else:
            plain.extend(data[i:i + n])
        i += n
    flush()
    return bytes(out) + b"\0"


def messages(col):
    """The status lines' bytes, all as wide as the longest; its cells, and
    the screen lines they take."""
    screens = []
    for _, text in MESSAGES:
        s = Screen(BLACK, LGREY)
        if s.text(text, col * 8, STATUS_BASE) > 640:
            sys.exit("mksplash128.py: too long: " + text)
        screens.append(bitmap(s))
    used = [i for data in screens for i, b in enumerate(data) if b]
    top, end = min(used) // 80, max(used) // 80 + 1
    cells = max(i % 80 for i in used) + 1 - col
    return b"".join(d[y * 80 + col:y * 80 + col + cells] for d in screens for y in range(top, end)), cells, top, end - top


def info(out, png, status):
    """The picture for the desktop's GeoUltra info (src/desktop/about.s): 200
    lines of 80 bytes, then the coloured areas for ColorRectangle: the VDC's
    colour byte, first and last line, left and right edge in cells; $FF $FF
    ends. An area's colour is that of its first cell when it was painted."""
    s = design(True, status)
    seen = {}
    areas = []
    for i, (x, y, w, h) in enumerate(s.areas):
        for cy in range(y, y + h):
            for cx in range(x, x + w):
                seen[cx, cy] = i
    for i, (x, y, w, h) in enumerate(s.areas):
        colours = {s.ink[cy][cx] << 4 | s.paper[cy][cx] for (cx, cy), n in seen.items() if n == i}
        if len(colours) > 1:
            sys.exit("mksplash128.py: an area with more than one colour")
        if colours:
            areas.append(bytes((colours.pop(), y * 8, (y + h) * 8 - 1, x, x + w - 1)))
    open(out, "wb").write(bitmap(s) + b"".join(areas) + b"\xff" * 5)
    s.image().save(png)


def main():
    if len(sys.argv) == 5 and sys.argv[1] == "--info":
        return info(*sys.argv[2:])
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    colour, mono = design(True), design(False)
    bits = bitmap(colour)
    line = BAND_LINE * 80
    if bitmap(mono) != bits[:line] + b"\xff" * 80 + bits[line + 80:]:
        sys.exit("mksplash128.py: the two pictures differ in more than the band's line")
    cards = bytes(colour.ink[y][x] << 4 | colour.paper[y][x] for y in range(25) for x in range(80))
    strips, cells, top, lines = messages(colour.status_col)
    parts = [pack(bits), pack(cards), strips]
    open(sys.argv[1], "wb").write(b"".join(parts))
    open(sys.argv[2], "w").write("""; Generated by tools/dev/splash/mksplash128.py
PIC_COLOURS  = %d       ; the packed colours, behind the picture's start
PIC_STATUS   = %d       ; the messages
PIC_LINE     = %d       ; in monochrome: this line of the bitmap set (its address)
STATUS_ADDR  = %d       ; a message's place in the bitmap
STATUS_CELLS = %d       ; bytes a line
STATUS_LINES = %d
STATUS_SIZE  = STATUS_CELLS * STATUS_LINES
""" % (len(parts[0]), len(parts[0]) + len(parts[1]), line, top * 80 + colour.status_col, cells, lines)
                                    + "".join("%-13s = %d\n" % (n, i) for i, (n, _) in enumerate(MESSAGES)))
    open(sys.argv[3], "wb").write(bits + cards)
    if len(sys.argv) > 4:
        os.makedirs(sys.argv[4], exist_ok=True)
        colour.image().save(os.path.join(sys.argv[4], "start128-64k.png"))
        mono.image().save(os.path.join(sys.argv[4], "start128-16k.png"))


if __name__ == "__main__":
    main()
