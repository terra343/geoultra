#!/usr/bin/env python3
"""start=gush from a real SETTINGS.INI, on the U64 (#81; g33.py plants its
bits in VICE): the cold start gives gush, a program that ends gives gush again
with $FIRST 0, exit the desktop. In homeu64.py's own home folder (GEOULTST
on /USB0, removed at the end); GeoUltra's folders stay as they are.

    shellu64.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "engine"))
from homeu64 import NAME, ROOT, U64, clean, ftp, put  # noqa: E402

STUB = 0x02C0
COLS = 53


def table(*path):
    out = {}
    for line in open(os.path.join(ROOT, "build", *path)):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    u, ok = U64(), True
    gush, desk = table("gush", "gush.lbl"), table("desktop", "desktop.lbl")
    crt = open(os.path.join(ROOT, "build", "geoultra64.crt"), "rb").read()
    head, rom = crt[:0x40], crt[0x40:]
    assert rom.count(b"\0GEOULTRA\0") == 1
    crt = head + rom.replace(b"\0GEOULTRA\0", b"\0" + NAME.encode() + b"\0")

    def make(f):
        clean(f)
        f.mkd("/USB0/" + NAME)
        put(f, "/USB0/" + NAME + "/SETTINGS.INI", "[system]\r\nversion=0.9.5\r\nstart=gush\r\n")
        put(f, "/USB0/" + NAME + "/gushrc", "echo first $FIRST\n")

    def runs():
        at = int.from_bytes(u.read(0x849B, 2), "little")
        return {gush["Tick"]: "gush", desk["ClockTick"]: "desktop"}.get(at, "$%04X" % at)

    def until(want, limit=30):
        end = time.time() + limit
        while runs() != want and time.time() < end:
            time.sleep(0.5)
        time.sleep(1)
        return runs()

    def text():
        d = u.read(gush["shadow"], COLS * 6)
        return [d[i:i + COLS].decode("latin1").rstrip() for i in range(0, len(d), COLS)]

    def call(to):
        u.write(STUB, bytes([0x4C, to & 255, to >> 8]))
        u.write(0x849B, bytes([STUB & 255, STUB >> 8]))
        time.sleep(1.5)

    def check(title, got, want):
        nonlocal ok
        ok = ok and got == want
        print("%s %s: %s" % ("pass" if got == want else "FAIL", title, got), flush=True)

    u.cart_none()                               # (the user's back at the end)
    u._req("PUT", u.rest + "/machine:reboot")
    time.sleep(4)
    try:
        ftp(u, make)
        u._req("POST", u.rest + "/runners:run_crt", crt)
        time.sleep(8)
        check("start=gush: gush", until("gush"), "gush")
        check("gushrc: the first start", "first 1" in text(), True)
        call(0xC22C)
        check("a program ends: gush", until("gush"), "gush")
        check("gushrc: not the first start", "first 0" in text(), True)
        call(gush["ToDesktop"])
        check("exit: the desktop", until("desktop"), "desktop")
        call(0xC22C)
        check("a program ends: the desktop", until("desktop"), "desktop")
        print("  guSafe $%02X" % u.read(0xC0FE, 1)[0])
    finally:
        u._req("PUT", u.rest + "/machine:reboot")
        time.sleep(5)
        ftp(u, clean)
    print("all pass" if ok else "FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
