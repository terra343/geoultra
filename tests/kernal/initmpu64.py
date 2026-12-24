#!/usr/bin/env python3
"""SETTINGS.INI, MOUNTS.INI and a theme after a save that was cut short, on
the Ultimate 64 (issue #94; src/kernal/mount.s module 172,
src/desktop/themetmp.s; in VICE: initmp.py, tests/desktop/d62.py). GeoUltra
is started twice from a cartridge in GEOULTRA/test:
1. only SETTINGS.TMP, MOUNTS.TMP and THEMES/gutest94.tmp there: each has
   taken its place, whole; the image named in MOUNTS.TMP (a copy made for
   the test) is on drive D, and pointer= is in use at this start already;
2. only a MOUNTS.TMP cut in its last line: nothing mounted from it, the
   file left alone; an old THEMES/gutest94.tmp beside a whole .ini: the
   .ini as it was.
The user's SETTINGS.INI, MOUNTS.INI and HIBERNAT.BIN are kept (a copy on
the PC too), and put back at the end, as in tests/settings/s12u64.py.
Not under `timeout`: it could not clean up.
Usage: tests/kernal/initmpu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import json
import os
import sys
import time
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

HOME = "/USB0/GEOULTRA/"
CRT = HOME + "test/gutest.crt"
IMAGE = HOME + "test/gutest94.dnp"
THEME = HOME + "THEMES/gutest94"
KEEP = ("SETTINGS.INI", "SETTINGS.TMP", "MOUNTS.INI", "MOUNTS.TMP", "HIBERNAT.BIN")
OUT = os.path.join(ROOT, "build", "harness", "kernal")
CART = "/v1/configs/C64%20and%20Cartridge%20Settings/Cartridge"
SETTINGS = b"[geoultra]\r\nformat=1\r\n[system]\r\npointer=2\r\n"
MOUNTS = b"[geoultra]\r\nformat=1\r\n[drives]\r\nD=" + IMAGE.encode() + b"\r\n"
COLOURS = b"[theme]\r\nname=gutest94\r\nborder=red\r\n"


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    desk = open(os.path.join(ROOT, "build", "desktop", "desktop.bin"), "rb").read()[:32]
    image = open(os.path.join(ROOT, "build", "sysdrive-plain.dnp"), "rb").read()
    u = U64()
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    def rest(method, path):
        for again in range(5):                      # (it may not answer for a moment)
            try:
                req = urllib.request.Request("http://%s%s" % (u.ip, path), method=method)
                with urllib.request.urlopen(req, timeout=30) as r:
                    return r.read()
            except OSError:
                if again == 4:
                    raise
                time.sleep(10)

    def ftp(what, *args):
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        try:
            return getattr(f, what)(*args)
        except ftplib.error_perm:
            return None
        finally:
            f.quit()

    def fetch(path):
        out = io.BytesIO()
        return out.getvalue() if ftp("retrbinary", "RETR " + path, out.write) else None

    def store(path, data):
        ftp("delete", path)                         # (an upload does not always
        if data is not None:                        # replace a file)
            ftp("storbinary", "STOR " + path, io.BytesIO(data))

    def start():
        store(HOME + "HIBERNAT.BIN", None)
        rest("PUT", "/v1/runners:run_crt?file=" + urllib.parse.quote(CRT))
        for _ in range(30):                         # (up to 60 s)
            time.sleep(2)
            if bytes(u.read(0x0400, 32)) == desk:
                return True
        return False

    def settled(done):
        """Seconds until done(), 90 at most: the desktop's own start (the
        drives, the themes) goes on after its code is in memory."""
        begin = time.time()
        while time.time() - begin < 90:
            if done():
                time.sleep(3)
                return time.time() - begin
            time.sleep(2)
        return None

    cart = json.loads(rest("GET", CART))["C64 and Cartridge Settings"]["Cartridge"]["current"]
    kept = {n: fetch(HOME + n) for n in KEEP}
    safe = os.path.join(OUT, "initmp-kept")
    os.makedirs(safe, exist_ok=True)
    for n, d in kept.items():
        if d is not None:
            open(os.path.join(safe, n), "wb").write(d)
    open(os.path.join(safe, "Cartridge"), "w").write(cart)
    try:
        store(CRT, open(crt, "rb").read())
        store(IMAGE, image)
        rest("PUT", CART + "?value=")
        for n in KEEP:
            store(HOME + n, None)
        store(HOME + "SETTINGS.TMP", SETTINGS)
        store(HOME + "MOUNTS.TMP", MOUNTS)
        store(THEME + ".ini", None)
        store(THEME + ".tmp", COLOURS)
        check("1: the desktop runs", start(), True)
        took = settled(lambda: fetch(THEME + ".ini") is not None)
        print("  the theme's .ini there after %s s" % (took and round(took)))
        check("drive D mounted (its type)", u.read(0x8491, 1)[0], 0x84)
        kern = [ln.split() for ln in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))]
        design = next(int(p[1], 16) for p in kern if p[2] == ".ptrDesign")
        print("  ptrDesign $%04X: %d (2, unless a program overwrote the start's code)" % (design, u.read(design, 1)[0]))
        check("MOUNTS.INI, MOUNTS.TMP", (fetch(HOME + "MOUNTS.INI"), fetch(HOME + "MOUNTS.TMP")), (MOUNTS, None))
        text = fetch(HOME + "SETTINGS.INI") or b""
        check("SETTINGS.INI with its pointer=, SETTINGS.TMP", (b"pointer=2" in text, fetch(HOME + "SETTINGS.TMP")),
              (True, None))
        check("the theme's .ini, .tmp", (fetch(THEME + ".ini"), fetch(THEME + ".tmp")), (COLOURS, None))

        store(HOME + "MOUNTS.INI", None)
        store(HOME + "MOUNTS.TMP", MOUNTS[:-6])
        store(THEME + ".tmp", COLOURS[:12])
        check("2: the desktop runs", start(), True)
        time.sleep((took or 0) + 20)                # (nothing to wait for: longer than the first)
        check("drive D empty", u.read(0x8491, 1)[0], 0)
        check("no MOUNTS.INI, the cut MOUNTS.TMP as it was",
              (fetch(HOME + "MOUNTS.INI"), fetch(HOME + "MOUNTS.TMP")), (None, MOUNTS[:-6]))
        check("the theme's whole .ini kept", fetch(THEME + ".ini"), COLOURS)
    finally:
        rest("PUT", CART + "?value=" + urllib.parse.quote(cart))
        rest("PUT", "/v1/machine:reboot")
        time.sleep(12)
        for p in (CRT, IMAGE, THEME + ".ini", THEME + ".tmp"):
            store(p, None)
        for n, d in kept.items():                   # the user's files back, read back
            for _ in range(3):
                store(HOME + n, d)
                if fetch(HOME + n) == d:
                    break
                time.sleep(10)
            check("%s put back" % n, fetch(HOME + n) == d, True)
    print("initmpu64: all passed" if ok else "initmpu64: FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
