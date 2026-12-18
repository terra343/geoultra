#!/usr/bin/env python3
"""The home device's switch on the U64 ([system] home=, overlay module
166, mount.s HomeSwitch; #74), with a GEOULTRA folder on /USB0 and one on
the SD card (the user's hand test of 2026-12-18: the SD card's folder
kept for it). After each start the kernal's home path (FE_HOME) shows
where it went:
- /USB0 home=sd, the SD's without home=: the SD card;
- /USB0 home=sd, the SD's home=usb0 (Settings' "usb0" chosen there): back
  to /USB0 (before the fix it stayed on the SD card);
- /USB0 home=sd, the SD's home=first: back to /USB0;
- /USB0 without home=: /USB0.
Both folders' SETTINGS.INI, MOUNTS.INI and HIBERNAT.BIN are kept first
and put back byte for byte. Stops without an SD card GEOULTRA folder.
Usage: tests/desktop/homeswu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64, BUF  # noqa: E402

DIRS = ("/USB0/GEOULTRA/", "/SD/GEOULTRA/")
KEEP = ("SETTINGS.INI", "MOUNTS.INI", "HIBERNAT.BIN")
FE_HOME = 26


def with_home(ini, value):
    """ini without its home= lines, with home=value in [system] (none:
    without)."""
    lines = [ln for ln in (ini or b"").split(b"\r\n") if not ln.lower().startswith(b"home=")]
    ini = b"\r\n".join(lines)
    if value is None:
        return ini
    line = b"home=" + value + b"\r\n"
    i = ini.lower().find(b"[system]")
    if i < 0:
        return b"[system]\r\n" + line + ini
    j = ini.find(b"\n", i) + 1
    return ini[:j] + line + ini[j:]


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    u = U64()
    ok = True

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

    def fetch(path):
        out = io.BytesIO()
        try:
            f = ftp()
            f.retrbinary("RETR " + path, out.write)
            f.quit()
        except ftplib.error_perm:
            return None
        return out.getvalue()

    def store(path, data):
        f = ftp()
        if data is None:
            try:
                f.delete(path)
            except ftplib.error_perm:
                pass
        else:
            f.storbinary("STOR " + path, io.BytesIO(data))
        f.quit()

    if fetch(DIRS[1] + "SETTINGS.INI") is None:
        sys.exit("stopped: no /SD/GEOULTRA/SETTINGS.INI (this test needs a GEOULTRA folder on the SD card)")
    kept = {d + n: fetch(d + n) for d in DIRS for n in KEEP}

    def start(usb, sd):
        store(DIRS[0] + "SETTINGS.INI", with_home(kept[DIRS[0] + "SETTINGS.INI"], usb))
        store(DIRS[1] + "SETTINGS.INI", with_home(kept[DIRS[1] + "SETTINGS.INI"], sd))
        for d in DIRS:
            store(d + "HIBERNAT.BIN", None)
        u.boot(crt)
        time.sleep(25)
        u.fe(FE_HOME, r1=BUF)
        return bytes(u.read(BUF, 32)).split(b"\0")[0].decode("latin1").upper()

    try:
        check("/USB0 home=sd, the SD's without home=: the SD card", start(b"sd", None), DIRS[1])
        check("/USB0 home=sd, the SD's home=usb0: back to /USB0 (#74)", start(b"sd", b"usb0"), DIRS[0])
        check("/USB0 home=sd, the SD's home=first: back to /USB0", start(b"sd", b"first"), DIRS[0])
        check("/USB0 without home=: /USB0", start(None, b"usb0"), DIRS[0])
    finally:
        u.boot()
        time.sleep(5)
        for path, data in kept.items():
            store(path, data)
        check("the user's files back", {p: fetch(p) for p in kept} == kept, True)
    print("homeswu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
