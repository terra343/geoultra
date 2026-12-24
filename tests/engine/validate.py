#!/usr/bin/env python3
"""FE_VALIDATE through gush's validate (#11; src/kernal/enginevalid.s,
src/gush/valid.s), in VICE. Drive B: gush's D81 (gush itself, a VLIR
file); C: a GEOS D64 with a sequential file, a VLIR file and a plain
PRG; D: a native DNP with a folder holding a file. Checks:

1. each disk as made: no error, "0 blocks freed, 0 taken", the blocks in
   use as the image's BAM counts them (every block the check follows is
   one the BAM has, and no other);
2. the BAM wrong (C): a used block marked free is taken, a free one
   marked used is freed; checked again: 0 and 0;
3. damage (C, written with PutBlock, put back after each): a chain into
   another file's block (used twice), a link outside the disk, a VLIR
   record outside it, a directory page linking to itself, the border
   block outside the disk; each report (the part, the file, the block,
   the block before it) and the BAM left as it was;
4. inside D's folder: a file's link outside the disk, reported with its
   name;
5. a D71 (a second run, on C): as made, and a free block of its second
   side (track 40, its BAM in 53/0) marked used: freed, the BAM then as
   made.
Usage: tests/engine/validate.py
"""
import os
import subprocess
import sys
import time
from types import SimpleNamespace

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from gushvice import Gush, OUT  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
import harness  # noqa: E402

GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
GUSH_CVT = os.path.join(ROOT, "build", "gush", "gush.cvt")
WC_CVT = os.path.join(ROOT, "build", "cmds", "wc.cvt")
BUF = 0x8000                            # diskBlkBuf
SPT = [0] + [21] * 17 + [19] * 7 + [18] * 6 + [17] * 5


def off(t, s):
    return (sum(SPT[1:t]) + s) * 256


def d64_used(img):
    """Blocks the D64's BAM has in use (683 less its free counts)."""
    return 683 - sum(img[off(18, 0) + 4 * t] for t in range(1, 36))


def dnp_used(img):
    tracks = len(img) >> 16
    free = 0
    for t in range(1, tracks + 1):
        o = 0x200 + 32 * t                      # 1/2 on: 32 bytes a track
        free += sum(bin(b).count("1") for b in img[o:o + 32])
    return tracks * 256 - free


def geosdisk(*args):
    subprocess.run([sys.executable, GEOSDISK] + list(args), check=True, capture_output=True)


def entries(img, t=18, s=1):
    """[(name, type, data T/S, header T/S, dir T/S, offset)] of a D64."""
    out = []
    while t:
        o = off(t, s)
        for e in range(8):
            p = o + 32 * e + 2
            if img[p]:
                name = img[p + 3:p + 19].split(b"\xa0")[0].decode("latin1")
                out.append((name, img[p], (img[p + 1], img[p + 2]), (img[p + 19], img[p + 20]), (t, s), 32 * e + 2))
        t, s = img[o], img[o + 1]
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    seq = os.path.join(OUT, "notes")
    open(seq, "wb").write(bytes(range(256)) * 3)
    c = os.path.join(OUT, "validate-c.d64")
    d = os.path.join(OUT, "validate-d.dnp")
    for p in (c, d):
        if os.path.exists(p):
            os.remove(p)
    geosdisk("new", c, "--name=valid c")
    geosdisk("add", c, seq, "--seq")
    geosdisk("add", c, GUSH_CVT, WC_CVT)
    geosdisk("new", d, "--name=valid d", "--tracks=4")
    geosdisk("mkdir", d, "docs")
    geosdisk("add", d, seq, "--seq", "--folder=docs")
    geosdisk("add", d, WC_CVT)
    os.environ["APPRUN_DRIVE_C"] = c
    os.environ["APPRUN_DRIVE_D"] = d
    g = Gush("validate", 6675)
    try:
        body(g, open(c, "rb").read(), open(d, "rb").read())
    finally:
        if g.proc.poll() is None:
            g.proc.kill()
    ok = g.ok
    e = os.path.join(OUT, "validate-e.d71")
    if os.path.exists(e):
        os.remove(e)
    geosdisk("new", e, "--name=valid e")
    geosdisk("add", e, WC_CVT)
    os.environ["APPRUN_DRIVE_C"] = e
    del os.environ["APPRUN_DRIVE_D"]
    g = Gush("validate71", 6677)
    try:
        d71(g, open(e, "rb").read())
    finally:
        if g.proc.poll() is None:
            g.proc.kill()
    ok = ok and g.ok
    print("validate: all passed" if ok else "validate: FAILED")
    sys.exit(0 if ok else 1)


