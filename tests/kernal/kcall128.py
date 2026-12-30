#!/usr/bin/env python3
"""The C128's KERNAL for a program of GEOS ($FF90-$FFE9, src/kernal/kcall128.s;
GeoDOS 64, issue #160): InitForIO, then the ROM's routines called at their
usual addresses from RAM block 1. A, X, Y, the carry go in and out, the
KERNAL's variables are block 0's, and the program's view of the memory, its
stack and its interrupt flag are as before. In x128.

Usage: tests/kernal/kcall128.py [40|80]
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
import harness128                               # noqa: E402

STUB, OUT, NAME = 0x4200, 0x4180, 0x4100
INIT_FOR_IO, DONE_WITH_IO = 0xC25C, 0xC25F
SETLFS, SETNAM, READST, OPEN, CHKIN, CLRCHN, CLALL = 0xFFBA, 0xFFBD, 0xFFB7, 0xFFC0, 0xFFC6, 0xFFCC, 0xFFE7
DATA_BANK, ENTER_DESKTOP = 0xC6, 0xC22C
FNBANK = 0xC7                                   # the RAM block of a file's name
# name, before (address: value), the calls (entry, A, X, Y), then what is
# expected of the last one: A, X, Y, the carry (None: not looked at) and
# zero page addresses of the KERNAL's variables
CASES = [
    ("SETLFS", {}, [(SETLFS, 2, 8, 15)], (2, 8, 15, None), {0xB8: 2, 0xBA: 8, 0xB9: 15}),
    ("SETNAM", {}, [(SETNAM, 1, NAME & 255, NAME >> 8)], (1, NAME & 255, NAME >> 8, None),
     {0xB7: 1, 0xBB: NAME & 255, 0xBC: NAME >> 8}),
    ("READST", {0x90: 0x40, 0xBA: 8}, [(READST, 0, 1, 2)], (0x40, 1, 2, None), {}),
    ("CHKIN, no such file", {0x98: 0}, [(CHKIN, 0, 9, 0)], (3, None, None, 1), {}),
    ("OPEN, no such device", {0x98: 0, FNBANK: 1},
     [(SETLFS, 2, 11, 2), (SETNAM, 1, NAME & 255, NAME >> 8), (OPEN, 0, 0, 0)], (5, None, None, 1), {}),
    ("CLALL", {0x98: 3, 0x99: 8, 0x9A: 8}, [(CLALL, 0, 0, 0)], (None, None, None, None),
     {0x98: 0, 0x99: 0, 0x9A: 3}),
]


def code(calls):
    c = [0x20, INIT_FOR_IO & 255, INIT_FOR_IO >> 8, 0xBA, 0x8E, OUT + 6 & 255, OUT >> 8]    # (the stack pointer)
    for entry, a, x, y in calls:
        c += [0xA9, a, 0xA2, x, 0xA0, y, 0x20, entry & 255, entry >> 8]
    c += [0x08, 0x8D, OUT + 1 & 255, OUT >> 8, 0x8E, OUT + 2 & 255, OUT >> 8, 0x8C, OUT + 3 & 255, OUT >> 8,
          0x68, 0x8D, OUT + 4 & 255, OUT >> 8, 0xBA, 0x8E, OUT + 7 & 255, OUT >> 8,
          0xAD, 0x00, 0xFF, 0x8D, OUT + 5 & 255, OUT >> 8, 0xAD, 0x06, 0xD5, 0x8D, OUT + 8 & 255, OUT >> 8,
          0xEE, OUT & 255, OUT >> 8]
    at = STUB + len(c)
    return bytes(c + [0x4C, at & 255, at >> 8])


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "40"
    bad = 0
    s = harness128.GeoUltra(mode, False, "-kcall")
    try:
        s.restore()
        rom = [s.vice.mem_get(a, b, "rom") for a, b in ((0xE073, 0xE092), (0xF800, 0xF859), (0xF85A, 0xF866))]
        ram = [s.read("back", a, b) for a, b in ((0x314, 0x333), (0x2A2, 0x2FB), (0x3F0, 0x3FC))]
        ok = [bytes(r) for r in rom] == [bytes(r) for r in ram]
        bad += not ok
        print("%s %s columns: the KERNAL's vectors and RAM routines in block 0" % ("pass" if ok else "FAIL", mode))
        # EnterDeskTop starts a program anew: the KERNAL's blocks as GEOS 128 2.0
        # leaves them after its start (seen in x128, 2026-12-30)
        s.restore()
        for at in (DATA_BANK, FNBANK):
            s.write("back", at, [0x55])
        s.write("front", OUT, bytes(9))
        s.vice.regs_set({"PC": ENTER_DESKTOP, "FL": 0x20})
        end = time.time() + 30
        while (seen := bytes(s.read("back", DATA_BANK, FNBANK)))[0] == 0x55 and time.time() < end:
            s.vice.resume()
            time.sleep(0.02)
        bad += seen != b"\1\0"
        print("%s %s columns: LOAD's block 1, a name's block 0 at a program's start: %s"
              % ("pass" if seen == b"\1\0" else "FAIL", mode, seen.hex()))
        for name, before, calls, want, zp in CASES:
            s.restore()
            for a, b in before.items():
                s.write("back", a, [b])
            s.write("front", NAME, b"X")
            s.write("front", OUT, bytes(9))
            s.write("front", STUB, code(calls))
            s.vice.regs_set({"PC": STUB, "FL": 0x20})
            end = time.time() + 30
            while not s.read("front", OUT, OUT)[0] and time.time() < end:
                s.vice.resume()
                time.sleep(0.05)
            got = s.read("front", OUT, OUT + 8)
            seen = {a: s.read("back", a, a)[0] for a in zp}
            regs = (got[1], got[2], got[3], got[4] & 1)
            view = (got[5], got[8], got[6] == got[7], got[4] & 4)
            ok = got[0] == 1 and all(w is None or w == g for w, g in zip(want, regs)) and seen == zp \
                and view == (0x7E, 0x40, True, 4)
            bad += not ok
            print("%s %s columns: %s: %s" % ("pass" if ok else "FAIL", mode, name, "did not come back" if not got[0]
                  else "A X Y carry %s, variables %s, the program's view %s" % (regs, seen, view)), flush=True)
    finally:
        s.close()
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
