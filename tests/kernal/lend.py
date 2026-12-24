#!/usr/bin/env python3
"""REU lent to programs from the pool, in VICE (src/kernal/lend.s; the
user's decisions of 2026-12-13): the legacy area from legacyFirst holds
the task slots' own REU (4 x 512 KB by default) and above them the pool;
a program borrows up to 2 MB in all at its start (Lend, as StartAppl
calls it), GeoUltra's own programs (class "GU ...", gush) nothing; the
print queue takes the rest of the pool while it is empty, and a program
borrows nothing above the queue while it holds jobs. Checked: ramExpSize
and lentBase, DoRAMOp's banks (own area, then the lent ones) against the
physical REU, the queue's ring (spoolExtra, spoolBase), LendFree, and
LendTop (what hibernation saves). The banks from tools/dev/harness/
reumap.py.
Usage: tests/kernal/lend.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, harness  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
import reumap  # noqa: E402  (tools/dev/harness: src/inc/reumap.inc)

RAM_EXP_SIZE, FILE_HEADER, O_GHFNAME = 0x88C3, 0x8100, 0x4D
QHEAD, Q_HEAD, Q_TAIL, SYS_BANK = 0xE700, 4, 7, 1
BUF, RES = 0x5000, 0x5200
OWN, MAX = 8, 32                                    # 512 KB own, 2 MB in all


def main():
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("kernal-lend", 6728, [])
    v = g.v
    check = g.check
    byte = lambda name: v.mem_get(kern[name], kern[name])[0]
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

        def run(code):
            prog = [0x78, 0xA9, 0x30, 0x85, 0x01] + code
            end = start + len(prog)
            prog += [0x4C, end & 0xFF, end >> 8]
            v.mem_set(start, bytes(prog))
            v.regs_set({"PC": start})
            cp = v.checkpoint(end)
            v.resume()
            v.wait_event(RESP_CHECKPOINT, timeout=30)
            v.delete_checkpoint(cp)

        def jsr(name):
            return [0x20, kern[name] & 0xFF, kern[name] >> 8]

        def ldw(value, zp):
            return [0xA9, value & 0xFF, 0x85, zp, 0xA9, value >> 8, 0x85, zp + 1]

        def ram(op, c64, reu_bank, reu_addr, length, system=False):
            """StashRAM/FetchRAM (programs' banks) or SysRAMOp (physical)."""
            code = ldw(c64, 0x02) + ldw(reu_addr, 0x04) + ldw(length, 0x06) + [0xA9, reu_bank, 0x85, 0x08]
            if system:
                code += [0xA0, 0x90 if op == "stash" else 0x91] + jsr("SysRAMOp")
            else:
                code += jsr("StashRAM" if op == "stash" else "FetchRAM")
            code += [0x8E, RES & 0xFF, RES >> 8]
            run(code)
            return v.mem_get(RES, RES)[0]

        def lend(cls):
            v.mem_set(FILE_HEADER + O_GHFNAME, cls.encode().ljust(20, b"\0"))
            run(jsr("Lend"))
            return (v.mem_get(RAM_EXP_SIZE, RAM_EXP_SIZE)[0], byte("lentBase"),
                    byte("spoolExtra"), byte("spoolBase"))

        first = byte("legacyFirst")
        pool = first + 4 * OWN
        check("the defaults: legacyFirst, ownBanks, maxBanks, spoolMin",
              (first, byte("ownBanks"), byte("maxBanks"), byte("spoolMin")), (reumap.LEGACY, OWN, MAX, 14))
        check("the desktop (GU Desktop) borrows nothing; the queue all of the pool",
              lend("GU Desktop"), (OWN, 0, 256 - pool, pool))
        got = lend("geoWrite    V2.1")
        check("a program: 2 MB in all, the pool's first %d banks lent, the queue above them" % (MAX - OWN),
              got, (MAX, pool, 256 - pool - (MAX - OWN), pool + MAX - OWN))
        v.mem_set(BUF, bytes(range(256)))
        ram("stash", BUF, OWN, 0x1200, 256)             # its bank 8: the first lent
        ram("stash", BUF, OWN - 1, 0x1200, 256)         # its bank 7: its own last
        v.mem_set(BUF, bytes(256))
        ram("fetch", BUF, pool, 0x1200, 256, system=True)
        check("its bank 8 is the pool's first bank", bytes(v.mem_get(BUF, BUF + 255)), bytes(range(256)))
        v.mem_set(BUF, bytes(256))
        ram("fetch", BUF, byte("legacyBase") + OWN - 1, 0x1200, 256, system=True)
        check("its bank 7 is its own area's last", bytes(v.mem_get(BUF, BUF + 255)), bytes(range(256)))
        check("its bank 32 is past its REU: an error", ram("fetch", BUF, MAX, 0, 1), 0x0D)
        run([0xA9, 4 * OWN] + jsr("LendTop") + [0x8D, RES & 0xFF, RES >> 8])
        check("hibernation saves the slots' areas and the lent banks",
              v.mem_get(RES, RES)[0], 4 * OWN + MAX - OWN)

        hdr = bytearray(19)
        ram("fetch", BUF, SYS_BANK, QHEAD, 19, system=True)
        hdr[:] = v.mem_get(BUF, BUF + 18)
        hdr[Q_HEAD:Q_HEAD + 3] = bytes([1, 0x40, 0x10])  # a job waiting
        v.mem_set(BUF, bytes(hdr))
        ram("stash", BUF, SYS_BANK, QHEAD, 19, system=True)
        check("GU Desktop again: its banks back; the queue holds a job, its ring stays",
              lend("GU Desktop"), (OWN, 0, 256 - pool - (MAX - OWN), pool + MAX - OWN))
        check("a program while the queue holds a job: only below the ring",
              lend("geoPaint    V2.0"), (MAX, pool, 256 - pool - (MAX - OWN), pool + MAX - OWN))
        hdr[Q_HEAD:Q_HEAD + 3] = hdr[Q_TAIL:Q_TAIL + 3]  # the job played: empty
        v.mem_set(BUF, bytes(hdr))
        ram("stash", BUF, SYS_BANK, QHEAD, 19, system=True)
        run([0xA2, 0] + jsr("LendFree"))
        check("LendFree (the task closed), the queue empty: all of the pool to the queue again",
              (byte("spoolExtra"), byte("spoolBase")), (256 - pool, pool))
        check("gush borrows nothing", lend("gush")[:2], (OWN, 0))

    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
