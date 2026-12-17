#!/usr/bin/env python3
"""GeoUltra on the U64: a GEOS file whose name holds "/" (issue #26;
GEOS allows it, as Bruce Thomas's Photo Album "MONTH/YEAR"; hand test 23,
which the user asked Claude to run, 2026-12-12) copied onto the
Ultimate's stick and back. The file engine writes the "/" as %2F there
(FAT cannot hold it; enginexfer.s Escaped) and turns it back into "/"
(docs/design/FILE_ENGINE.md, "A "/" inside a name"); in a path the
name's "/" is the byte NAME_SLASH ($1F). The desktop's and gush's sides
are checked in VICE (tests/desktop/d54.py, tests/gush/g25.py).

Two D64s made here (tools/geosdisk.py) in test/img: guslash.d64 with a
small geoWrite document renamed "MONTH/YEAR", gusl2.d64 empty; both gone
into like folders. FE_COPY of MONTH/YEAR onto test/img: a CVT named
MONTH%2FYEAR.cvt; gusl2.d64 mounted as B, FE_COPY of the CVT onto /b: a
GEOS file named MONTH/YEAR again; FE_RENAME there to A/B; unmounted
(written back): the image holds A/B with the original's records; mounted
again, FE_DELETE of A/B. (A copy from the stick into an image gone into
like a folder, not mounted, failed until issue #49 was fixed: tests/engine/
imgcopyu64.py.) MOUNTS.INI
and HIBERNAT.BIN are set aside and put back (no other drives mounted:
only the test images change); the test images and the CVT are deleted.
Usage: tests/engine/slashu64.py [build/geoultra64.crt]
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
TOOLS = os.path.join(ROOT, "tools")
HOME = "/USB0/GEOULTRA"
DIR = HOME + "/test/img"
UDIR = "/usb0/geoultra/test/img"
FE_STAT, FE_COPY, FE_DELETE, FE_RENAME, FE_MOUNT, FE_UMOUNT = 1, 5, 7, 10, 17, 18
FILE_NOT_FOUND = 5
SL = "\x1f"                                     # NAME_SLASH (engine.inc)
CVT = "MONTH%2FYEAR.cvt"


def raw_rename(data, old, new):
    """A D64's directory entry OLD renamed NEW, bytes as they are (geosdisk
    takes "/" as a folder: issue #48)."""
    d = bytearray(data)
    o, n = old.encode().ljust(16, b"\xa0"), new.encode().ljust(16, b"\xa0")
    t, s = 18, 1
    while t:
        at = (357 + s) * 256                    # (track 18 starts at block 357)
        for e in range(8):
            if d[at + e * 32 + 5:at + e * 32 + 21] == o:
                d[at + e * 32 + 5:at + e * 32 + 21] = n
                return bytes(d)
        t, s = d[at], d[at + 1]
    raise ValueError("no entry " + old)


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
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

    def names(path):
        f = ftp()
        try:
            got = f.nlst(path)
        except ftplib.error_perm:
            got = []
        f.quit()
        return [os.path.basename(n) for n in got]

    def listing(data, d):
        p = os.path.join(d, "x.d64")
        open(p, "wb").write(data)
        r = subprocess.run([sys.executable, os.path.join(TOOLS, "geosdisk.py"), "list", p],
                           capture_output=True, text=True)
        return r.stdout

    def extract(data, d, name):
        p = os.path.join(d, "y.d64")
        open(p, "wb").write(data)
        o = os.path.join(d, "out")
        os.makedirs(o, exist_ok=True)
        subprocess.run([sys.executable, os.path.join(TOOLS, "geosdisk.py"), "extract", p, name,
                        "--out=" + o], capture_output=True, check=True)
        f = [n for n in os.listdir(o)]
        return open(os.path.join(o, f[0]), "rb").read()[254:] if f else None   # (past the CVT's
                                                                              # directory entry)
    with tempfile.TemporaryDirectory() as d:
        gd = [sys.executable, os.path.join(TOOLS, "geosdisk.py")]
        src = os.path.join(d, "guslash.d64")
        empty = os.path.join(d, "gusl2.d64")
        doc = os.path.join(ROOT, "build", "harness", "print", "psfeat", "PS features.cvt")
        if not os.path.exists(doc):
            sys.path.insert(0, os.path.join(ROOT, "tests", "print"))
            sys.path.insert(0, TOOLS)
            import psref
            psref.features_doc()
        subprocess.run(gd + ["new", src, "--name=SLASH", "--id=SL"], check=True, capture_output=True)
        subprocess.run(gd + ["add", src, doc], check=True, capture_output=True)
        open(src, "r+b").write(raw_rename(open(src, "rb").read(), "PS features", "MONTH/YEAR"))
        subprocess.run(gd + ["new", empty, "--name=SLASH2", "--id=S2"], check=True, capture_output=True)
        check("the source image holds MONTH/YEAR", "MONTH/YEAR" in listing(open(src, "rb").read(), d), True)
        orig = extract(raw_rename(open(src, "rb").read(), "MONTH/YEAR", "MONTHxYEAR"), d, "MONTHxYEAR")
        hib = get(HOME + "/HIBERNAT.BIN")
        mounts = get(HOME + "/MOUNTS.INI")
        f = ftp()
        try:
            f.mkd(DIR)
        except ftplib.error_perm:
            pass
        f.quit()
        try:
            put(DIR + "/guslash.d64", open(src, "rb").read())
            put(DIR + "/gusl2.d64", open(empty, "rb").read())
            delete(DIR + "/" + CVT)
            put(HOME + "/MOUNTS.INI", b"[drives]\r\n")
            delete(HOME + "/HIBERNAT.BIN")
            u.boot(crt)
            time.sleep(20)
            x = u.fe(FE_STAT, s0=UDIR + "/guslash.d64/MONTH" + SL + "YEAR", timeout=120)[0]
            check("FE_STAT of MONTH/YEAR in the image", x, 0)
            x = u.fe(FE_COPY, s0=UDIR + "/guslash.d64/MONTH" + SL + "YEAR", s1=UDIR, timeout=180)[0]
            check("FE_COPY onto the stick", x, 0)
            check("there as " + CVT, CVT in names(DIR), True)
            x = u.fe(FE_MOUNT, s0="/b", s1=UDIR + "/gusl2.d64", timeout=180)[0]
            check("the empty image mounted as B", x, 0)
            x = u.fe(FE_COPY, s0=UDIR + "/" + CVT, s1="/b", timeout=180)[0]
            check("FE_COPY of the CVT back onto drive B", x, 0)
            check("there as MONTH/YEAR (FE_STAT)", u.fe(FE_STAT, s0="/b/MONTH" + SL + "YEAR")[0], 0)
            u.text(0x6100, "A/B")
            x = u.fe(FE_RENAME, s0="/b/MONTH" + SL + "YEAR", r1=0x6100, timeout=120)[0]
            check("FE_RENAME to A/B", x, 0)
            check("A/B there, MONTH/YEAR gone (FE_STAT)",
                  (u.fe(FE_STAT, s0="/b/A" + SL + "B")[0], u.fe(FE_STAT, s0="/b/MONTH" + SL + "YEAR")[0]),
                  (0, FILE_NOT_FOUND))
            x = u.fe(FE_UMOUNT, s0="/b", timeout=180)[0]
            check("B unmounted (written back)", x, 0)
            back = get(DIR + "/gusl2.d64")
            lst = listing(back, d)
            check("the image holds A/B", " A/B " in lst, True)
            check("its contents as the original's",
                  extract(raw_rename(back, "A/B", "AxB"), d, "AxB") == orig, True)
            x = u.fe(FE_MOUNT, s0="/b", s1=UDIR + "/gusl2.d64", timeout=180)[0]
            x = x or u.fe(FE_DELETE, s0="/b/A" + SL + "B", timeout=120)[0]
            check("FE_DELETE of A/B", x, 0)
            u.fe(FE_UMOUNT, s0="/b", timeout=180)
            check("deleted", " A/B " in listing(get(DIR + "/gusl2.d64"), d), False)
        finally:
            delete(HOME + "/HIBERNAT.BIN")
            if hib is not None:
                put(HOME + "/HIBERNAT.BIN", hib)
            if mounts is not None:
                put(HOME + "/MOUNTS.INI", mounts)
            for n in ("guslash.d64", "gusl2.d64", CVT):
                delete(DIR + "/" + n)
            print("put back: MOUNTS.INI %s, HIBERNAT.BIN %s" % (
                get(HOME + "/MOUNTS.INI") == mounts, get(HOME + "/HIBERNAT.BIN") == hib))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
