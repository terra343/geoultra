"""What the 80-column drawing has to do, in Python: a model of the routines
of src/vdc/ on two screens of 16000 bytes (80 bytes a line), written from
HG2G and from what record.py saw GEOS 128 2.0 do. vdc.py checks it against
those records and GeoUltra128's code against both."""
import cases

WIDTH, HEIGHT, LINE = 640, 200, 80
FORE_BIT, BACK_BIT = 0x80, 0x40


def normalize(v, wide=True):
    """NormalizeX of the word v (observed on GEOS 128 2.0, all 65536)."""
    if not (v >> 15 ^ v >> 14) & 1:
        return v                                # no DOUBLE_W: as it is
    if not wide:
        return v & 0x1FFF if v & 0x8000 else v & 0x1FFF | 0xE000
    double = 2 * (v & 0x0FFF)
    if v & 0x8000:
        return double | (v >> 13 & 1)
    double += 0x200                             # (a negative number: not HG2G's value)
    return 0xE000 | double & 0x1FFF | (v >> 13 & 1) | (v >> 12 & double >> 13 & 1)


class Screens:
    def __init__(self, fore, back):
        self.fore, self.back = bytearray(fore[:cases.SCREEN]), bytearray(back)

    def span(self, x1, x2, y):
        """(offset, mask) of the bytes of a line; clipped to the screen, the
        ends in any order."""
        x1, x2 = min(x1, x2), max(x1, x2)
        if y >= HEIGHT or x1 >= WIDTH:
            return
        x2 = min(x2, WIDTH - 1)
        for c in range(x1 >> 3, (x2 >> 3) + 1):
            mask = 0xFF
            if c == x1 >> 3:
                mask &= 0xFF >> (x1 & 7)
            if c == x2 >> 3:
                mask &= 0xFF00 >> ((x2 & 7) + 1) & 0xFF
            yield y * LINE + c, mask

    def put(self, disp, at, mask, bits):
        """Bits in place, the background (or the only screen) as the source,
        to every screen of dispBufferOn."""
        old = self.back[at] if disp & BACK_BIT else self.fore[at]
        new = old & ~mask | bits & mask
        if disp & FORE_BIT:
            self.fore[at] = new
        if disp & BACK_BIT:
            self.back[at] = new

    def line(self, op, disp, x1, x2, y, pattern=0):
        for at, mask in self.span(x1, x2, y):
            if op == "pattern":
                self.put(disp, at, mask, pattern)
            elif op == "invert":
                old = self.fore[at] if disp & FORE_BIT else self.back[at]
                if disp & FORE_BIT:
                    self.fore[at] = old ^ mask
                if disp & BACK_BIT:             # (the whole byte)
                    self.back[at] = old ^ mask
            elif op == "recover":
                self.fore[at] = self.fore[at] & ~mask | self.back[at] & mask
            elif op == "imprint":
                self.back[at] = self.back[at] & ~mask | self.fore[at] & mask

    def vertical(self, disp, x, y1, y2, pattern):
        for y in range(y1, max(y1, y2) + 1):
            for at, mask in self.span(x, x, y):
                self.put(disp, at, mask, 0xFF if pattern & 0x80 >> (y & 7) else 0)

    def point(self, disp, x, y, flags):
        for at, mask in self.span(x, x, y):
            if "N" in flags:
                self.fore[at] = self.fore[at] & ~mask | self.back[at] & mask
            else:
                self.put(disp, at, mask, 0xFF if "C" in flags else 0)

    def test(self, disp, x, y):
        old = self.back if disp & BACK_BIT else self.fore
        return any(old[at] & mask for at, mask in self.span(x, x, y))

    def draw_line(self, disp, x1, y1, x2, y2, flags):
        """Bresenham from the smaller x (or y, when steep), as the C64's."""
        if y1 == y2 and "N" not in flags:
            self.line("pattern", disp, min(x1, x2), max(x1, x2), y1, 0xFF if "C" in flags else 0)
            return
        dx, dy = abs(x2 - x1), abs(y2 - y1)
        steep = dx < dy
        a, b = ((y1, x1), (y2, x2)) if steep else ((x1, y1), (x2, y2))
        if a[0] > b[0]:
            a, b = b, a
        major, minor = max(dx, dy), min(dx, dy)
        step, error, m = 1 if b[1] >= a[1] else -1, 2 * minor - major, a[1]
        for k in range(a[0], b[0] + 1):
            self.point(disp, *((m, k) if steep else (k, m)), flags)
            if error < 0:
                error += 2 * minor
            else:
                error += 2 * (minor - major)
                m += step

    def bitmap(self, disp, x, y, width, height, data, skip=(0, 0, 0)):
        """With DOUBLE_B in the width the window's cards left and right of it
        count on the screen, so half a byte of the data each (observed)."""
        if width & 0x80:
            data, width = [b for v in data for b in doubled(v)], 2 * (width & 0x7F)
        x = 2 * (x & 0x7F) if x & 0x80 else x
        left, right, above = skip
        full = left + width + right
        for row in range(height):
            at = (above + row) * full + left
            for i, v in enumerate(data[at:at + width]):
                if x + i < LINE and y + row < HEIGHT:
                    self.put(disp, (y + row) * LINE + x + i, 0xFF, v)


