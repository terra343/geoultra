#!/usr/bin/env python3
"""The desktop's write-back warning (docs/design/PHASES.md, "Sticks coming
and going", part 2; src/desktop/spool.s WbCheck, Ov_WbWarn): a drive
whose last write-back did not finish (F_WBFAIL in the kernal's drive
flags, read through guDrvFlags at $C0E7) is named on the status line
within a second, "Drive B not written back: stick missing?"; the
flag cleared (a retry that worked), the usual status line is back.
Then part 3 (home.s): with guNoHome set (a device without a GEOULTRA
folder, mount.s FindHome) HomeNote asks "No GEOULTRA folder found";
No: the flag cleared, the desktop carries on; without the flag,
nothing is asked; Yes: GEOULTRA on each device. The Wheels theme (view > theme's seventh item): its
colours.
VICE has no Ultimate, so the flag is set by hand as the kernal's
write-back sets it (busy.s DrivePrep) and clears it (writeback.s).
Screens: build/harness/gush/desktop-d60*.png.
Usage: tests/desktop/d60.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, KEY_STUB  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tests", "lang"))
from langvice import Lang  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tests", "desktop80"))
from h1 import LOG, RECORDER, YES_X, YES_Y, paths, recorder  # noqa: E402

GU_DRV_FLAGS = 0xC0E7
F_WBFAIL = 0x20
DRIVE_B = 1
GU_NO_HOME = 0xC0E9
DLG_X, DLG_Y = 64, 32                           # DEF_DB_POS
NO_XY = (DLG_X + 17 * 8 + 20, DLG_Y + 72 + 8)  # DBI_X_2, DBI_Y_2


def main():
    k = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d60", 6830, [])
    check = g.check
    v = g.v

    def status():
        a = k["stBuf"]
        return bytes(v.mem_get(a, a + 48)).split(b"\0")[0].decode("latin1")

    def run(s=3):
        v.resume()
        time.sleep(s)
        v.ping()

    try:
        run(4)
        flags = int.from_bytes(bytes(v.mem_get(GU_DRV_FLAGS, GU_DRV_FLAGS + 1)), "little")
        normal = status()
        check("no warning at first (stBuf: the status line's last text)", "written back" in normal, False)
        b = flags + DRIVE_B
        v.mem_set(b, bytes([v.mem_get(b, b)[0] | F_WBFAIL]))
        run(4)
        check("drive B's write-back failed: the warning", status(),
              "Drive B not written back: stick missing?")
        check("its drive remembered (wbShown: B + 1)", v.mem_get(k["wbShown"], k["wbShown"])[0], 2)
        g.png("desktop-d60-warn")
        v.mem_set(b, bytes([v.mem_get(b, b)[0] & ~F_WBFAIL & 0xFF]))
        run(4)
        check("written back after all: the usual status line again", status(), normal)
        check("nothing remembered", v.mem_get(k["wbShown"], k["wbShown"])[0], 0)
        g.png("desktop-d60-ok")

        def call(routine, s=4):
            tick = k["ClockTick"]
            v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                       0x84, 0x4C, routine & 0xFF, routine >> 8]))
            v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
            run(s)

        def press(x, y, s=3):
            v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
            v.mem_set(0x8505, b"\x00")
            v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
            run(0.5)
            v.mem_set(0x8505, b"\x80")
            run(s)

        def box_text():                             # the dialogue's first line on the screen
            return Lang.on(g).shown(b"No GEOULTRA folder found.", 64, 256, 32, 100)

        screen = bytes(v.mem_get(0xA000, 0xBF3F))
        call(k["HomeNote"])
        check("no flag: nothing asked (the box's rows as they were)",
              bytes(v.mem_get(0xA000 + 4 * 320, 0xA000 + 17 * 320 - 1)) == screen[4 * 320:17 * 320], True)
        v.mem_set(GU_NO_HOME, b"\x01")
        call(k["HomeNote"])
        g.png("desktop-d60-home")
        check("guNoHome: the question (its first line, the screen changed)",
              (box_text(), bytes(v.mem_get(0xA000, 0xBF3F)) != screen), (True, True))
        check("asked once: the flag cleared", v.mem_get(GU_NO_HOME, GU_NO_HOME)[0], 0)
        press(*NO_XY)
        g.png("desktop-d60-home-no")
        check("No: the desktop carries on (the box gone)", bytes(v.mem_get(0xA000 + 4 * 320, 0xA000 + 17 * 320 - 1))
              == screen[4 * 320:17 * 320], True)
        # Yes: the C64's folder on each device (the C128's: h1.py, whose
        # recorder in the file engine's vector refuses each)
        vec = k["feVec"]
        engine = bytes(v.mem_get(vec, vec + 1))
        v.mem_set(LOG - 1, bytes(0x80))
        for at, code in recorder(int.from_bytes(engine, "little")):
            v.mem_set(at, code)
        v.mem_set(vec, bytes([RECORDER & 0xFF, RECORDER >> 8]))
        v.mem_set(GU_NO_HOME, b"\x01")
        call(k["HomeNote"])
        press(YES_X, YES_Y)
        check("Yes: the folders asked for", paths(bytes(v.mem_get(LOG - 1, LOG + 0x7E)), 5),
              ["/usb0/GEOULTRA", "/usb1/GEOULTRA", "/usb2/GEOULTRA", "/sd/GEOULTRA", ""])
        v.mem_set(vec, engine)

        # The Wheels theme (the user, 2026-12-17; themefile.s, the seventh
        # built-in): view > theme's seventh item (no THEMES folder in VICE:
        # the built-in list); Wheels's colours: the menu bar blue on white,
        # the black border, the theme's name in use.
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, 6, 0x4C, k["Theme"] & 0xFF, k["Theme"] >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        run(6)
        g.png("desktop-d60-wheels")
        check("Wheels: its name in use", bytes(v.mem_get(k["curName"], k["curName"] + 6)), b"Wheels\0")
        check("Wheels: the menu bar blue on white", v.mem_get(0x8C00 + 2, 0x8C00 + 2)[0], 0x61)
        check("Wheels: the black border", v.mem_get(0xD020, 0xD020, bank="io")[0] & 15, 0)
    finally:
        g.stop()
    print("d60: all passed" if g.ok else "d60: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
