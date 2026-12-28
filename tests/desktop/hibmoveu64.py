#!/usr/bin/env python3
"""A session comes back when its images lie elsewhere at the next start, on
the U64 or the emulated Ultimate (issue #127; src/kernal/hibmoved.s). The
cold start mounts in the order of MOUNTS.INI, so the same images in another
order get other REU banks: a session is saved with drive B mounted first,
MOUNTS.INI is turned round, and the next start must go on with it, each
image at the session's banks (its BAM read from the REU). Then: an image
of another name on B, no session, that image mounted and the file kept;
and with the first images back the session after all.
The user's HIBERNAT.BIN and MOUNTS.INI are set aside first and put back;
the images are made here, in /USB0/GEOULTRA/test/.
Usage: tests/desktop/hibmoveu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

MARK = 0x0334
KEY_STUB = 0xC0A0
CODE = 0x0348
RAM_BASE = 0x88C7           # GEOS: the drives' first banks
HOME = "/USB0/GEOULTRA/"


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def image(name):
    """An empty D64 (683 blocks) with its disk name NAME."""
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "x.d64")
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "new", path,
                        "--name=" + name, "--id=GU"], check=True, capture_output=True)
        return open(path, "rb").read()


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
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

    def get(name):
        out = io.BytesIO()
        try:
            f = ftp()
            f.retrbinary("RETR " + HOME + name, out.write)
            f.quit()
        except ftplib.error_perm:
            return None
        return out.getvalue()

    def size(name):
        f = ftp()
        try:
            return f.size(HOME + name)
        except ftplib.error_perm:
            return None
        finally:
            f.quit()

    def put(name, data):
        f = ftp()
        if data is None:
            try:
                f.delete(HOME + name)
            except ftplib.error_perm:
                pass
        else:
            f.storbinary("STOR " + HOME + name, io.BytesIO(data))
        f.quit()

    def turn(tick):
        """Waits for the desktop to have run the code put at $849B: it puts
        TICK back there first. (A fixed wait was too short on a busy PC: the
        name of the drive before was read again, 2026-12-28.)"""
        end = time.monotonic() + 30
        while int.from_bytes(bytes(u.read(0x849B, 2)), "little") != tick:
            if time.monotonic() > end:
                raise SystemExit("hibmoveu64: the desktop does not run")
            time.sleep(0.2)
        time.sleep(0.5)

    def call(routine, t=10):
        tick = int.from_bytes(bytes(u.read(0x849B, 2)), "little")    # (the desktop's, either screen)
        u.write(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                 0x4C, routine & 0xFF, routine >> 8]))
        u.write(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        time.sleep(t)

    def start(crt=None):
        u.boot(crt) if crt else u.boot()
        time.sleep(25)

    def drives():
        """Per drive A, B: the first bank and the disk name found there."""
        out = []
        base = u.read(RAM_BASE, 2)
        for bank in base:                               # 18/0 at $16500, the name + $90
            code = []
            for at, value in enumerate((0x40, 0x03, 0x90, 0x65, 8, 0, bank + 1)):
                code += [0xA9, value, 0x85, 2 + at]
            code += [0xA0, 0x91, 0x20, kern["SysRAMOp"] & 0xFF, kern["SysRAMOp"] >> 8]
            tick = int.from_bytes(bytes(u.read(0x849B, 2)), "little")    # (the desktop's, either screen)
            code = [0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84] + code + [0x60]
            u.write(CODE, bytes(code))
            u.write(0x0340, bytes(8))
            u.write(0x849B, bytes([CODE & 0xFF, CODE >> 8]))
            turn(tick)
            out.append((bank, u.read(0x0340, 8).rstrip(b"\xa0").decode("latin-1").upper()))
        return out

    def mounts(*lines):
        put("MOUNTS.INI", "[drives]\r\n".encode() + "".join("%s=%stest/%s\r\n" % (d, HOME, n) for d, n in lines).encode())

    keep = get("HIBERNAT.BIN")
    ini = get("MOUNTS.INI")
    names = {"hibmove-1.d64": "HMONE", "hibmove-2.d64": "HMTWO", "hibmove-3.d64": "HMTHREE"}
    a, b, c = ("A", "hibmove-1.d64"), ("B", "hibmove-2.d64"), ("B", "hibmove-3.d64")
    try:
        for n, disk in names.items():
            put("test/" + n, image(disk))
        put("HIBERNAT.BIN", None)
        mounts(b, a)
        start(crt)
        then = drives()
        check("B mounted first, A after it", (then[0][0] > then[1][0], [n for _, n in then]),
              (True, ["HMONE", "HMTWO"]))
        u.write(MARK, b"\xDD")
        call(kern["HibSuspend"], t=25)
        check("the session saved", size("HIBERNAT.BIN") is not None, True)
        mounts(a, b)
        start()
        check("MOUNTS.INI turned round: the session goes on", u.read(MARK, 1)[0], 0xDD)
        check("the images at its banks", drives(), then)
        check("the file used once: gone", size("HIBERNAT.BIN"), None)
        u.write(MARK, b"\xEE")
        call(kern["HibSuspend"], t=25)
        mounts(a, c)
        start()
        now = drives()
        check("another image on B: started afresh", u.read(MARK, 1)[0] == 0xEE, False)
        check("with that image", [n for _, n in now], ["HMONE", "HMTHREE"])
        check("the session's file kept", size("HIBERNAT.BIN") is not None, True)
        mounts(a, b)
        start()
        check("the first images back: the session goes on", (u.read(MARK, 1)[0], drives()), (0xEE, then))
    finally:
        u.stop()
        put("MOUNTS.INI", ini)
        put("HIBERNAT.BIN", keep)
        for n in names:
            put("test/" + n, None)
    print("hibmoveu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
