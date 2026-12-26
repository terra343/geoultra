#!/usr/bin/env python3
"""An upgrade from the previous release on the U64 (issues #23 and #24;
the user's decision of 2026-12-10: a round trip before every Beta and
release). The previous release's cartridge (BETA_CRT; Beta 2, 0.9.1,
from its GitHub release) runs with a Beta 2 SETTINGS.INI and a MOUNTS.INI
of test images, its session hibernated (geos > GeoUltra > hibernate now);
then this build's cartridge runs on the same files, as a user who only
replaced the .crt: the desktop runs, the pointer is on and keys are
taken, the old session set aside as HIBERNAT.OLD (another build) and
noted, "GeoUltra was updated" from 0.9.1 (oldVer), the drives mounted as
MOUNTS.INI says, SETTINGS.INI keeps its lines and gets version= and
[geoultra] format=1, MOUNTS.INI its format=1 once written again.
The user's SETTINGS.INI, MOUNTS.INI, RECENT.INI, HIBERNAT.BIN and
HIBERNAT.OLD and the Cartridge setting are kept first and put back.
Usage: tests/desktop/d55u64.py [build/geoultra64.crt] [beta2.crt]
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

HOME = "/USB0/GEOULTRA/"
TEST = HOME + "test/"
CRT, OLD_CRT = TEST + "gutest.crt", TEST + "guold.crt"
KEEP = ("SETTINGS.INI", "MOUNTS.INI", "RECENT.INI", "HIBERNAT.BIN", "HIBERNAT.OLD")
OUT = os.path.join(ROOT, "build", "harness", "desktop")
CART = "/v1/configs/C64%20and%20Cartridge%20Settings/Cartridge"
FE_MOUNTINFO, FE_MOUNT = 23, 17
MENU_BOTTOM, ROW, HIBERNATE = 14, 14, 5             # (d37u64: geos > GeoUltra's items)
OK_XY = (64 + 17 * 8 + 20, 32 + 72 + 8)
KEY_DOWN = 17
SETTINGS = ("[desktop]\r\ntheme=GeoUltra\r\nview=list\r\n[system]\r\nversion=0.9.1\r\npointer=0\r\n"
            "hibernate=30\r\n[time]\r\noffset=3600\r\nntp=pool.ntp.org\r\n[favourites]\r\n/b\r\n")
MOUNTS = "[drives]\r\nA=/USB0/GEOULTRA/test/GEOS64.D81\r\nB=/USB0/GEOULTRA/test/prgtest.d64\r\n"


def version():
    v = {}
    for line in open(os.path.join(ROOT, "Makefile")):
        for key in ("VERSION_MAJOR", "VERSION_MINOR", "VERSION_PATCH"):
            if line.startswith(key) and "=" in line:
                v[key] = line.split("=", 1)[1].strip()
    return "%s.%s.%s" % (v["VERSION_MAJOR"], v["VERSION_MINOR"], v["VERSION_PATCH"])


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    old = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("BETA_CRT", "")
    if not old or not os.path.exists(old):
        raise SystemExit("d55u64: the previous release's .crt needed (argument 2 or BETA_CRT)")
    desk = open(os.path.join(ROOT, "build", "desktop", "desktop.bin"), "rb").read()[:32]
    k, kern = {}, {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    u = U64()
    base = "http://%s" % u.ip
    ok = True
    os.makedirs(OUT, exist_ok=True)

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    def rest(method, path):
        req = urllib.request.Request(base + path, method=method)
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.read()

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

    def press(x, y, t=2):
        u.write(0x3A, bytes([x & 0xFF, x >> 8, y]))
        u.write(0x8505, b"\x00")
        u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))
        time.sleep(0.5)
        u.write(0x8505, b"\x80")
        time.sleep(t)

    def lines(data):
        return [ln.strip() for ln in (data or b"").decode("latin1").replace("\r", "\n").split("\n")]

    def gu_up(secs=60, ours=True):
        """GeoUltra's kernal running (its info block's "GU"; for this build
        the interrupt ticking too: frameCount is this build's address)."""
        for _ in range(secs // 2):
            time.sleep(2)
            if bytes(u.read(0xC0E0, 2)) == b"GU":
                if not ours:
                    time.sleep(20)
                    return True
                f1 = u.read(kern["frameCount"], 1)[0]
                time.sleep(1)
                if u.read(kern["frameCount"], 1)[0] != f1:
                    time.sleep(8)
                    return True
        return False

    cart = json.loads(rest("GET", CART))["C64 and Cartridge Settings"]["Cartridge"]["current"]
    kept = {n: fetch(n) for n in KEEP}
    safe = os.path.join(OUT, "d55-kept")
    os.makedirs(safe, exist_ok=True)
    for n, d in kept.items():
        if d is not None:
            open(os.path.join(safe, n), "wb").write(d)
    open(os.path.join(safe, "Cartridge"), "w").write(cart)
    try:
        for n in ("HIBERNAT.BIN", "HIBERNAT.OLD", "RECENT.INI"):
            store(HOME + n, None)
        store(HOME + "SETTINGS.INI", SETTINGS.encode("latin1"))
        store(HOME + "MOUNTS.INI", MOUNTS.encode("latin1"))
        store(CRT, open(crt, "rb").read())
        store(OLD_CRT, open(old, "rb").read())
        rest("PUT", CART + "?value=")                       # (no cartridge set)
        u.require_test_drives("AB")

        # the previous release: its session hibernated
        rest("PUT", "/v1/runners:run_crt?file=" + urllib.parse.quote(OLD_CRT))
        check("the previous release runs", gu_up(ours=False), True)
        old_ver = bytes(u.read(0xC0E2, 2))
        print("previous release: %d.%d" % (old_ver[0], old_ver[1]))
        press(*OK_XY, 5)                                    # (its first start's "GeoUltra was updated" box)
        top = bytes(u.read(0xA000 + 320 * 3, 8))            # (card row 3, column 0 closed)
        for _ in range(3):                                  # geos > GeoUltra > hibernate
            press(12, 5)                                    # now (d37u64's way; Beta 2's
            if bytes(u.read(0xA000 + 320 * 3, 8)) != top:   # menu has the same places)
                break
        press(30, MENU_BOTTOM + 7)
        press(120, MENU_BOTTOM + HIBERNATE * ROW + 7, 35)
        press(*OK_XY, 3)
        check("its session hibernated: HIBERNAT.BIN", (fetch("HIBERNAT.BIN") or b"") != b"", True)

        # this build on the same files
        rest("PUT", "/v1/runners:run_crt?file=" + urllib.parse.quote(CRT))
        up = gu_up(80)
        check("this build: the kernal runs", up, True)
        for _ in range(20):
            if bytes(u.read(0x0400, 32)) == desk:
                break
            time.sleep(2)
        check("the desktop runs", bytes(u.read(0x0400, 32)) == desk, True)
        check("the pointer on", u.read(0xD015, 1)[0] & 1, 1)
        head = u.read(kern["qHead"], 1)[0]
        u.write(kern["keyQueue"] + head, bytes([KEY_DOWN]))
        u.write(kern["qHead"], bytes([(head + 1) & 15]))
        u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x80]))
        time.sleep(2)
        check("a key taken", u.read(kern["qTail"], 1)[0] == u.read(kern["qHead"], 1)[0], True)
        check("the old session set aside: HIBERNAT.OLD, no HIBERNAT.BIN",
              ((fetch("HIBERNAT.OLD") or b"") != b"", fetch("HIBERNAT.BIN") in (None, b"")), (True, True))
        ov = bytes(u.read(k["oldVer"], 8)).split(b"\0")[0].decode("latin1")
        if version() != "0.9.1":                            # (a build still numbered
            want = os.environ.get("OLD_VERSION", "0.9.1")   # 0.9.1: no note; Beta 5: 0.9.4)
            check("\"GeoUltra was updated\" from " + want, ov, want)
        for letter, image in (("a", "GEOS64.D81"), ("b", "prgtest.d64")):
            x, _, _ = u.fe(FE_MOUNTINFO, s0="/" + letter, r1=0x5200)
            got = bytes(u.read(0x5200, 64)).split(b"\0")[0].decode("latin1")
            check("drive %s as MOUNTS.INI says" % letter, (x, got.lower().endswith(image.lower())), (0, True))
        sl = lines(fetch("SETTINGS.INI"))
        check("SETTINGS.INI: its lines kept", [x for x in ("ntp=pool.ntp.org", "hibernate=30", "/b") if x not in sl], [])
        if version() != "0.9.1":                            # (stamped with the
            check("SETTINGS.INI: version= and [geoultra] format=1",   # version's change)
                  ("version=" + version() in sl, "[geoultra]" in sl and "format=1" in sl), (True, True))
        x, _, _ = u.fe(FE_MOUNT, s0="/b", s1=TEST + "prgtest.d64")   # (MOUNTS.INI written anew)
        ml = lines(fetch("MOUNTS.INI"))
        check("MOUNTS.INI written anew: [geoultra] format=1 and the drives",
              (x, "format=1" in ml, any(x.lower().endswith("prgtest.d64") for x in ml)), (0, True, True))
    finally:
        for n, d in kept.items():
            store(HOME + n, d)
        store(CRT, None)
        store(OLD_CRT, None)
        rest("PUT", CART + "?value=" + urllib.parse.quote(cart))
        rest("PUT", "/v1/machine:reboot")
        time.sleep(12)
        for n, d in kept.items():
            store(HOME + n, d)
    print("d55u64: all passed" if ok else "d55u64: FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
