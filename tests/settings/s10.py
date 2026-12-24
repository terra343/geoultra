#!/usr/bin/env python3
"""GeoUltra Settings in VICE: "defaults" on the System page (issue #24,
src/settings/psys.s ToDefaults, KeepOnly). VICE has no Ultimate, so the
file part (SETTINGS.OLD, SETTINGS.INI written) is the U64's; here
KeepOnly runs on a SETTINGS.INI text put into Settings' INI buffer: the
lines before the first section, [serials], [favourites] and in [system]
only serial= and version= stay (CR LF, CR and LF line ends alike); the
other settings and sections go. Screen: build/harness/gush/settings-s10.png.
Usage: tests/settings/s10.py
"""
import os
import sys
import time
from pages import goto  # noqa: E402  (the groups and tabs)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

PAGE_SYSTEM = 2
SIDE_TOP, SIDE_ROW = 16, 16

TEXT = (b"; my notes\r\n"
        b"[desktop]\r\ntheme=Night\r\nview=icons\r\n"
        b"[system]\r\nturbo=off\r\nSerial=12AB\r\nslow=GEOPAINT\r\nversion=0.9.1\r\nhibernate=30\r\n"
        b"[serials]\r\ngeoWrite=1234\r\n"
        b"[time]\nntp=pool.ntp.org\n"
        b"[favourites]\r/usb0/Geos\r"
        b"[print]\r\nfastbus=on")
WANT = (b"; my notes\r\n"
        b"[system]\r\nSerial=12AB\r\nversion=0.9.1\r\n"
        b"[serials]\r\ngeoWrite=1234\r\n"
        b"[favourites]\r/usb0/Geos\r")


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    s = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"))
    kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    g = Gush("settings-s10", 6798, [])
    check = g.check
    v = g.v

    def sbyte(name, off=0):
        return v.mem_get(s[name] + off, s[name] + off)[0]

    def settle(t=3):
        time.sleep(t)
        v.ping()

    def call(routine, a, t=6):
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(t)

    def press(x, y, t=4):
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00")
        pf = v.mem_get(0x39, 0x39)[0]
        v.mem_set(0x39, bytes([pf | 0x20]))
        v.resume()
        time.sleep(0.5)                             # (released, as a real
        v.ping()                                    # click: Drag waits
        for _ in range(60):                         # for it; the press taken
            if not v.mem_get(0x39, 0x39)[0] & 0x20:  # first: a release set
                break                               # before it lost the
            v.resume()                              # click in long runs, #37)
            time.sleep(0.25)
            v.ping()
        v.mem_set(0x8505, b"\x80")
        v.resume()
        settle(t)

    def ini():
        n = v.mem_get(s["iniLen"], s["iniLen"] + 1)
        n = n[0] | n[1] << 8
        return bytes(v.mem_get(s["iniText"], s["iniText"] + n - 1)) if n else b""

    try:
        fe = kern["ExtTable"] + 30                          # the desktop, as d13
        start = harness.TRAMPOLINE
        desk = 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
                0xA9, desk & 0xFF, 0x85, 0x02, 0xA9, desk >> 8, 0x85, 0x03,
                0xA9, 22, 0x20, fe & 0xFF, fe >> 8]
        end = start + len(code)
        code += [0x4C, end & 0xFF, end >> 8]
        v.resume()
        settle(5)
        jt = v.mem_get(0xC1C3, 0xC1C5)
        cid = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        v.mem_set(start, bytes(code))
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)
        call(k["Settings"], 0, t=8)
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_SYSTEM)
        check("the System page", sbyte("page"), PAGE_SYSTEM)
        g.png("settings-s10")
        v.mem_set(s["iniText"], TEXT + b"\0")
        v.mem_set(s["iniLen"], bytes([len(TEXT) & 0xFF, len(TEXT) >> 8]))
        v.mem_set(s["iniBase"], bytes([s["iniText"] & 0xFF, s["iniText"] >> 8]))
        am = v.mem_get(0x849B, 0x849C)                      # KeepOnly once
        ko = s["KeepOnly"]
        v.mem_set(KEY_STUB, bytes([0xA9, am[0], 0x8D, 0x9B, 0x84, 0xA9, am[1], 0x8D, 0x9C, 0x84,
                                   0x4C, ko & 0xFF, ko >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(3)
        got = ini()
        check("only the serials, favourites, serial= and version= stay", got, WANT)
        check("the text ends in its zero",
              v.mem_get(s["iniText"] + len(WANT), s["iniText"] + len(WANT))[0], 0)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
