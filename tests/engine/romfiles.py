#!/usr/bin/env python3
"""A program starts with the ROM's KERNAL as GEOS 2.0 leaves it: no error, no
file open, no byte waiting, input from the keyboard, output to the screen (load.s RomFiles),
whatever our desktop kept in those bytes. GeoDOS 64's OPEN failed otherwise
(2026-12-25). In VICE, on the C64.

Usage: tests/engine/romfiles.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, harness  # noqa: E402

PROGRAM = 0x4000                # jmp to itself
ROM_ZP, SIZE, DFLTO = 0x90, 0x20, 0x9A
R7 = 0x10


def main():
    g = Gush("romfiles", 6897)
    v = g.v
    try:
        g.start()
        v.mem_set(PROGRAM, bytes([0x4C, PROGRAM & 0xFF, PROGRAM >> 8]))
        v.mem_set(ROM_ZP, b"\xA8" * SIZE)
        v.mem_set(R7, bytes([PROGRAM & 0xFF, PROGRAM >> 8]))
        v.mem_set(0x02, b"\0")                              # r0L: a plain start
        start = harness.jumptab()["StartAppl"]
        v.mem_set(harness.TRAMPOLINE, bytes([0x78, 0xA9, 0x30, 0x85, 0x01, 0x4C, start & 0xFF, start >> 8]))
        v.regs_set({"PC": harness.TRAMPOLINE})
        for _ in range(40):
            v.resume()
            time.sleep(0.25)
            v.ping()
            if v.regs_get()["PC"] == PROGRAM:
                break
        started = v.regs_get()["PC"] == PROGRAM
        zp = v.mem_get(ROM_ZP, ROM_ZP + SIZE - 1)
        low = v.mem_get(0x02A1, 0x02A1)[0]                  # (ENABL, #32)
    finally:
        g.stop()
    want = bytearray(SIZE)
    want[DFLTO - ROM_ZP] = 3
    ok = started and zp == bytes(want) and low == 0
    print("%s started %s; the ROM's $90-$AF %s; ENABL %d" % ("pass" if ok else "FAIL", started, zp.hex(), low))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
