#!/usr/bin/env python3
"""CTRL with the cursor keys and RETURN moves the pointer and clicks (task.s KeyPointer, docs/design/
DRIVERS.md), on the C64 in VICE; the keys given to the kernal's own scan as in rollover.py. Plain
keys, CTRL + letters and C= go to the program as before.
Usage: tests/kernal/keypointer.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rollover                                 # noqa: E402

RIGHT, DOWN, CTRL, SHIFT, RETURN, CBM, A, STOP = 2, 7, 58, 15, 1, 61, 10, 63
MOUSE = 0x4100                                  # the program's mouse routine: a press and a release counted
STUB = bytes([0xAD, 0x05, 0x85, 0x30, 0x04, 0xEE, 0x90, 0x41, 0x60, 0xEE, 0x91, 0x41, 0x60])


def main():
    k = rollover.Keys("geoultra")
    v, ok = k.v, True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %r%s" % ("pass" if good else "FAIL", title, got, "" if good else ", expected %r" % (want,)), flush=True)

    def at():
        x = v.mem_get(0x3A, 0x3C)
        return x[0] | x[1] << 8, x[2]

    def put(x, y):
        v.mem_set(0x3A, bytes((x & 255, x >> 8, y)))

    def clicks():
        got = tuple(v.mem_get(0x4190, 0x4191))
        v.mem_set(0x4190, b"\0\0")
        return got
    try:
        v.mem_set(MOUSE, STUB)
        v.mem_set(0x4190, b"\0\0")
        v.mem_set(0x84A1, bytes((MOUSE & 255, MOUSE >> 8)))         # mouseVector
        v.mem_set(0x30, bytes([v.mem_get(0x30, 0x30)[0] | 0x80]))   # mouseOn
        k.scans((), 6)
        k.codes()
        clicks()
        for name, keys, dx, dy in (("right", (CTRL, RIGHT), 2, 0), ("left", (CTRL, SHIFT, RIGHT), -2, 0),
                                   ("down", (CTRL, DOWN), 0, 2), ("up", (CTRL, SHIFT, DOWN), 0, -2)):
            put(150, 100)
            k.scans((CTRL,), 3)
            k.scans(keys, 6)
            k.scans((), 6)
            check("CTRL and %s: two dots, no key for the program" % name, (at(), k.codes()), ((150 + dx, 100 + dy), ""))
        put(20, 100)
        k.scans((CTRL, RIGHT), 60)
        k.scans((), 6)
        check("held: on and on, faster", at()[0] > 80, True)
        put(3, 1)
        k.scans((CTRL, SHIFT, RIGHT), 60)
        k.scans((), 6)
        k.scans((CTRL, SHIFT, DOWN), 60)
        k.scans((), 6)
        check("stops at the top left", at(), (0, 0))
        put(310, 190)
        k.scans((CTRL, RIGHT), 60)
        k.scans((), 6)
        k.scans((CTRL, DOWN), 60)
        k.scans((), 6)
        check("and at the bottom right", at(), (319, 199))
        k.codes()
        clicks()
        k.scans((CTRL, RETURN), 60)
        check("CTRL and RETURN: one press while it is held", (clicks(), v.mem_get(0x8505, 0x8505)[0], k.codes()), ((1, 0), 0, ""))
        k.scans((), 6)
        check("the key up: let go", (clicks(), v.mem_get(0x8505, 0x8505)[0]), ((0, 1), 0x80))
        k.scans((RIGHT,), 5)
        k.scans((), 5)
        k.scans((RETURN,), 5)
        k.scans((), 5)
        k.scans((CTRL, A), 5)
        k.scans((), 5)
        check("plain keys and CTRL and a letter: the program's", (k.codes(), clicks()), ("<1E><0D><01>", (0, 0)))
        k.scans((CBM, STOP), 2)
        held = [int(x.split()[1], 16) for x in open(os.path.join(rollover.ROOT, "build", "kernal64.lbl")) if x.split()[2] == ".taskHeld"][0]
        seen = v.mem_get(held, held)[0]
        k.scans((), 2)
        check("C= and RUN/STOP seen, and let go", (seen, v.mem_get(held, held)[0]), (0x80, 0))
    finally:
        k.s.close()
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
