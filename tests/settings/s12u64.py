#!/usr/bin/env python3
"""SETTINGS.INI robustness on the U64 (issues #23 and #24; the user's
decision of 2026-12-10: SETTINGS.INI is, next to HIBERNAT.BIN, the file
an upgrade can trip over). GeoUltra started from the .crt (as the user
starts it) with each of a set of SETTINGS.INI files a real stick could
hold: Beta 1's and Beta 2's layout, unknown keys and sections (a newer
version's, a format number from the future), wrong values, LF-only and
CR-only line ends, an empty file, a very long line, garbage bytes, a file
larger than the desktop reads, a save stopped before its last step (only
SETTINGS.TMP there, #92: it takes SETTINGS.INI's place). Each must give a working system: the
desktop runs, the interrupt ticks, the pointer is on and keys are taken
(#23: no pointer, no keys), gush starts, and (a second start) GU
Settings, which reads every key; afterwards the file still holds
its unknown lines, with version= and [geoultra] format=1 (issue #24).
The user's SETTINGS.INI, MOUNTS.INI, RECENT.INI, HIBERNAT.BIN and the
Cartridge setting are kept first and put back (a copy on the PC too).
Usage: tests/settings/s12u64.py [build/geoultra64.crt]
"""
import ftplib
import io
import json
import os
import sys
import time
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
import apprun  # noqa: E402

HOME = "/USB0/GEOULTRA/"
CRT = HOME + "test/gutest.crt"
KEEP = ("SETTINGS.INI", "SETTINGS.TMP", "MOUNTS.INI", "RECENT.INI", "HIBERNAT.BIN")
OUT = os.path.join(ROOT, "build", "harness", "settings")
CART = "/v1/configs/C64%20and%20Cartridge%20Settings/Cartridge"
FE_RUNSYS = 22
KEY_DOWN = 17


def version():
    v = {}
    for line in open(os.path.join(ROOT, "Makefile")):
        for key in ("VERSION_MAJOR", "VERSION_MINOR", "VERSION_PATCH"):
            if line.startswith(key) and "=" in line:
                v[key] = line.split("=", 1)[1].strip()
    return "%s.%s.%s" % (v["VERSION_MAJOR"], v["VERSION_MINOR"], v["VERSION_PATCH"])


def crlf(text):
    return text.replace("\n", "\r\n").encode("latin1")


BETA1 = """[desktop]
theme=GeoUltra
view=list
clock=24
[system]
pointer=0
hibernate=30
[time]
offset=3600
summer=eu
ntp=pool.ntp.org
[favourites]
/b
"""
BETA2 = BETA1.replace("[system]\n", "[system]\nversion=0.9.0\nturbo=15\n") + "[print]\nfastbus=on\n"
                                    # (an older version than this build's: the
                                    # upgrade pass runs and stamps the file)
UNKNOWN = BETA2 + "[mystery]\nfrom=the future\ncolour=ultraviolet\n[geoultra]\nformat=7\n" \
    "[desktop]\nwobble=3\n"
BAD = """[desktop]
theme=No Such Theme
view=sideways
clock=99
toolbar=huge
panes=9
sort=random
[system]
pointer=200
hibernate=-5
turbo=99
tasks=0
charset=klingon
y2k=maybe
[time]
offset=abc
summer=mars
adjust=999999999
"""
LONG = "[desktop]\ntheme=" + "x" * 300 + "\n[" + "s" * 200 + "]\nkey=" + "v" * 250 + "\n" + BETA1
GARBAGE = bytes((i * 151 + 7) & 0xFF for i in range(700))
BIG = ("; a comment line to fill the file past what the desktop reads\n" * 60) + BETA1

