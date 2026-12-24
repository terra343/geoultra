"""The cases of the 80-column drawing (src/vdc/), used twice: record.py runs
them on GEOS 128 2.0 (the oracle, tools/dev/harness/harness128.py, whose case
format this is) and vdc.py on GeoUltra128's own drawing code. Written from
HG2G and docs/design/C128.md.

Both screens are filled with noise first, each with its own, so that a bit
taken from the wrong screen or a bit too many shows.
"""
import random

DW, A1 = 0x8000, 0x2000                     # DOUBLE_W, ADD1_W
DB = 0x80                                   # DOUBLE_B
FORE, BACK, BOTH = 0x80, 0x40, 0xC0         # dispBufferOn
SCREEN = 80 * 200
BACK_1, BACK_2 = 0x6000, 0xA040             # lines 0-99, lines 100-199
ZP_DISP = 0x2F
SWEEP = 0x4D00                              # code of the sweeps
SWEEP_OUT = 0x2000
CHECKER = [0xAA, 0x55] * 4
STRIPES = [0xFF, 0x00, 0x81, 0x42, 0x24, 0x18, 0x00, 0xF0]
GREY = [0x11, 0x44, 0x88, 0x22, 0x99, 0x66, 0x5A, 0xC3]

_rnd = random.Random(128)
NOISE_FORE = bytes(_rnd.randrange(256) for _ in range(0x4000))      # to $3FFF
NOISE_BACK = bytes(_rnd.randrange(256) for _ in range(SCREEN))
DATA = bytes(_rnd.randrange(256) for _ in range(0x800))

CASES = []


def case(name, routine, noise=True, **more):
    c = dict(name=name, routine=routine, modes=("80",), compare=[], **more)
    if noise:
        c["vdc"] = {0: NOISE_FORE, **c.get("vdc", {})}
        c["front"] = {BACK_1: NOISE_BACK[:8000], BACK_2: NOISE_BACK[8000:], **c.get("front", {})}
    CASES.append(c)


def x_text(x):
    return ("%d" % (x & 0x1FFF)) + ("W" if x & DW else "") + ("+1" if x & A1 else "")


DISP = {BOTH: "", FORE: ", fore only", BACK: ", back only", 0: ", no screen"}

# --- lines ------------------------------------------------------------------
SPANS = [(0, 639), (0, 0), (639, 639), (0, 7), (1, 6), (7, 8), (3, 300), (8, 15), (8, 631),
         (5, 12), (100, 107), (101, 108), (255, 256), (320, 639), (257, 640 - 9), (16, 40)]
for i, (x1, x2) in enumerate(SPANS):
    y = (0, 199, 99, 100, 37, 101, 163)[i % 7]
    for disp in (BOTH, FORE, BACK):
        r = {"r3": x1, "r4": x2, "r11L": y}
        where = " %d-%d, y %d%s" % (x1, x2, y, DISP[disp])
        case("HorizontalLine" + where, "HorizontalLine", a=0xB4, disp=disp, r=r)
        case("InvertLine" + where, "InvertLine", disp=disp, r=r)
    case("RecoverLine %d-%d, y %d" % (x1, x2, y), "RecoverLine",
         disp=(0, BOTH, FORE, BACK)[i % 4], r=r)
for x1, x2 in ((DW | 5, DW | A1 | 5), (DW | 0, DW | A1 | 319), (DW | 10, DW | 19), (10, DW | 100),
               (DW | A1 | 33, DW | A1 | 200)):
    where = " %s-%s" % (x_text(x1), x_text(x2))
    case("HorizontalLine" + where, "HorizontalLine", a=0xFF, r={"r3": x1, "r4": x2, "r11L": 50})
    case("InvertLine" + where, "InvertLine", r={"r3": x1, "r4": x2, "r11L": 150})
    case("RecoverLine" + where, "RecoverLine", r={"r3": x1, "r4": x2, "r11L": 98})
