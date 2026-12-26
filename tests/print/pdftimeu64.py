#!/usr/bin/env python3
"""How long GU PDF takes for a page on the U64 (a measurement, no pass or
fail; pdftime128.py is the emulated C128's): GU PDF A4 from drive E, 94
strips of random dots in colour recorded in the print queue by a loop on the
machine itself, then the time until the PDF is complete in GEOULTRA/print.
The PDF is taken away again; HIBERNAT.BIN is set aside and put back.
Usage: tests/print/pdftimeu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import random
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64, APP_MAIN  # noqa: E402

HOME = "/USB0/GEOULTRA/"
STUB, NAME, RES, DONE, COUNT = 0x5000, 0x50C0, 0x50E0, 0x50FF, 0x50E1
BAND, COLR, WORK = 0x5200, 0x5480, 0x5500
STRIPS = 94
GET_FILE = 0xC208


def reg(at, value):
    return [0xA9, value & 0xFF, 0x85, at, 0xA9, value >> 8, 0x85, at + 1]


def jsr(at):
    return [0x20, at & 0xFF, at >> 8]


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    u = U64()

    def ftp(job):
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        try:
            return job(f)
        except ftplib.error_perm:
            return None
        finally:
            f.quit()

    def run(code, timeout=60):
        head = [0xA9, 0, 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8, 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8]
        code = head + code + [0x8E, RES & 0xFF, RES >> 8, 0xA9, 1, 0x8D, DONE & 0xFF, DONE >> 8, 0x60]
        assert STUB + len(code) <= NAME, len(code)
        u.write(STUB, code)
        u.write(DONE, [0])
        u.write(APP_MAIN, [STUB & 0xFF, STUB >> 8])
        end = time.time() + timeout
        while u.read(DONE, 1)[0] != 1:
            if time.time() > end:
                raise TimeoutError("the call did not return")
            time.sleep(0.2)
        return u.read(RES, 1)[0]

    data = io.BytesIO()
    ftp(lambda f: f.retrbinary("RETR " + HOME + "HIBERNAT.BIN", data.write))
    kept = data.getvalue()
    pdf = None
    try:
        if kept:
            ftp(lambda f: f.delete(HOME + "HIBERNAT.BIN"))
        u.boot(crt)
        time.sleep(20)
        old = set(ftp(lambda f: f.nlst(HOME + "print")) or [])
        u.write(NAME, b"GU PDF A4\0")
        x = run(reg(0x0E, NAME) + [0xA9, 0, 0x85, 0x02] + jsr(GET_FILE))
        run(jsr(0x7900))
        x |= run(reg(0x04, WORK) + jsr(0x7903))
        rnd = random.Random(94)
        u.write(BAND, bytes(rnd.getrandbits(8) for _ in range(640)))
        u.write(COLR, bytes(rnd.getrandbits(8) for _ in range(80)))
        loop = reg(0x02, BAND) + reg(0x04, WORK) + reg(0x06, COLR) + jsr(0x7906)
        loop += [0xCE, COUNT & 0xFF, COUNT >> 8]
        t0 = time.time()
        x |= run([0xA9, STRIPS, 0x8D, COUNT & 0xFF, COUNT >> 8] + loop + [0xD0, 256 - len(loop) - 2]
                 + reg(0x02, BAND) + reg(0x04, WORK) + jsr(0x7909), 300)
        t1 = time.time()
        print("the driver's calls: X=%02X; %d strips recorded in %.1f s" % (x, STRIPS, t1 - t0), flush=True)
        size = 0
        while time.time() < t1 + 900:
            time.sleep(2)
            names = ftp(lambda f: f.nlst(HOME + "print")) or []
            new = [n for n in names if n not in old and n.lower().endswith(".pdf")]
            if new and not any(n.lower().endswith("gupdf.tmp") for n in names):
                pdf = new[0] if new[0].startswith("/") else HOME + "print/" + new[0]
                size = ftp(lambda f: f.size(pdf))
                break
        print("the PDF (%s bytes) complete %.0f s after the last call, %.0f s after the first"
              % (size, time.time() - t1, time.time() - t0))
    finally:
        u.stop()
        if pdf:
            ftp(lambda f: f.delete(pdf))
        if kept:
            ftp(lambda f: f.storbinary("STOR " + HOME + "HIBERNAT.BIN", io.BytesIO(kept)))


if __name__ == "__main__":
    main()
