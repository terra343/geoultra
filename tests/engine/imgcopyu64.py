#!/usr/bin/env python3
"""GeoUltra on the U64: a file copied from the stick into a disk image
gone into like a folder, not mounted (issue #49). FE_COPY opened the
source on the Ultimate first and resolved the target after: the image's
load then shared the DOS target with the open source and the copy failed
with FE_ULTIMATE ($4F); it worked only when the image was still in the
REU from an earlier call. Now the target is resolved first.

Two empty D64s and a SEQ file made in /USB0/GEOULTRA/test/i49 (made and
removed here). Checked: a copy into a.d64/P49 with the image not yet
loaded, into b.d64 after a call loaded it, into b.d64/ (the image as a
folder: the source's name, there already), a copy on the stick, and a
move into a.d64; then a.d64 read back by FTP and listed (geosdisk.py):
both files written back. MOUNTS.INI and HIBERNAT.BIN are set aside and
put back (no drives mounted: only the test files change).
Usage: tests/engine/imgcopyu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feu64 import U64  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
HOME = "/USB0/GEOULTRA"
DIR = HOME + "/test/i49"
UDIR = "/usb0/geoultra/test/i49"
FE_STAT, FE_COPY, FE_MOVE = 1, 5, 6
FILE_EXISTS = 0x40
TEXT = b"issue 49\r"


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    u = U64()
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title,
                             got if good else "%s, expected %s" % (got, want)), flush=True)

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

    def delete(path, folder=False):
        f = ftp()
        try:
            f.rmd(path) if folder else f.delete(path)
        except ftplib.error_perm:
            pass
        f.quit()

    def copy(src, dst, fn=FE_COPY):
        return u.fe(fn, s0=UDIR + "/" + src, s1=UDIR + "/" + dst, timeout=180)[0]

    with tempfile.TemporaryDirectory() as d:
        img = os.path.join(d, "e.d64")
        subprocess.run([sys.executable, GEOSDISK, "new", img], check=True, capture_output=True)
        hib, mounts = get(HOME + "/HIBERNAT.BIN"), get(HOME + "/MOUNTS.INI")
        f = ftp()
        try:
            f.mkd(DIR)
        except ftplib.error_perm:
            pass
        f.quit()
        try:
            for n in ("a.d64", "b.d64"):
                put(DIR + "/" + n, open(img, "rb").read())
            put(DIR + "/p49.seq", TEXT)
            put(HOME + "/MOUNTS.INI", b"[drives]\r\n")
            delete(HOME + "/HIBERNAT.BIN")
            u.boot(crt)
            time.sleep(20)
            check("copy into a.d64/P49, the image not loaded yet", copy("p49.seq", "a.d64/P49"), 0)
            check("there (FE_STAT)", u.fe(FE_STAT, s0=UDIR + "/a.d64/P49", timeout=120)[0], 0)
            u.fe(FE_STAT, s0=UDIR + "/b.d64/X", timeout=120)      # (b.d64 loaded)
            check("copy into b.d64/P49, the image loaded", copy("p49.seq", "b.d64/P49"), 0)
            check("into b.d64/: the source's name, there already", copy("p49.seq", "b.d64/"), FILE_EXISTS)
            check("a copy on the stick", copy("p49.seq", "copy.seq"), 0)
            check("its bytes", get(DIR + "/copy.seq"), TEXT)
            check("a move into a.d64/MOVED", copy("copy.seq", "a.d64/MOVED", FE_MOVE), 0)
            check("the moved file gone from the stick", get(DIR + "/copy.seq"), None)
            u.fe(FE_STAT, s0=UDIR + "/p49.seq", timeout=120)        # (the image written back)
            time.sleep(3)
            back = os.path.join(d, "back.d64")
            open(back, "wb").write(get(DIR + "/a.d64") or b"")
            listed = subprocess.run([sys.executable, GEOSDISK, "list", back],
                                    capture_output=True, text=True).stdout.split()
            check("a.d64 on the stick holds P49 and MOVED", ("P49" in listed, "MOVED" in listed), (True, True))
            out = os.path.join(d, "x")
            subprocess.run([sys.executable, GEOSDISK, "extract", back, "P49", "--out=" + out],
                           capture_output=True)
            got = [open(os.path.join(out, n), "rb").read() for n in os.listdir(out)] if os.path.isdir(out) else []
            check("P49's bytes", got[0] if got else None, TEXT)
        finally:
            delete(HOME + "/HIBERNAT.BIN")
            if hib is not None:
                put(HOME + "/HIBERNAT.BIN", hib)
            if mounts is not None:
                put(HOME + "/MOUNTS.INI", mounts)
            for n in ("a.d64", "b.d64", "p49.seq", "copy.seq"):
                delete(DIR + "/" + n)
            delete(DIR, folder=True)
            print("put back: MOUNTS.INI %s, HIBERNAT.BIN %s" % (
                get(HOME + "/MOUNTS.INI") == mounts, get(HOME + "/HIBERNAT.BIN") == hib))
    print("imgcopyu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