def doubled(v):
    """The byte with each pixel twice: two bytes."""
    bits = sum(3 << 2 * i for i in range(8) if v >> i & 1)
    return bits >> 8, bits & 0xFF


def word(r, name):
    return normalize(r[name])


def lines(y1, y2):
    """y1 to y2; from 255 on to 0 when y2 is above y1."""
    return [y & 0xFF for y in range(y1, y1 + (y2 - y1 & 0xFF) + 1)]


def run(case):
    """The case (cases.py) on the model: (foreground, background, carry of
    TestPoint or None); None for a routine it does not know."""
    front = case.get("front", {})
    back = b"".join(bytes(front[a]) for a in (cases.BACK_1, cases.BACK_2)) if cases.BACK_1 in front \
        else bytes(cases.SCREEN)
    s = Screens(case.get("vdc", {0: bytes(cases.SCREEN)})[0], back)
    r, disp, routine = case.get("r", {}), case.get("disp", cases.BOTH), case["routine"]
    pattern = case.get("pattern", [0xFF] * 8)
    line = {"HorizontalLine": "pattern", "InvertLine": "invert", "RecoverLine": "recover"}
    area = {"Rectangle": "pattern", "InvertRectangle": "invert", "RecoverRectangle": "recover",
            "ImprintRectangle": "imprint"}
    carry = None
    if routine in line:
        s.line(line[routine], disp, word(r, "r3"), word(r, "r4"), r["r11L"], case.get("a", 0))
    elif routine in area:
        for y in lines(r["r2L"], r["r2H"]):
            s.line(area[routine], disp, word(r, "r3"), word(r, "r4"), y, pattern[y & 7])
    elif routine == "VerticalLine":
        s.vertical(disp, word(r, "r4"), r["r3L"], r["r3H"], case["a"])
    elif routine == "FrameRectangle":
        x1, x2, y1, y2 = word(r, "r3"), word(r, "r4"), r["r2L"], r["r2H"]
        for y in (y1, y2):
            s.line("pattern", disp, x1, x2, y, case["a"])
        for x in (x1, x2):
            s.vertical(disp, x, y1, y2, case["a"])
    elif routine == "DrawPoint":
        s.point(disp, word(r, "r3"), r["r11L"], case["flags"])
    elif routine == "TestPoint":
        carry = s.test(disp, word(r, "r3"), r["r11L"])
    elif routine == "DrawLine":
        s.draw_line(disp, word(r, "r3"), r["r11L"], word(r, "r4"), r["r11H"], case["flags"])
    elif routine in ("BitmapUp", "BitmapClip", "BitOtherClip"):
        skip = (r.get("r11L", 0), r.get("r11H", 0), r.get("r12", 0))
        s.bitmap(disp, r["r1L"], r["r1H"], r["r2L"], r["r2H"], unpack(front[cases.BITMAP]), skip)
    else:
        return None
    return bytes(s.fore), bytes(s.back), carry