VARIANTS = [
    ("beta1", crlf(BETA1), ["ntp=pool.ntp.org"]),
    ("beta2", crlf(BETA2), ["fastbus=on"]),
    ("unknown", crlf(UNKNOWN), ["[mystery]", "colour=ultraviolet", "wobble=3"]),
    ("bad values", crlf(BAD), ["view=sideways", "charset=klingon"]),
    ("LF only", BETA2.encode("latin1"), ["fastbus=on"]),
    ("CR only", BETA2.replace("\n", "\r").encode("latin1"), ["fastbus=on"]),
    ("missing", None, []),
    ("save cut short", None, ["ntp=pool.ntp.org", "fastbus=on"]),  # (#92: only SETTINGS.TMP is there)
    ("empty", b"\r\n", []),
    ("long lines", crlf(LONG), []),
    ("long theme", crlf("[desktop]\ntheme=" + "x" * 300 + "\n" + BETA1), []),
    ("long section", crlf("[" + "s" * 200 + "]\nkey=1\n" + BETA1), []),
    ("long value", crlf("[other]\nkey=" + "v" * 250 + "\n" + BETA1), []),
    ("garbage", GARBAGE, []),
    ("larger than read", crlf(BIG), []),
]


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    desk = open(os.path.join(ROOT, "build", "desktop", "desktop.bin"), "rb").read()[:32]
    gush = open(os.path.join(ROOT, "build", "gush", "gush.bin"), "rb").read()[:32]
    sett = open(os.path.join(ROOT, "build", "settings", "settings.bin"), "rb").read()[:32]
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    u = U64()
    base = "http://%s" % u.ip
    ok = True
    os.makedirs(OUT, exist_ok=True)
    want_ver = "version=" + version()

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    def rest(method, path):
        for again in range(5):                              # (the U64 may not answer
            try:                                            # for a moment: a run broke
                req = urllib.request.Request(base + path, method=method)    # off, 2026-12-23)
                with urllib.request.urlopen(req, timeout=30) as r:
                    return r.read()
            except OSError:
                if again == 4:
                    raise
                time.sleep(10)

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

    def byte(name):
        return u.read(kern[name], 1)[0]

    def start():
        rest("PUT", "/v1/runners:run_crt?file=" + urllib.parse.quote(CRT))
        for _ in range(30):                                 # (up to 60 s)
            time.sleep(2)
            if bytes(u.read(0x0400, 32)) == desk:
                time.sleep(4)
                return True
        return False

    cart = json.loads(rest("GET", CART))["C64 and Cartridge Settings"]["Cartridge"]["current"]
    kept = {n: fetch(n) for n in KEEP}
    safe = os.path.join(OUT, "s12-kept")                    # (a copy on the PC too,
    os.makedirs(safe, exist_ok=True)                        # should the test break off)
    for n, d in kept.items():
        if d is not None:
            open(os.path.join(safe, n), "wb").write(d)
    open(os.path.join(safe, "Cartridge"), "w").write(cart)
    try:
        store(HOME + "HIBERNAT.BIN", None)
        store(CRT, open(crt, "rb").read())
        rest("PUT", CART + "?value=")                       # (no cartridge set)
        only = os.environ.get("S12_ONLY")                   # (only these, comma between)
        for name, data, keep in VARIANTS:
            if only and name not in only.split(","):
                continue
            store(HOME + "SETTINGS.INI", None)              # (the Ultimate's FTP
            if data is not None:                            # keeps an old file on an
                store(HOME + "SETTINGS.INI", data)          # empty upload)
            store(HOME + "SETTINGS.TMP", crlf(BETA2) if name == "save cut short" else None)
            store(HOME + "HIBERNAT.BIN", None)
            up = start()
            check("%s: the desktop runs" % name, up, True)
            if not up:
                apprun.render(u.read(0xA000, 0x1F40), u.read(0x8C00, 0x3E8),
                              os.path.join(OUT, "s12-%s.png" % name.replace(" ", "-")))
                print("  $0400: %s" % bytes(u.read(0x0400, 16)).hex(), flush=True)
                print("  $4E00: %s" % bytes(u.read(0x4E00, 64)).hex(), flush=True)
                f1 = byte("frameCount")
                time.sleep(1)
                print("  GU %s, frames %d -> %d, appMain %s" % (bytes(u.read(0xC0E0, 2)), f1, byte("frameCount"),
                      bytes(u.read(0x849B, 2)).hex()), flush=True)
                continue
            f1 = byte("frameCount")
            time.sleep(1)
            check("%s: the interrupt ticks" % name, byte("frameCount") != f1, True)
            check("%s: the pointer on" % name, u.read(0xD015, 1)[0] & 1, 1)
            head = byte("qHead")
            u.write(kern["keyQueue"] + head, bytes([KEY_DOWN]))
            u.write(kern["qHead"], bytes([(head + 1) & 15]))
            u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x80]))
            time.sleep(2)
            check("%s: a key taken" % name, byte("qTail") == byte("qHead"), True)
            text = (fetch("SETTINGS.INI") or b"").decode("latin1")
            lines = [ln.strip() for ln in text.replace("\r", "\n").split("\n")]
            if name not in ("larger than read", "missing"):  # (not read: not written)
                fmt = "format=7" if name == "unknown" else "format=1"   # (a newer one's: kept)
                check("%s: version= and %s" % (name, fmt),
                      (want_ver in lines, "[geoultra]" in lines and fmt in lines), (True, True))
            check("%s: its own lines kept" % name, [k for k in keep if k not in lines], [])
            try:
                u.fe(FE_RUNSYS, s0="gush", timeout=4)       # (no return: started)
            except TimeoutError:
                pass
            time.sleep(8)
            check("%s: gush starts" % name, bytes(u.read(0x0400, 32)) == gush, True)
            if not start():                                 # again, for Settings
                check("%s: the desktop again" % name, False, True)
                continue
            try:
                u.fe(FE_RUNSYS, s0="GU Settings", timeout=4)
            except TimeoutError:
                pass
            for _ in range(15):                             # (up to 30 s: without a
                time.sleep(2)                               # file it takes longer)
                if bytes(u.read(0x0400, 32)) == sett:
                    break
            time.sleep(2)
            f1 = byte("frameCount")
            time.sleep(1)
            got = (bytes(u.read(0x0400, 32)) == sett, byte("frameCount") != f1)
            check("%s: Settings starts and runs" % name, got, (True, True))
            if got != (True, True):
                apprun.render(u.read(0xA000, 0x1F40), u.read(0x8C00, 0x3E8),
                              os.path.join(OUT, "s12-%s-settings.png" % name.replace(" ", "-")))
                print("  $0400: %s" % bytes(u.read(0x0400, 16)).hex(), flush=True)
            open(os.path.join(OUT, "s12-%s.ini" % name.replace(" ", "-")), "w").write(text)
    finally:
        for n, d in kept.items():                           # the user's files back
            store(HOME + n, d)
        store(CRT, None)
        rest("PUT", CART + "?value=" + urllib.parse.quote(cart))
        rest("PUT", "/v1/machine:reboot")
        time.sleep(12)
        for n, d in kept.items():                           # (a GeoUltra still
            store(HOME + n, d)                              # running may have
                                                            # written its own)
        for n, d in kept.items():                           # read back: HIBERNAT.BIN was
            for _ in range(3):                              # missing after a run that
                if fetch(n) == d:                           # broke off (2026-12-23)
                    break
                time.sleep(10)
                store(HOME + n, d)
            check("%s put back" % n, fetch(n) == d, True)
    print("s12u64: all passed" if ok else "s12u64: FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
