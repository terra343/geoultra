#!/usr/bin/env python3
"""geoPublish 1.1 in Wheels mode scrolls on the U64 with turbo (docs/design/WHEELS.md:
1.0 crashed there once, from the page's right edge to its left in one go). A page at
full size; the pointer pushed against the edges; after each push the kernal's code
around $BF40-$C00F as it was, the clock running, no error box.
Drives A and B are copies of the user's own disks (a calendar; geoPublish 1.1) in
/USB0/GEOULTRA/test, removed at the end; the user's home files are set aside and put
back. Never under `timeout`: the cleanup must run.
Usage: tests/desktop/wheelscrollu64.py [build/geoultra64.crt] [PUSHES]
"""
import ftplib
import io
import os
import random
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, d) for d in ("tests/engine", "tests/apps", "tests/uci", "tests/desktop", "tools/dev/harness", "tools")]
from feu64 import U64  # noqa: E402
import apprun  # noqa: E402
import vicestick  # noqa: E402
import wheels  # noqa: E402
from wheelsu64 import FE_SELECT, GET_FILE, HOME, KEEP, OUT, PATH, SHORT, STUB, TEST, labels  # noqa: E402

CALENDAR = wheels.localcfg.disk("GEOS_CALENDAR", os.path.join(ROOT, "private", "incoming", "bruce", "Annual2027.d81"))
DISKS = {"A": ("scroll-a.d81", CALENDAR), "B": ("scroll-b.d81", wheels.DISK)}
CODE = 0xBF40, 0xD0             # what the crash of 1.0 cleared
JIFFY = 0x850A                  # random: changes with every interrupt
LEFT, RIGHT, TOP, BOTTOM = (-1, 100), (330, 100), (150, -1), (150, 205)


