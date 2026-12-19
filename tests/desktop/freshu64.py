#!/usr/bin/env python3
"""A fresh install on the U64 (#85, Werner Weicht's report on Beta 4):
no GEOULTRA folder, and the REU's refusal note (bank 17 $F1F0) holding
bytes from before, as after a power-on. Random bytes are planted there
while GeoUltra runs (a DMA stash through the appMain stub), the user's
GEOULTRA folder is renamed GEOULTRA.KEEP over FTP (every GEOULTRA folder FindHome could take: USB0-USB2, SD), and a cartridge is
started from the stick's root. Under its "No GEOULTRA folder found"
box refCls must not hold the planted bytes; then Yes, as Werner
answered: the folder is made and GeoUltra starts afresh, and the
desktop's first tick queries the note into refCls (pickup.s Refused).
The bug (Beta 4, reproduced 2026-12-19): refCls holds the planted bytes
and "<garbage> refused to run" is asked; fixed: the note was cleared, so
refCls does not hold them. Screens: build/harness/desktop/freshN.png
and freshNyes.png. Then the new folder is deleted, the user's folders
renamed back, and GeoUltra started from them again. The REU note area
is printed at each step (14 bytes from GF_GEN).
Usage: tests/desktop/freshu64.py CRT [CRT ...]   (each run in turn;
       e.g. the old release first to see the bug, then the fix)
"""
import ftplib
import os
import subprocess
import sys
import time
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness", "desktop")
NO_HOME = 0xC0E9                                # info.s guNoHome

