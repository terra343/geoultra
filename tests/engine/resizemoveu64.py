#!/usr/bin/env python3
"""File engine on the Ultimate 64: a drive with unsaved changes made
larger while the other drive has to be moved for it (the twenty-seventh
code sweep, 2026-12-23: FE_RESIZE moved the other drive over this one's
banks before its changes were written back, so the image on the stick got
the other drive's blocks).

Two copies of build/sysdrive-plain.dnp in test/img (the second's folder
and file blocks inverted, to tell them apart) are mounted on /d and /c,
in that order, with no other drives. A folder is made on /d (F_DIRTY),
then /d grown at once to more tracks than any free stretch has, but not
more than are free in all. Then: /c moved down; both list; after FE_UMOUNT
of both, /c's file is as it was, /d's has the new length, the new folder
and every block that the folder did not change. MOUNTS.INI and
HIBERNAT.BIN are set aside and put back, the copies removed.
Usage: tests/engine/resizemoveu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feu64 import U64  # noqa: E402

FE_OPENDIR, FE_CLOSE, FE_MKDIR, FE_MOUNT, FE_UMOUNT, FE_RESIZE = 2, 4, 8, 17, 18, 44
DRIVE_TYPE, RAM_BASE, F_DIRTY = 0x848E, 0x88C7, 0x01
HOME = "/USB0/GEOULTRA"
DIR = HOME + "/test/img"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def labels(path):
    return {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in open(path))}


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    k = labels(os.path.join(os.path.dirname(crt), os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    u = U64()
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title,
                             got if good else "%s, expected %s" % (got, want)), flush=True)

    def ftp(do):
        for n in range(5):
            try:
                f = ftplib.FTP(u.ip, timeout=60)
                f.login()
                try:
                    return do(f)
                finally:
                    f.close()
            except ftplib.error_perm:
                return None
            except OSError:
                if n == 4:
                    raise
                time.sleep(5)

    def get(path):
        b = io.BytesIO()
        return b.getvalue() if ftp(lambda f: f.retrbinary("RETR " + path, b.write)) else None

    def put(path, data):
        ftp(lambda f: f.storbinary("STOR " + path, io.BytesIO(data)))

    def delete(path):
        ftp(lambda f: f.delete(path))

    def lists(drive):
        x, h, _ = u.fe(FE_OPENDIR, s0=drive)
        if x == 0:
            u.fe(FE_CLOSE, y=h)
        return x

    kept = {n: get(HOME + "/" + n) for n in ("MOUNTS.INI", "HIBERNAT.BIN")}
    if kept["MOUNTS.INI"] is None:
        sys.exit("MOUNTS.INI not read: nothing done")
    save = os.path.join(ROOT, "build", "harness", "engine-kept")
    os.makedirs(save, exist_ok=True)
    for n, d in kept.items():
        if d is not None:
            open(os.path.join(save, n), "wb").write(d)
    ftp(lambda f: f.mkd(DIR))
    d_img = open(os.path.join(ROOT, "build", "sysdrive-plain.dnp"), "rb").read()
    c_img = d_img[:0x2300] + bytes(b ^ 0xFF for b in d_img[0x2300:])
    tracks = len(d_img) // 65536
    paths = {"d": DIR + "/gumoved.dnp", "c": DIR + "/gumovec.dnp"}
    try:
        delete(HOME + "/HIBERNAT.BIN")
        empty = b"[geoultra]\r\nformat=1\r\n[drives]\r\n"
        put(HOME + "/MOUNTS.INI", empty)
        check("MOUNTS.INI without drives written", get(HOME + "/MOUNTS.INI") == empty, True)
        put(paths["d"], d_img)
        put(paths["c"], c_img)
        u.boot(crt)
        time.sleep(18)
        types = u.read(DRIVE_TYPE, 4)
        print("drives at the start: %s at banks %s" % (list(types), list(u.read(RAM_BASE, 4))))
        for n in range(4):                      # (the REU's table kept: away, nothing written)
            if types[n] & 15:
                if u.read(k["drvFlags"] + n, 1)[0] & F_DIRTY:
                    sys.exit("drive %s has unsaved changes: stopped" % "ABCD"[n])
                check("drive %s unmounted" % "ABCD"[n], u.fe(FE_UMOUNT, s0="/" + "abcd"[n], timeout=300)[0], 0)
        for d in "dc":
            check("mounted on /" + d, u.fe(FE_MOUNT, s0="/" + d, s1=paths[d].lower(), timeout=300)[0], 0)
        base = u.read(RAM_BASE, 4)
        limit = u.read(k["driveLimit"], 1)[0]
        check("/c right after /d", base[2] - base[3], tracks)
        behind = limit - 1 - (base[2] + tracks)
        want = behind + 3
        check("the test's size: no stretch has it, all together do", want <= behind + tracks, True)
        check("a folder made on /d", u.fe(FE_MKDIR, s0="/d/made by test")[0], 0)
        made = 1
        for n in range(24):                     # (an emulator in warp: the write-back, a few
            dirty = u.read(k["drvFlags"] + 3, 1)[0] & F_DIRTY       # seconds later, is over soon)
            if dirty:
                break
            if u.fe(FE_MKDIR, s0="/d/more %d" % n)[0] == 0:
                made += 1
        check("/d has unsaved changes", dirty, F_DIRTY)
        x, _, r = u.fe(FE_RESIZE, s0="/d", r2=want, timeout=600)
        check("/d grown to %d tracks" % want, (x, r[3] & 0xFF), (0, want))
        check("/c moved down to /d's old place", u.read(RAM_BASE, 4)[2], base[3])
        check("/d lists", lists("/d"), 0)
        for d in "cd":
            check("FE_UMOUNT /" + d, u.fe(FE_UMOUNT, s0="/" + d, timeout=600)[0], 0)
        check("/c's file as it was", get(paths["c"]) == c_img, True)
        got = get(paths["d"]) or b""
        check("/d's file: its new length", len(got), want * 65536)
        changed = [n for n in range(0x23, len(d_img) // 256)
                   if got[256 * n:256 * n + 256] != d_img[256 * n:256 * n + 256]]
        alien = [n for n in changed if got[256 * n:256 * n + 256] == c_img[256 * n:256 * n + 256]]
        check("/d's file: no block of /c's", alien, [])
        check("/d's file: at most 4 blocks changed for each of the %d folders" % made, len(changed) <= 4 * made, True)
        check("/d's file: the new folder in it", b"made by test" in got.lower(), True)
    finally:
        for p in paths.values():
            delete(p)
            delete(HOME + "/BACKUP/" + os.path.basename(p))
        ftp(lambda f: f.rmd(DIR))
        u.stop()
        time.sleep(3)
        for n, d in kept.items():
            for _ in range(3):
                if d is None:
                    delete(HOME + "/" + n)
                else:
                    put(HOME + "/" + n, d)
                if get(HOME + "/" + n) == d:
                    break
            check(n + " put back", get(HOME + "/" + n) == d, True)
    print("resizemoveu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
