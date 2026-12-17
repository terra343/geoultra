#!/usr/bin/env python3
"""GeoUltra on the U64: the desktop sets the Ultimate's printer up for the
printer chosen (src/desktop/prnult.s, PrnUlt, called at the desktop's
start from side.s SideLoad; in the desktop's overlay 9 since 2026-12-16,
when the status count of issue #65 took its room in overlay 6).

The user's SETTINGS.INI names the printer (printer=); this test needs GU
Epson FX-80 or GU Commodore MPS there and leaves the file alone. The
Ultimate's printer settings are set to the other emulation, the IEC
printer off and another output file (in its memory only), GeoUltra is
booted, and the desktop must have set the matching emulation, the
printer on at bus 4 and the output file home + "print/epson" or
"print/mps". The Ultimate's printer and SoftIEC settings are put back
and GeoUltra stopped (the Cartridge setting as it was) at the end.
HIBERNAT.BIN is set aside and put back, so the desktop starts afresh.
Usage: tests/print/prnultu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import json
import os
import sys
import time
import urllib.parse

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

HOME = "/USB0/GEOULTRA/"
CFG = "Printer Settings"
SOFTIEC = "SoftIEC Drive Settings"
DRIVERS = {"GU Epson FX-80": ("Epson FX-80/JX-80", "Commodore MPS", "epson"),
           "GU Commodore MPS": ("Commodore MPS", "Epson FX-80/JX-80", "mps")}


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    u = U64()
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title,
                             got if good else "%s, expected %s" % (got, want)), flush=True)

    def setting(key, value, cat=CFG):
        u._req("PUT", "%s/configs/%s/%s?value=%s" % (u.rest, urllib.parse.quote(cat), urllib.parse.quote(key),
                                                    urllib.parse.quote(str(value))))

    def config(cat):
        return json.loads(u._req("GET", "%s/configs/%s" % (u.rest, urllib.parse.quote(cat))))[cat]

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

    ini = get(HOME + "SETTINGS.INI") or b""
    printer = None
    for line in ini.decode("latin1").splitlines():
        if line.strip().lower().startswith("printer="):
            printer = line.split("=", 1)[1].strip()
    if printer not in DRIVERS:
        sys.exit("prnultu64: SETTINGS.INI's printer= is %r, the test needs GU Epson FX-80 or "
                 "GU Commodore MPS" % printer)
    want_emu, other_emu, base = DRIVERS[printer]
    before = config(CFG)
    soft = config(SOFTIEC)
    hib = get(HOME + "HIBERNAT.BIN")
    try:
        setting("Emulation", other_emu)
        setting("IEC printer", "Disabled")
        setting("Output file", HOME + "test/prnult-none")
        f = ftp()
        try:
            f.delete(HOME + "HIBERNAT.BIN")
        except ftplib.error_perm:
            pass
        f.quit()
        u.boot(crt)
        time.sleep(30)
        now = config(CFG)
        check("the emulation for %s" % printer, now.get("Emulation"), want_emu)
        check("the IEC printer on", now.get("IEC printer"), "Enabled")
        check("at bus 4", str(now.get("Bus ID")), "4")
        check("the output file in the print folder",
              str(now.get("Output file")).lower(), (HOME + "print/" + base).lower())
        check("the SoftIEC drive on", config(SOFTIEC).get("IEC Drive"), "Enabled")
    finally:
        u.stop()
        for key, value in before.items():
            if config(CFG).get(key) != value:
                setting(key, value)
        for key in ("IEC Drive",):
            if config(SOFTIEC).get(key) != soft[key]:
                setting(key, soft[key], SOFTIEC)
        if hib is not None:
            f = ftp()
            f.storbinary("STOR " + HOME + "HIBERNAT.BIN", io.BytesIO(hib))
            f.quit()
        check("the Ultimate's printer settings back", config(CFG), before)
        check("its SoftIEC settings back", config(SOFTIEC), soft)
    print("prnultu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
