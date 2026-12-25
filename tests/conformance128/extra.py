"""The 13 jump table entries GEOS 128 adds ($C2D7-$C2FD, jumptab128.txt)
and SetNewMode, on GEOS 128 2.0 (tools/dev/harness/harness128.py,
docs/design/C128.md "The oracle"). `hg2g` is what HG2G says, `expect` what
GEOS 128 2.0 does where that is not the same, or HG2G says nothing.

Usage: make conformance128
"""
DW, A1 = 0x8000, 0x2000                     # DOUBLE_W, ADD1_W
BLOCK = bytes(range(1, 17))                 # sixteen bytes to tell apart
OTHER = bytes(range(0xA0, 0xB0))
ZERO = bytes(16)
THIRD = bytes(range(0x50, 0x60))
SRC, DST = 0x4000, 0x4800
AT = "$4800-$480f"
FROM = "$4000-$400f"

CASES = []


def case(name, routine, **more):
    CASES.append(dict(name=name, routine=routine, **more))


# --- NormalizeX (x: the zero page address of the word; r1 = $04) -----
for title, value, at40, at80 in (
        ("plain", 100, 100, 100),
        ("DOUBLE_W", DW | 100, 100, 200),
        ("DOUBLE_W and ADD1_W", DW | A1 | 100, 100, 201),
        ("ADD1_W alone", A1 | 100, None, None),
        ("-10", 0xFFF6, 0xFFF6, 0xFFF6),
        ("-10 eor DOUBLE_W", 0xFFF6 ^ DW, 0xFFF6, 0xFFEC),
        ("-10 eor both", 0xFFF6 ^ DW ^ A1, 0xFFF6, 0xFFED)):
    case("NormalizeX " + title, "NormalizeX", x=0x04, r={"r1": value},
         compare=["r1", "X"],
         hg2g={} if at40 is None else {"40": {"r1": at40}, "80": {"r1": at80}},
         expect={"80": {"r1": 0xE1ED}} if title.startswith("-10 eor") else {})

# GEOS 128 2.0 does not give HG2G's value for a negative number in 80 columns.
NEGATIVE = {-1: (0xE1FF, 0xE1FF), -2: (0xE1FD, 0xE1FD), -100: (0xE139, 0xE139),
            -319: (0xFF83, 0xFF82)}
for value in (-1, -2, -100, -319):
    for title, bits in (("DOUBLE_W", DW), ("both", DW | A1)):
        case("NormalizeX %d eor %s" % (value, title), "NormalizeX", x=0x04,
             r={"r1": value & 0xFFFF ^ bits}, compare=["r1"], modes=("80",),
             hg2g={"r1": (2 * value + (1 if bits & A1 else 0)) & 0xFFFF},
             expect={"r1": NEGATIVE[value][bool(bits & A1)]})

# Data points for the later kernal (compare only)
for value, at80 in ((-256, 0xE001), (-257, 0xFFFF), (-1000, 0xFA31), (-4096, 0xE201),
                    (1000, 2000), (4095, 8190), (4096, 0), (8191, 8190)):
    case("NormalizeX %d eor DOUBLE_W" % value, "NormalizeX", x=0x04,
         r={"r1": value & 0xFFFF ^ DW}, compare=["r1"], modes=("80",), expect={"r1": at80})

# --- the other bank -----------------------------------------------------
BANKS = {"front": 1, "back": 0}             # HG2G, MoveBData: 0 = backRAM
for source in ("front", "back"):
    for target in ("front", "back"):
        case("MoveBData %s to %s" % (source, target), "MoveBData",
             r={"r0": SRC, "r1": DST, "r2": 16, "r3L": BANKS[source], "r3H": BANKS[target]},
             front={SRC: BLOCK if source == "front" else OTHER, DST: ZERO},
             back={SRC: BLOCK if source == "back" else OTHER, DST: ZERO},
             compare=["front:" + AT, "back:" + AT, "r0", "r1", "r2", "r3"],
             hg2g={"front:" + AT: (BLOCK if target == "front" else ZERO).hex(),
                   "back:" + AT: (BLOCK if target == "back" else ZERO).hex(),
                   "r0": SRC, "r1": DST, "r2": 16})
