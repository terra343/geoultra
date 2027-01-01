#!/usr/bin/env python3
"""Wheels mode on the U64 (docs/design/WHEELS.md, step 4): PostPrint II from
drive B, hibernation, a reboot, the program there again with its memory
($0400-$7FFF) and its modules; then it prints geoPublish 1.1's licence to a
PostScript file on drive B and ends by its Exit. The file is read from the
image on the stick, after the write-back: the one that PostPrint writes on
Wheels 64 4.4, byte for byte (tests/apps/wheels.py, WHEELS_PS).
Drives B and C are copies of the user's own disks (as in tests/apps/wheels.py)
in /USB0/GEOULTRA/test, removed at the end. The user's home files are set
aside and put back. Never under `timeout`: the cleanup must run.
Usage: tests/desktop/wheelsu64.py [build/geoultra64.crt]
"""
import ftplib
import hashlib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, d) for d in ("tests/engine", "tests/apps", "tests/uci", "tools/dev/harness", "tools")]
from feu64 import U64  # noqa: E402
import apprun  # noqa: E402
import vicestick  # noqa: E402
import wheels  # noqa: E402

HOME, TEST = "/USB0/GEOULTRA/", "/USB0/GEOULTRA/test/"
DISKS = {"B": ("wheels-b.d81", wheels.POSTPRINT), "C": ("wheels-c.d81", wheels.DISK)}
KEEP = ("MOUNTS.INI", "SETTINGS.INI", "RECENT.INI", "HIBERNAT.BIN", "HIBERNAT.OLD", "gush_history")
OUT = os.path.join(ROOT, "build", "harness", "wheels")
FE_SELECT, GET_FILE, SHORT, PATH, STUB = 21, 0xC208, 0x7F40, 0x7EC0, 0x7E00
KEY_DOWN, CR = 17, 13


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def file_in(d81, name):
    """The sequential file NAME in a D81's bytes, or None."""
    sector = lambda t, s: d81[((t - 1) * 40 + s) * 256:][:256]
    t, s = 40, 3
    while t:
        block = sector(t, s)
        for e in range(0, 256, 32):
            if block[e + 2] & 0x80 and block[e + 5:e + 21].rstrip(b"\xa0") == name:
                out, t, s = b"", block[e + 3], block[e + 4]
                while t:
                    b = sector(t, s)
                    out += b[2:] if b[0] else b[2:b[1] + 1]
                    t, s = b[0], b[1]
                return out
        t, s = block[0], block[1]
    return None


