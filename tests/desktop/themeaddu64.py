#!/usr/bin/env python3
"""A built-in theme added in an update reaches an existing THEMES folder
(themefile.s AddNew; the Wheels theme, the user's decision of
2026-12-17): GEOULTRA/THEMES as the user has it (without Wheels.ini: it
is set aside first when there); after a boot of this build the desktop
has written Wheels.ini (name=Wheels, its black border, its blue on white
menu bar); the other files untouched. Afterwards THEMES as it was
(Wheels.ini removed or put back) and HIBERNAT.BIN as it was.
Usage: tests/desktop/themeaddu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

HOME = "/USB0/GEOULTRA/"
THEMES = HOME + "THEMES/"
WHEELS = "Wheels.ini"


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

    def listing():
        f = ftp()
        names = sorted(f.nlst(THEMES))
        f.quit()
        return [os.path.basename(n) for n in names]

    before = listing()
    others = {n: fetch(THEMES + n) for n in before if n.lower() != WHEELS.lower()}
    kept_wheels = fetch(THEMES + WHEELS)
    hib = fetch(HOME + "HIBERNAT.BIN")
    try:
        store(THEMES + WHEELS, None)
        store(HOME + "HIBERNAT.BIN", None)
        check("THEMES there, without Wheels.ini", (len(others) > 0, WHEELS in listing()), (True, False))
        u.boot(crt)
        time.sleep(25)
        text = fetch(THEMES + WHEELS) or b""
        check("Wheels.ini written at the start", text != b"", True)
        check("its name", b"name=Wheels" in text, True)
        check("its black border", b"border=black" in text, True)
        check("its menu bar blue on white", b"blue on white" in text, True)
        check("the other theme files untouched", {n: fetch(THEMES + n) for n in others} == others, True)
    finally:
        store(THEMES + WHEELS, kept_wheels)
        store(HOME + "HIBERNAT.BIN", hib)
        check("THEMES as before", listing() == before, True)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
