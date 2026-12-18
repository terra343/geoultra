#!/usr/bin/env python3
"""File engine on the Ultimate 64: FE_RESIZE, a mounted DNP drive at
another size (engineresize.s, module 167; the user's scope of
2026-12-13: from the desktop and gush, and shrinking to what is used).

build/sysdrive-plain.dnp (8 tracks, blocks used on tracks 1-5) is
copied to test/img/gusize.dnp and mounted on /d, its long names set off.
FE_RESIZE to 12: 12 tracks, F_RESIZED, long names still off, MOUNTS.INI
",tracks=12", its files listed. FE_RESIZE to 0 (to fit): the last used
track, from the image's own BAM. Refused, the drive unchanged: 1 track,
a size below its used blocks, 255 tracks (no room in the REU). After
FE_UMOUNT the file has the fitted length; FE_RESIZE of the empty drive:
DEV_NOT_FOUND. The user's MOUNTS.INI and HIBERNAT.BIN are set aside and
put back; the copy and its backup removed.
Usage: tests/engine/resizeu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feu64 import U64  # noqa: E402

FE_OPENDIR, FE_CLOSE, FE_MOUNT, FE_UMOUNT, FE_MOUNTINFO, FE_RESIZE = 2, 4, 17, 18, 23, 44
F_RESIZED, F_NOLONG, FE_NOT_SUPPORTED, DEV_NOT_FOUND, INSUFF_SPACE = 0x08, 0x10, 0x4E, 13, 3
BUF = 0x5400
HOME = "/USB0/GEOULTRA"
DIR = HOME + "/test/img"
IMG = DIR + "/gusize.dnp"
UIMG = "/usb0/geoultra/test/img/gusize.dnp"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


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

    def info():
        x, _, r = u.fe(FE_MOUNTINFO, s0="/d", r1=BUF)
        return x, r[3] & 0xFF, r[3] >> 8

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
    put(IMG, image)
    try:
        u.boot(crt)
        time.sleep(18)
        x = u.fe(FE_MOUNT, s0="/d", s1=UIMG, timeout=300)[0]
        x2 = u.fe(FE_MOUNTINFO, s0="/d", r1=0, r3=1)[0]
        check("mounted on /d, long names off", (x, x2, info()[1]), (0, 0, tracks0))
        x, _, r = u.fe(FE_RESIZE, s0="/d", r2=12, timeout=300)
        x2, tracks, flags = info()
        check("FE_RESIZE 12: 12 tracks (r3L too), F_RESIZED, long names still off",
              (x, r[3] & 0xFF, x2, tracks, flags & (F_RESIZED | F_NOLONG)),
              (0, 12, 0, 12, F_RESIZED | F_NOLONG))
        line = [l for l in get(HOME + "/MOUNTS.INI").split(b"\r\n") if l.startswith(b"D=")]
        check("MOUNTS.INI: D=...,tracks=12,longnames=off", line,
              [b"D=" + UIMG.encode() + b",tracks=12,longnames=off"])
        x, h, _ = u.fe(FE_OPENDIR, s0="/d")
        u.fe(FE_CLOSE, y=h)
        check("its files listed", x, 0)
        x, _, r = u.fe(FE_RESIZE, s0="/d", r2=0, timeout=300)
        check("FE_RESIZE 0: to fit, the last used track", (x, r[3] & 0xFF, info()[1]), (0, fit, fit))
        for want, err, title in ((1, FE_NOT_SUPPORTED, "1 track"),
                                 (fit - 1, FE_NOT_SUPPORTED, "below its used blocks"),
                                 (255, INSUFF_SPACE, "255 tracks: no room in the REU")):
            x = u.fe(FE_RESIZE, s0="/d", r2=want, timeout=300)[0]
            x2, tracks, flags = info()
            check("refused, %s: the drive unchanged" % title, (x, x2, tracks), (err, 0, fit))
        check("FE_UMOUNT /d: the file %d tracks long" % fit,
              (u.fe(FE_UMOUNT, s0="/d", timeout=300)[0], len(get(IMG) or b"")), (0, fit * 65536))
        check("FE_RESIZE of the empty drive: DEV_NOT_FOUND", u.fe(FE_RESIZE, s0="/d", r2=0)[0], DEV_NOT_FOUND)
    finally:
        put(HOME + "/MOUNTS.INI", ini)
        if hib is not None:
            put(HOME + "/HIBERNAT.BIN", hib)
        for p in (IMG, HOME + "/BACKUP/gusize.dnp"):
            delete(p)
        f = ftp()
        try:
            f.rmd(DIR)
        except ftplib.error_perm:
            pass
        f.quit()
        u.stop()
        check("MOUNTS.INI as it was", get(HOME + "/MOUNTS.INI") == ini, True)
    print("resizeu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
