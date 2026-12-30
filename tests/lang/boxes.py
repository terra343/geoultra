#!/usr/bin/env python3
"""The desktop's Info box, validate report and dates in VICE, in English
and in German (docs/design/LOCALISATION.md; src/desktop/infobox.s,
dates.s): every line in memory as lang/texts.txt and the PO file say, with
its numbers and names in place, and on the screen dot for dot.

1. Info of a CBM file and of a GEOS file (the full box);
2. validate disk: a good disk (one block freed, then none) and one with a
   link off the disk;
3. the detailed list's date, the Info box's and the clock's in the four
   formats of [system] dates=, and Info's time with hours=12 (the clock's: d5.py).
Screens: build/harness/gush/box-<language>-*.png.
Usage: tests/lang/boxes.py [en|de]
"""
import os
import sys

from langvice import GU_DATES, GU_HOURS, ROOT, Lang

sys.path.insert(0, os.path.join(ROOT, "tests", "desktop"))
import d52  # noqa: E402  (its two disks)

PORT = {"en": 6746, "de": 6747}
SMALL_OK, FULL_OK = (220, 112), (244, 161)      # (d52.py, d12.py)
SMALL, FULL = (64, 256, 32, 128), (32, 288, 24, 176)
DETAILED = 2
MONTHS = "JAN FEB MAR APR MAY JUN JUL AUG SEP OCT NOV DEC".split()


def geos_date(path):
    """(y, m, d, h, min) of the image's first GEOS file (D64, block 18/1)."""
    data = open(path, "rb").read()
    d1 = d52.off(18, 1)
    for i in range(8):
        e = data[d1 + 32 * i:d1 + 32 * i + 32]
        if e[2] and e[24]:
            return tuple(e[25:30])


