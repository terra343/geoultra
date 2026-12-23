"""Graphics on GEOS 128 2.0 in 40 and 80 columns: the x bits DOUBLE_W
($8000), ADD1_W ($2000), DOUBLE_B ($80), and the two screens' layout
(tools/dev/harness/harness128.py, docs/design/C128.md "The oracle").
`box` is [x0, y0, x1, y1, pixels] of the pixels that changed on the screen
of the mode. `hg2g` from HG2G (GEOS_API_REFERENCE.md, "128:" notes).

Usage: make conformance128
"""
DW, A1 = 0x8000, 0x2000
SHOW = ["box"]

CASES = []


def case(name, routine, **more):
    CASES.append(dict(name=name, routine=routine, **more))


def both(at40, at80):
    return {"40": {"box": at40}, "80": {"box": at80}}


case("Rectangle plain x 8-23", "Rectangle", r={"r2L": 10, "r2H": 17, "r3": 8, "r4": 23},
     compare=SHOW, hg2g={"box": [8, 10, 23, 17, 128]})
case("Rectangle DOUBLE_W x 8-23", "Rectangle",
     r={"r2L": 10, "r2H": 17, "r3": DW | 8, "r4": DW | A1 | 23},
     compare=["box", "r3", "r4"], png=True,
     hg2g=both([8, 10, 23, 17, 128], [16, 10, 47, 17, 256]))
case("Rectangle DOUBLE_W, no ADD1_W", "Rectangle",
     r={"r2L": 10, "r2H": 17, "r3": DW | 8, "r4": DW | 23}, compare=SHOW,
     hg2g=both([8, 10, 23, 17, 128], [16, 10, 46, 17, 248]))
case("Rectangle whole screen", "Rectangle",
     r={"r2L": 0, "r2H": 199, "r3": 0, "r4": DW | A1 | 319}, compare=SHOW,
     hg2g=both([0, 0, 319, 199, 64000], [0, 0, 639, 199, 128000]))
case("HorizontalLine DOUBLE_W x 10-19", "HorizontalLine", a=0xFF,
     r={"r3": DW | 10, "r4": DW | A1 | 19, "r11L": 20}, compare=SHOW,
     hg2g=both([10, 20, 19, 20, 10], [20, 20, 39, 20, 20]))
case("VerticalLine DOUBLE_W x 100", "VerticalLine", a=0xFF,
     r={"r3L": 20, "r3H": 29, "r4": DW | 100}, compare=SHOW,
     hg2g=both([100, 20, 100, 29, 10], [200, 20, 200, 29, 10]))
case("FrameRectangle DOUBLE_W", "FrameRectangle", a=0xFF,
     r={"r2L": 30, "r2H": 39, "r3": DW | 10, "r4": DW | A1 | 29}, compare=SHOW, png=True)
case("InvertRectangle DOUBLE_W", "InvertRectangle",
     r={"r2L": 30, "r2H": 39, "r3": DW | 10, "r4": DW | A1 | 29}, compare=SHOW,
     hg2g=both([10, 30, 29, 39, 200], [20, 30, 59, 39, 400]))
for title, x, at40, at80 in (("plain x 100", 100, 100, 100), ("DOUBLE_W x 100", DW | 100, 100, 200),
                             ("DOUBLE_W ADD1_W x 100", DW | A1 | 100, 100, 201)):
    case("DrawPoint " + title, "DrawPoint", flags="C", r={"r3": x, "r11L": 50}, compare=["box", "r3"],
         hg2g=both([at40, 50, at40, 50, 1], [at80, 50, at80, 50, 1]))
case("DrawPoint x 400", "DrawPoint", flags="C", r={"r3": 400, "r11L": 50}, modes=("80",),
     compare=SHOW, hg2g={"box": [400, 50, 400, 50, 1]})
case("DrawLine DOUBLE_W 10,60 to 50,80", "DrawLine", flags="C",
     r={"r3": DW | 10, "r11L": 60, "r4": DW | 50, "r11H": 80}, compare=SHOW, png=True)
case("PutChar A at DOUBLE_W x 20", "PutChar", a=0x41, r={"r11": DW | 20, "r1H": 40},
     pre=["UseSystemFont"], compare=["box", "r11", "r1H"], png=True)
case("PutChar A at plain x 20", "PutChar", a=0x41, r={"r11": 20, "r1H": 40},
     pre=["UseSystemFont"], compare=["box", "r11"])
case("PutChar A past x 319", "PutChar", a=0x41, r={"r11": 400, "r1H": 40}, modes=("80",),
     pre=["UseSystemFont"], compare=["box", "r11"])

# A compacted bitmap of 2 x 8 bytes, each $AA (127 or fewer: repeat).
BITMAP = bytes([16, 0xAA])
for title, x, w in (("plain", 4, 2), ("DOUBLE_B", 0x80 | 4, 0x80 | 2)):
    case("BitmapUp %s, card 4, 2 wide" % title, "BitmapUp",
         r={"r0": 0x4000, "r1L": x, "r1H": 100, "r2L": w, "r2H": 8},
         front={0x4000: BITMAP}, compare=SHOW, png=True,
         hg2g=both([32, 100, 46, 107, 64], [64, 100, 93, 107, 128] if x & 0x80
                   else [32, 100, 46, 107, 64]))

# The screens' layout: GetScanLine's r5 and r6 (HG2G: in 80 columns r5 is
# a VDC address, r6 one in memory, the background screen in two parts).
for y in (0, 1, 8, 99, 100, 199):
    case("GetScanLine line %d" % y, "GetScanLine", x=y, compare=["r5", "r6"],
         hg2g={"40": {"r5": 0xA000 + (y >> 3) * 320 + (y & 7),
                      "r6": 0x6000 + (y >> 3) * 320 + (y & 7)},
               "80": {"r5": y * 80}},
         expect={"80": {"r6": 0x6000 + y * 80 if y < 100 else 0xA040 + (y - 100) * 80}})
    case("GetScanLine line %d, background only" % y, "GetScanLine", x=y, disp=0x40,
         compare=["r5", "r6"])

AREA = {"r2L": 96, "r2H": 103, "r3": DW | 16, "r4": DW | A1 | 47}
case("Rectangle to the background only", "Rectangle", disp=0x40, r=AREA,
     compare=["box", "changed:front", "changed:back", "changed:vdc"])
# Draw, keep a copy, wipe, get it back (the screen only, but for the copy);
# lines 96-103 straddle the two parts of the 80-column background screen.
case("ImprintRectangle, wipe, RecoverRectangle", "RecoverRectangle", disp=0x80, r=AREA,
     pre=[{"routine": name, "r": AREA} for name in ("Rectangle", "ImprintRectangle",
                                                    "InvertRectangle")],
     compare=SHOW, hg2g=both([16, 96, 47, 103, 256], [32, 96, 95, 103, 512]))
