#!/usr/bin/env python3
"""MOUNTS.INI keeps the lines of images that could not be mounted at the
start (issue #116; enginemount.s module 67): B's is larger than the room in
the REU, C's is not there. Checked: both stay, options too, when D is mounted
and unmounted; C's goes when another drive gets that image, B's when B gets
another one; a drive unmounted by hand loses its line.

On copies in /USB0/GEOULTRA/test; MOUNTS.INI is put back at the end.
Usage: tests/engine/keepu64.py [build/geoultra64.crt]
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mntu64 import FE_MOUNT, FE_UMOUNT, DEV_NOT_FOUND, INI, D64, OUT, ROOT, TEST, Test  # noqa: E402
from feu64 import U64  # noqa: E402

BIG, LATE = "keepbig.dnp", "keeplate.dnp"


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    os.makedirs(OUT, exist_ok=True)
    u = U64()
    dnp = os.path.join(ROOT, "build", "sysdrive-plain.dnp")
    saved = os.path.join(OUT, "keep-ini")
    u.ftp_get(INI, saved)
    mine = os.path.join(OUT, "keep-mine")
    head = b"[geoultra]\r\nformat=1\r\n[drives]\r\n"
    a = b"A=%s/GEOS64.D81\r\n" % TEST.encode()
    b = b"B=%s/%s,tracks=250,longnames=off\r\n" % (TEST.encode(), BIG.encode())
    c = b"C=%s/%s\r\n" % (TEST.encode(), LATE.encode())
    d = b"D=%s/%s\r\n" % (TEST.encode(), D64.encode())
    try:
        u.ftp_put(dnp, TEST + "/" + BIG)
        with open(mine, "wb") as f:
            f.write(head + a + b + c)
        u.ftp_put(mine, INI)
        t = Test(crt)                           # (starts GeoUltra)
        fe, check, info = t.fe, t.check, t.info
        check("A mounted, B and C not", (info("/a")[0], info("/b"), info("/c")), (0, (DEV_NOT_FOUND,), (DEV_NOT_FOUND,)))
        x = fe(FE_MOUNT, s0="/d", s1=TEST + "/" + D64, timeout=120)[0]
        check("D mounted: B's and C's lines are still there", (x, t.ini()), (0, head + a + b + c + d))
        x = fe(FE_UMOUNT, s0="/d", timeout=120)[0]
        check("D unmounted: they stay, D's goes", (x, t.ini()), (0, head + a + b + c))
        t.u.ftp_put(dnp, TEST + "/" + LATE)
        x = fe(FE_MOUNT, s0="/d", s1=(TEST + "/" + LATE).lower(), timeout=300)[0]
        check("C's image onto D: listed once", (x, t.ini()),
              (0, head + a + b + b"D=" + (TEST + "/" + LATE).lower().encode() + b"\r\n"))
        x = fe(FE_MOUNT, s0="/b", s1=TEST + "/" + D64, timeout=120)[0]
        check("another image onto B: its line is new", (x, t.ini().split(b"\r\n")[4]), (0, b"B=" + d[2:-2]))
        x = [fe(FE_UMOUNT, s0=n, timeout=120)[0] for n in ("/b", "/d")]
        check("both unmounted: A alone", (x, t.ini()), ([0, 0], head + a))
        ok = t.ok
    finally:
        u.ftp_put(saved, INI)
        for n in (BIG, LATE):
            subprocess.run(["curl", "-s", "-Q", "DELE %s/%s" % (TEST, n), "ftp://%s/" % u.ip], capture_output=True)
    print("keepu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
