#!/usr/bin/env python3
"""Go to BASIC after a write-back, on the U64 (issue #66; tobasic.s module
128): ToBASIC saves the session and writes the drives back before it
switches, and that write-back used r0, where ToBASIC kept the command it
types in BASIC: BASIC started with a stray line typed (under JiffyDOS a
SAVE). GeoUltra started fresh, drive B (a test copy) made dirty
(OpenDisk, PutDirHead), then ToBASIC with an empty command, as the
desktop's geos > GeoUltra > BASIC. Checks: BASIC's READY., nothing typed
after it, the keyboard queue empty. The user's HIBERNAT.BIN and
HIBERNAT.OLD are put back, the Cartridge setting too (a reboot).
Usage: tests/drives/tobasicu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64, APP_MAIN  # noqa: E402

HOME = "/USB0/GEOULTRA/"
STUB, EMPTY = 0x5000, 0x50F0


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    jtn = [l.split("#")[0].split("=")[0].strip() for l in open(os.path.join(ROOT, "src", "kernal", "jumptab.txt"))]
    jtn = [n for n in jtn if n]

    def jsr(name):
        a = 0xC100 + 3 * jtn.index(name)
        return [0x20, a & 0xFF, a >> 8]

    u = U64()
    u.require_test_drives("B")
    ok = True

    def check(title, good, detail=""):
        nonlocal ok
        ok = ok and good
        print("%s %s%s" % ("pass" if good else "FAIL", title, "" if good else ": " + str(detail)), flush=True)

    def ftp():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        return f

    def get(path):
        b = io.BytesIO()
        f = ftp()
        try:
            f.retrbinary("RETR " + path, b.write)
        except ftplib.error_perm:
            return None
        finally:
            f.quit()
        return b.getvalue()

    def put(path, data):
        f = ftp()
        if data is None:
            try:
                f.delete(path)
            except ftplib.error_perm:
                pass
        else:
            f.storbinary("STOR " + path, io.BytesIO(data))
        f.quit()

    keep = {n: get(HOME + n) for n in ("HIBERNAT.BIN", "HIBERNAT.OLD")}
    try:
        put(HOME + "HIBERNAT.BIN", None)                # a fresh start
        u.boot(crt)
        time.sleep(20)
        code = ([0xA9, 0x00, 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8, 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8,
                 0xA9, 9] + jsr("SetDevice") + jsr("OpenDisk") + jsr("PutDirHead")
                + [0xA9, EMPTY & 0xFF, 0x85, 0x02, 0xA9, EMPTY >> 8, 0x85, 0x03,     # r0: ""
                   0xA9, 0x00, 0x85, 0x0C, 0x85, 0x0D,                              # r5: no file
                   0xA9, 0x03, 0x85, 0x10, 0xA9, 0x08, 0x85, 0x11]                  # r7: $0803
                + jsr("ToBASIC"))
        u.write(EMPTY, [0])
        u.write(STUB, code)
        u.write(APP_MAIN, [STUB & 0xFF, STUB >> 8])
        time.sleep(30)                                  # the write-back, the session, BASIC
        scr = bytes(u.read(0x0400, 1000))
        rows = [scr[i * 40:(i + 1) * 40] for i in range(25)]
        ready = [i for i, r in enumerate(rows) if r.startswith(bytes([18, 5, 1, 4, 25, 46]))]  # "READY."
        check("BASIC started: READY. on the screen", bool(ready), [r[:12].hex() for r in rows[:8]])
        if ready:
            after = rows[ready[0] + 1:]
            typed = [i for i, r in enumerate(after) if r.strip(b"\x20")]
            check("nothing typed after READY. (no stray command)", not typed,
                  [after[i][:20].hex() for i in typed[:3]])
        ndx = u.read(0xC6, 1)[0]
        check("the keyboard queue empty", ndx == 0, ndx)
    finally:
        for n, d in keep.items():
            put(HOME + n, d)
        u.stop()
        check("the user's HIBERNAT.BIN and HIBERNAT.OLD back as they were",
              all(get(HOME + n) == d for n, d in keep.items()))
    print("tobasicu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