for i, (x, y1, y2) in enumerate(((0, 0, 199), (639, 0, 199), (33, 10, 60), (290, 95, 105),
                                 (400, 100, 100), (DW | 100, 3, 40), (DW | A1 | 319, 90, 110),
                                 (7, 199, 199))):
    for disp in (BOTH, FORE, BACK):
        case("VerticalLine x %s, y %d-%d%s" % (x_text(x), y1, y2, DISP[disp]), "VerticalLine",
             a=(0xFF, 0xA6, 0x01)[i % 3], disp=disp, r={"r3L": y1, "r3H": y2, "r4": x})

# --- rectangles ---------------------------------------------------------------
AREAS = [(0, 0, 639, 199), (13, 21, 290, 70), (8, 90, 631, 110), (100, 99, 100, 100),
         (321, 40, 327, 48), (320, 0, 335, 15), (3, 198, 12, 199), (DW | 16, 96, DW | A1 | 47, 103),
         (DW | 7, 5, DW | 140, 50)]
for i, (x1, y1, x2, y2) in enumerate(AREAS):
    r = {"r2L": y1, "r2H": y2, "r3": x1, "r4": x2}
    where = " %s,%d-%s,%d" % (x_text(x1), y1, x_text(x2), y2)
    pattern = (CHECKER, STRIPES, GREY, [0] * 8, [0xFF] * 8)[i % 5]
    for disp in (BOTH, FORE, BACK):
        case("Rectangle" + where + DISP[disp], "Rectangle", pattern=pattern, disp=disp, r=r)
        case("InvertRectangle" + where + DISP[disp], "InvertRectangle", disp=disp, r=r)
        case("FrameRectangle" + where + DISP[disp], "FrameRectangle", a=(0xFF, 0xCC, 0x35)[i % 3],
             disp=disp, r=r)
    case("RecoverRectangle" + where, "RecoverRectangle", disp=(0, FORE, BACK)[i % 3], r=r)
    case("ImprintRectangle" + where, "ImprintRectangle", disp=(BACK, 0, FORE)[i % 3], r=r)

# --- points and lines -----------------------------------------------------------
for x, y in ((0, 0), (639, 199), (17, 99), (300, 100), (DW | 100, 50), (DW | A1 | 100, 50), (400, 77)):
    for disp in (BOTH, FORE, BACK):
        where = " %s,%d%s" % (x_text(x), y, DISP[disp])
        for title, flags in (("set", "C"), ("clear", ""), ("recover", "N"), ("recover C", "NC")):
            if disp == BOTH or flags in ("", "C"):
                case("DrawPoint %s%s" % (title, where), "DrawPoint", flags=flags, disp=disp,
                     r={"r3": x, "r11L": y})
        case("TestPoint" + where, "TestPoint", disp=disp, r={"r3": x, "r11L": y})
LINES = [(10, 20, 200, 60), (250, 150, 30, 120), (100, 10, 130, 190), (140, 180, 90, 5),
         (0, 0, 199, 199), (240, 10, 639, 70), (55, 55, 55, 55), (160, 10, 160, 150),
         (10, 77, 300, 77), (614, 2, 216, 2), (0, 199, 639, 0), (DW | 10, 60, DW | 50, 80),
         (DW | 300, 100, DW | A1 | 3, 99), (5, 90, 6, 110)]
for i, (x1, y1, x2, y2) in enumerate(LINES):
    for title, flags in (("set", "C"), ("clear", ""), ("recover", "N")):
        case("DrawLine %s %s,%d-%s,%d" % (title, x_text(x1), y1, x_text(x2), y2), "DrawLine",
             flags=flags, disp=(BOTH, FORE, BACK)[i % 3] if flags != "N" else BOTH,
             r={"r3": x1, "r11L": y1, "r4": x2, "r11H": y2})

# --- bitmaps ----------------------------------------------------------------------
BITMAP, BUFFER, INPUT, SYNC = 0x4000, 0x4B00, 0x4C00, 0x4C20


def stream(size, big):
    """A compacted bitmap of `size` bytes: unique, repeated and (with big)
    repeated groups; and its bytes (tests/conformance/graphics.py)."""
    out, plain, k = [], [], 0
    while len(plain) < size:
        k += 1
        left, n = size - len(plain), len(plain)
        if big and k % 5 == 3 and left >= 8:
            out += [220 + 2, 4, 2, (k * 29) & 0xFF]             # 4 x (2 x one byte)
            plain += [(k * 29) & 0xFF] * 8
        elif k % 2:
            c = min((5, 23, 91)[k % 3], left)
            data = [DATA[(n + i) % len(DATA)] for i in range(c)]
            out += [128 + c] + data
            plain += data
        else:
            c = min((7, 40, 127)[k % 3], left)
            out += [c, (k * 53) & 0xFF]
            plain += [(k * 53) & 0xFF] * c
    return out, plain