def d71(g, img):
    """5. (above); helpers as in body()."""
    h = helpers(g)
    used = 1366 - sum(img[off(18, 0) + 4 * t] for t in range(1, 36)) - sum(img[off(18, 0) + 0xDD + t - 36] for t in range(36, 71))
    used -= 18                                  # track 53: only 53/0 counted
    h.good("c", used, "E (D71)", 1)
    bam0 = h.block(10, 18, 0)
    side0 = h.block(10, 53, 0)
    bam, side = bytearray(bam0), bytearray(side0)
    o = (40 - 36) * 3                           # track 40, sector 3
    assert side[o] & 8
    side[o] &= ~8 & 0xFF
    bam[0xDD + 4] -= 1
    h.block(10, 18, 0, bam)
    h.block(10, 53, 0, side)
    g.check("E, a block of side 2 marked used: freed", h.validate("c")[1:],
            ["the BAM written anew: 1 block freed, 0 taken"])
    g.check("E's BAM as made again", (h.block(10, 18, 0), h.block(10, 53, 0)) == (bam0, side0), True)
    g.stop()


def helpers(g):
    """VICE started; call, block, validate and good for its drives."""
    v = g.v
    g.start()
    t = harness.jumptab()
    mainloop = 0
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        if p[2].lstrip(".") == "MainLoop":
            mainloop = int(p[1], 16)

    def call(code):
        """code (6502) run from the top of MainLoop (as busy.py)."""
        cid = v.checkpoint(mainloop, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        tr = harness.TRAMPOLINE
        prog = [0x08, 0x78] + code + [0x28]
        end = tr + len(prog)
        prog += [0x4C, end & 0xFF, end >> 8]
        v.mem_set(tr, bytes(prog))
        regs = v.regs_get()
        cid = v.checkpoint(end, temporary=False)
        v.regs_set({"PC": tr})
        v.resume()
        v.wait_event(RESP_CHECKPOINT, timeout=20)
        v.delete_checkpoint(cid)
        v.regs_set(dict((r, regs[r]) for r in ("PC", "A", "X", "Y", "SP", "FL") if r in regs))

    def jsr(name):
        return [0x20, t[name] & 0xFF, t[name] >> 8]

    def block(dev, tr, se, data=None):
        """Drive dev's block read (data None) or written; the drive and
        disk of gush (B) current again after."""
        if data is not None:
            v.mem_set(BUF, bytes(data))
        code = ([0xA9, dev] + jsr("SetDevice")
                + [0xA9, tr, 0x85, 0x04, 0xA9, se, 0x85, 0x05, 0xA9, 0x00, 0x85, 0x0A, 0xA9, 0x80, 0x85, 0x0B]
                + jsr("GetBlock" if data is None else "PutBlock")
                + [0xA9, 9] + jsr("SetDevice"))
        call(code)
        return bytes(v.mem_get(BUF, BUF + 255))

    def validate(drive):
        g.run("validate /" + drive, settle=3)
        end = time.time() + 60
        rows = g.lines()
        while rows[-1] != "$" and time.time() < end:
            v.resume()
            time.sleep(1)
            v.ping()
            rows = g.lines()
        out = []
        for r in reversed(rows[:-1]):
            if r.startswith("$ validate"):
                break
            out.insert(0, r)
        return out

    def good(drive, used, name, files):
        g.check("%s: as made" % name, validate(drive),
                ["%d file%s, %d blocks in use" % (files, "" if files == 1 else "s", used),
                 "the BAM written anew: 0 blocks freed, 0 taken"])

    return SimpleNamespace(call=call, block=block, validate=validate, good=good)


def body(g, cimg, dimg):
    check = g.check
    h = helpers(g)
    block, validate = h.block, h.validate

    def good(drive, used, name):
        h.good(drive, used, name, FILES[drive])

    FILES["c"] = len(entries(cimg)) + len(entries(cimg, 17, 0))
    good("c", d64_used(cimg), "C (D64)")
    good("d", dnp_used(dimg), "D (DNP, a folder)")
    bout = validate("b")
    check("B (gush's D81): no error, nothing changed", bout[1:], ["the BAM written anew: 0 blocks freed, 0 taken"])

    # 2. the BAM wrong
    bam = bytearray(cimg[off(18, 0):off(18, 0) + 256])
    files = dict((e[0], e) for e in entries(cimg))
    nt, ns = files["notes"][2]                  # a used block marked free
    bam[4 * nt] += 1
    bam[4 * nt + 1 + ns // 8] |= 1 << (ns % 8)
    ft, fs = 30, 5                              # a free block marked used
    assert bam[4 * ft + 1 + fs // 8] & (1 << (fs % 8))
    bam[4 * ft] -= 1
    bam[4 * ft + 1 + fs // 8] &= ~(1 << (fs % 8)) & 0xFF
    block(10, 18, 0, bam)
    check("C, the BAM wrong: one block taken, one freed", validate("c")[1:],
          ["the BAM written anew: 1 block freed, 1 taken"])
    check("C's BAM as made again", block(10, 18, 0) == cimg[off(18, 0):off(18, 0) + 256], True)
    good("c", d64_used(cimg), "C checked again")

    # 3. damage, put back after each
    def damage(name, tr, se, patch, want):
        orig = cimg[off(tr, se):off(tr, se) + 256]
        blk = bytearray(orig)
        for i, b in patch.items():
            blk[i] = b
        block(10, tr, se, blk)
        bam0 = block(10, 18, 0)
        check(name, validate("c"), want)
        check(name + ": the BAM left as it was", block(10, 18, 0) == bam0, True)
        block(10, tr, se, orig)

    seq0 = files["notes"][2]
    gush0 = files["gush"][2]                    # its index block
    wc0 = files["wc"][2]
    first_wc = (cimg[off(*wc0) + 2], cimg[off(*wc0) + 3]) if files["wc"][3][0] else wc0
    # notes (before gush in the directory) linking into gush's index
    # block: notes takes it, gush's index is then used twice
    assert list(files)[:2] == ["notes", "gush"]
    damage("a chain into another file's block", seq0[0], seq0[1], {0: gush0[0], 1: gush0[1]},
           ["gush: its VLIR index is bad", "block %d/%d is used twice" % gush0, "no block before it"])
    damage("a link outside the disk", seq0[0], seq0[1], {0: 99, 1: 0},
           ["notes: the file is bad", "a link to 99/0, outside the disk", "the block before it: %d/%d" % seq0])
    damage("a VLIR record outside the disk", gush0[0], gush0[1], {4: 99, 5: 3},
           ["gush: VLIR record 1 is bad", "a link to 99/3, outside the disk", "no block before it"])
    damage("a directory page linking to itself", 18, 1, {0: 18, 1: 1},
           ["directory page 2 is bad", "block 18/1 is used twice", "the block before it: 18/1"])
    damage("the border block outside the disk", 18, 0, {0xAB: 77, 0xAC: 0},
           ["the border block is bad", "a link to 77/0, outside the disk", "no block before it"])

    # 4. inside D's folder: notes' first block linking outside the disk
    def noff(t, s):
        return ((t - 1) * 256 + s) * 256

    def nentries(t, s):
        out = {}
        while t:
            o = noff(t, s)
            for e in range(8):
                p = o + 32 * e + 2
                if dimg[p]:
                    out[dimg[p + 3:p + 19].split(b"\xa0")[0].decode("latin1")] = (dimg[p], dimg[p + 1], dimg[p + 2])
            t, s = dimg[o], dimg[o + 1]
        return out
    root = nentries(dimg[noff(1, 1)], dimg[noff(1, 1) + 1])
    ft, fs = root["docs"][1:]
    inner = nentries(dimg[noff(ft, fs)], dimg[noff(ft, fs) + 1])
    nt, ns = inner["notes"][1:]
    orig = dimg[noff(nt, ns):noff(nt, ns) + 256]
    blk = bytearray(orig)
    blk[0], blk[1] = 99, 0
    block(11, nt, ns, blk)
    check("D, in its folder: a link outside the disk", validate("d"),
          ["notes: the file is bad", "a link to 99/0, outside the disk", "the block before it: %d/%d" % (nt, ns)])
    block(11, nt, ns, orig)
    # the BAM's last track 100 (a drive made smaller kept the old one)
    bam = dimg[noff(1, 2):noff(1, 2) + 256]
    block(11, 1, 2, bam[:8] + b"\x64" + bam[9:])
    good("d", dnp_used(dimg), "D checked again, its last track wrong")
    check("D's BAM: the last track right again", block(11, 1, 2) == bam, True)
    g.stop()


FILES = {"b": 0, "d": 3}


if __name__ == "__main__":
    main()
