"""Dialog boxes, menus and icons with GEOS 128's doubling, and the dialog
commands the C64's cases leave out (HG2G: "GEOS 128 X-position and Bitmap
Doubling", "GEOS 128 Icon Doubling"; HG2G says a menu table with DOUBLE_W
draws but the pointer cannot use it)."""
DW = 0x8000
CASES = []
DLG, TEXT, MENU, ITEMS, ROUTINE, RESULT = 0x4000, 0x4100, 0x4000, 0x4100, 0x4200, 0x4380
OK, CANCEL, YES, NO, OPEN, DISK = 1, 2, 3, 4, 5, 6
STORE_R0L = [0xA5, 0x02, 0x8D, RESULT & 0xFF, RESULT >> 8]
AFTER = ["screen", "bg", "front:$4380-$4380"]
FILL = dict(fillfore=0x00, fillback=0x24)


def word(v):
    return [v & 0xFF, v >> 8]


def click(x, y):
    return [dict(x=x, y=y, button="press"), dict(x=x, y=y, button="release")]


def dlg(name, table, events, modes=("40", "80"), result=None, **more):
    c = dict(name=name, routine="DoDlgBox", modes=modes, r={"r0": DLG},
             front={DLG: table, TEXT: [ord(ch) for ch in "Doubled?"] + [0], RESULT: [0xEE]},
             zp0={0x30: 0x80}, after=STORE_R0L, noreturn=True, events=events, compare=AFTER,
             png=True, **FILL)
    if result is not None:
        c["hg2g"] = {"front:$4380-$4380": "%02x" % result}
    c.update(more)
    CASES.append(c)


# all six system icons in the default box; in 80 columns it is twice as wide
ICONS = [0x80 | 1, OK, 1, 8, CANCEL, 9, 8, YES, 17, 8, NO, 1, 40, OPEN, 9, 40, DISK, 17, 40, 0]
PLACES = {OK: (88, 46), CANCEL: (152, 46), YES: (216, 46), NO: (88, 78), OPEN: (152, 78),
          DISK: (216, 78)}
for mode, factor in (("40", 1), ("80", 2)):
    dlg("dialog with the six system icons", ICONS, [dict(x=300, y=180)], modes=(mode,))
    for number, (x, y) in PLACES.items():
        dlg("dialog icon %d ends with %d" % (number, number), ICONS, click(x * factor, y),
            modes=(mode,), result=number)

# a box of its own, its sides with DOUBLE_W
CUSTOM = [0x00 | 1, 40, 120] + word(DW | 40) + word(DW | 272) + [
    11, 12, 20] + word(TEXT) + [YES, 2, 50, NO, 20, 50, 0]
for mode, factor in (("40", 1), ("80", 2)):
    dlg("custom box with DOUBLE_W, drawn", CUSTOM, [dict(x=300, y=190)], modes=(mode,))
    for x, what in ((60, YES), (100, YES), (204, NO), (388, NO)):
        dlg("custom box with DOUBLE_W, press at x %d" % (x * factor), CUSTOM,
            click(x * factor, 98), modes=(mode,))

# the file box: its list's frame and rows (a type no disk has: empty), without
# the strip below (GeoUltra's drive letters) and the buttons
for mode, factor in (("40", 1), ("80", 2)):
    dlg("file box: the empty list's frame", [0x81, 16, 4, 4, 5, 17, 16, 0], [dict(x=300, y=190)], modes=(mode,),
        r={"r0": DLG, "r5": TEXT + 0x40, "r7L": 13, "r10": 0}, area=(64 * factor, 32, 195 * factor, 104),
        compare=["box"])

# --- menus ----------------------------------------------------------------
COUNT = [0x8D, RESULT & 0xFF, RESULT >> 8, 0x60]        # sta RESULT: the item


def menu(right, names=("geos", "file", "options")):
    data = [0, 14] + word(0) + word(right) + [len(names)]
    texts, at = [], ITEMS
    for n in names:
        data += word(at) + [0] + word(ROUTINE)
        texts += [ord(c) for c in n] + [0]
        at += len(n) + 1
    return {MENU: data, ITEMS: texts, ROUTINE: COUNT, RESULT: [0xEE]}


def m(name, right, events, modes=("40", "80"), **more):
    CASES.append(dict(name=name, routine="DoMenu", a=0, modes=modes, r={"r0": MENU},
                      front=menu(right), zp0={0x30: 0x80}, events=events,
                      compare=["screen", "bg", "front:$4380-$4380", "front:$84b7-$84b7"],
                      png=True, **dict(FILL, **more)))


m("menu drawn, right 140", 140, [dict(x=300, y=190)])
m("menu drawn, right 500 (no doubling)", 500, [dict(x=300, y=190)], modes=("80",))
m("menu drawn, right DOUBLE_W 140", DW | 140, [dict(x=300, y=190)])
for x in (8, 50, 100, 200):
    # HG2G: the pointer cannot use such a menu. GEOS 128 2.0 takes the presses.
    m("menu right DOUBLE_W 140, press at x %d" % x, DW | 140, click(x, 7),
      hg2g={"front:$4380-$4380": "ee"})

# --- icons -----------------------------------------------------------------
PIC = [32, 0xFF, 64, 0x81, 32, 0xFF]
HANDLER = [0xEE, RESULT & 0xFF, RESULT >> 8, 0x60]


def icons(x, w):
    table = [1, 0, 0, 0] + word(0x4300) + [x, 40, w, 32] + word(ROUTINE)
    return {0x4000: table, 0x4300: PIC, ROUTINE: HANDLER, RESULT: [0]}


def ic(name, x, w, events, modes=("40", "80")):
    CASES.append(dict(name=name, routine="DoIcons", modes=modes, r={"r0": 0x4000},
                      front=icons(x, w), zp0={0x30: 0x80}, poke={0x84B5: [0]}, events=events,
                      compare=["screen", "bg", "front:$4380-$4380"], png=True, **FILL))


for title, x, w in (("plain", 10, 2), ("DOUBLE_B x", 0x80 | 10, 2), ("DOUBLE_B width", 10, 0x80 | 2),
                    ("DOUBLE_B x and width", 0x80 | 10, 0x80 | 2)):
    ic("icon %s drawn" % title, x, w, [dict(x=300, y=190)])
    for px in (88, 104, 168, 190):
        ic("icon %s, press at x %d" % (title, px), x, w, click(px, 50))

# presses outside the box: is the DOUBLE_W word taken as it is by the hit test?
m("menu right 140, press at x 250 (outside)", 140, click(250, 7))
m("menu right DOUBLE_W 140, press at x 250", DW | 140, click(250, 7), modes=("40",))
m("menu right DOUBLE_W 140, press at x 500", DW | 140, click(500, 7), modes=("80",))