def test(lang):
    used, notes = d52.images("box-" + lang)
    disks = [os.path.join(d52.OUT, "box-%s-%s.d64" % (lang, c)) for c in "cd"]
    os.environ["APPRUN_DRIVE_C"], os.environ["APPRUN_DRIVE_D"] = disks
    y, m, d, h, mi = geos_date(disks[0])
    u = Lang(lang, "box-" + lang, PORT.get(lang, PORT["de"]))
    k, g, v, says = u.k, u.g, u.v, u.says
    month = says("MON_" + MONTHS[m - 1])

    def date(style, long):
        yy = b"%02d" % y
        whole = (b"19" if y >= 80 else b"20") + yy
        return [b"%d %s %s" % (d, month, whole if long else yy), b"%02d.%02d.%s" % (d, m, whole if long else yy),
                b"%s-%02d-%02d" % (whole, m, d), b"%02d/%02d/%s" % (m, d, whole if long else yy)][style]

    def line(name):
        at = k[name]
        return bytes(v.mem_get(at, at + 39)).split(b"\0")[0]

    def lines():
        return [line("infoLine%d" % i) for i in range(1, 6)]

    def box(what, want, area, ok):
        got = lines()
        g.check("%s %s: its lines" % (lang, what), got[:len(want)], want)
        plain = [bytes(c for c in t if c >= 32) for t in want]
        g.check("%s %s: on the screen" % (lang, what), [t for t in plain if t and not u.shown(t, *area)], [])
        g.png("box-%s-%s" % (lang, what.replace(" ", "-")))
        g.click(*ok)

    def info(n):
        v.mem_set(k["cur"], bytes([n, 0]))
        u.call(k["Info"], settle=4)

    try:
        u.start()
        u.call(k["Drive"], ord("c"))

        # 1. Info
        gush, seq = 1, 2                                    # ("..", then the two files by name)
        info(seq)
        box("info of a file", [b"\x18notes\x1b", says("KIND_CBM"), says("SIZE_BLOCKS", 4), b"", b""], SMALL, SMALL_OK)
        info(gush)
        blocks = open(disks[0], "rb").read()[d52.off(18, 1):][:256]
        e = next(blocks[i:i + 32] for i in range(0, 256, 32) if blocks[i + 2] and blocks[i + 24])
        when = date(0, True) + b"  %02d:%02d" % (h, mi)
        want = [says("KIND_APPL"), says("SIZE_BLOCKS", e[30] | e[31] << 8), says("INFO_DATE", 0, 0, when)]
        g.check("%s info of gush: its lines" % lang, lines()[1:4], want)
        author = line("line6")
        g.check("%s info of gush: its author and class" % lang,
                (author.startswith(says("INFO_AUTHOR", 0, 0, b"")), len(author) > 10,
                 lines()[4].startswith(says("INFO_CLASS", 0, 0, b"gush"))), (True, True, True))
        g.check("%s info of gush: on the screen" % lang,
                [t for t in want + [author, lines()[4]] if not u.shown(t, *FULL)], [])
        g.png("box-%s-info-of-gush" % lang)
        g.click(*FULL_OK)

        # 2. validate disk
        title, anew = says("VAL_TITLE") + b"\x1b", says("VAL_ANEW")
        files = says("VAL_NF_NB", 2, used)
        u.call(k["Validate"], settle=10)
        box("validate", [title, files, anew, says("VAL_FREED_1", 1, 0), b""], SMALL, SMALL_OK)
        u.call(k["Validate"], settle=10)
        box("validate again", [title, files, anew, says("VAL_FREED", 0, 0), b""], SMALL, SMALL_OK)
        u.call(k["Drive"], ord("d"))
        u.call(k["Validate"], settle=10)
        box("validate, an error", [b"\x18notes\x1b", says("VAL_FILE"), says("VAL_LINK", 99, 0), says("VAL_BEFORE", *notes),
                                   says("VAL_LEFT")], SMALL, SMALL_OK)

        # 3. the dates
        u.call(k["Drive"], ord("c"))
        for style, name in enumerate(("12 Nov 26", "12.11.26", "2026-11-12", "11/12/26")):
            v.mem_set(GU_DATES, bytes([style]))
            v.mem_set(k["cur"], bytes([0, 0]))              # (the cursor's frame touches the rows beside it)
            u.call(k["View"], DETAILED, settle=4)
            row = v.mem_get(k["listTop"], k["listTop"])[0]
            g.check("%s dates as %s: in the detailed list" % (lang, name),
                    u.shown(date(style, False), 250, 316, row, 190), True)
            for _ in range(4):                              # (a minute passed between drawing and reading:
                v.mem_set(k["lastMin"], b"\xff")            # again; lastMin $FF: all of it, not a new minute only)
                u.call(k["ClockDraw"], settle=2)
                now = v.mem_get(0x8516, 0x851A)             # year, month, day, hour, minutes
                cy, cm, cd, ch, cmi = now
                whole = b"%d%02d" % (19 if cy >= 80 else 20, cy)
                mon = says("MON_" + MONTHS[cm - 1])
                clock = [b"%d %s %s" % (cd, mon, whole), b"%02d.%02d.%s" % (cd, cm, whole),
                         b"%s-%02d-%02d" % (whole, cm, cd), b"%02d/%02d/%s" % (cm, cd, whole)][style]
                seen = [u.shown(clock, 150, 320, 0, 15),    # (the time in its own place)
                        u.shown(b"%02d:%02d" % (ch, cmi), 250, 320, 0, 15)]
                if seen == [True, True]:
                    break
            g.check("%s dates as %s: the clock" % (lang, name), seen, [True, True])
            g.png("box-%s-dates-%d" % (lang, style))
            info(gush)
            g.check("%s dates as %s: in the Info box" % (lang, name), lines()[3],
                    says("INFO_DATE", 0, 0, date(style, True) + b"  %02d:%02d" % (h, mi)))
            g.click(*FULL_OK)
        v.mem_set(GU_HOURS, b"\x80")
        info(gush)
        g.check("%s hours=12: in the Info box" % lang, lines()[3],
                says("INFO_DATE", 0, 0, date(3, True) + b"  %d:%02d " % (h % 12 or 12, mi)
                     + says("CLOCK_PM" if h > 11 else "CLOCK_AM")))
        g.click(*FULL_OK)
    finally:
        g.stop()
    return g.ok


if __name__ == "__main__":
    ok = [test(lang) for lang in (sys.argv[1:] or ["en", "de"])]
    sys.exit(0 if all(ok) else 1)