INPUT_CODE = [0xA0, 0x00, 0xB1, 0x70, 0x91, 0x02, 0xE6, 0x70, 0xD0, 0x02, 0xE6, 0x71, 0x60]
SYNC_CODE = [0xA9, BUFFER & 0xFF, 0x85, 0x02, 0xA9, BUFFER >> 8, 0x85, 0x03, 0x60]


def bitmap(routine, x, y, w, h, clip=None, big=False, disp=BOTH, long=False):
    dx1, dx2, dy1 = clip or (0, 0, 0)
    data, _ = stream((dx1 + (w & 0x7F) + dx2) * (dy1 + h), big)
    if long:
        data = [b for i in range(0, 0x700, 64) for b in [128 + 64] + list(DATA[i:i + 64])]
    r = {"r0": BITMAP, "r1L": x, "r1H": y, "r2L": w, "r2H": h}
    front = {BITMAP: bytes(data)}
    more = {}
    if clip:
        r.update({"r11L": dx1, "r11H": dx2, "r12": dy1})
    if routine == "BitOtherClip":
        r.update({"r0": BUFFER, "r13": INPUT, "r14": SYNC})
        front.update({INPUT: bytes(INPUT_CODE), SYNC: bytes(SYNC_CODE)})
        more["poke"] = {0x70: [BITMAP & 0xFF, BITMAP >> 8]}
    case("%s card %d%s, y %d, %d%s x %d%s%s%s" % (
        routine, x & 0x7F, "B" if x & DB else "", y, w & 0x7F, "B" if w & DB else "", h,
        ", window %s" % (clip,) if clip else "", ", groups" if big else "", DISP[disp]),
        routine, r=r, front=front, disp=disp, **more)


for disp in (BOTH, FORE, BACK):
    bitmap("BitmapUp", 4, 95, 6, 12, disp=disp)
    bitmap("BitmapUp", DB | 4, 95, DB | 6, 12, big=True, disp=disp)
bitmap("BitmapUp", 0, 0, 80, 20)
bitmap("BitmapUp", 40, 100, 40, 30, big=True)
bitmap("BitmapUp", DB | 0, 150, DB | 40, 20)
bitmap("BitmapUp", DB | 10, 10, 7, 5)
bitmap("BitmapUp", 10, 10, DB | 7, 5)
bitmap("BitmapUp", 79, 199, 1, 1)
for routine in ("BitmapClip", "BitOtherClip"):
    bitmap(routine, 5, 40, 3, 6, (1, 2, 2))
    bitmap(routine, 5, 97, 6, 10, (0, 0, 0))
    bitmap(routine, DB | 5, 97, DB | 6, 10, (3, 1, 4))
    bitmap(routine, 60, 0, 20, 9, (10, 10, 0), disp=FORE)
bitmap("BitmapClip", 5, 40, 3, 6, (1, 2, 2), big=True)
# the window with DOUBLE_B; a long stream without two equal bytes in a row,
# so that a picture shows which of its bytes it is
for x, w in ((DB | 5, DB | 6), (5, DB | 6), (DB | 5, 6)):
    for clip in ((3, 1, 0), (0, 0, 2), (3, 1, 2), (0, 5, 0)):
        bitmap("BitmapClip", x, 120, w, 4, clip, long=True)

# --- colours -------------------------------------------------------------------------
VDC_EMPTY = {0: bytes(0x8000), 0x8000: bytes(0x8000)}


def colour(mode):
    return {"routine": "SetColorMode", "a": mode}


for mode in range(5):
    case("SetColorMode %d" % mode, "SetColorMode", noise=False, a=mode, vdc=VDC_EMPTY, vdcregs=True)
    case("SetColorMode %d then 0" % mode, "SetColorMode", noise=False, a=0, pre=[colour(mode)],
         vdc=VDC_EMPTY, vdcregs=True)