case("MoveBData 600 bytes", "MoveBData",
     r={"r0": SRC, "r1": DST, "r2": 600, "r3L": 1, "r3H": 0},
     front={SRC: bytes(i % 251 for i in range(600))}, back={DST: bytes(601)},
     compare=["back:$4800-$4a58", "r0", "r1", "r2"])
case("MoveBData down, overlapping", "MoveBData",
     r={"r0": SRC + 4, "r1": SRC, "r2": 12, "r3L": 1, "r3H": 1},
     front={SRC: BLOCK}, compare=["front:" + FROM],
     hg2g={"front:" + FROM: (BLOCK[4:] + BLOCK[12:]).hex()})
case("MoveBData count 0", "MoveBData",
     r={"r0": SRC, "r1": DST, "r2": 0, "r3L": 1, "r3H": 1},
     front={SRC: BLOCK, DST: ZERO}, compare=["changed:front"])

# SwapBData and VerifyBData: HG2G gives 0 = frontRAM here, the opposite of
# MoveBData. The cases use MoveBData's numbers (1 = front).
for one, two in (("front", "back"), ("back", "front"), ("front", "front"), ("back", "back")):
    case("SwapBData %s with %s" % (one, two), "SwapBData",
         r={"r0": SRC, "r1": DST, "r2": 16, "r3L": BANKS[one], "r3H": BANKS[two]},
         front={SRC: BLOCK if one == "front" else ZERO, DST: OTHER if two == "front" else ZERO},
         back={SRC: BLOCK if one == "back" else ZERO, DST: OTHER if two == "back" else ZERO},
         compare=["front:" + FROM, "front:" + AT, "back:" + FROM, "back:" + AT, "r0", "r1", "r2"])
for title, other in (("same", BLOCK), ("last byte differs", BLOCK[:15] + b"\xff")):
    case("VerifyBData front with back, " + title, "VerifyBData",
         r={"r0": SRC, "r1": DST, "r2": 16, "r3L": 1, "r3H": 0},
         front={SRC: BLOCK, DST: ZERO}, back={SRC: ZERO, DST: other},
         compare=["A", "X", "Z", "r0", "r1", "r2"],
         hg2g={"X": 0 if other == BLOCK else 0xFF})
    case("VerifyBData back with front, " + title, "VerifyBData",
         r={"r0": SRC, "r1": DST, "r2": 16, "r3L": 0, "r3H": 1},
         front={SRC: ZERO, DST: other}, back={SRC: BLOCK, DST: ZERO},
         compare=["A", "X", "Z"])

# DoBOp: the mode in y (HG2G names no register). Four different blocks, so
# that a result shows where it came from.
FOURTH = bytes(range(0xC0, 0xD0))
ALL4 = ["front:" + FROM, "front:" + AT, "back:" + FROM, "back:" + AT]


def four(front_src, front_dst, back_src, back_dst):
    return {k: v.hex() for k, v in zip(ALL4, (front_src, front_dst, back_src, back_dst))}


WAS = (BLOCK, THIRD, FOURTH, OTHER)         # as ALL4, before the call
AFTER = (four(BLOCK, THIRD, FOURTH, BLOCK),         # ADDR1 (front) to ADDR2 (back)
         four(OTHER, THIRD, FOURTH, OTHER),         # ADDR2 to ADDR1
         four(OTHER, THIRD, FOURTH, BLOCK),         # swapped
         four(*WAS))
