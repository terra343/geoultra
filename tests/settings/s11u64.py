#!/usr/bin/env python3
"""GeoUltra Settings on the U64: the Drives page's chooser with a folder of
more images than it keeps (#27; pdrives.s ReadDir, NAMES_MAX in
settings.inc). Test files only: /USB0/GEOULTRA/test/many with 140
one-byte files gu000.d64 ... gu139.d64 (the Ultimate's FTP makes no
file of 0 bytes) (made and removed here; the chooser lists
them by name, nothing is mounted). "choose" on D: the browser in
GEOULTRA, into test, into many: NAMES_MAX entries, ".." first, the note
"(more here, not shown)" last; paged to the end with the scroll bar's
track (#68): the note on screen;
the note clicked twice: still the browser, D not changed. Then ".." and
/USB0/GEOULTRA/test/exact with 127 images: with ".." exactly NAMES_MAX
entries, all shown, no note (the nineteenth sweep). The user's
MOUNTS.INI and HIBERNAT.BIN are set aside first and put back at the end.
Screens: build/harness/gush/settings-s11-*.png.
Usage: tests/settings/s11u64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time
from pages import goto  # noqa: E402  (the groups and tabs)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
from feu64 import U64  # noqa: E402
import apprun  # noqa: E402

HOME = "/USB0/GEOULTRA"
DIR = HOME + "/test/many"
FILES = ["gu%03d.d64" % i for i in range(140)]
DIR2 = HOME + "/test/exact"
FILES2 = ["gx%03d.d64" % i for i in range(127)]
NAMES_MAX, NAME_LEN = 128, 48                    # (src/settings/settings.inc)
MORE = "(more here, not shown)"
KEY_STUB = 0xC0A0
PAGE_DRIVES, SIDE_TOP, SIDE_ROW = 4, 16, 16
ROW0_Y, ROW_DY = 30, 34
CHOOSE_X, NAME_X = 232, 110
LIST_TOP, ROW_H, LIST_ROWS, LIST_R = 42, 11, 10, 296
DOWN_XY = (LIST_R + 4, LIST_TOP + LIST_ROWS * ROW_H + 2 - 11)   # the scroll bar's track
                                # below the thumb: a page (#68; the [+] button before)
OUT = os.path.join(ROOT, "build", "harness", "gush")


def labels(path, overlay=False):
    """The labels of a label file; overlay: only those in the page
    overlays ($5000-$5FFF), which share names with the core's."""
    out = {}
    for line in open(path):
        p = line.split()
        a = int(p[1], 16)
        if not overlay or 0x5000 <= a < 0x6000:
            out.setdefault(p[2].lstrip("."), a)
    return out


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    s = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"))
    o = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"), overlay=True)
    u = U64()
    ok = True
    os.makedirs(OUT, exist_ok=True)

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)))

    def ftp():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        return f

    def get(path):
        f = ftp()
        b = io.BytesIO()
        try:
            f.retrbinary("RETR " + path, b.write)
        except ftplib.error_perm:
            f.quit()
            return None
        f.quit()
        return b.getvalue()

    def put(path, data):
        f = ftp()
        f.storbinary("STOR " + path, io.BytesIO(data))
        f.quit()

    def call(routine, t=10):
        tick = k["ClockTick"]
        u.write(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                 0x4C, routine & 0xFF, routine >> 8]))
        u.write(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        time.sleep(t)

    def press(x, y, t=4):
        u.write(0x3A, bytes([x & 0xFF, x >> 8, y]))
        u.write(0x8505, b"\x00")
        u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))
        time.sleep(0.5)
        u.write(0x8505, b"\x80")
        time.sleep(t)

    def shot(name):
        apprun.render(u.read(0xA000, 0x1F40), u.read(0x8C00, 0x3E8),
                      os.path.join(OUT, "settings-s11-%s.png" % name))

    def obyte(name):
        return u.read(o[name], 1)[0]

    def entries():
        n = obyte("count")
        raw = bytes(u.read(s["names"], n * NAME_LEN))
        return [raw[i * NAME_LEN:(i + 1) * NAME_LEN].split(b"\0")[0].decode("latin1") for i in range(n)]

    def click_row(i, t=8):
        """Entry i (in view) clicked twice."""
        y = LIST_TOP + 1 + (i - obyte("top")) * ROW_H + 5
        press(NAME_X + 20, y, t=4)
        press(NAME_X + 20, y, t=t)

    def open_entry(name):
        click_row([e.lower() for e in entries()].index(name.lower()))

    ini = get(HOME + "/MOUNTS.INI")
    hib = get(HOME + "/HIBERNAT.BIN")
    f = ftp()
    if hib is not None:
        f.delete(HOME + "/HIBERNAT.BIN")
    for d, names in ((DIR, FILES), (DIR2, FILES2)):
        try:
            f.mkd(d)
        except ftplib.error_perm:
            pass
        for n in names:
            f.storbinary("STOR " + d + "/" + n, io.BytesIO(b"\0"))
    f.quit()
    try:
        u.boot(crt)
        time.sleep(20)
        call(k["Settings"])
        goto(press, lambda a: u.read(a, 1)[0], s, PAGE_DRIVES, t=8)
        press(CHOOSE_X + 10, ROW0_Y + 3 * ROW_DY - 5, t=8)          # D: choose
        check("the browser", obyte("mode"), 1)
        open_entry("test")
        open_entry("many")
        e = entries()
        shot("top")
        check("NAMES_MAX entries kept", len(e), NAMES_MAX)
        check("'..' first, the note last", (e[0], e[-1]), ("..", MORE))
        check("the images before the note: gu*.d64",
              all(x.lower().startswith("gu") and x.lower().endswith(".d64") for x in e[1:-1]), True)
        for _ in range(NAMES_MAX // LIST_ROWS + 1):
            press(*DOWN_XY, t=2)
        top = obyte("top")
        check("paged to the end: the note in view", top <= NAMES_MAX - 1 < top + LIST_ROWS, True)
        shot("end")
        mounts = get(HOME + "/MOUNTS.INI")
        click_row(NAMES_MAX - 1, t=6)
        check("the note clicked twice: still the browser, MOUNTS.INI unchanged",
              (obyte("mode"), get(HOME + "/MOUNTS.INI") == mounts), (1, True))
        u.write(o["top"], b"\0")       # back to ".." (rows map through top)
        open_entry("..")
        open_entry("exact")
        e = entries()
        shot("exact")
        check("exactly NAMES_MAX entries: all shown, no note",
              (len(e), e[0], MORE in e, sorted(x.lower() for x in e[1:]) == FILES2),
              (NAMES_MAX, "..", False, True))
    finally:
        put(HOME + "/MOUNTS.INI", ini)
        if hib is not None:
            put(HOME + "/HIBERNAT.BIN", hib)
        f = ftp()
        for d, names in ((DIR, FILES), (DIR2, FILES2)):
            for n in names:
                try:
                    f.delete(d + "/" + n)
                except ftplib.error_perm:
                    pass
            try:
                f.rmd(d)
            except ftplib.error_perm:
                pass
        f.quit()
        check("MOUNTS.INI as it was", get(HOME + "/MOUNTS.INI") == ini, True)
    print("s11u64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