for mode in range(5):
    for x, y in ((40, 16), (0, 0), (639, 199), (319, 171), (641, 3)):
        case("ColorCard set, mode %d, %d,%d" % (mode, x, y), "ColorCard", noise=False, vdc=VDC_EMPTY,
             pre=[colour(mode)], a=0x4E, flags="C", r={"r3": x, "r11L": y})
        case("ColorCard get, mode %d, %d,%d" % (mode, x, y), "ColorCard", noise=False,
             vdc=VDC_EMPTY, flags="", r={"r3": x, "r11L": y},
             pre=[colour(mode), {"routine": "ColorCard", "a": 0x35, "flags": "C",
                                 "r": {"r3": x, "r11L": y}}])
    for x1, y1, x2, y2 in ((16, 16, 47, 31), (0, 0, 639, 175), (9, 3, 9, 3), (630, 170, 639, 175)):
        case("ColorRectangle mode %d, %d,%d-%d,%d" % (mode, x1, y1, x2, y2), "ColorRectangle",
             noise=False, vdc=VDC_EMPTY, a=0x4E, pre=[colour(mode)],
             r={"r2L": y1, "r2H": y2, "r3": x1, "r4": x2})


# --- sweeps: a routine called with many values from RAM (CallRoutine) --------------------
def word(v):
    return [v & 0xFF, v >> 8]


def back_to(code, at, op):
    """A branch at the end of `code` to its byte `at`."""
    return code + [op, (at - len(code) - 2) & 0xFF]


def norm_sweep(first, normalize):
    """NormalizeX of the 4096 values from `first`: words at SWEEP_OUT."""
    code = [0xA9, 0, 0x85, 0x70, 0x85, 0x72, 0xA9, first >> 8, 0x85, 0x71,
            0xA9, SWEEP_OUT >> 8, 0x85, 0x73]
    loop = len(code)
    code += [0xA5, 0x70, 0x85, 0x04, 0xA5, 0x71, 0x85, 0x05, 0xA2, 0x04, 0x20] + word(normalize)
    code += [0xA0, 0, 0xA5, 0x04, 0x91, 0x72, 0xC8, 0xA5, 0x05, 0x91, 0x72,
             0x18, 0xA5, 0x72, 0x69, 2, 0x85, 0x72, 0x90, 2, 0xE6, 0x73, 0xE6, 0x70]
    code = back_to(code, loop, 0xD0) + [0xE6, 0x71, 0xA5, 0x71, 0x29, 0x0F]
    return back_to(code, loop, 0xD0) + [0x60]


def scan_sweep(disp, scan):
    """GetScanLine of y 0-255: r5L, r5H, r6L, r6H at SWEEP_OUT, a page each."""
    code = [0xA9, disp, 0x85, ZP_DISP, 0xA2, 0]
    loop = len(code)
    code += [0x86, 0x70, 0x20] + word(scan) + [0xA6, 0x70]
    for i, a in enumerate((0x0C, 0x0D, 0x0E, 0x0F)):
        code += [0xA5, a, 0x9D] + word(SWEEP_OUT + 256 * i)
    return back_to(code + [0xE8], loop, 0xD0) + [0x60]


SWEEPS = []                 # (name, routine, code maker, bytes of the result)
for h in range(16):
    SWEEPS.append(("NormalizeX of $%X000-$%XFFF" % (h, h), "NormalizeX",
                   lambda at, h=h: norm_sweep(h << 12, at), 0x2000))
for d in (BOTH, FORE, BACK, 0):
    SWEEPS.append(("GetScanLine, all lines" + DISP[d], "GetScanLine",
                   lambda at, d=d: scan_sweep(d, at), 0x400))

# --- values no program should give: what GEOS does is recorded, GeoUltra only has to
# keep to the screens -------------------------------------------------------------------
WILD = len(CASES)
for y in (200, 203, 204, 255):
    case("wild: HorizontalLine y %d" % y, "HorizontalLine", a=0xFF, r={"r3": 0, "r4": 100, "r11L": y})