for mode, what in enumerate(("move 1 to 2", "move 2 to 1", "swap", "verify")):
    case("DoBOp %s (y = %d)" % (what, mode), "DoBOp", y=mode,
         r={"r0": SRC, "r1": DST, "r2": 16, "r3L": 1, "r3H": 0},
         front={SRC: BLOCK, DST: THIRD}, back={SRC: FOURTH, DST: OTHER},
         compare=ALL4 + ["r0", "r1", "r3"] + (["A", "X"] if mode == 3 else []),
         hg2g=AFTER[mode], expect=four(THIRD, THIRD, FOURTH, OTHER) if mode == 1 else {})


# Mode 1 again, with the other banks in r3L and r3H: GEOS 128 2.0 copies
# ADDR2 to ADDR1 within bank r3L, whatever r3H says.
for one, two, after in ((0, 1, four(BLOCK, THIRD, OTHER, OTHER)),
                        (1, 1, four(THIRD, THIRD, FOURTH, OTHER)),
                        (0, 0, four(BLOCK, THIRD, OTHER, OTHER))):
    case("DoBOp move 2 to 1, r3L %d r3H %d" % (one, two), "DoBOp", y=1,
         r={"r0": SRC, "r1": DST, "r2": 16, "r3L": one, "r3H": two},
         front={SRC: BLOCK, DST: THIRD}, back={SRC: FOURTH, DST: OTHER},
         compare=ALL4 + ["r0", "r1", "r3"], expect=after)


# --- AccessCache: the mode in y, the block in r1H, the buffer in r4 -----
def cache(mode, block, buffer):
    return {"routine": "AccessCache", "y": mode, "r": {"r1H": block, "r4": buffer}}


FIRST = bytes([0x12, 0x34]) + bytes(range(2, 256))
SECOND = bytes(255 - i for i in range(256))
BUF = {SRC: FIRST, DST: bytes(256), 0x5000: SECOND}
case("AccessCache save block 3, read it back", "AccessCache",
     pre=[cache(0, 3, SRC)], y=1, r={"r1H": 3, "r4": DST}, front=BUF,
     compare=["front:$4800-$48ff", "Z", "changed:back"])
case("AccessCache verify, same", "AccessCache",
     pre=[cache(0, 3, SRC)], y=3, r={"r1H": 3, "r4": SRC}, front=BUF,
     compare=["A", "X", "Y"], hg2g={"A": 0, "X": 0, "Y": 0})
case("AccessCache verify, different", "AccessCache",
     pre=[cache(0, 3, SRC)], y=3, r={"r1H": 3, "r4": 0x5000}, front=BUF,
     compare=["A", "X", "Y"], hg2g={"A": 0xFF, "X": 0, "Y": 0xFF})
case("AccessCache swap", "AccessCache",
     pre=[cache(0, 3, SRC), cache(2, 3, 0x5000), cache(1, 3, DST)],
     y=1, r={"r1H": 3, "r4": DST}, front=BUF,
     compare=["front:$4800-$48ff", "front:$5000-$50ff"])
READ = ["front:$4800-$4807", "Z", "A"]
case("AccessCache read after erase", "AccessCache",
     pre=[cache(0, 3, SRC), cache(0xFF, 0, SRC)], y=1, r={"r1H": 3, "r4": DST}, front=BUF,
     compare=READ, hg2g={"Z": 1}, expect={"Z": 0, "front:$4800-$4807": "0000020304050607"})
case("AccessCache read, erased and never written", "AccessCache",
     pre=[cache(0xFF, 0, SRC)], y=1, r={"r1H": 7, "r4": DST}, front=BUF,
     compare=READ, hg2g={"Z": 1}, expect={"Z": 0, "front:$4800-$4807": "0000ffffffff0000"})


# --- the soft pointer ---------------------------------------------------
for routine, hg2g in (("TempHideMouse", {}), ("HideOnlyMouse", {})):
    case(routine + " with the pointer shown", routine, hide=False, clear=False,
         compare=["box", "io:$d015-$d015"], png=True,
         hg2g={"40": {"box": None}}, expect={"80": {"box": [0, 0, 15, 7, 64]}})
    case(routine + " twice", routine, hide=False, clear=False, pre=[routine], compare=["box"],
         hg2g={"box": None})
