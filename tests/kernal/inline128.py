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
            end = time.time() + 30             # (only a hang takes it all; a busy PC took more than 5)
            got = 0
            while not got and time.time() < end:
                time.sleep(0.05)
                got = s.read("front", RESULT, RESULT)[0]
                s.vice.resume() if not got else None
            ok = got == RAM_IO
            bad += not ok
            print("%s %s columns: %s: %s" % ("pass" if ok else "FAIL", mode, name,
                                             "did not come back" if not got else "$%02X" % got), flush=True)
        # GetString without a default text, x with DOUBLE_W: the prompt blinks in
        # the interrupt, where nothing under I/O may be needed to take it out
        s.restore()
        x = 0x8000 | 40
        s.write("front", BUFFER, [0])
        s.write("front", STUB, bytes([0xA9, 0, 0x85, 2, 0xA9, BUFFER >> 8, 0x85, 3, 0xA9, x & 255, 0x85, 0x18,
                                      0xA9, x >> 8, 0x85, 0x19, 0xA9, 60, 0x85, 5, 0xA9, 0, 0x85, 4, 0xA9, 10,
                                      0x85, 6, 0x20, 0xBA, 0xC1, 0xA9, 1, 0x8D, RESULT & 255, RESULT >> 8,
                                      0x4C, 0xC3, 0xC1]))
        s.write("front", RESULT, [0])
        s.vice.regs_set({"PC": STUB, "FL": 0x20})
        s.vice.resume()
        time.sleep(3)
        got = s.read("front", 0x84BE, 0x84BF)
        want = bytes([40 if mode == "40" else 80, 0])
        s.write("front", RESULT, [0])           # appMain: is MainLoop still there?
        s.write("front", STUB, bytes([0xEE, RESULT & 255, RESULT >> 8, 0x60]))
        s.write("front", 0x849B, bytes([STUB & 255, STUB >> 8]))
        s.vice.resume()
        time.sleep(1)
        runs = s.read("front", RESULT, RESULT)[0] > 0
        ok = bytes(got) == want and runs
        bad += not ok
        print("%s %s columns: GetString at a doubled x: stringX %s, MainLoop %s"
              % ("pass" if ok else "FAIL", mode, bytes(got).hex(), "runs" if runs else "is gone"), flush=True)
        # The program's interrupt routine (intTopVector) uses an inline routine
        # too: each time inside the main program's, which must come back as before
        s.restore()
        old = bytes(s.read("front", 0x849D, 0x849E))
        times, wrong, irqs, there = RESULT + 1, RESULT + 2, RESULT + 3, STUB + 0x100
        fill = bytes([0x20, 0xB4, 0xC1, 4, 0, BUFFER + 32 & 255, BUFFER >> 8, 0xAA])        # i_FillRam
        keep = b"".join(bytes([0xA5, 2 + n, 0x48]) for n in range(5))                      # r0-r2L
        back = b"".join(bytes([0x68, 0x85, 2 + n]) for n in reversed(range(5)))
        s.write("front", there, keep + fill + back + bytes([0xEE, irqs & 255, irqs >> 8, 0x4C]) + old)
        big = bytes([20, 180, 16, 0, 40, 1])
        s.write("front", STUB, bytes([0xA9, there & 255, 0x8D, 0x9D, 0x84, 0xA9, there >> 8, 0x8D, 0x9E, 0x84,
                                      0xA9, RAM_IO, 0x8D, 0x00, 0xFF, 0x20, 0x9F, 0xC1]) + big
                + bytes([0xAD, 0x00, 0xFF, 0xC9, RAM_IO, 0xF0, 3, 0xEE, wrong & 255, wrong >> 8,
                         0xCE, times & 255, times >> 8, 0xD0, 0xE3, 0xEE, RESULT & 255, RESULT >> 8, 0x4C, 0xC3, 0xC1]))
        s.write("front", RESULT, [0, 100, 0, 0])
        s.vice.regs_set({"PC": STUB, "FL": 0x20})
        end = time.time() + 40
        while s.read("front", RESULT, RESULT)[0] == 0 and time.time() < end:
            s.vice.resume()
            time.sleep(0.2)
        done, left, off, seen = s.read("front", RESULT, irqs)
        ok = done == 1 and off == 0 and seen > 0
        bad += not ok
        print("%s %s columns: 100 times i_Rectangle, i_FillRam in the interrupt (%d seen): %s"
              % ("pass" if ok else "FAIL", mode, seen,
                 "%d back with another configuration" % off if done else "%d left, it hangs" % left), flush=True)
    finally:
        s.close()
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
