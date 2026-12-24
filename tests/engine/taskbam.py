#!/usr/bin/env python3
"""A native (DNP) drive's block map across task switches (issue #95;
src/kernal/enginecompact.s Resync, src/drivers/reudrv.s natLoaded and
bamDrive), in VICE. The working copy of the map lies in REU bank 1, one
for all tasks; each task's RAM says whose it is.

Drives C (8 tracks, a file of 700 blocks) and D (8 tracks, empty) are
DNPs made here. Task 0 opens C, then makes B its drive (SetDevice and a
FindFile, as a program that fetches its own code: C's header and map stay
the ones in memory, as on GEOS 2.0). Task 1 opens D. Back in task 0:
1. SetDevice C and CalcBlksFree: C's free blocks, not D's;
2. curDirHead is C's header again, not drive B's;
3. a block of the file on C, free on D: AllocateBlock says BAD_BAM;
4. SetNextFree from 1/64: the first free block of C after it, and
   PutDirHead. After the run C's header, its files' blocks and the rest of
   its map are as they were, D's image all of it.
5. Task 1 closed while it has D open: C's count again.
6. A VLIR file open on C with a record just written (its index and C's
   map not yet on the disk; the switch writes them): a new task is a new
   one, not task 0's own slot; then a second record, B current at the
   switch. After the run both records are in the file's index on C, their
   blocks used in C's map, and nothing was written on B.
The programs' part is code run from MainLoop, with the desktop's own work
(appMain) switched off meanwhile.
Usage: tests/engine/taskbam.py
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, harness, KEY_STUB  # noqa: E402
import apprun  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness", "engine")
KEY_UP, KEY_DOWN, CR = 16, 17, 13
YES_XY = (64 + 8 + 20, 32 + 72 + 8)                # (DEF_DB_POS at 64, 32; YES at card 1)
CODE, NONE, RES, IDLE = 0x7F40, 0x7FD0, 0x7FE0, 0x7FFE           # (free above GEOS's background screen)
APP_MAIN, CUR_DRIVE, CUR_DIR_HEAD = 0x849B, 0x8489, 0x8200
OPEN_DISK, CALC_BLKS_FREE, SET_NEXT_FREE, PUT_DIR_HEAD = 0x9014, 0x9020, 0x9024, 0x901C   # (vectors)
ALLOCATE_BLOCK = 0x9048
FILE_HEADER, CUR_RECORD = 0x8100, 0x8496
BAD_BAM = 6
FE_RUNSYS, FE_CHDIR = 22, 11
FILE_BLOCKS = 700


def geosdisk(*args):
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")] + list(args),
                   check=True, capture_output=True)


def is_free(img, t, s):
    """Block t/s free in a DNP's map (from 1/2 offset $20, bit 7 first)."""
    return bool(img[0x200 + 32 * t + s // 8] & (0x80 >> (s & 7)))


def free_blocks(img):
    tracks = len(img) >> 16
    return sum(is_free(img, t, s) for t in range(1, tracks + 1) for s in range(256))


def next_free(img, t, s):
    """The first free block after t/s."""
    while True:
        s += 1
        if s == 256:
            t, s = t + 1, 0
        if is_free(img, t, s):
            return t, s


def main():
    os.makedirs(OUT, exist_ok=True)
    big = os.path.join(OUT, "big")
    open(big, "wb").write(bytes(i & 0xFF for i in range(FILE_BLOCKS * 254)))
    paths = []
    for name in "cd":
        p = os.path.join(OUT, "taskbam-%s.dnp" % name)
        if os.path.exists(p):
            os.remove(p)
        geosdisk("new", p, "--name=task %s" % name, "--tracks=8")
        paths.append(p)
    geosdisk("add", paths[0], big, "--seq")
    geosdisk("add", paths[0], os.path.join(ROOT, "build", "gush", "gush.cvt"))      # (any VLIR file)
    img_c, img_d = (open(p, "rb").read() for p in paths)
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    os.environ["APPRUN_DRIVE_C"], os.environ["APPRUN_DRIVE_D"] = paths
    g = Gush("taskbam", 6687)
    check, v = g.check, g.v
    fe = kern["ExtTable"] + 30
    jumptab = harness.jumptab()

    def settle(s=2):
        time.sleep(s)
        v.ping()

    def kbyte(name):
        return v.mem_get(kern[name], kern[name])[0]

    def jsr(a):
        return [0x20, a & 0xFF, a >> 8]

    def vec(a):
        """The driver routine at the vector A (CallRoutine: A, X = its address)."""
        return [0xAD, a & 0xFF, a >> 8, 0xAE, (a + 1) & 0xFF, a >> 8] + jsr(jumptab["CallRoutine"])

    def device(d):
        return [0xA9, d] + jsr(jumptab["SetDevice"])

    def store(reg, at):
        return [{"X": 0x8E, "A": 0x8D}[reg], (RES + at) & 0xFF, RES >> 8]

    def zp(a, at):
        return [0xA5, a] + store("A", at)

    count = [0xA9, 0x00, 0x85, 0x0C, 0xA9, 0x82, 0x85, 0x0D] + vec(CALC_BLKS_FREE) + zp(0x0A, 0) + zp(0x0B, 1)

    def run(code):
        """CODE from MainLoop, once; appMain then does nothing. The 16
        result bytes."""
        code = [0xA9, IDLE & 0xFF, 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8,
                0xA9, IDLE >> 8, 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8] + code + [0xA9, 1] + store("A", 15) + [0x60]
        assert len(code) <= NONE - CODE
        v.mem_set(CODE, bytes(code))
        v.mem_set(RES, bytes(16))
        v.mem_set(IDLE, b"\x60")
        v.mem_set(APP_MAIN, bytes([CODE & 0xFF, CODE >> 8]))
        done = g.until(lambda: v.mem_get(RES + 15, RES + 15)[0], 1)
        if done != 1:
            check("the code ran", done, 1)
        return v.mem_get(RES, RES + 15)

    def popup():
        v.mem_set(kern["taskReq"], b"\x80")
        v.resume()
        settle(3)

    def key(c, s=1.5):
        head = kbyte("qHead")
        v.mem_set(kern["keyQueue"] + head, bytes([c]))
        v.mem_set(kern["qHead"], bytes([(head + 1) & 15]))
        v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x80]))
        v.resume()
        settle(s)

    def switch(to, *keys):
        popup()
        for c in keys:
            key(c)
        check("in task %d" % to, g.until(lambda: kbyte("taskCur"), to), to)

    def blocks(r):
        return r[0] | r[1] << 8

    try:
        start = harness.TRAMPOLINE
        nm, desk = 0x4F00, 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
                0xA9, nm & 0xFF, 0x85, 0x02, 0xA9, nm >> 8, 0x85, 0x03, 0xA9, FE_CHDIR] + jsr(fe) \
            + [0xA9, desk & 0xFF, 0x85, 0x02, 0xA9, desk >> 8, 0x85, 0x03, 0xA9, FE_RUNSYS] + jsr(fe)
        end = start + len(code)
        code += [0x4C, end & 0xFF, end >> 8]
        v.resume()
        settle(5)
        jt = v.mem_get(0xC1C3, 0xC1C5)
        cid = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        v.mem_set(start, bytes(code))
        v.mem_set(nm, b"/b\0")
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)

        open_c = device(10) + vec(OPEN_DISK)
        open_d = device(11) + vec(OPEN_DISK)
        want_c, want_d = free_blocks(img_c), free_blocks(img_d)
        check("the images' free blocks differ", want_c != want_d, True)
        check("task 0: C's free blocks", blocks(run(open_c + count)), want_c)
        run(device(9))                              # (C's map stays the one in memory)
        switch(1, KEY_DOWN, CR)
        settle(8)
        check("task 1: D's free blocks", blocks(run(open_d + count)), want_d)
        switch(0, KEY_UP, CR)

        # 1. the count
        check("back in task 0: C's free blocks", blocks(run(device(10) + count)), want_c)

        # 2. the header; then writing
        v.mem_set(NONE, b"no such file\0")
        run(open_c + device(9) + [0xA9, NONE & 0xFF, 0x85, 0x0E, 0xA9, NONE >> 8, 0x85, 0x0F] + jsr(jumptab["FindFile"]))
        check("still C's map, after a FindFile that looked on drive E too", kbyte("bamDrive"), 10)
        head = bytes(v.mem_get(CUR_DIR_HEAD, CUR_DIR_HEAD + 255))
        check("curDirHead: C's name in it", b"task c" in head, True)
        switch(1, KEY_DOWN, CR)
        run(open_d)
        switch(0, KEY_UP, CR)
        check("curDirHead: C's header again", g.until(  # (taskCur is 0 just before it is read)
            lambda: bytes(v.mem_get(CUR_DIR_HEAD, CUR_DIR_HEAD + 255)) == head, True), True)
        check("its drive still B", v.mem_get(CUR_DRIVE, CUR_DRIVE)[0], 9)
        used = next((t, s) for t in range(1, 9) for s in range(64, 256)
                    if not is_free(img_c, t, s) and is_free(img_d, t, s))
        r = run(device(10) + [0xA9, used[0], 0x85, 0x0E, 0xA9, used[1], 0x85, 0x0F]
                + jsr(ALLOCATE_BLOCK) + store("X", 0))
        check("AllocateBlock of C's block %d/%d, in use there: BAD_BAM" % used, r[0], BAD_BAM)
        want = next_free(img_c, 1, 64)
        r = run(device(10) + [0xA9, 1, 0x85, 0x08, 0xA9, 64, 0x85, 0x09] + vec(SET_NEXT_FREE)
                + store("X", 0) + zp(0x08, 1) + zp(0x09, 2) + vec(PUT_DIR_HEAD) + store("X", 3))
        check("SetNextFree on C (X, block; PutDirHead's X)", (r[0], (r[1], r[2]), r[3]), (0, want, 0))
        run(open_c)

        # 5. task 1 closed
        run(device(9))
        switch(1, KEY_DOWN, CR)
        run(open_d)
        popup()
        key(KEY_DOWN)
        key(KEY_DOWN)
        key(CR, 5)                                  # (close task: asks)
        g.click(*YES_XY)
        check("task 1 closed: in task 0", g.until(lambda: kbyte("taskCur"), 0), 0)
        settle(2)
        check("C's free blocks (one taken)", blocks(run(device(10) + count)), want_c - 1)

        # 6. a VLIR file with changes at the switch
        v.mem_set(NONE, b"gush\0")
        record = jsr(jumptab["AppendRecord"]) + [0xA9, 0x00, 0x85, 0x10, 0xA9, 0x82, 0x85, 0x11,
                                                 0xA9, 100, 0x85, 0x06, 0xA9, 0, 0x85, 0x07] \
            + jsr(jumptab["WriteRecord"]) + store("X", 1)
        r = run(open_c + [0xA9, NONE & 0xFF, 0x85, 0x02, 0xA9, NONE >> 8, 0x85, 0x03]
                + jsr(jumptab["OpenRecordFile"]) + store("X", 0) + record)
        check("a VLIR file on C opened, a record written", (r[0], r[1]), (0, 0))
        index = v.mem_get(kern["indexTS"], kern["indexTS"] + 1)
        switch(1, KEY_DOWN, CR)
        settle(8)
        switch(0, KEY_UP, CR)
        r = run(record + device(9))
        check("a second one, then B the drive", r[1], 0)
        n = v.mem_get(CUR_RECORD, CUR_RECORD)[0]
        switch(1, KEY_DOWN, CR)
        switch(0, KEY_UP, CR)
        # ... and with B's header and map read before the switch: C's stay C's
        r = run(device(10) + record + vec(PUT_DIR_HEAD) + device(9) + vec(OPEN_DISK) + store("X", 2))
        check("a third, C's map written, B's disk opened", (r[1], r[2]), (0, 0))
        head = bytes(v.mem_get(CUR_DIR_HEAD, CUR_DIR_HEAD + 255))
        switch(1, KEY_DOWN, CR)
        switch(0, KEY_UP, CR)
        check("curDirHead: B's again", g.until(
            lambda: bytes(v.mem_get(CUR_DIR_HEAD, CUR_DIR_HEAD + 255)) == head, True), True)
        header = bytes(v.mem_get(FILE_HEADER, FILE_HEADER + 255))
        settle(2)
        bases = list(v.mem_get(0x88C7, 0x88CA))
        g.png("taskbam")
    finally:
        g.stop()
    reu = open(apprun.REU_IMAGE, "rb").read()
    now_c = reu[bases[2] << 16:(bases[2] << 16) + len(img_c)]
    now_d = reu[bases[3] << 16:(bases[3] << 16) + len(img_d)]
    now_b = reu[bases[1] << 16:(bases[1] << 16) + os.path.getsize(g.disk)]
    at = ((index[0] - 1) << 16) + (index[1] << 8)
    check("the file's index on C as in memory", now_c[at:at + 256] == header, True)
    recs = [(header[2 * i + 2], header[2 * i + 3]) for i in (n - 1, n, n + 1)]
    check("the records in it, their blocks apart", all(t for t, _ in recs) and len(set(recs)), 3)
    taken = {want} | set(recs)
    check("those blocks were free before", [is_free(img_c, *b) for b in taken], [True] * 4)
    wrong = [(t, s) for t in range(1, 9) for s in range(256)
             if is_free(now_c, t, s) != (is_free(img_c, t, s) and (t, s) not in taken)]
    check("C's map: only the four new blocks used (else: blocks)", wrong[:6], [])
    check("C's header unchanged", now_c[0x100:0x200] == img_c[0x100:0x200], True)
    check("B's image unchanged", now_b == open(g.disk, "rb").read(), True)
    check("D's image unchanged", now_d == img_d, True)
    print("taskbam: all passed" if g.ok else "taskbam: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
