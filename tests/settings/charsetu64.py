#!/usr/bin/env python3
"""GeoUltra on the U64: SETTINGS.INI's [system] charset=de read at the cold
start (mount.s; #32): nationality ($C010) = 1 with the key, 0 without it,
and the system font German (module 140; its header, read under I/O by
the Ultimate's DMA while GEOS runs with all RAM) or English.
The user's SETTINGS.INI and HIBERNAT.BIN are set aside first and put back
at the end (compared).
Usage: tests/settings/charsetu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

HOME = "/USB0/GEOULTRA"
NATIONALITY = 0xC010


def system_font():
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        if p[2] == ".SystemFont":
            return int(p[1], 16)


def with_charset(ini):
    """The INI text with charset=de in [system] (the section made when
    missing), any charset= line replaced."""
    lines = [l for l in ini.split(b"\r\n") if not l.lower().startswith(b"charset=")]
    for i, l in enumerate(lines):
        if l.strip().lower() == b"[system]":
            lines.insert(i + 1, b"charset=de")
            return b"\r\n".join(lines)
    text = b"\r\n".join(lines)
    if text and not text.endswith(b"\r\n"):
        text += b"\r\n"
    return text + b"[system]\r\ncharset=de\r\n"


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    u = U64()
    ok = True

    font = system_font()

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

    ini = get(HOME + "/SETTINGS.INI")
    hib = get(HOME + "/HIBERNAT.BIN")
    try:
        if hib is not None:
            delete(HOME + "/HIBERNAT.BIN")
        put(HOME + "/SETTINGS.INI", with_charset(ini or b""))
        u.boot(crt)
        time.sleep(20)
        check("charset=de: nationality ($C010) = 1", u.read(NATIONALITY, 1)[0], 1)
        check("charset=de: the German system font (set width 61)",
              u.read(font, 4).hex(), "063d0009")
        delete(HOME + "/HIBERNAT.BIN")                  # (no resume of this session)
        if ini is not None:
            put(HOME + "/SETTINGS.INI", ini)
        else:
            delete(HOME + "/SETTINGS.INI")
        u.boot(crt)
        time.sleep(20)
        check("no charset= key: nationality = 0", u.read(NATIONALITY, 1)[0], 0)
        check("no charset= key: the English system font (set width 60)",
              u.read(font, 4).hex(), "063c0009")
    finally:
        delete(HOME + "/HIBERNAT.BIN")
        if ini is not None:
            put(HOME + "/SETTINGS.INI", ini)
        else:
            delete(HOME + "/SETTINGS.INI")
        if hib is not None:
            put(HOME + "/HIBERNAT.BIN", hib)
        check("SETTINGS.INI as it was", get(HOME + "/SETTINGS.INI") == ini, True)
    print("charsetu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
