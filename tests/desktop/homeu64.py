#!/usr/bin/env python3
"""The home device on the U64 ([system] home=, mount.s HomeDev and
overlay module 166; the user's decision of 2026-12-17). home=sd while the
SD card has no GEOULTRA folder: the start stays on the first device with
one (/USB0), reads its SETTINGS.INI and mounts its MOUNTS.INI as before;
no "No GEOULTRA folder" question. (The switch itself needs a second
GEOULTRA folder: a hand test, docs/design/HANDTESTS.md.)
The user's SETTINGS.INI, MOUNTS.INI, RECENT.INI and HIBERNAT.BIN are kept
first and put back byte for byte. Screen: build/harness/desktop/home-*.png.
Usage: tests/desktop/homeu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
from feu64 import U64  # noqa: E402
import apprun  # noqa: E402

HOME = "/USB0/GEOULTRA/"
KEEP = ("SETTINGS.INI", "MOUNTS.INI", "RECENT.INI", "HIBERNAT.BIN")
OUT = os.path.join(ROOT, "build", "harness", "desktop")
DRIVE_TYPE = 0x848E                     # driveType, drives A-D
GU_NO_HOME = 0xC0E9


def with_home(ini, value):
    """ini with home=value in its [system] section (made when missing)."""
    line = b"home=" + value + b"\r\n"
    i = ini.lower().find(b"[system]")
    if i < 0:
        return b"[system]\r\n" + line + ini
    j = ini.find(b"\n", i) + 1
    return ini[:j] + line + ini[j:]


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    desk = open(os.path.join(ROOT, "build", "desktop", "desktop.bin"), "rb").read()[:32]
    u = U64()
    ok = True
    os.makedirs(OUT, exist_ok=True)

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    def ftp():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        return f

    def fetch(name):
        out = io.BytesIO()
        try:
            f = ftp()
            f.retrbinary("RETR " + HOME + name, out.write)
            f.quit()
        except ftplib.error_perm:
            return None
        return out.getvalue()

    def store(name, data):
        f = ftp()
        if data is None:
            try:
                f.delete(HOME + name)
            except ftplib.error_perm:
                pass
        else:
            f.storbinary("STOR " + HOME + name, io.BytesIO(data))
        f.quit()

    kept = {n: fetch(n) for n in KEEP}
    try:
        store("HIBERNAT.BIN", None)
        u.boot(crt)                             # the user's settings: drives as they are
        time.sleep(25)
        want = bytes(u.read(DRIVE_TYPE, 4))
        check("without home=: the desktop runs", bytes(u.read(0x0400, 32)) == desk, True)
        store("SETTINGS.INI", with_home(kept["SETTINGS.INI"] or b"", b"sd"))
        store("HIBERNAT.BIN", None)
        u.boot(crt)
        time.sleep(25)
        apprun.render(u.read(0xA000, 0x1F40), u.read(0x8C00, 0x3E8), os.path.join(OUT, "home-sd.png"))
        check("home=sd, no folder there: the desktop runs", bytes(u.read(0x0400, 32)) == desk, True)
        check("no question asked (guNoHome 0)", u.read(GU_NO_HOME, 1)[0], 0)
        check("the same drives mounted (from /USB0's MOUNTS.INI)", bytes(u.read(DRIVE_TYPE, 4)), want)
        check("a drive there at all", any(want), True)
    finally:
        for n, data in kept.items():
            store(n, data)
        check("the user's files back", {n: fetch(n) for n in KEEP} == kept, True)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
