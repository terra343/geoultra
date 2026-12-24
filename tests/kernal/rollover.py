#!/usr/bin/env python3
"""Overlapping key presses, on the C64, against GEOS 2.0: a key pressed while
another is still held counts at once, and the first one released does not
count again. The rows of the keyboard are given to the system's own scan in
VICE: every read of $DC01 is stopped, and the 6502 gets the rows of the keys
that count as held, for the columns selected at that moment ($DC00).

Each case is a list of steps (the keys held, for SCANS scans); a step's
result is what keyVector gave the program during it (its first characters:
how often a held key repeats is not compared). EXPECT is what GEOS 2.0 gave.
Usage: tests/kernal/rollover.py [--geos] [--trace]
       --geos: GEOS 2.0 itself (the conformance harness's snapshot)
"""
import os
import socket
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
import harness                                  # noqa: E402
from vicemon import CMD_CHECKPOINT_SET, RESP_CHECKPOINT     # noqa: E402

STUB, COUNT, CODES = 0x4200, 0x4380, 0x4381
OP_LOAD = 1
SCANS = 5                       # (well below both systems' repeat delay)
N, Z, C = 0x80, 0x02, 0x01
KEYS = dict(a=10, e=14, b=28, s=13, d=18, SHIFT=15, CBM=61, CTRL=58, RETURN=1)
CASES = [("a", "a+e", "e"), ("e", "e+a", "a"), ("a", "a+e", "a"), ("e", "e+a", "e"), ("a+b+e",),
         ("a", "a+s", "a+s+d", "s+d", "d"), ("SHIFT", "SHIFT+a", "SHIFT+a+e", "a+e", "e"),
         ("a", "a+SHIFT", "a", "a+CBM"), ("a", "a+RETURN", "RETURN"), ("d", "d+s")]
EXPECT = dict(zip(CASES, [
    ["a", "e", "", ""], ["e", "a", "", ""], ["a", "e", "", ""], ["e", "a", "", ""], ["bea", ""],
    ["a", "s", "d", "", "", ""], ["", "A", "E", "", "", ""], ["a", "", "", "", ""],
    ["a", "<0D>", "", ""], ["d", "s", ""]]))


class Keys:
    def __init__(self, name):
        self.s = harness.System(name, False)
        self.v = v = self.s.vice
        v.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        v.undump(self.s.snapshot)
        v.events.clear()
        jt = v.mem_get(0xC1C3, 0xC1C5)
        v.mem_set(STUB, bytes([0xAE, 0x80, 0x43, 0xAD, 0x04, 0x85, 0x9D, 0x81, 0x43, 0xEE, 0x80, 0x43, 0x60]))
        v.mem_set(COUNT, bytes(65))
        v.mem_set(0x849B, b"\0\0")
        v.mem_set(0x84A3, bytes([STUB & 255, STUB >> 8]))
        v.mem_set(1, b"\x30")
        v.regs_set({"PC": jt[1] | jt[2] << 8, "FL": 0x20})
        v.request(CMD_CHECKPOINT_SET, struct.pack("<HHBBBB", 0xDC01, 0xDC01, 1, 1, OP_LOAD, 0))
        self.trace, self.last = [], 0

    def step(self, held):
        """On to the next read of the rows; True when a new scan began (the
        clock: more than half a frame since the last read)."""
        v = self.v
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        r = v.regs_get()
        op = bytes(v.mem_get(r["PC"] - 3, r["PC"] - 1))
        cols = v.mem_get(0xDC00, 0xDC00, "io")[0]
        self.trace.append("%02X@%d" % (cols, r["LIN"]))
        row = 0xFF
        for k in held:
            if not cols >> (k // 8) & 1:
                row &= ~(1 << (k % 8))
        fl, reg = r["FL"], {0xAD: "A", 0xAE: "X", 0xAC: "Y"}.get(op[0])
        if op[1:] != b"\x01\xDC":
            sys.exit("a read of $DC01 this test does not know: %s" % op.hex())
        if reg:
            v.regs_set({reg: row, "FL": fl & ~(N | Z) | (row & N) | (Z if row == 0 else 0)})
        elif op[0] == 0xCD:
            d = r["A"] - row
            v.regs_set({"FL": fl & ~(N | Z | C) | (d & N) | (Z if d == 0 else 0) | (C if d >= 0 else 0)})
        else:
            sys.exit("a read of $DC01 this test does not know: %s" % op.hex())
        new = r["LIN"] < self.last
        self.last = r["LIN"]
        return new

    def scans(self, held, n=SCANS):
        while n:
            n -= self.step(held)

    def codes(self):
        n = self.v.mem_get(COUNT, COUNT)[0]
        out = bytes(self.v.mem_get(CODES, CODES + n - 1)) if n else b""
        self.v.mem_set(COUNT, b"\0")
        return "".join(chr(c) if 32 < c < 127 else "<%02X>" % c for c in out)


def main():
    k = Keys("geos" if "--geos" in sys.argv else "geoultra")
    ok = True
    try:
        k.scans((), 6)
        if "--trace" in sys.argv:
            print(k.trace[:40])
        k.codes()
        for case in CASES:
            got = []
            for step in case + ("",):
                k.scans([KEYS[n] for n in step.split("+") if n])
                got.append(k.codes())
            want = EXPECT.get(case)
            good = "--geos" in sys.argv or got == want
            ok = ok and good
            print("%s %s: %s%s" % ("pass" if good else "FAIL", " | ".join(case), got,
                                   "" if good else ", GEOS 2.0: %s" % want), flush=True)
    finally:
        k.s.close()
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