for x1, x2 in ((600, 700), (640, 700), (0, 640), (200, 100), (20, 17), (0, 0x3F01), (0, 0xFFFF)):
    case("wild: HorizontalLine x %d-%d" % (x1, x2), "HorizontalLine", a=0xFF,
         r={"r3": x1, "r4": x2, "r11L": 60})
    case("wild: InvertLine x %d-%d" % (x1, x2), "InvertLine", r={"r3": x1, "r4": x2, "r11L": 60})
case("wild: Rectangle y 190-202", "Rectangle", r={"r2L": 190, "r2H": 202, "r3": 10, "r4": 50})
case("wild: Rectangle y 50-40", "Rectangle", r={"r2L": 50, "r2H": 40, "r3": 10, "r4": 50})
case("wild: VerticalLine x 640", "VerticalLine", a=0xFF, r={"r3L": 10, "r3H": 20, "r4": 640})
case("wild: VerticalLine y 190-210", "VerticalLine", a=0xFF, r={"r3L": 190, "r3H": 210, "r4": 64})
case("wild: DrawPoint 640,10", "DrawPoint", flags="C", r={"r3": 640, "r11L": 10})
case("wild: DrawPoint 10,200", "DrawPoint", flags="C", r={"r3": 10, "r11L": 200})
for routine in ("HorizontalLine", "InvertLine"):
    case("wild: %s, no screen" % routine, routine, a=0xFF, disp=0, r={"r3": 5, "r4": 20, "r11L": 60})
case("wild: DrawPoint, no screen", "DrawPoint", flags="C", disp=0, r={"r3": 5, "r11L": 60})
bitmap("BitmapUp", 4, 60, 2, 2, disp=0)
bitmap("BitmapUp", 78, 60, 4, 3)
bitmap("BitmapUp", 10, 198, 2, 4)
for c in CASES[WILD:]:
    c["wild"] = True


def norm40(first, normalize):
    """The same in 40 columns (graphMode 0 meanwhile)."""
    code = norm_sweep(first, normalize)[:-1]
    return [0xA9, 0, 0x85, 0x3F] + code + [0xA9, 0x80, 0x85, 0x3F, 0x60]


for h in range(16):
    SWEEPS.append(("NormalizeX of $%X000-$%XFFF, 40 columns" % (h, h), "NormalizeX",
                   lambda at, h=h: norm40(h << 12, at), 0x2000))

# --- soft sprites and the pointer ------------------------------------------------------
# (sprite 2's picture, x, y, doubled in x, in y, the pointer's x, y): on GEOS
# 128 drawn by MainLoop. The pointer's picture is GEOS's own; it is taken as
# drawn (vdc.py), or lies outside what is compared.
PICTURE = 0x4000
NOISY = bytes(DATA[100:163]) + bytes([21])
SHORT = bytes(DATA[200:263]) + bytes([9])
NARROW = bytes(DATA[300:363]) + bytes([0x80 | 21])
SPRITES = [("noise", NOISY, 100, 60, 0, 0), ("noise, x 103", NOISY, 103, 60, 0, 0),
           ("noise, wide", NOISY, 205, 60, 1, 0), ("noise, tall", NOISY, 205, 60, 0, 1),
           ("noise, wide and tall", NOISY, 333, 100, 1, 1), ("9 lines", SHORT, 100, 60, 0, 0),
           ("narrow", NARROW, 100, 60, 0, 0), ("narrow, x 101, wide", NARROW, 101, 60, 1, 0),
           ("right edge", NOISY, 625, 60, 0, 0), ("bottom edge", NOISY, 300, 190, 0, 0)]
SPRITE_CASES = []
for title, picture, x, y, wide, tall in SPRITES:
    SPRITE_CASES.append(dict(
        name="soft sprite: " + title, routine="EnablSprite", r={"r3L": 2}, modes=("80",), compare=[],
        pre=[{"routine": "DrawSprite", "r": {"r3L": 2, "r4": PICTURE}},
             {"routine": "PosSprite", "r": {"r3L": 2, "r4": x, "r5L": y}}],
        front={PICTURE: picture}, vdc={0: NOISE_FORE}, zp0={0x3A: 0x2C, 0x3B: 1, 0x3C: 190},
        poke={0xD01D: [4 * wide], 0xD017: [4 * tall]}, events=[], settle=12, sprites=True))
