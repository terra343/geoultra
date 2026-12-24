#!/usr/bin/env python3
"""GeoUltra on the U64: SETTINGS.INI's [system] language=, dates= and
decimal= read at the cold start (mount.s SysKeys, module 171; #33) into the
info block ($C0ED-$C0EF), the German letters in the system font
(gettext.s LangFont) and the desktop in German; unknown values and no keys:
the defaults. With charset=de as well: the letters in that font. Screens:
build/harness/langu64-*.png (the Ultimate's video stream).
The user's SETTINGS.INI and HIBERNAT.BIN are set aside first and put back
at the end (compared).
Usage: tests/settings/langu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for part in (("tests", "engine"), ("tools",), ("tools", "fonts")):
    sys.path.insert(0, os.path.join(ROOT, *part))
from feu64 import U64  # noqa: E402
import letters  # noqa: E402
import localcfg  # noqa: E402
import mkfont  # noqa: E402

HOME = "/USB0/GEOULTRA"
NATIONALITY, LANG = 0xC010, 0xC0ED
KEYS = (b"charset", b"language", b"dates", b"decimal")
EN, DE = mkfont.build(letters.EN), mkfont.build(letters.WithLetters(letters.EN, "de"))
DIN = mkfont.build(letters.WithLetters(letters.DE, "de"))


def with_keys(ini, new):
    """The INI text with NEW's lines in [system], other lines for KEYS out."""
    lines = [l for l in ini.split(b"\r\n") if l.partition(b"=")[0].strip().lower() not in KEYS]
    at = next((i for i, l in enumerate(lines) if l.strip().lower() == b"[system]"), None)
    if at is None:
        lines[:0], at = [b"[system]"], 0
    lines[at + 1:at + 1] = new
    return b"\r\n".join(lines)


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    u = U64()
    ok = True
    font = next(int(p[1], 16) for p in map(str.split, open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")))
                if p[2] == ".SystemFont")

    def check(title, got, want):
        nonlocal ok
        ok = ok and got == want
        print("%s %s: %s" % ("pass" if got == want else "FAIL", title,
                             got if got == want else "%s, expected %s" % (got, want)), flush=True)

    def ftp(verb, path, data=None):
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        out = io.BytesIO()
        try:
            if verb == "get":
                f.retrbinary("RETR " + path, out.write)
            elif verb == "put":
                f.storbinary("STOR " + path, io.BytesIO(data))
            else:
                f.delete(path)
        except ftplib.error_perm:
            out = None
        f.quit()
        return out and out.getvalue()

    def shot(name):
        out = os.path.join(ROOT, "build", "harness", "langu64-%s.png" % name)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run([sys.executable, os.path.join(localcfg.GEOUTOOLS, "tests", "e2e", "shot.py"), out],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    ini, hib = ftp("get", HOME + "/SETTINGS.INI"), ftp("get", HOME + "/HIBERNAT.BIN")
    try:
        for name, new, nat, want, image in (
                ("de", [b"language=de", b"dates=dot", b"decimal=comma"], 0, [10, 1, ord(",")], DE),
                ("din", [b"Decimal=Comma", b"charset=de", b"LANGUAGE=DE", b"dates=us"], 1, [10, 3, ord(",")], DIN),
                ("unknown", [b"language=xx", b"dates=", b"decimal=point"], 0, [9, 0, ord(".")], EN),
                ("none", [], 0, [9, 0, ord(".")], EN)):
            ftp("del", HOME + "/HIBERNAT.BIN")                      # (no resume)
            ftp("put", HOME + "/SETTINGS.INI", with_keys(ini or b"", new))
            u.boot(crt)
            time.sleep(20)
            check("%s: language, dates, decimal" % name, list(u.read(LANG, 3)), want)
            check("%s: the programs' character set" % name, u.read(NATIONALITY, 1)[0], nat)
            for _ in range(40):                 # (RAM under I/O: now and then the
                got = bytes(u.read(font, len(image)))   # chips are read: until a font
                if got[0] == 6 and got[2:4] == b"\0\x09":  # header comes, twice the same
                    if got == bytes(u.read(font, len(image))):
                        break
                time.sleep(0.1)
            check("%s: the system font (%d bytes)" % (name, len(image)),
                  [i for i in range(len(image)) if got[i] != image[i]][:8], [])
            shot(name)
    finally:
        ftp("del", HOME + "/HIBERNAT.BIN")
        if ini is not None:
            ftp("put", HOME + "/SETTINGS.INI", ini)
        else:
            ftp("del", HOME + "/SETTINGS.INI")
        if hib is not None:
            ftp("put", HOME + "/HIBERNAT.BIN", hib)
        check("SETTINGS.INI as it was", ftp("get", HOME + "/SETTINGS.INI") == ini, True)
    print("langu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
