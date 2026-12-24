#!/usr/bin/env python3
"""The print spooler's banks in VICE (docs/design/DESIGN.md "Print spooler";
src/kernal/spool.s): SpoolInit as module 92 calls it with
spool='s first and fourth characters (since 0.9.1 the extra banks come
from bank 255 down, in the legacy area the task slots leave; the drives
keep theirs): the ring always takes all the slots leave (4 MB with 4
slots of 512 KB); spool= (128, 1024, 2048; none or "5000": 1 MB) is its
part never lent to programs, spoolMin (since 2026-12-13, lend.s); 8
slots of 512 KB leave 2 MB, 8 of 768 KB fill the area (27-28 only).
The banks from tools/dev/harness/reumap.py. Reads spoolExtra,
spoolBase, driveLimit, spoolMin.
Usage: tests/spool/sp1.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, harness  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
import reumap  # noqa: E402  (tools/dev/harness: src/inc/reumap.inc)

DRIVE_TYPE, RAM_BASE, RAM_EXP_SIZE = 0x848E, 0x88C7, 0x88C3


def main():
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("spool-sp1", 6727, [])
    v = g.v
    check = g.check
    try:
        v.resume()
        time.sleep(5)
        v.ping()
        jt = v.mem_get(0xC1C3, 0xC1C5)
        cid = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        start = harness.TRAMPOLINE
        si = kern["SpoolInit"]

        def init(a, x):
            code = [0x78, 0xA9, 0x30, 0x85, 0x01, 0xA9, a, 0xA2, x, 0x20, si & 0xFF, si >> 8]
            end = start + len(code)
            code += [0x4C, end & 0xFF, end >> 8]
            v.mem_set(start, bytes(code))
            v.regs_set({"PC": start})
            v.resume()
            time.sleep(1)
            v.ping()
            return tuple(v.mem_get(kern[n], kern[n])[0] for n in ("spoolExtra", "spoolBase", "driveLimit"))

        limit = reumap.LEGACY + 1                           # (driveLimit: legacyFirst + 1)
        free = reumap.LEGACY_BANKS - 4 * 8                  # (4 slots of 512 KB)
        smin = lambda: v.mem_get(kern["spoolMin"], kern["spoolMin"])[0]
        check("none: all the slots leave (%d from bank 255 down), 1 MB of it never lent" % free,
              init(0, 0) + (smin(),), (free, 256 - free, limit, 14))
        check("128 KB: the same ring, none of it kept from programs", init(ord("1"), 0) + (smin(),),
              (free, 256 - free, limit, 0))
        check("1024 KB: 14 banks never lent", init(ord("1"), ord("0")) + (smin(),), (free, 256 - free, limit, 14))
        check("2048 KB: 30 banks never lent", init(ord("2"), ord("4")) + (smin(),), (free, 256 - free, limit, 30))
        slots = kern["taskSlots"]
        keep = v.mem_get(slots, slots)[0]
        v.mem_set(slots, b"\x08")                         # 8 slots of 512 KB
        check("8 slots of 512 KB: the last 2 MB to the queue", init(ord("1"), ord("0")), (32, 224, limit))
        size = v.mem_get(RAM_EXP_SIZE, RAM_EXP_SIZE)[0]
        v.mem_set(RAM_EXP_SIZE, bytes([reumap.LEGACY_BANKS // 8]))   # 8 slots fill it
        check("8 slots filling the area: banks 27-28 only", init(ord("1"), ord("0")), (0, 0, limit))
        v.mem_set(RAM_EXP_SIZE, bytes([size]))
        v.mem_set(slots, bytes([keep]))
        check("5000: not a size, as none", init(ord("5"), ord("0")) + (smin(),), (free, 256 - free, limit, 14))
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
