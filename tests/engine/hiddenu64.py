#!/usr/bin/env python3
"""GeoUltra on the U64: deleting a folder on the Ultimate that holds hidden
files (issue #53). The firmware's listings (READ_DIR, FTP) leave out names
starting with "." and FAT-hidden entries, so such a folder looked empty
and FE_RMDIR failed. Now FE_RMDIR answers FE_HIDDEN for it, and
FE_RMHIDDEN deletes the hidden entries (FILE_STAT on "*" finds them one
at a time, hidden folders emptied first) and then the folder
(src/kernal/engineult.s, module 164).

Three folders made by FTP in /USB0/GEOULTRA/test: hid53a with only hidden
entries (.hidden, ._mac, an empty .empty folder, and .Trashes/501 holding
file.txt and .DS_Store, as a Mac leaves them), hid53b with a visible file
and a hidden one, hid53c empty. FE_RMDIR of hid53c: removed; of hid53b:
DIR_NOT_EMPTY; of hid53a: FE_HIDDEN, the folder and .hidden still there;
FE_RMHIDDEN of hid53a: removed. MOUNTS.INI and HIBERNAT.BIN are set
aside and put back (no drives mounted meanwhile); the folders left are
removed by FTP.
Usage: tests/engine/hiddenu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feu64 import U64  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HOME = "/USB0/GEOULTRA"
TEST = HOME + "/test"
UTEST = "/usb0/geoultra/test"
FE_RMDIR, FE_RMHIDDEN = 9, 43
DIR_NOT_EMPTY, FE_HIDDEN = 0x41, 0x54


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

    def mkd(path):
        f = ftp()
        try:
            f.mkd(path)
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

    def remove(path, entries):
        """The test's own entries under path deleted by FTP (deepest first);
        FTP finds hidden names by their exact name."""
        f = ftp()
        for e in sorted(entries, key=lambda n: -n.count("/")):
            for cmd in (f.delete, f.rmd):
                try:
                    cmd(path + "/" + e)
                    break
                except ftplib.error_perm:
                    pass
        try:
            f.rmd(path)
        except ftplib.error_perm:
            pass
        f.quit()

    A_DIRS = [".empty", ".Trashes", ".Trashes/501"]
    A_FILES = [".hidden", "._mac", ".Trashes/501/file.txt", ".Trashes/501/.DS_Store"]
    hib = get(HOME + "/HIBERNAT.BIN")
    mounts = get(HOME + "/MOUNTS.INI")
    mkd(TEST)
    try:
        for d in ("hid53a", "hid53b", "hid53c"):
            mkd(TEST + "/" + d)
        for d in A_DIRS:
            mkd(TEST + "/hid53a/" + d)
        for n in A_FILES:
            put(TEST + "/hid53a/" + n, b"hidden " + n.encode() + b"\r\n")
        put(TEST + "/hid53b/visible.txt", b"visible\r\n")
        put(TEST + "/hid53b/.hidden", b"hidden\r\n")
        check("hid53a looks empty over FTP", names(TEST + "/hid53a"), [])
        check("its .hidden there by name", get(TEST + "/hid53a/.hidden") is not None, True)
        put(HOME + "/MOUNTS.INI", b"[drives]\r\n")
        f = ftp()
        try:
            f.delete(HOME + "/HIBERNAT.BIN")
        except ftplib.error_perm:
            pass
        f.quit()
        u.boot(crt)
        time.sleep(20)
        x = u.fe(FE_RMDIR, s0=UTEST + "/hid53c", timeout=120)[0]
        check("FE_RMDIR of the empty hid53c", x, 0)
        check("hid53c gone", "hid53c" in names(TEST), False)
        x = u.fe(FE_RMDIR, s0=UTEST + "/hid53b", timeout=120)[0]
        check("FE_RMDIR of hid53b (a visible file): DIR_NOT_EMPTY", x, DIR_NOT_EMPTY)
        x = u.fe(FE_RMDIR, s0=UTEST + "/hid53a", timeout=120)[0]
        check("FE_RMDIR of hid53a (hidden files only): FE_HIDDEN", x, FE_HIDDEN)
        check("hid53a and its .hidden still there",
              ("hid53a" in names(TEST), get(TEST + "/hid53a/.hidden") is not None), (True, True))
        x = u.fe(FE_RMHIDDEN, s0=UTEST + "/hid53a", timeout=180)[0]
        check("FE_RMHIDDEN of hid53a", x, 0)
        check("hid53a gone, with its hidden folders", "hid53a" in names(TEST), False)
    finally:
        u.stop()
        f = ftp()
        try:
            f.delete(HOME + "/HIBERNAT.BIN")
        except ftplib.error_perm:
            pass
        f.quit()
        if hib is not None:
            put(HOME + "/HIBERNAT.BIN", hib)
        if mounts is not None:
            put(HOME + "/MOUNTS.INI", mounts)
        remove(TEST + "/hid53a", A_FILES + A_DIRS)
        remove(TEST + "/hid53b", ["visible.txt", ".hidden"])
        remove(TEST + "/hid53c", [])
        print("put back: MOUNTS.INI %s, HIBERNAT.BIN %s" % (
            get(HOME + "/MOUNTS.INI") == mounts, get(HOME + "/HIBERNAT.BIN") == hib))
    print("hiddenu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
