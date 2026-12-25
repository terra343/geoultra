#!/usr/bin/env python3
"""A scrap replaced does not touch the screen (src/kernal/scrap.s
NextLink; Bruce Thomas's test of 2026-12-05: a copy in Text Manager and
Photo Manager left the scrap's bytes in the menu bar of geoWrite and
geoPublish). In VICE, from GeoUltra's desktop as the running program:
three times DeleteFile and SaveFile of a "Text  Scrap" of more than one
block (as the managers do on "copy"); the screen's first two card rows
under the menu (x 0-159, left of the date and clock, which the desktop
draws after the test's first look and whose width varies with the date)
unchanged, and SaveFile without an error.
Before the fix NextLink's fetch of a block's link ran 256 bytes past
$9FFF into the screen.
Screen: build/harness/gush/desktop-d51.png.
Usage: tests/desktop/d51.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, KEY_STUB  # noqa: E402

HDR, NAME, DATA = 0x5E00, 0x5F00, 0x5F40
SAVE_FILE, DELETE_FILE = 0xC1ED, 0xC238
APP_MAIN = 0x849B
LEFT = 160                              # bytes of a card row left of the date


def rows(v):
    return [bytes(v.mem_get(0xA000 + r * 320, 0xA000 + r * 320 + LEFT - 1)) for r in (0, 1)]


def main():
    g = Gush("desktop-d51", 6802)
    check, v = g.check, g.v
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        v.ping()
        hdr = bytearray(256)
        hdr[0], hdr[1] = NAME & 0xFF, NAME >> 8
        hdr[2:5] = bytes([3, 21, 0xBF])
        hdr[0x44] = 0x81                                    # SEQ, sequential
        text = b"\x00\x0eThe quick brown fox jumps over the lazy dog" * 8   # (2 blocks)
        end = DATA + len(text)
        hdr[0x47:0x4B] = bytes([DATA & 0xFF, DATA >> 8, end & 0xFF, end >> 8])
        hdr[0x4D:0x4D + 16] = b"Text  Scrap V1.1"
        before = rows(v)
        am = v.mem_get(APP_MAIN, APP_MAIN + 1)
        code = [0xA9, am[0], 0x8D, 0x9B, 0x84, 0xA9, am[1], 0x8D, 0x9C, 0x84,
                0xA9, NAME & 0xFF, 0x85, 0x02, 0xA9, NAME >> 8, 0x85, 0x03,
                0x20, DELETE_FILE & 0xFF, DELETE_FILE >> 8,
                0xA9, HDR & 0xFF, 0x85, 0x14, 0xA9, HDR >> 8, 0x85, 0x15,
                0xA9, 0, 0x85, 0x16,                        # r10L: the directory from its first page
                0x20, SAVE_FILE & 0xFF, SAVE_FILE >> 8, 0x8E, 0xF0, 0x02, 0x60]
        v.mem_set(KEY_STUB, bytes(code))
        errs = []
        for _ in range(3):
            v.mem_set(HDR, bytes(hdr))      # (each time: they lie in the overlays' place, and
            v.mem_set(NAME, b"Text  Scrap\0")   # a new minute loads the clock's there)
            v.mem_set(DATA, text)
            v.mem_set(0x02F0, b"\xEE")
            v.mem_set(APP_MAIN, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
            v.resume()
            time.sleep(4)
            v.ping()
            errs.append(v.mem_get(0x2F0, 0x2F0)[0])
        check("SaveFile three times without an error", errs, [0, 0, 0])
        check("the menu bar's rows unchanged (under the menu)", rows(v) == before, True)
        g.png("desktop-d51")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
