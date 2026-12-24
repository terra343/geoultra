#!/usr/bin/env python3
"""The C128's inline routines (i_Rectangle ...): each returns to the byte after
its data, with the memory configuration the program had: I/O visible, or a
program that then waits for the VDC waits for ever (geoPaint with a document,
2026-12-25: i_GraphicsString and i_PutString left it off). In x128.

Usage: tests/kernal/inline128.py [40|80]
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
import harness128                               # noqa: E402

RAM_IO = 0x7E                                   # mmuConfig of a program
STUB, RESULT = 0x4200, 0x4180
BUFFER = 0x4000
RECT = bytes([20, 40, 16, 0, 80, 0])            # top, bottom, left, right
CASES = [                                       # name, entry, the bytes behind the jsr
    ("i_Rectangle", 0xC19F, RECT),
    ("i_FrameRectangle", 0xC1A2, RECT + b"\xFF"),
    ("i_RecoverRectangle", 0xC1A5, RECT),
    ("i_ImprintRectangle", 0xC253, RECT),
    ("i_GraphicsString", 0xC1A8, bytes([1, 16, 0, 20, 2, 80, 0, 40, 0])),
    ("i_GraphicsString with text", 0xC1A8, bytes([6, 16, 0, 60]) + b"text\0"),
    ("i_PutString", 0xC1AE, bytes([16, 0, 80]) + b"text\0"),
    ("i_BitmapUp", 0xC1AB, bytes([STUB + 0x80 & 255, STUB + 0x80 >> 8, 2, 100, 1, 8])),
    ("i_FillRam", 0xC1B4, bytes([4, 0, BUFFER & 255, BUFFER >> 8, 0x55])),
    ("i_MoveData", 0xC1B7, bytes([BUFFER & 255, BUFFER >> 8, BUFFER + 16 & 255, BUFFER >> 8, 4, 0])),
]


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "80"
    bad = 0
    s = harness128.GeoUltra(mode, False, "-inline")
    try:
        for name, entry, data in CASES:
            s.restore()
            code = bytes([0xA9, RAM_IO, 0x8D, 0x00, 0xFF, 0x20, entry & 255, entry >> 8]) + data
            code += bytes([0xAD, 0x00, 0xFF, 0x8D, RESULT & 255, RESULT >> 8])          # what it is now
            here = STUB + len(code)
            code += bytes([0x4C, here & 255, here >> 8])
            s.write("front", RESULT, [0])
            s.write("front", STUB, code)
            s.write("front", STUB + 0x80, bytes([0x88, 1, 2, 3, 4, 5, 6, 7, 8]))        # i_BitmapUp's
            s.vice.regs_set({"PC": STUB, "FL": 0x20})
            s.vice.resume()
            end = time.time() + 5
            got = 0
            while not got and time.time() < end:
                time.sleep(0.05)
                got = s.read("front", RESULT, RESULT)[0]
                s.vice.resume() if not got else None
            ok = got == RAM_IO
            bad += not ok
            print("%s %s columns: %s: %s" % ("pass" if ok else "FAIL", mode, name,
                                             "did not come back" if not got else "$%02X" % got), flush=True)
    finally:
        s.close()
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
