#!/usr/bin/env python3
"""The lending table emptied at the cold start, in VICE (src/kernal/init.s
LendClear; lend.s LEND_TABLE in REU bank 1 at $E980).

The Ultimate's REU keeps its contents over a reboot, VICE's starts empty:
on the U64 an earlier session's entries in the table looked lent, so
hibernation saved almost the whole 6 MB area (hibtasku64, 2026-12-16)
and Lend found that room taken. Here the REU image is given such
entries before VICE starts (slots 1-7 "lent" up to bank 254). Checked:
at MainLoop the table is empty, and LendTop with A = 8 (one slot's own
area) gives 8, not 94.
Usage: tests/kernal/lendcold.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
import gushvice  # noqa: E402
from gushvice import Gush, harness  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

TABLE = 0x01E980                                    # REU bank 1, $E980
STALE = bytes([200, 210, 220, 230, 240, 250, 180, 170, 10, 10, 10, 10, 10, 5, 8, 9])
BUF, RES = 0x5000, 0x5200


def main():
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    made = gushvice.apprun.reu_image

    def stale_image():                              # an earlier session's
        made()                                      # table left in the REU
        with open(gushvice.apprun.REU_IMAGE, "r+b") as f:
            f.seek(TABLE)
            f.write(STALE)
    gushvice.apprun.reu_image = stale_image
    g = Gush("kernal-lendcold", 6729, [])
    gushvice.apprun.reu_image = made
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

        v.mem_set(BUF, b"\xEE" * 16)
        run(ldw(BUF, 0x02) + ldw(TABLE & 0xFFFF, 0x04) + ldw(16, 0x06) + [0xA9, TABLE >> 16, 0x85, 0x08]
            + [0xA0, 0x91] + jsr("SysRAMOp"))       # (REU_FETCH)
        check("at MainLoop: the table empty (the earlier session's entries gone)",
              bytes(v.mem_get(BUF, BUF + 15)), bytes(16))
        run([0xA9, 8] + jsr("LendTop") + [0x8D, RES & 0xFF, RES >> 8])
        check("LendTop: one slot's own 8 banks, nothing lent", v.mem_get(RES, RES)[0], 8)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
