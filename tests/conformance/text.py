# Conformance cases for text output (tools/dev/harness/harness.py).
#
# Metrics are compared with each system's own system font (same metrics
# by design). Drawing is compared with one shared test font: GeoUltra's
# system font, placed at FONT_AT on both systems, with the font variables
# pointing to it, so the screens must match pixel for pixel.

import importlib.util
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def _load(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


_mkfont = _load(os.path.join(ROOT, "tools", "mkfont.py"), "mkfont")
_font = _mkfont.build(_load(os.path.join(ROOT, "tools", "fonts", "system9.py"), "system9"))

FONT_AT = 0x4000
STRING_AT = 0x4800
SCREENS = ["fore", "back"]
TEXT_STATE = "mem:$0026-$002E"          # font variables and currentMode


def font_vars(mode=0):
    """Memory writes that select the shared test font and text defaults."""
    idx, data = FONT_AT + 8, FONT_AT + (_font[6] | _font[7] << 8)
    return {
        FONT_AT: list(_font),
        0x26: [_font[0], _font[1], _font[2], _font[3],
               idx & 0xFF, idx >> 8, data & 0xFF, data >> 8, mode],
        0x33: [0, 199, 0, 0, 0x3F, 0x01],     # windowTop/Bottom, margins 0-319
        0x84AB: [0, 0],                      # StringFaultVec
    }


def text(s, **kw):
    """Font defaults plus a string at STRING_AT."""
    mem = font_vars(kw.pop("mode", 0))
    data = []
    for c in s:
        data.append(c if isinstance(c, int) else ord(c))
    mem[STRING_AT] = data + [0]
    mem.update(kw.pop("mem", {}))
    return mem


def with_mem(base, extra):
    base = dict(base)
    base.update(extra)
    return base


CASES = []

# Metrics with each system's own font
for ch in " !AiMW~0":
    CASES.append(dict(name="GetCharWidth %r" % ch, routine="GetCharWidth",
                      pre=["UseSystemFont"], a=ord(ch), compare=["A"]))
CASES.append(dict(name="GetCharWidth C= sign ($80)", routine="GetCharWidth",
                  pre=["UseSystemFont"], a=0x80, compare=["A"]))
CASES.append(dict(name="GetCharWidth below 32", routine="GetCharWidth",
                  pre=["UseSystemFont"], a=13, compare=["A"]))
for mode, label in ((0x00, "plain"), (0x40, "bold"), (0x08, "outline"), (0xA0, "underline reverse")):
    CASES.append(dict(name="GetRealSize 'A' %s" % label, routine="GetRealSize",
                      pre=["UseSystemFont"], a=ord("A"), x=mode, compare=["A", "X", "Y"]))
CASES.append(dict(name="UseSystemFont font variables", routine="UseSystemFont",
                  compare=["mem:$0026-$0026", "mem:$0027-$0029"]))

# Drawing with the shared test font
CASES += [
    dict(name="PutChar 'A' plain", routine="PutChar", a=ord("A"), mem=font_vars(),
         r={"r11": 10, "r1H": 20}, compare=SCREENS + ["r11", "r1H"]),
    dict(name="PutChar on a filled screen", routine="PutChar", a=ord("g"), fill=0xFF,
         mem=font_vars(), r={"r11": 13, "r1H": 40}, compare=SCREENS + ["r11"]),
    dict(name="PutChar on a pattern", routine="PutChar", a=ord("W"), fill=0x55,
         mem=font_vars(), r={"r11": 101, "r1H": 60}, compare=SCREENS + ["r11"]),
    dict(name="PutChar bold", routine="PutChar", a=ord("M"), mem=font_vars(0x40),
         r={"r11": 30, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar underline", routine="PutChar", a=ord("y"), mem=font_vars(0x80),
         r={"r11": 30, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar reverse", routine="PutChar", a=ord("e"), mem=font_vars(0x20),
         fill=0xAA, r={"r11": 30, "r1H": 30}, compare=SCREENS + ["r11"]),
    # underline: the row under the baseline inverted over the cell (issue #52)
    dict(name="PutChar underline H", routine="PutChar", a=ord("H"), mem=font_vars(0x80),
         r={"r11": 32, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar underline space", routine="PutChar", a=ord(" "), mem=font_vars(0x80),
         r={"r11": 32, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar bold underline y", routine="PutChar", a=ord("y"), mem=font_vars(0xC0),
         r={"r11": 32, "r1H": 30}, compare=SCREENS + ["r11"]),
    # italic and outline (issue #52)
    dict(name="PutChar italic H", routine="PutChar", a=ord("H"), mem=font_vars(0x10),
         r={"r11": 32, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar italic g, odd line, filled", routine="PutChar", a=ord("g"), fill=0xFF,
         mem=font_vars(0x10), r={"r11": 37, "r1H": 31}, compare=SCREENS + ["r11"]),
    dict(name="PutChar outline H", routine="PutChar", a=ord("H"), mem=font_vars(0x08),
         r={"r11": 32, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar outline g on a pattern", routine="PutChar", a=ord("g"), fill=0x55,
         mem=font_vars(0x08), r={"r11": 101, "r1H": 60}, compare=SCREENS + ["r11"]),
    dict(name="PutChar outline bold underline M", routine="PutChar", a=ord("M"),
         mem=font_vars(0xC8), r={"r11": 30, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar italic outline W", routine="PutChar", a=ord("W"), mem=font_vars(0x18),
         r={"r11": 30, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar italic bold reverse e", routine="PutChar", a=ord("e"), fill=0xAA,
         mem=font_vars(0x70), r={"r11": 30, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar outline reverse underline A", routine="PutChar", a=ord("A"),
         mem=font_vars(0xA8), r={"r11": 30, "r1H": 30}, compare=SCREENS + ["r11"]),
    dict(name="PutChar italic, baseline 3", routine="PutChar", a=ord("H"), fill=0xFF,
         mem=with_mem(font_vars(0x10), {0x26: [3]}), r={"r11": 32, "r1H": 30},
         compare=SCREENS + ["r11"]),
    dict(name="PutChar outline at windowTop", routine="PutChar", a=ord("H"),
         mem=with_mem(font_vars(0x08), {0x33: [24, 199]}), r={"r11": 20, "r1H": 30},
         compare=SCREENS),
    dict(name="PutChar x above 255", routine="PutChar", a=ord("Q"), mem=font_vars(),
         r={"r11": 300, "r1H": 100}, compare=SCREENS + ["r11"]),
    dict(name="PutChar left of leftMargin", routine="PutChar", a=ord("A"),
         mem=with_mem(font_vars(), {0x35: [50, 0]}), r={"r11": 40, "r1H": 50},
         compare=SCREENS + ["r11"]),
    dict(name="PutChar past rightMargin", routine="PutChar", a=ord("A"),
         mem=with_mem(font_vars(), {0x37: [50, 0]}), r={"r11": 48, "r1H": 50},
         compare=SCREENS + ["r11"]),
    dict(name="PutChar clipped by windowTop", routine="PutChar", a=ord("H"),
         mem=with_mem(font_vars(), {0x33: [18, 199]}), r={"r11": 20, "r1H": 22},
         compare=SCREENS),
    dict(name="PutChar clipped by windowBottom", routine="PutChar", a=ord("p"),
         mem=with_mem(font_vars(), {0x33: [0, 21]}), r={"r11": 20, "r1H": 20},
         compare=SCREENS),
    dict(name="SmallPutChar 'k'", routine="SmallPutChar", a=ord("k"), mem=font_vars(),
         r={"r11": 70, "r1H": 70}, compare=SCREENS + ["r11"]),
    dict(name="PutString plain", routine="PutString",
         mem=text("Hello, GEOS!"), r={"r0": STRING_AT, "r11": 8, "r1H": 12},
         compare=SCREENS + ["r0", "r11", "r1H"]),
    dict(name="PutString style codes", routine="PutString",
         mem=text(["a", 24, "b", 14, "c", 18, "d", 19, 15, "e", 27, "f"]),
         r={"r0": STRING_AT, "r11": 8, "r1H": 40},
         compare=SCREENS + ["r0", "r11", TEXT_STATE]),
    dict(name="PutString italic and outline codes", routine="PutString",
         mem=text(["G", 25, "e", "o", 26, "s", 27, "!"]), r={"r0": STRING_AT, "r11": 8, "r1H": 40},
         compare=SCREENS + ["r0", "r11", TEXT_STATE]),
    dict(name="PutString CR and LF", routine="PutString",
         mem=with_mem(text(["a", 13, "b", 10, "c"]), {0x35: [6, 0]}),
         r={"r0": STRING_AT, "r11": 30, "r1H": 60},
         compare=SCREENS + ["r0", "r11", "r1H"]),
    dict(name="PutString GOTOX GOTOY GOTOXY", routine="PutString",
         mem=text(["a", 20, 0x2C, 0x01, "b", 21, 90, "c", 22, 7, 0, 150, "d"]),
         r={"r0": STRING_AT, "r11": 5, "r1H": 20},
         compare=SCREENS + ["r0", "r11", "r1H"]),
    dict(name="PutString UPLINE and HOME", routine="PutString",
         mem=text(["a", 12, "b", 11, "c"]), r={"r0": STRING_AT, "r11": 100, "r1H": 100},
         compare=SCREENS + ["r0", "r11", "r1H"]),
    dict(name="PutDecimal right justified", routine="PutDecimal", a=0x28,
         mem=font_vars(), r={"r0": 1234, "r11": 40, "r1H": 80}, compare=SCREENS + ["r11"]),
    dict(name="PutDecimal right, zeros", routine="PutDecimal", a=0x28,
         mem=font_vars(), r={"r0": 7, "r11": 40, "r1H": 80}, compare=SCREENS + ["r11"]),
    dict(name="PutDecimal left, suppressed", routine="PutDecimal", a=0xC0,
         mem=font_vars(), r={"r0": 65535, "r11": 40, "r1H": 80}, compare=SCREENS + ["r11"]),
    dict(name="PutDecimal left, suppressed zero", routine="PutDecimal", a=0xC0,
         mem=font_vars(), r={"r0": 0, "r11": 40, "r1H": 80}, compare=SCREENS + ["r11"]),
    dict(name="PutDecimal right, suppressed", routine="PutDecimal", a=0x5A,
         mem=font_vars(), r={"r0": 305, "r11": 40, "r1H": 80}, compare=SCREENS + ["r11"]),
]


def margins(left, right, mode=0):
    """font_vars(mode) with leftMargin/rightMargin set (window 0-199)."""
    m = font_vars(mode)
    m[0x33] = [0, 199, left & 0xFF, left >> 8, right & 0xFF, right >> 8]
    return m


# Clipping (issue #1, geoPublish): SmallPutChar draws only the columns
# inside leftMargin/rightMargin (HG2G; GEOS 2.0 measured). A character
# whose top is above line 0 is not drawn at all, not even its rows below
# line 0 (GEOS 2.0 measured, 2026-11-27).
CASES += [
    dict(name="SmallPutChar 'W' across leftMargin", routine="SmallPutChar", a=ord("W"),
         mem=margins(100, 319), r={"r11": 97, "r1H": 70}, compare=SCREENS + ["r11"]),
    dict(name="SmallPutChar 'W' across rightMargin", routine="SmallPutChar", a=ord("W"),
         mem=margins(0, 103), r={"r11": 100, "r1H": 70}, compare=SCREENS + ["r11"]),
    dict(name="SmallPutChar 'W' wholly right of rightMargin", routine="SmallPutChar", a=ord("W"),
         mem=margins(0, 90), r={"r11": 100, "r1H": 70}, compare=SCREENS + ["r11"]),
    dict(name="SmallPutChar 'W' at x -3 (leftMargin 0)", routine="SmallPutChar", a=ord("W"),
         mem=margins(0, 319), r={"r11": 0xFFFD, "r1H": 70}, compare=SCREENS + ["r11"]),
    dict(name="SmallPutChar 'g' top above line 0", routine="SmallPutChar", a=ord("g"),
         mem=margins(0, 319), r={"r11": 100, "r1H": 2}, compare=SCREENS + ["r11"]),
    dict(name="SmallPutChar 'W' bold across rightMargin", routine="SmallPutChar", a=ord("W"),
         mem=margins(0, 104, mode=0x40), r={"r11": 100, "r1H": 70},
         compare=SCREENS + ["r11"]),
]

# Bold glyphs and glyphs wider than 8 columns drawn by bytes (text.s
# WideSetup/WideRows, issue #12: the C= sign in menus, 11 columns, and
# the bold shortcut letter after it): every offset within a card, on a
# pattern, across x 256, and at the screen's right edge.
for x in (8, 10, 13, 15, 100, 251, 303, 308):
    CASES.append(dict(name="PutChar C= sign at x %d" % x, routine="PutChar", a=0x80,
                      fill=0x55, mem=font_vars(), r={"r11": x, "r1H": 60},
                      compare=SCREENS + ["r11"]))
for x in (32, 33, 37, 39, 250, 309):
    CASES.append(dict(name="PutChar 'M' bold at x %d" % x, routine="PutChar", a=ord("M"),
                      fill=0xAA, mem=font_vars(0x40), r={"r11": x, "r1H": 80},
                      compare=SCREENS + ["r11"]))
for ch, x in ((0x80, 12), (0x80, 307), (ord("W"), 45), (ord("i"), 46)):
    CASES.append(dict(name="PutChar %r bold at x %d" % (chr(ch) if ch < 128 else "C=", x),
                      routine="PutChar", a=ch, mem=font_vars(0x40),
                      r={"r11": x, "r1H": 100}, compare=SCREENS + ["r11"]))
CASES.append(dict(name="PutString C= sign and a bold letter (a menu shortcut)",
                  routine="PutString", mem=text([0x80, 0x18, "N", 0x1B], mem={}),
                  r={"r0": STRING_AT, "r11": 141, "r1H": 120}, compare=SCREENS + ["r11"]))