def main():
    for _, disk in DISKS.values():
        if not os.path.exists(disk):
            print("skip: no %s (the user's own)" % disk)
            return 0
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    kern = labels(os.path.join(ROOT, "build", "kernal64.lbl"))
    tick = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))["ClockTick"]
    os.makedirs(OUT, exist_ok=True)
    u, bad = U64(), []

    def check(title, got, want):
        if got != want:
            bad.append(title)
        print("%s %s: %s" % ("pass" if got == want else "FAIL", title, got if got == want else "%s, expected %s" % (got, want)),
              flush=True)

    def ftp(job):
        f = ftplib.FTP(u.ip, timeout=90)
        f.login()
        try:
            return job(f)
        except ftplib.error_perm:
            return None
        finally:
            f.quit()

    def get(path):
        b = io.BytesIO()
        return b.getvalue() if ftp(lambda f: f.retrbinary("RETR " + path, b.write)) else None

    def put(path, data):
        if data is None:
            ftp(lambda f: f.delete(path))
        else:
            ftp(lambda f: f.storbinary("STOR " + path, io.BytesIO(data)))

    def byte(name):
        return u.read(kern[name], 1)[0]

    def key(c, t=1.5):
        head = byte("qHead")
        u.write(kern["keyQueue"] + head, bytes([c]))
        u.write(kern["qHead"], bytes([(head + 1) & 15]))
        u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x80]))
        time.sleep(t)

    def click(x, y, t):
        u.write(0x3A, bytes([x & 0xFF, x >> 8, y]))
        for data in (0x00, 0x80):
            u.write(0x8505, bytes([data]))
            u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))
            time.sleep(0.5)
        time.sleep(t)

    def shot(name):
        apprun.render(u.read(0xA000, 0x1F40), u.read(0x8C00, 0x3E8), os.path.join(OUT, "u64-%s.png" % name))

    def until(what, seconds):
        for _ in range(seconds):
            if what():
                return True
            time.sleep(1)
        return False

    def desktop():
        return int.from_bytes(u.read(0x849B, 2), "little") == tick

    def mode(when):
        check(when + "the version bytes ($C00F, $904F)", (u.read(0xC00F, 1)[0], u.read(0x904F, 1)[0]), (0x41, 0x52))
        check(when + "the gate module in the slot", (byte("ovCur"), u.read(0x9D80, 1)[0], u.read(0x9D83, 1)[0]), (189, 0x4C, 0x4C))

    kept = {n: get(HOME + n) for n in KEEP}
    print("set aside:", {n: len(d) if d is not None else None for n, d in kept.items()}, flush=True)
    for n, d in kept.items():                       # (a copy on the PC too)
        if d is not None:
            open(os.path.join(OUT, "u64-kept-" + n), "wb").write(d)
    try:
        u.cart_hold()
        for name, disk in DISKS.values():
            put(TEST + name, open(disk, "rb").read())
        for n in KEEP:
            put(HOME + n, None)
        put(HOME + "MOUNTS.INI", ("[geoultra]\r\nformat=1\r\n[drives]\r\nA=%sGEOS64.D81\r\n" % TEST
                                  + "".join("%s=%s%s\r\n" % (k, TEST, n) for k, (n, _) in DISKS.items())).encode())
        put(HOME + "SETTINGS.INI", ("[geoultra]\r\nformat=1\r\n[system]\r\nversion=%s\r\nhibernate=0\r\n" % vicestick.version()).encode())
        u.boot(crt)
        check("the desktop", until(desktop, 90), True)
        time.sleep(5)
        u.write(PATH, b"/b/PP2\0")
        code = [0xA9, 0, 0x8D, 0x9B, 0x84, 0x8D, 0x9C, 0x84]
        word = lambda value, at: [0xA9, value & 255, 0x85, at, 0xA9, value >> 8, 0x85, at + 1]
        ext = u.ext + 5 * 6
        code += word(PATH, 2) + word(SHORT, 4) + [0xA9, FE_SELECT, 0x20, ext & 255, ext >> 8]
        code += [0xA9, 0, 0x85, 2] + word(SHORT, 0x0E) + [0x4C, GET_FILE & 255, GET_FILE >> 8]
        u.write(STUB, code)
        u.write(0x849B, [STUB & 255, STUB >> 8])
        time.sleep(15)
        mode("before: ")
        shot("before")
        ram = u.read(0x0400, 0x7C00)
        u.write(kern["hibState"], b"\x80")          # (input: the session changed)
        u.write(kern["taskReq"], b"\x80")
        time.sleep(4)
        shot("popup")
        for k in (KEY_DOWN, KEY_DOWN, KEY_DOWN):    # the program, new, close, hibernate now
            key(k)
        key(CR, 30)
        size = len(get(HOME + "HIBERNAT.BIN") or b"")
        check("HIBERNAT.BIN written: whole banks", (size > 0, size % 65536), (True, 0))
        u.boot()
        check("resumed after the reboot", until(lambda: u.read(0xC00F, 1)[0] == 0x41 and byte("ovCur") == 189, 60), True)
        time.sleep(5)
        mode("after: ")
        now = u.read(0x0400, 0x7C00)
        check("its memory as it was: bytes that differ", [hex(0x400 + i) for i in range(0x7C00) if ram[i] != now[i]][:9], [])
        shot("after")
        for x, y, t in ((265, 45, 8), (103, 63, 6), (103, 63, 4), (95, 128, 10), (212, 102, 8), (222, 64, 15), (91, 112, 4),
                        (91, 112, 4), (63, 131, 8), (84, 70, 3), (95, 128, 6), (103, 111, 6)):     # (wheels.py, print_ps)
            click(x, y, t)
        for c in b"eula.ps":
            key(c, 0.6)
        shot("name")
        key(CR, 45)
        shot("printed")
        click(192, 131, 8)                          # Cancel twice, EXIT
        click(224, 128, 10)
        shot("back")
        click(235, 165, 5)
        check("its Exit: the desktop", until(desktop, 60), True)
        check("GEOS 2.0's version, no driver version", (u.read(0xC00F, 1)[0], u.read(0x904F, 1)[0]), (0x20, 0))
        shot("desktop")
        ps = None
        for _ in range(8):                          # the write-back
            time.sleep(5)
            ps = file_in(get(TEST + DISKS["B"][0]) or bytes(819200), b"eula.ps")
            if ps and len(ps) == wheels.WHEELS_PS[0]:
                break
        check("the PostScript file of Wheels 4.4, from the stick", (len(ps or b""), hashlib.md5(ps or b"").hexdigest()), wheels.WHEELS_PS)
    finally:
        u.stop()                                    # first: a running GeoUltra writes its own files
        for name, _ in DISKS.values():
            put(TEST + name, None)
        for n, d in kept.items():
            put(HOME + n, d)
        check("the user's files as they were", [n for n in KEEP if get(HOME + n) != kept[n]], [])
    print("wheelsu64: %s" % ("FAILED" if bad else "all passed"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
