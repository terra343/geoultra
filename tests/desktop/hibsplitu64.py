#!/usr/bin/env python3
"""Hibernation and another REU split on the U64 (src/kernal/hibernate.s
Parts, hibresume.s SetAside; SETTINGS.INI [system] reu=, the user's
decisions of 2026-12-13).

A session saved with the default split (reu=6: the area from bank 160)
cannot come back when reu= changed meanwhile: the drives' banks and the
area's first bank differ. Checked: a session suspended (HibSuspend,
$0334 marked $DD), then reu=5 written into SETTINGS.INI, a reboot: the
session is not resumed but set aside as HIBERNAT.OLD (HIBERNAT.BIN
gone), GeoUltra starts fresh with the new split (legacyFirst 176). Then
reu= removed again, and a session saved and resumed with the same split
comes back ($0334 = $EE). The user's SETTINGS.INI and HIBERNAT.BIN are
set aside first and put back; reu=5 gives the drives more room than the
default, so the user's mounts still fit.
Usage: tests/desktop/hibsplitu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import re
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

MARK = 0x0334
KEY_STUB = 0xC0A0
HOME = "/USB0/GEOULTRA/"


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def with_reu(ini, mb):
    """SETTINGS.INI's text with [system] reu= set to mb (None: removed)."""
    lines = [l for l in ini.split("\n") if not re.match(r"\s*reu\s*=", l)]
    if mb is not None:
        for i, l in enumerate(lines):
            if l.strip().lower() == "[system]":
                lines.insert(i + 1, "reu=%d" % mb)
                break
        else:
            lines = ["[system]", "reu=%d" % mb, ""] + lines
    return "\n".join(lines)


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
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

    def call(routine, t=10):
        tick = k["ClockTick"]
        u.write(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                 0x4C, routine & 0xFF, routine >> 8]))
        u.write(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        time.sleep(t)

    def first():
        return u.read(kern["legacyFirst"], 1)[0]

    keep = get("HIBERNAT.BIN")
    keep_old = get("HIBERNAT.OLD")
    ini = get("SETTINGS.INI")
    text = ini.decode("latin-1") if ini else ""
    try:
        put("HIBERNAT.BIN", None)
        put("HIBERNAT.OLD", None)
        put("SETTINGS.INI", with_reu(text, None).encode("latin-1"))
        u.boot(crt)
        time.sleep(20)
        check("default split: the area from bank 160", first(), 160)
        u.write(MARK, b"\xDD")
        call(kern["HibSuspend"], t=25)
        check("the session saved", size("HIBERNAT.BIN") is not None, True)
        put("SETTINGS.INI", with_reu(text, 5).encode("latin-1"))
        u.boot()
        time.sleep(25)
        check("reu=5: the area from bank 176", first(), 176)
        check("not resumed: HIBERNAT.BIN gone", size("HIBERNAT.BIN"), None)
        check("set aside as HIBERNAT.OLD", size("HIBERNAT.OLD") is not None, True)
        check("a fresh start: task 0", u.read(kern["taskCur"], 1)[0], 0)
        put("HIBERNAT.OLD", None)
        u.write(MARK, b"\xEE")
        call(kern["HibSuspend"], t=25)
        u.boot()
        time.sleep(25)
        check("the same split (reu=5): resumed, its RAM", (first(), u.read(MARK, 1)[0]), (176, 0xEE))
        check("the file used once: gone", size("HIBERNAT.BIN"), None)
    finally:
        u.stop()                                    # (first: a running GeoUltra
        put("SETTINGS.INI", ini)                    # would save over them)
        put("HIBERNAT.OLD", keep_old)
        put("HIBERNAT.BIN", keep)
    print("hibsplitu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