# A block 16 x 8 as the pointer (mask of 0: all cleared; the picture set),
# at 100,100; MainLoop draws it.
POINTER = 0x4000
AT100 = {0x3A: 100, 0x3B: 0, 0x3C: 100}
NEAR = (80, 80, 140, 130)
case("SetMsePic a block, drawn by MainLoop", "SetMsePic", modes=("80",),
     r={"r0": POINTER}, front={POINTER: bytes(16) + b"\xff" * 16}, zp=AT100,
     clear=False, mainloop=1.5, compare=["box"], area=NEAR, png=True)
case("the arrow, drawn by MainLoop", "TempHideMouse", modes=("80",), zp=AT100,
     clear=False, mainloop=1.5, compare=["box"], area=NEAR, png=True)
case("SetMsePic ARROW after a block", "SetMsePic", modes=("80",),
     pre=[{"routine": "SetMsePic", "r": {"r0": POINTER}}], r={"r0": 0},
     front={POINTER: bytes(16) + b"\xff" * 16}, zp=AT100,
     clear=False, mainloop=1.5, compare=["box"], area=NEAR, png=True)
case("SetMsePic in 40 columns", "SetMsePic", modes=("40",), r={"r0": POINTER},
     front={POINTER: bytes(16) + b"\xff" * 16}, compare=["changed:front", "changed:back"])

# --- colour ---------------------------------------------------------------
VDCMODE = "front:$88bc-$88be"           # (registers 24 and 26 as they are to be; the
                                        # byte SetColorMode changes)
# mode 2's attributes: 25 rows of 80 at $4000. Modes 3 and 4: the
# attributes are not compared, what SetColorMode leaves there depended on
# the boot and on the cases run before (cause not found)
ATTRS = {2: "vdc:$4000-$47cf"}
for mode in range(5):
    # (the VDC's RAM emptied: what a boot leaves on the screen and in the
    # attributes is not always the same)
    case("SetColorMode %d" % mode, "SetColorMode", a=mode, modes=("80",),
         vdc={0: bytes(0x8000), 0x8000: bytes(0x8000)},
         # (from mode 2 no "changed:vdc": the screen read through 64 KB
         # addressing differs from boot to boot)
         compare=[VDCMODE, "vdcregs"] + ([ATTRS[mode]] if mode in ATTRS else
                                         ["changed:vdc"] if mode < 2 else []),
         png=mode == 2,
         hg2g={VDCMODE: "%02x" % mode})
case("SetColorMode 2 in 40 columns", "SetColorMode", a=2, modes=("40",),
     compare=[VDCMODE, "changed:vdc", "box"])


def colour(mode):
    return {"routine": "SetColorMode", "a": mode}


def card(value, x, y):
    """ColorCard: carry set writes a, clear reads."""
    call = {"routine": "ColorCard", "r": {"r3": x, "r11L": y},
            "flags": "C" if value is not None else ""}
    if value is not None:
        call["a"] = value
    return call


# VDC attributes: $4000 in the colour modes with 64 KB (HG2G, SetColorMode)
for mode, rows, one in ((2, 8, "$40A5"), (3, 4, "$4145"), (4, 2, "$4285")):
    call = card(0x4E, 40, 16)
    case("ColorCard set, mode %d, x 40 y 16" % mode, pre=[colour(mode)], modes=("80",),
         compare=["changed:vdc"], expect={"changed:vdc": [1, one + "-" + one]}, **call)
    case("ColorCard get, mode %d" % mode, pre=[colour(mode), card(0x4E, 40, 16)], modes=("80",),
         compare=["A"], hg2g={"A": 0x4E}, **card(None, 40, 16))
    case("ColorRectangle mode %d, 16,16-47,31" % mode, "ColorRectangle", a=0x4E,
         pre=[colour(mode)], r={"r2L": 16, "r2H": 31, "r3": 16, "r4": 47}, modes=("80",),
         compare=["changed:vdc"])
