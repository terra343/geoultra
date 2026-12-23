#!/usr/bin/env python3
"""GeoUltra's desktop on the U64: a DNP drive's size from the context
menu's "disk >" submenu (src/desktop/resize.s, overlay 7) and a paste
onto a full DNP drive (tree.s Grow; the user's decisions of 2026-12-17).

build/sysdrive-plain.dnp is copied to test/img/gusize.dnp and mounted on
/d (FE_MOUNT). size... (ResizeSize, once through appMain, DISK_PATH
"/d"): its lines read from memory, + twice, OK: 2 tracks more
(FE_MOUNTINFO). fit to files (ResizeFit): the last used track. Then a
file on the Ultimate one track larger than the drive's free blocks
(test/img/big.prg) copied (C=C) and pasted (C=V) into /d: the question
"Drive D is full." asked, Yes: 16 tracks more and the file there. Then
gush copied from drive E, and a last fit. After every step the image on
the stick has the new size within 20 s and a right block map
(tests/drives/dnpmap.py; the user's damaged images, 2026-12-23). The
user's MOUNTS.INI and HIBERNAT.BIN are set aside and put back; the
copies and their backups removed. Drive C is unmounted first (the
REU's drive banks end at 160: with the user's A-C, D could not grow by
16 tracks); MOUNTS.INI put back mounts it again at the next start.
Usage: tests/desktop/d61u64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
sys.path.insert(0, os.path.join(ROOT, "tests", "drives"))
from feu64 import U64  # noqa: E402
from dnpmap import problems  # noqa: E402

HOME = "/USB0/GEOULTRA"
DIR = HOME + "/test/img"
IMG = DIR + "/gusize.dnp"
BIG = DIR + "/big.prg"
UIMG = "/usb0/geoultra/test/img/gusize.dnp"
KEY_STUB = 0xC0A0               # the info block's unused bytes (gushvice.py)
PATH_STR = 0xC0B8               # a path for Into, up to $C0DF
DISK_PATH = 0x7F40              # desktop.inc (APP_SPARE)
BUF = 0x5400
KEY_HOME, KEY_DOWN = 18, 17
C = 0x80
FE_STAT, FE_COPY, FE_MOUNT, FE_UMOUNT, FE_MOUNTINFO = 1, 5, 17, 18, 23
PLUS_XY = (110, 88)             # resize.s sizeDlg: + at card 5, y 50 (+ the box's 64/32)
YES_XY = (90, 110)              # OK or Yes: card 1, y 72


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    k = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    u = U64()
    ok = True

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

    def delete(path):
        f = ftp()
        try:
            f.delete(path)
        except ftplib.error_perm:
            pass
        f.quit()

    def fe(*a, **kw):
        """An engine call (feu64: its stub in the overlay area, appMain
        taken); the desktop's clock and overlay state put back."""
        r = u.fe(*a, **kw)
        u.write(k["curOvl"], b"\xff")
        tick = k["ClockTick"]
        u.write(0x849B, bytes([tick & 0xFF, tick >> 8]))
        return r

    def tracks():
        x, _, r = fe(FE_MOUNTINFO, s0="/d", r1=BUF)
        return r[3] & 0xFF if x == 0 else -x

    def on_stick(what, want):
        """The image written back: WANT tracks, nothing wrong in its map."""
        time.sleep(6)                                # (100-150 frames, the write)
        for _ in range(7):
            data = get(IMG)
            if len(data) == want << 16 and not problems(data):
                break
            time.sleep(2)
        check(what + ": the image on the stick", (len(data) / 65536, problems(data)), (want, []))

    def call(routine, s=4):
        """A desktop routine once through appMain (as a menu runs it)."""
        tick = k["ClockTick"]
        u.write(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                 0x4C, routine & 0xFF, routine >> 8]))
        u.write(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        time.sleep(s)

    def key(c, s=2):
        old = u.read(0x849B, 2)
        u.write(KEY_STUB, bytes([0xA9, c, 0x8D, 0x04, 0x85, 0xA9, old[0], 0x8D, 0x9B, 0x84,
                                 0xA9, old[1], 0x8D, 0x9C, 0x84, 0x6C, 0xA3, 0x84]))
        u.write(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        time.sleep(s)

    def press(xy, s=4):
        u.write(0x3A, bytes([xy[0], 0, xy[1]]))
        u.write(0x8505, b"\x00")
        u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))
        time.sleep(0.5)                             # (released, as a real
        u.write(0x8505, b"\x80")                  # click: Drag waits)
        time.sleep(s)

    def into(path, s=6):
        u.write(PATH_STR, path.encode() + b"\0")
        tick, routine = k["ClockTick"], k["Into"]
        u.write(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                 0xA9, PATH_STR & 0xFF, 0xA2, PATH_STR >> 8,
                                 0x4C, routine & 0xFF, routine >> 8]))
        u.write(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        time.sleep(s)

    def cursor(name):
        """The cursor on the entry of that name, copied (C=C on each)."""
        key(KEY_HOME, 1)
        for _ in range(int.from_bytes(bytes(u.read(k["count"], 2)), "little")):
            key(C | ord("c"), 1)
            if bytes(u.read(k["entryName"], 20)).split(b"\0")[0].lower() == name.lower().encode():
                return True
            key(KEY_DOWN, 1)
        return False

    def shot(name):
        """With D61_SHOTS set: the screen (VIC stream, GeoUTools' shot.py)
        to build/d61-<name>.png."""
        if os.environ.get("D61_SHOTS"):
            import subprocess
            subprocess.run([sys.executable, os.path.expanduser("~/git/GeoUTools/tests/e2e/shot.py"),
                            "--device", u.ip, os.path.join(ROOT, "build", "d61-%s.png" % name)])

    def text(name, n=32):
        return bytes(u.read(k[name], n)).split(b"\0")[0].decode("latin1")

    ini = get(HOME + "/MOUNTS.INI")
    hib = get(HOME + "/HIBERNAT.BIN")
    delete(HOME + "/HIBERNAT.BIN")
    f = ftp()
    try:
        f.mkd(DIR)
    except ftplib.error_perm:
        pass
    f.quit()
    image = open(os.path.join(ROOT, "build", "sysdrive-plain.dnp"), "rb").read()
    tracks0 = len(image) // 65536
    fit = max(2, max(t for t in range(1, tracks0 + 1)
                     if any(b != 0xFF for b in image[0x200 + 32 * t:0x220 + 32 * t])))
    free = sum(bin(b).count("1") for t in range(1, fit + 1) for b in image[0x200 + 32 * t:0x220 + 32 * t])
    put(IMG, image)
    put(BIG, bytes(254 * (free + 256)))            # a track more than fits
    try:
        u.boot(crt)
        time.sleep(18)
        fe(FE_UMOUNT, s0="/c", timeout=300)          # (REU room for 16 tracks
                                                    # more: drives end at bank 160)
        x = fe(FE_MOUNT, s0="/d", s1=UIMG, timeout=300)[0]
        check("mounted on /d", (x, tracks()), (0, tracks0))
        into("/d")

        # size...: the dialog's lines, + twice, OK
        u.write(DISK_PATH, b"/d\0")
        call(k["ResizeSize"], 4)
        check("size...: its lines", (text("nowLine"), text("sizeLine")),
              ("Drive D: %d tracks now" % tracks0, "New size: %d tracks (%d KB)" % (tracks0, tracks0 * 64)))
        press(PLUS_XY, 2)
        press(PLUS_XY, 2)
        check("+ twice: the new size", text("sizeLine"),
              "New size: %d tracks (%d KB)" % (tracks0 + 2, (tracks0 + 2) * 64))
        press(YES_XY, 25)
        check("OK: 2 tracks more", tracks(), tracks0 + 2)
        on_stick("size...", tracks0 + 2)

        # fit to files
        u.write(DISK_PATH, b"/d\0")
        call(k["ResizeFit"], 25)
        check("fit to files: the last used track", tracks(), fit)
        on_stick("fit to files", fit)

        # a paste onto the full drive: asked, Yes, grown and copied
        into("/usb0/geoultra/test/img")
        check("big.prg found (copied)", cursor("big.prg"), True)
        into("/d")
        key(C | ord("v"), 8)
        check("paste: the question, drive D", text("GrowText")[1:17], "Drive D is full.")
        shot("question")
        press(YES_XY, 10)
        shot("yes")
        time.sleep(50)
        shot("after")
        r = fe(FE_STAT, s0="/d/big", r1=BUF)[0]
        check("Yes: 16 tracks more, the file there", (tracks(), r), (fit + 16, 0))
        on_stick("the paste", fit + 16)

        # from drive E, then a file after it, then fit again
        check("FE_COPY /e/gush", fe(FE_COPY, s0="/e/gush", s1="/d/gush2", timeout=120)[0], 0)
        on_stick("the copy from E", fit + 16)
        check("FE_COPY on /d after it", fe(FE_COPY, s0="/d/gush2", s1="/d/gush3", timeout=120)[0], 0)
        on_stick("the copy on D", fit + 16)
        u.write(DISK_PATH, b"/d\0")
        call(k["ResizeFit"], 25)
        n = tracks()
        check("fit to files again", fit < n < fit + 16, True)
        on_stick("the second fit", n)
        check("FE_UMOUNT /d", fe(FE_UMOUNT, s0="/d", timeout=300)[0], 0)
    finally:
        put(HOME + "/MOUNTS.INI", ini)
        if hib is not None:
            put(HOME + "/HIBERNAT.BIN", hib)
        for p in (IMG, BIG, HOME + "/BACKUP/gusize.dnp"):
            delete(p)
        f = ftp()
        try:
            f.rmd(DIR)
        except ftplib.error_perm:
            pass
        f.quit()
        u.stop()
        check("MOUNTS.INI as it was", get(HOME + "/MOUNTS.INI") == ini, True)
    print("d61u64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