def unpack(data):
    """A compacted bitmap's bytes (HG2G, "GEOS Compacted Bitmap Format")."""
    out, i = [], 0
    while i < len(data):
        n = data[i]
        if n < 128:
            out += [data[i + 1]] * n
            i += 2
        elif n < 220:
            out += data[i + 1:i + 1 + n - 128]
            i += 1 + n - 128
        else:
            out += unpack(data[i + 2:i + 2 + n - 220]) * data[i + 1]
            i += 2 + n - 220
    return out


def bit_rows(s, disp, source, bit, x1, x2, y, rows, stride):
    """VdcBitRows: the pixels x1-x2 of `rows` lines from y on."""
    for row in range(rows):
        for x in range(x1, x2 + 1):
            at = row * stride * 8 + bit + x - x1
            on = source[at >> 3] >> (7 - (at & 7)) & 1
            for a, mask in s.span(x, x, y + row):
                s.put(disp, a, mask, 0xFF if on else 0)


# Colour modes: (attributes at, lines of a card, lines with cards)
MODES = {1: (0x3880, 8, 176), 2: (0x4000, 8, 200), 3: (0x4000, 4, 200), 4: (0x4000, 2, 200)}


def cards(case):
    """The addresses in VDC RAM that a ColorCard or ColorRectangle case
    writes to."""
    mode = case["pre"][0]["a"]
    if mode not in MODES:
        return []
    base, height, lines = MODES[mode]
    r = case["r"]
    if case["routine"] == "ColorCard":
        x1, y1, x2, y2 = r["r3"], r["r11L"], r["r3"], r["r11L"]
    else:
        x1, y1, x2, y2 = r["r3"], r["r2L"], r["r4"], r["r2H"]
    if x1 >= WIDTH:
        return []
    return [base + (y // height) * LINE + x
            for y in range(y1 // height * height, min(y2, lines - 1) + 1, height)
            for x in range(x1 >> 3, (min(x2, WIDTH - 1) >> 3) + 1)] if y1 < lines else []


class Object:
    """The pointer or a soft sprite on a screen of bits."""

    def __init__(self, x, y, picture, mask=None):
        self.x, self.y, self.picture, self.mask = x, y, picture, mask

    def draw(self, fore):
        """picture, mask: rows of 0 and 1; mask 0: cleared first."""
        for dy, bits in enumerate(self.picture):
            for dx, bit in enumerate(bits):
                x, y = self.x + dx, self.y + dy
                if not (0 <= x < WIDTH and 0 <= y < HEIGHT):
                    continue
                at, one = y * LINE + (x >> 3), 0x80 >> (x & 7)
                if self.mask and not self.mask[dy][dx]:
                    fore[at] &= ~one
                if bit:
                    fore[at] |= one


def rows_of(data, width):
    """Rows of `width` bytes as rows of bits."""
    return [[b >> (7 - i) & 1 for b in data[at:at + width] for i in range(8)]
            for at in range(0, len(data) - width + 1, width)]


def soft_sprite(x, y, data, wide=False, tall=False):
    """Sprite data of 64 bytes at x, y (byte 63: lines, bit 7: narrow: only
    the first 2 bytes on the screen are drawn, 4 when wide, as on GEOS 128)."""
    count = data[63] & 0x7F
    picture = rows_of(data[:63], 3)[:count if 1 <= count <= 21 else 21]
    if wide:
        picture = [[b for b in row for _ in (0, 1)] for row in picture]
    if data[63] & 0x80:
        picture = [row[:(32 if wide else 16) - (x & 7)] for row in picture]
    if tall:
        picture = [row for row in picture for _ in (0, 1)]
    return Object(x, y, picture)
