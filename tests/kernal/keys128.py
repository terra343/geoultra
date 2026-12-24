#!/usr/bin/env python3
"""The C128's keyboard: what each of its 88 matrix positions gives a program
(keyData, through keyVector), alone and with SHIFT, C=, CTRL and ALT. Each
position is presented to the kernal's own scan in x128: every read of the
CIA's rows ($DC01) is stopped, and the 8502 gets the rows of the keys that
count as held, for the columns selected at that moment ($DC00, and $D02F for
the 24 extra keys). GEOS 128 2.0 is a black box here (harness128.py).

Usage: tests/kernal/keys128.py [--geos] [--part I/N] [--idle]
       --geos: GEOS 128 itself, else GeoUltra128 (compared with EXPECT)
       --idle: only what the scan reads with no key held
"""
import argparse
import os
import socket
import struct
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
import harness128                               # noqa: E402
from vicemon import CMD_CHECKPOINT_SET, RESP_CHECKPOINT     # noqa: E402

STUB, COUNT, CODES = 0x4200, 0x4380, 0x4381     # the program's memory
OP_LOAD = 1
BUDGET = 160                                    # reads of the rows for a key at most (7 scans)
IDLE = "--idle" in sys.argv
LSHIFT, CTRL, CBM, ALT = 15, 58, 61, 80         # matrix positions
EXTRA = range(64, 88)
# What GEOS 128 2.0 gave for the 24 extra keys (2026-12-24); SHIFT and CTRL
# change nothing, C= sets bit 7 (and the keypad's minus becomes "_")
EXPECT = [0x19, 0x38, 0x35, 0x09, 0x32, 0x34, 0x37, 0x31, 0x1B, 0x2B, 0x2D, 0x0A, 0x0B, 0x36, 0x39, 0x33,
          0x1A, 0x30, 0x2E, 0x10, 0x11, 0x08, 0x1E, 0x07]
N, V, U, Z, C = 0x80, 0x40, 0x20, 0x02, 0x01


class Keys:
    def __init__(self, system):
        self.s, self.v, self.seen = system, system.vice, set()
        self.v.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.trace = []
        system.restore()
        # keyVector: keyData to the list
        system.write("front", STUB, [0xAE, 0x80, 0x43, 0xAD, 0x04, 0x85, 0x9D, 0x81, 0x43, 0xEE, 0x80, 0x43, 0x60])
        system.write("front", COUNT, [0] * 17)
        system.write("front", 0x849B, [0, 0])           # appMain
        system.write("front", 0x84A3, [STUB & 255, STUB >> 8])
        self.v.regs_set({"PC": system.main_address(), "FL": 0x20})
        body = struct.pack("<HHBBBB", 0xDC01, 0xDC01, 1, 1, OP_LOAD, 0)
        self.v.request(CMD_CHECKPOINT_SET, body)

    def rows(self, held):
        cols = self.v.mem_get(0xDC00, 0xDC00, "io")[0] | self.v.mem_get(0xD02F, 0xD02F, "io")[0] << 8
        out = 0xFF
        for k in held:
            if not cols >> (k // 8) & 1:
                out &= ~(1 << (k % 8))
        return out

    def step(self, held):
        """On to the next read of the rows, answered for the keys HELD."""
        v = self.v
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        r = v.regs_get()
        op = v.mem_get(r["PC"] - 3, r["PC"] - 1, "cpu")
        if bytes(op[1:]) != b"\x01\xDC":
            self.seen.add("other " + bytes(op).hex())
            return
        row, fl = self.rows(held), r["FL"]
        reg = {0xAD: "A", 0xAE: "X", 0xAC: "Y"}.get(op[0])
        self.trace.append("%02X%d" % (v.mem_get(0xDC00, 0xDC00, "io")[0], v.mem_get(0xD02F, 0xD02F, "io")[0] & 7)) if IDLE else None
        self.seen.add("%02X" % op[0])
        if reg:
            fl = fl & ~(N | Z) | (row & N) | (Z if row == 0 else 0)
            v.regs_set({reg: row, "FL": fl})
        elif op[0] == 0xCD:
            d = r["A"] - row
            v.regs_set({"FL": fl & ~(N | Z | C) | (d & N) | (Z if d == 0 else 0) | (C if d >= 0 else 0)})
        else:
            self.seen.add("unknown %02X" % op[0])

    def count(self):
        return self.s.read("front", COUNT, COUNT)[0]

    def key(self, held):
        """The codes the program gets while HELD are down (None: nothing)."""
        self.s.write("front", COUNT, [0])
        for _ in range(BUDGET):
            self.step(held)
            if self.count():
                break
        n = self.count()
        codes = list(self.s.read("front", CODES, CODES + max(n, 1) - 1)) if n else []
        for _ in range(BUDGET // 2):
            self.step(())
        return codes[0] if codes else None


def cases():
    out = [("", (k,)) for k in range(88)]
    for name, mod in (("shift", LSHIFT), ("cbm", CBM), ("ctrl", CTRL), ("alt", ALT)):
        out += [(name, (mod, k)) for k in EXTRA if k != mod]
    out += [("alt", (ALT, k)) for k in (10, 28)] + [("shift+cbm", (LSHIFT, CBM, k)) for k in EXTRA]
    return out


def expected(name, key):
    """GEOS 128's code, or None where this test has no reference."""
    if key < 64 or name not in ("", "shift", "ctrl", "cbm"):
        return None
    code = EXPECT[key - 64]
    return code if name != "cbm" else 0x5F if code == 0x2D else code | 0x80


def main():
    bad = 0
    ap = argparse.ArgumentParser()
    ap.add_argument("--geos", action="store_true")
    ap.add_argument("--idle", action="store_true")
    ap.add_argument("--part", default="0/1")
    a = ap.parse_args()
    i, n = map(int, a.part.split("/"))
    system = (harness128.Oracle if a.geos else harness128.GeoUltra)("40", False, "-keys%d" % i)
    try:
        k = Keys(system)
        t = time.time()
        for _ in range(24):
            k.step(())
        print("counts per read:", k.trace) if a.idle else None
        print("idle reads:", sorted(k.seen), "%.2f s" % (time.time() - t), flush=True)
        if a.idle:
            return
        for name, held in cases()[i::n]:
            code = k.key(held)
            want = expected(name, held[-1])
            word = "" if want is None else "pass " if code == want else "FAIL "
            bad += word == "FAIL "
            print("%s%-9s %2d %s%s" % (word, name or "alone", held[-1], "none" if code is None else "$%02X" % code,
                                       ", GEOS 128: $%02X" % want if word == "FAIL " else ""), flush=True)
    finally:
        system.close()
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
