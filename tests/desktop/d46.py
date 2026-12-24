#!/usr/bin/env python3
"""Programs and desk accessories in the Ultimate's own palette (issue
#19, the user's hand test of Beta 2: geoPaint ran in the theme's
colours). In VICE, which has no palette control and no theme files (a
palette comes only from GEOULTRA/THEMES on the Ultimate): the state a
theme with a palette leaves is set up (a known palette in the REU copy,
bank 6 $FFC0, and hasPal), and checkpoints on the desktop's PalReset and
PalSend (themefile.s, overlay 1) show which one runs and when:
- in /a (GEOS 2.0's disk), geos > the first desk accessory: PalReset before it runs (desktop.s
  Leave, PalAway);
- the accessory ends (RstrAppl through appMain): PalSend again with that
  palette (open.s Back, PalBack: from the REU copy, as palCmd is
  overlay scratch); and the theme's border again (open.s Back,
  ThemeBorder; the user's hand test 2026-12-05: GEOS's border stayed),
  the theme's border set to red here so it differs from GEOS's;
- the accessory gets r10L = 0 (issue #80: accessories that can save the
  screen themselves left an empty "foreground buff" file with anything
  else), whatever is in it before: 1 is put there on the way.
Usage: tests/desktop/d46.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
from gushvice import Gush, harness  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

KEY_STUB = 0xC0A0
KEY_HOME, CR = 18, 13
GEOS_FIXED = 1                  # (desktop.s: geos > its items before the DAs)
RSTR_APPL = 0xC23E
R10L = 0x16
STASH_RAM = 0xC2C8
PAL_LEN = 48
PAL_SRC = 0x0340                # (the cassette buffer: free under GEOS)
STUB = 0x0370
PAL_KEEP, PAL_BANK = 0xFFC0, 6  # (themefile.s PalKeep)


def main():
    k = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    harness.use_disk_set("d81")                         # (A: GEOS 2.0's disk,
    g = Gush("desktop-d46", 6793)                      # with accessories)
    check, v = g.check, g.v

    def call(routine, a):
        """routine(A) once through appMain, as a menu click runs it."""
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()

    def hit(addr, go=None, timeout=60):
        """True when the checkpoint at addr is reached in time (set before
        go() lets VICE run on: in warp, the moment passes quickly)."""
        cid = v.checkpoint(addr, temporary=True)
        if go:
            go()
        else:
            v.resume()
        try:
            v.wait_event(RESP_CHECKPOINT, timeout=timeout)
            return True
        except Exception:
            v.ping()
            v.delete_checkpoint(cid)
            return False

    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        v.ping()
        pal = bytes((i * 37 + 11) & 0xFF for i in range(PAL_LEN))     # (any 48)
        v.mem_set(PAL_SRC, pal)
        tick, hp = k["ClockTick"], k["hasPal"]
        v.mem_set(STUB, bytes([0xA9, PAL_SRC & 0xFF, 0x85, 0x02, 0xA9, PAL_SRC >> 8, 0x85, 0x03,
                               0xA9, PAL_KEEP & 0xFF, 0x85, 0x04, 0xA9, PAL_KEEP >> 8, 0x85, 0x05,
                               0xA9, PAL_LEN, 0x85, 0x06, 0xA9, 0, 0x85, 0x07,
                               0xA9, PAL_BANK, 0x85, 0x08,
                               0x20, STASH_RAM & 0xFF, STASH_RAM >> 8,
                               0xA9, 1, 0x8D, hp & 0xFF, hp >> 8,
                               0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84,
                               0xA9, tick >> 8, 0x8D, 0x9C, 0x84, 0x60]))
        v.mem_set(0x849B, bytes([STUB & 0xFF, STUB >> 8]))
        v.resume()
        time.sleep(3)
        v.ping()
        check("a theme with a palette in use (hasPal)", v.mem_get(hp, hp)[0], 1)
        v.mem_set(k["cBorder"], b"\x02")                   # (red: not GEOS's)
        g.keys([KEY_HOME, CR], settle=1)                   # "/": a first
        time.sleep(4)
        call(k["GeosMenu"], 0)                             # (the geos menu's list)
        time.sleep(4)
        v.ping()
        das = v.mem_get(k["daCount"], k["daCount"])[0]
        check("a desk accessory in geos", das > 0, True)
        check("geos > the accessory: PalReset before it runs",
              hit(k["PalReset"], lambda: call(k["RunDA"], GEOS_FIXED)), True)
        v.mem_set(R10L, b"\x01")
        v.resume()
        time.sleep(8)
        v.ping()
        check("the accessory gets r10L = 0 (#80)", v.mem_get(kern["loadR10"], kern["loadR10"])[0], 0)
        g.png("desktop-d46-da")
        v.mem_set(0x849B, bytes([RSTR_APPL & 0xFF, RSTR_APPL >> 8]))   # its end
        got = hit(k["PalSend"])
        check("the accessory ended: PalSend again", got, True)
        if got:
            sent = bytes(v.mem_get(k["palCmd"] + 2, k["palCmd"] + 1 + PAL_LEN))
            check("with the theme's palette (from the REU copy)", sent, pal)
        v.resume()
        time.sleep(6)
        v.ping()
        check("the theme's border again", v.mem_get(0xD020, 0xD020, bank="io")[0] & 0x0F, 2)
        g.png("desktop-d46")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