YES_XY = (64 + 8 + 24, 32 + 72 + 8)            # DEF_DB_POS, YES at DBI_X_0, DBI_Y_2
HOMES = ("/USB0/GEOULTRA", "/USB1/GEOULTRA", "/USB2/GEOULTRA", "/SD/GEOULTRA")   # (FindHome's order)
HOME = HOMES[0]
GARBAGE = bytes([0x8F, 0xC3, 0x41, 0xFE, 0x7A, 0x13, 0xB0, 0x5D, 0x6F, 0x92, 0x24, 0xE1, 0x00])
STUB, GBUF, DONE = 0x5300, 0x5380, 0x53F0
APP_MAIN = 0x849B


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    crts = sys.argv[1:]
    if not crts:
        sys.exit(__doc__)
    u = U64()
    base = "http://%s" % u.ip
    d = labels(os.environ.get("FRESH_LBL") or os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)))

    def rest(method, path):
        for tries in range(4):                  # (busy right after a start)
            try:
                req = urllib.request.Request(base + path, method=method)
                return urllib.request.urlopen(req, timeout=30).read()
            except OSError:
                if tries == 3:
                    raise
                time.sleep(10)

    def shot(name):
        os.makedirs(OUT, exist_ok=True)
        subprocess.run([sys.executable, localcfg.GEOUTOOLS_SHOT, "--device", u.ip,
                        os.path.join(OUT, name + ".png")], check=False, capture_output=True, timeout=60)

    def ftp():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        return f

    def exists(f, path):
        try:
            f.cwd(path)
            return True
        except ftplib.error_perm:
            return False

    def rmtree(f, path):
        for name, facts in list(f.mlsd(path)):
            if name in (".", ".."):
                continue
            p = path + "/" + name
            if facts.get("type") == "dir":
                rmtree(f, p)
            else:
                f.delete(p)
        f.rmd(path)

    def press(x, y):
        u.write(0x3A, bytes([x & 0xFF, x >> 8, y]))
        for data in (0x00, 0x80):
            u.write(0x8505, bytes([data]))
            u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))
            time.sleep(0.4)

    def gu_up(secs=60):
        end = time.time() + secs
        while time.time() < end:
            if bytes(u.read(0xC0E0, 2)) == b"GU":
                return True
            time.sleep(1)
        return False

    def plant():
        """GARBAGE to REU bank 17 $F1F0 (13 bytes), through appMain (GEOS
        runs with $01 = $30: the stub maps I/O in for the DMA)."""
        u.write(GBUF, GARBAGE[:-1] + b"\x5A")   # (no zero: all 13 count)
        code = [0xA9, 0x00, 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8, 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8,
                0x08, 0x78, 0xA5, 0x01, 0x48, 0xA9, 0x35, 0x85, 0x01,   # php sei, $01 kept, I/O in
                0xA9, GBUF & 0xFF, 0x8D, 0x02, 0xDF, 0xA9, GBUF >> 8, 0x8D, 0x03, 0xDF,
                0xA9, 0xF0, 0x8D, 0x04, 0xDF, 0xA9, 0xF1, 0x8D, 0x05, 0xDF, 0xA9, 17, 0x8D, 0x06, 0xDF,
                0xA9, 13, 0x8D, 0x07, 0xDF, 0xA9, 0, 0x8D, 0x08, 0xDF, 0x8D, 0x0A, 0xDF,
                0xA9, 0x90, 0x8D, 0x01, 0xDF,         # stash, $FF00 off
                0x68, 0x85, 0x01, 0x28,             # $01 back, plp
                0xA9, 0x01, 0x8D, DONE & 0xFF, DONE >> 8, 0x60]
        u.write(STUB, bytes(code))
        u.write(DONE, b"\x00")
        u.write(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        end = time.time() + 20
        while u.read(DONE, 1)[0] != 1:
            if time.time() > end:
                raise TimeoutError("plant: appMain did not run")
            time.sleep(0.2)

    def peek():
        """REU bank 17 $F1EF, 14 bytes (GF_GEN, then the note), to GBUF."""
        code = [0xA9, 0x00, 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8, 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8,
                0x08, 0x78, 0xA5, 0x01, 0x48, 0xA9, 0x35, 0x85, 0x01,   # php sei, $01 kept, I/O in
                0xA9, GBUF & 0xFF, 0x8D, 0x02, 0xDF, 0xA9, GBUF >> 8, 0x8D, 0x03, 0xDF,
                0xA9, 0xEF, 0x8D, 0x04, 0xDF, 0xA9, 0xF1, 0x8D, 0x05, 0xDF, 0xA9, 17, 0x8D, 0x06, 0xDF,
                0xA9, 14, 0x8D, 0x07, 0xDF, 0xA9, 0, 0x8D, 0x08, 0xDF, 0x8D, 0x0A, 0xDF,
                0xA9, 0x91, 0x8D, 0x01, 0xDF,         # fetch, $FF00 off
                0x68, 0x85, 0x01, 0x28,             # $01 back, plp
                0xA9, 0x01, 0x8D, DONE & 0xFF, DONE >> 8, 0x60]
        u.write(STUB, bytes(code))
        u.write(DONE, b"\x00")
        u.write(APP_MAIN, bytes([STUB & 0xFF, STUB >> 8]))
        end = time.time() + 10
        while u.read(DONE, 1)[0] != 1:
            if time.time() > end:
                return b"(appMain did not run)"
            time.sleep(0.2)
        return bytes(u.read(GBUF, 14))

    f = ftp()
    for h in HOMES:
        if exists(f, h + ".KEEP"):
            sys.exit("freshu64: %s.KEEP exists already: nothing touched" % h)
    homes = [h for h in HOMES if exists(f, h)]      # every one moved aside
    if HOME not in homes:
        sys.exit("freshu64: no %s" % HOME)
    if not gu_up(5):
        sys.exit("freshu64: GeoUltra does not run (needed to plant the bytes)")
    names = []
    for i, crt in enumerate(crts):
        name = "/USB0/gufresh%d.crt" % i
        with open(crt, "rb") as fh:
            f.storbinary("STOR " + name, fh)
        names.append(name)
    f.quit()
    renamed = False
    try:
        for crt, name in zip(crts, names):
            plant()
            print("  planted, REU 17:F1EF:", peek().hex(), flush=True)
            f = ftp()
            for h in homes:
                f.rename(h, h + ".KEEP")
            renamed = True
            f.quit()
            u.write(0xC0E0, b"xx")              # (GU again: the new kernal is in)
            rest("PUT", "/v1/runners:run_crt?file=" + urllib.parse.quote(name))
            time.sleep(3)
            gu_up(60)
            time.sleep(10)                      # (the desktop up, the box drawn)
            cls = bytes(u.read(d["refCls"], 13))
            print("  refCls:", cls.hex(), " REU 17:F1EF:", peek().hex(), flush=True)
            shot("fresh%d" % names.index(name))
            check("%s: no refusal read from the REU's leftovers" % os.path.basename(crt),
                  GARBAGE[:4] not in cls, True)
            if GARBAGE[:4] in cls:
                print("  refCls:", cls.hex())
            u.write(0xC0E0, b"xx")
            press(*YES_XY)                      # Werner: Yes, the folder made, a
            time.sleep(5)                       # fresh start, which finds it
            gu_up(60)
            time.sleep(12)
            cls = bytes(u.read(d["refCls"], 13))
            shot("fresh%dyes" % names.index(name))
            print("  after Yes: refCls:", cls.hex(), " REU 17:F1EF:", peek().hex(), flush=True)
            check("%s, after Yes: no refusal read from the REU's leftovers" % os.path.basename(crt),
                  GARBAGE[:4] not in cls, True)
            f = ftp()                           # the new folder away, the user's back
            if exists(f, HOME) and exists(f, HOME + ".KEEP"):
                rmtree(f, HOME)
            for h in homes:
                if exists(f, h + ".KEEP") and not exists(f, h):
                    f.rename(h + ".KEEP", h)
            renamed = False
            f.quit()
            rest("PUT", "/v1/runners:run_crt?file=" + urllib.parse.quote(name))
            time.sleep(5)
            gu_up(60)                           # (for the next plant: the user's setup)
            time.sleep(10)
    finally:
        f = ftp()
        for h in HOMES:
            if exists(f, h + ".KEEP"):
                if renamed and h == HOME and exists(f, HOME):
                    rmtree(f, HOME)             # (the folder the test made)
                if not exists(f, h):
                    f.rename(h + ".KEEP", h)
                else:
                    print("freshu64: both %s and %s.KEEP exist: check by hand" % (h, h))
        for name in names:
            try:
                f.delete(name)
            except ftplib.error_perm:
                pass
        f.quit()
    print("freshu64: all passed" if ok else "freshu64: FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