def main():
    for _, disk in DISKS.values():
        if not os.path.exists(disk):
            print("skip: no %s (the user's own)" % disk)
            return 0
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    pushes = int(sys.argv[2]) if len(sys.argv) > 2 else 30
    tick = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))["ClockTick"]
    os.makedirs(OUT, exist_ok=True)
    u, bad = U64(), []

    def check(title, got, want):
        if got != want:
            bad.append(title)
        print("%s %s: %s" % ("pass" if got == want else "FAIL", title, got if got == want else "%s, expected %s" % (got, want)),
              flush=True)

    def ftp(job):
        f = ftplib.FTP(u.ip, timeout=90)
        f.login()
        try:
            return job(f)
        except ftplib.error_perm:
            return None
        finally:
            f.quit()

    def get(path):
        b = io.BytesIO()
        return b.getvalue() if ftp(lambda f: f.retrbinary("RETR " + path, b.write)) else None

    def put(path, data):
        ftp((lambda f: f.delete(path)) if data is None else (lambda f: f.storbinary("STOR " + path, io.BytesIO(data))))

    def at(x, y):
        u.write(0x3A, bytes([x & 0xFF, x >> 8 & 0xFF, y & 0xFF]))

    def button(down):
        u.write(0x8505, bytes([0 if down else 0x80]))
        u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))

    def click(x, y, t):
        at(x, y)
        button(True)
        button(False)
        time.sleep(t)

    def shot(name):
        apprun.render(u.read(0xA000, 0x1F40), u.read(0x8C00, 0x3E8), os.path.join(OUT, "scroll-%s.png" % name))

    def menu(x, y, t):
        """A menu opened (looked at, as a press can miss) and one of its items. Only
        presses: GEOS opens it at the press, and a release on it is a second click."""
        for _ in range(6):
            before = u.read(0xA500, 0xB00)
            at(x, 7)
            button(True)
            time.sleep(0.6)
            if u.read(0xA500, 0xB00) != before:
                break
        shot("menu%d" % x)
        at(x + 10, y)
        button(True)
        time.sleep(0.3)
        button(False)
        time.sleep(t)

    def push(x, y, seconds):
        end = time.time() + seconds
        while time.time() < end:
            at(x, y)
            time.sleep(0.05)

    def until(what, seconds):
        for _ in range(seconds):
            if what():
                return True
            time.sleep(1)
        return False

    kept = {n: get(HOME + n) for n in KEEP}
    print("set aside:", {n: len(d) if d is not None else None for n, d in kept.items()}, flush=True)
    for n, d in kept.items():                       # (a copy on the PC too)
        if d is not None:
            open(os.path.join(OUT, "scroll-kept-" + n), "wb").write(d)
    try:
        u.cart_hold()
        for name, disk in DISKS.values():
            put(TEST + name, open(disk, "rb").read())
        for n in KEEP:
            put(HOME + n, None)
        put(HOME + "MOUNTS.INI", ("[geoultra]\r\nformat=1\r\n[drives]\r\n"
                                  + "".join("%s=%s%s\r\n" % (k, TEST, n) for k, (n, _) in DISKS.items())).encode())
        put(HOME + "SETTINGS.INI", ("[geoultra]\r\nformat=1\r\n[system]\r\nversion=%s\r\nhibernate=0\r\n" % vicestick.version()).encode())
        u.boot(crt)
        check("the desktop", until(lambda: int.from_bytes(u.read(0x849B, 2), "little") == tick, 90), True)
        time.sleep(4)
        u.write(PATH, b"/b/GEOPUBLISH\0")
        word = lambda value, zp: [0xA9, value & 255, 0x85, zp, 0xA9, value >> 8, 0x85, zp + 1]
        ext = u.ext + 5 * 6
        u.write(STUB, [0xA9, 0, 0x8D, 0x9B, 0x84, 0x8D, 0x9C, 0x84] + word(PATH, 2) + word(SHORT, 4)
                + [0xA9, FE_SELECT, 0x20, ext & 255, ext >> 8, 0xA9, 0, 0x85, 2] + word(SHORT, 0x0E)
                + [0x4C, GET_FILE & 255, GET_FILE >> 8])
        u.write(0x849B, [STUB & 255, STUB >> 8])
        time.sleep(12)
        check("Wheels mode ($C00F, $904F)", (u.read(0xC00F, 1)[0], u.read(0x904F, 1)[0]), (0x41, 0x52))
        if "GEOULTRA_U64" not in os.environ:        # (the stand-in has no turbo)
            check("the turbo at full speed", u.read(labels(os.path.join(ROOT, "build", "kernal64.lbl"))["turboNow"], 1)[0] & 15, 15)
            check("$FF: no turbo registers", u.read(labels(os.path.join(ROOT, "build", "kernal64.lbl"))["turboNow"], 1)[0] == 0xFF, False)
        shot("start")
        for n, step in enumerate(os.environ.get("SCROLL_OPEN", "103,86,4 222,64,10").split()):
            x, y, t = (int(c) for c in step.split(","))
            click(x, y, t)
            shot("open%d" % n)
        menu(63, 22, 8)                             # mode > the page's layout (zoom is off before)
        shot("mode")
        menu(92, 36, 1.5)                           # disp > zoom, then the place
        small = u.read(0xA500, 0x1400)
        click(230, 60, 8)
        shot("zoom")
        check("the page at full size", sum(a != b for a, b in zip(small, u.read(0xA500, 0x1400))) > 1000, True)
        code = u.read(*CODE)

        def well():
            now = u.read(JIFFY, 2)
            time.sleep(0.1)
            return u.read(*CODE) == code and u.read(JIFFY, 2) != now

        push(*TOP, 4)
        random.seed(1)
        done = moved = 0
        for n in range(pushes):                     # right to left in one go; then at random
            way, seconds = ((RIGHT, LEFT)[n % 2], 5) if n < pushes * 2 // 3 else (random.choice((LEFT, RIGHT, TOP, BOTTOM)), random.uniform(0.5, 4))
            was = u.read(0xA500, 0x1400)
            push(*way, seconds)
            at(150, 100)
            time.sleep(0.3)
            moved += u.read(0xA500, 0x1400) != was
            if not well():
                break
            done += 1
            if n < 2 or n == pushes - 1:
                shot("push%d" % n)
        shot("end")
        check("pushes without damage", done, pushes)
        check("most of them scrolled the page (%d)" % moved, moved >= pushes // 2, True)
    finally:
        u.stop()                                    # first: a running GeoUltra writes its own files
        for name, _ in DISKS.values():
            put(TEST + name, None)
        for n, d in kept.items():
            put(HOME + n, d)
        check("the user's files as they were", [n for n in KEEP if get(HOME + n) != kept[n]], [])
    print("wheelscrollu64: %s" % ("FAILED" if bad else "all passed"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