case("ColorCard get, mode 2, x DOUBLE_W not normalised", pre=[colour(2), card(0x4E, 80, 16)],
     modes=("80",), compare=["A"], **card(None, DW | 40, 16))
case("ColorCard set in 40 columns, x 40 y 16", modes=("40",), compare=["changed:front"],
     **card(0x4E, 40, 16))
case("ColorCard get in 40 columns", pre=[card(0x4E, 40, 16)], modes=("40",),
     compare=["A"], hg2g={"A": 0x4E}, **card(None, 40, 16))
case("ColorRectangle in 40 columns", "ColorRectangle", a=0x4E, modes=("40",),
     r={"r2L": 16, "r2H": 31, "r3": 16, "r4": 47}, compare=["changed:front", "changed:vdc"])

# --- SetNewMode: graphMode is zero page $3F ------------------------------
STATE = ["zp:$3f-$3f", "zp:$37-$38", "zp:$29-$29", "zp:$27-$27", "io:$d030-$d030",
         "io:$d011-$d011", "io:$d015-$d015", "vdcregs", "box"]
case("SetNewMode 40 to 80", "SetNewMode", modes=("40",), zp={0x3F: 0x80}, clear=False,
     compare=STATE, png=True, hg2g={"zp:$37-$38": "7f02"})
case("SetNewMode 80 to 40", "SetNewMode", modes=("80",), zp={0x3F: 0x00}, clear=False,
     compare=STATE, png=True, hg2g={"zp:$37-$38": "3f01"})
case("SetNewMode, the mode it is in", "SetNewMode", clear=False, compare=STATE,
     hg2g={"40": {"zp:$37-$38": "3f01"}, "80": {"zp:$37-$38": "7f02"}})
case("Rectangle after SetNewMode 40 to 80", "Rectangle", modes=("40",), zp={0x3F: 0x80},
     pre=["SetNewMode"], r={"r2L": 10, "r2H": 17, "r3": DW | 8, "r4": DW | A1 | 23},
     compare=["changed:vdc", "changed:front"], png=True)

# --- MoveData and the zero page: REU DMA does not see the common RAM, the
# CPU's copy does (geoWrite 128 fetches its page number from the document's
# header to $E2: 44128 on GeoUltra128 before 2026-12-25) ------------------
case("MoveData to the zero page", "MoveData", r={"r0": SRC, "r1": 0xE2, "r2": 4},
     front={SRC: BLOCK}, compare=["zp:$e2-$e5", "r0", "r1", "r2"],
     hg2g={"zp:$e2-$e5": "01020304"})
case("MoveData from the zero page", "MoveData", r={"r0": 0xE2, "r1": DST, "r2": 4},
     zp={0xE2: 0xA1, 0xE3: 0xA2, 0xE4: 0xA3, 0xE5: 0xA4}, front={DST: ZERO},
     compare=["front:$4800-$4804"], hg2g={"front:$4800-$4804": "a1a2a3a400"})
case("MoveData, 16 bytes", "MoveData", r={"r0": SRC, "r1": DST, "r2": 16, "r3": 0x7788},
     front={SRC: BLOCK, DST: ZERO}, compare=["front:" + AT, "r0", "r1", "r2", "r3", "X"], x=0x5A,
     hg2g={"front:" + AT: BLOCK.hex(), "X": 0x5A})
case("MoveData up, overlapping", "MoveData", r={"r0": SRC, "r1": SRC + 3, "r2": 10},
     front={SRC: BLOCK}, compare=["front:" + FROM],
     hg2g={"front:" + FROM: (BLOCK[:3] + BLOCK[:10] + BLOCK[13:]).hex()})
