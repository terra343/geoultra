#!/usr/bin/env python3
"""The drives' REU banks moved together (src/kernal/enginecompact.s,
module 169; module 68 Banks0; issue #91) and a task's drive state taken
from the mount table after a switch (Resync), in VICE.

VICE has no UCI, so no image can be mounted here: drive A (the GEOS 2.0
disk, 3 banks) and B (a D81, 13 banks) are the harness's; a native drive
C of 5 banks is planted high in the drive area (its driver state, its
mount table entry and a pattern in its banks), so the free banks are in
gaps and none is long enough. Checks:

0. Room, FE_RESIZE's check: counts only, moves nothing;
1. Banks0 for drive D with more banks than any gap but fewer than all
   free ones: found (C clear), the others moved down in order (A in
   place, B after it, C after B), mBank right after them;
2. ramBase and the mount table entries of the moved drives agree;
3. drive B still reads (the run's OpenDisk, a listing of /b);
4. Resync puts back a spoiled ramBase from the mount table;
   and empties a drive whose entry is empty (unmounted meanwhile);
5. more banks than there are free in all: refused (C set, X
   INSUFF_SPACE), nothing moved;
6. after the run: B's banks hold the D81 byte for byte, C's banks the
   pattern, at their new places.

Usage: python3 tests/engine/compact.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feharness import Engine, D81_SIZE, INSUFF_SPACE, RES  # noqa: E402

PORT = 6573
DRIVE_TYPE, RAM_BASE = 0x848E, 0x88C7
FE_WORK = 0x9F70
FE_INFO = FE_WORK + 62
M_SLOT, M_BANKS, M_BANK = FE_INFO, FE_INFO + 2, FE_INFO + 4
MOUNT_ENTRY, SYS_BANK = 0x0120, 1
STUB = 0x0500                       # jsr OvlCall / .byte module, entry
BUF = 0x4800                        # a page for REU transfers
C_BANK, C_TRACKS = 100, 5


def labels():
    out = {}
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    for line in open(os.path.join(root, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        parts = line.split()
        out[parts[2].lstrip(".")] = int(parts[1], 16)
    return out


def main():
    k = labels()
    e = Engine("compact", PORT)
    v = e.v
    ok = True

    def check(title, got, want):
        nonlocal ok
        if got == want:
            print("pass %s: %s" % (title, got))
        else:
            ok = False
            print("FAIL %s: %s, expected %s" % (title, got, want))

    def dma(cmd, c64, reu_addr, bank, length):
        """A REU transfer with I/O mapped (code for run)."""
        regs = [(0xDF02, c64 & 0xFF), (0xDF03, c64 >> 8), (0xDF04, reu_addr & 0xFF),
                (0xDF05, reu_addr >> 8), (0xDF06, bank), (0xDF07, length & 0xFF),
                (0xDF08, length >> 8), (0xDF0A, 0), (0xDF01, cmd)]
        code = [0xA9, 0x35, 0x85, 0x01]
        for addr, val in regs:
            code += [0xA9, val, 0x8D, addr & 0xFF, addr >> 8]
        return code + [0xA9, 0x30, 0x85, 0x01]

    def call(module, entry, pre=()):
        v.mem_set(STUB, bytes([0x20, k["OvlCall"] & 0xFF, k["OvlCall"] >> 8, module, entry]))
        code = list(pre) + e.jsr(STUB)
        code += [0x08, 0x8E, RES & 0xFF, RES >> 8, 0x68, 0x8D, (RES + 1) & 0xFF, RES >> 8,
                 0xAD, M_BANK & 0xFF, M_BANK >> 8, 0x8D, (RES + 2) & 0xFF, RES >> 8]
        r = e.run(code)
        return r[0], r[1] & 1, r[2]

    def entries():
        e.run(dma(0x91, BUF, MOUNT_ENTRY, SYS_BANK, 128))
        b = v.mem_get(BUF, BUF + 127)
        return [tuple(b[32 * i:32 * i + 4]) for i in range(4)]

    try:
        e.start()
        types = list(v.mem_get(DRIVE_TYPE, DRIVE_TYPE + 3))
        bases = list(v.mem_get(RAM_BASE, RAM_BASE + 3))
        limit = v.mem_get(k["driveLimit"], k["driveLimit"])[0]
        check("drives C and D empty at the start", (types[2], types[3]), (0, 0))
        tracks_at = k["drvTracks"]

        # drive C planted: driver state, mount table entry, a pattern
        v.mem_set(DRIVE_TYPE + 2, bytes([0x84]))
        v.mem_set(RAM_BASE + 2, bytes([C_BANK]))
        v.mem_set(tracks_at + 2, bytes([C_TRACKS]))
        v.mem_set(BUF, bytes([4, C_BANK, C_TRACKS, 0]))
        e.run(dma(0x90, BUF, MOUNT_ENTRY + 64, SYS_BANK, 4))
        pattern = bytes((i * 7 + 3) & 0xFF for i in range(256))
        for i in range(C_TRACKS):
            v.mem_set(BUF, bytes([(b + i) & 0xFF for b in pattern]))
            e.run(dma(0x90, BUF, 0x0000, C_BANK + i, 256) + dma(0x90, BUF, 0xFF00, C_BANK + i, 256))

        sizes = {0: 3, 1: 13, 2: C_TRACKS}
        bases[2] = C_BANK
        first, last = k.get("FE_FIRST_BANK", 43), limit - 2
        used = sum(sizes.values())
        total_free = last - first + 1 - used
        spans = sorted((bases[i], bases[i] + sizes[i]) for i in sizes)
        gaps, at = [], first
        for s, end in spans:
            gaps.append(s - at)
            at = end
        gaps.append(last + 1 - at)
        want = max(gaps) + 1
        check("the test's layout: no gap long enough, enough in all",
              want <= total_free, True)

        # 0. Room (FE_RESIZE's check): enough in all, nothing moved yet
        before = list(v.mem_get(RAM_BASE, RAM_BASE + 3))
        for n, carry in ((want, 0), (total_free, 0), (total_free + 1, 1)):
            pre = [0xA9, 3, 0x8D, M_SLOT & 0xFF, M_SLOT >> 8, 0xA9, n, 0x8D, M_BANKS & 0xFF, M_BANKS >> 8]
            check("Room for %d of %d free banks: C" % (n, total_free), call(169, 6, pre)[1], carry)
        check("Room: nothing moved", list(v.mem_get(RAM_BASE, RAM_BASE + 3)), before)

        # 1. Banks0 for drive D: moved together, then found
        pre = [0xA9, 3, 0x8D, M_SLOT & 0xFF, M_SLOT >> 8, 0xA9, want, 0x8D, M_BANKS & 0xFF, M_BANKS >> 8]
        x, c, bank = call(68, 3, pre)
        new = list(v.mem_get(RAM_BASE, RAM_BASE + 3))
        order = sorted(sizes, key=lambda i: bases[i])
        expect, at = {}, first
        for i in order:
            expect[i] = at
            at += sizes[i]
        check("Banks0: found (C clear) after moving", c, 0)
        check("the drives in order from the first bank",
              [new[i] for i in sorted(sizes)], [expect[i] for i in sorted(sizes)])
        check("mBank: right after them", bank, at)

        # 2. the mount table follows
        t = entries()
        check("the mount table entries' banks", [t[i][1] for i in sorted(sizes)],
              [expect[i] for i in sorted(sizes)])

        # 3. drive B still reads
        check("drive B lists after the move", len(e.listing("/b")) > 0, True)

        # 4. Resync: a spoiled ramBase put back
        v.mem_set(RAM_BASE + 1, bytes([0x99]))
        call(169, 3)
        check("Resync: drive B's bank from the mount table", v.mem_get(RAM_BASE + 1, RAM_BASE + 1)[0],
              expect[1])

        # 4b. a drive unmounted by another task (its entry empty): emptied
        v.mem_set(BUF, bytes([0, expect[2], 0, 0]))
        e.run(dma(0x90, BUF, MOUNT_ENTRY + 64, SYS_BANK, 4))
        call(169, 3)
        check("Resync: drive C, unmounted meanwhile, is empty; two drives left",
              (v.mem_get(DRIVE_TYPE + 2, DRIVE_TYPE + 2)[0], v.mem_get(0x848D, 0x848D)[0]), (0, 2))
        v.mem_set(BUF, bytes([4, expect[2], C_TRACKS, 0]))
        e.run(dma(0x90, BUF, MOUNT_ENTRY + 64, SYS_BANK, 4))
        call(169, 3)
        check("Resync: mounted again", v.mem_get(DRIVE_TYPE + 2, DRIVE_TYPE + 2)[0], 0x84)

        # 5. more than all: refused, nothing moved
        before = list(v.mem_get(RAM_BASE, RAM_BASE + 3))
        pre = [0xA9, 3, 0x8D, M_SLOT & 0xFF, M_SLOT >> 8, 0xA9, total_free + 1,
               0x8D, M_BANKS & 0xFF, M_BANKS >> 8]
        x, c, _ = call(68, 3, pre)
        check("more than all: refused", (c, x), (1, INSUFF_SPACE))
        check("nothing moved", list(v.mem_get(RAM_BASE, RAM_BASE + 3)), before)
    finally:
        e.stop()

    # 6. the bytes at their new places
    reu = open(__import__("apprun").REU_IMAGE, "rb").read()
    ref = open(e.ref, "rb").read()
    b0 = expect[1] << 16
    check("drive B's banks: the D81 byte for byte", reu[b0:b0 + D81_SIZE] == ref[:D81_SIZE], True)
    good = True
    for i in range(C_TRACKS):
        b = (expect[2] + i) << 16
        page = bytes([(p + i) & 0xFF for p in pattern])
        good &= reu[b:b + 256] == page and reu[b + 0xFF00:b + 0x10000] == page
    check("drive C's banks: the pattern", good, True)
    print("compact: %s" % ("all passed" if ok and e.ok else "FAILED"))
    sys.exit(0 if ok and e.ok else 1)


if __name__ == "__main__":
    main()
