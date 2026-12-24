#!/usr/bin/env python3
"""The system's hourglass and backup=off, in VICE (#17; src/kernal/busy.s).
VICE has no Ultimate, so the write-back itself does not run here
(tests/engine/backupu64.py checks backup=off on the U64); this calls
DrivePrep as the write-back does before each changed drive:

1. backupOff 0: sprite 0's picture is the hourglass (inc/hourglass.inc),
   the drive's flags unchanged;
2. backupOff F_BACKUP (SETTINGS.INI [system] backup=off): the drive
   counts as backed up (F_BACKUP set), X kept;
3. a few frames of MainLoop later: the program's pointer is back
   (irq.s PtrPic copies msePicPtr's picture every frame).
Usage: tests/kernal/busy.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
import harness  # noqa: E402

SPRITE0 = 0x8A00
F_BACKUP = 0x04
RESULT = 0x02F0


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def hourglass():
    """The 42 bytes of src/inc/hourglass.inc."""
    out = []
    for line in open(os.path.join(ROOT, "src", "inc", "hourglass.inc")):
        if line.strip().startswith(".byte"):
            out += [int(x.strip().lstrip("$"), 16) for x in line.split(".byte")[1].split(";")[0].split(",")]
    return bytes(out)


def main():
    k = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    g = Gush("busy", 6674)
    try:
        body(g, k)
    finally:
        if g.proc.poll() is None:
            g.proc.kill()
    print("busy: all passed" if g.ok else "busy: FAILED")
    sys.exit(0 if g.ok else 1)


def body(g, k):
    v, check = g.v, g.check
    v.resume()
    time.sleep(20)
    v.ping()
    glass = hourglass()
    mainloop = k["MainLoop"]

    def run(prog):
        """prog at the trampoline from the top of MainLoop, then MainLoop
        again with the registers as they were (as tests/kernal/keysde.py)."""
        cid = v.checkpoint(mainloop, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        tr = harness.TRAMPOLINE
        prog = [0x08, 0x78] + prog + [0x28]
        end = tr + len(prog)
        prog = prog + [0x4C, end & 0xFF, end >> 8]
        v.mem_set(tr, bytes(prog))
        regs = v.regs_get()
        cid = v.checkpoint(end, temporary=False)
        v.regs_set({"PC": tr})
        v.resume()
        v.wait_event(RESP_CHECKPOINT, timeout=10)
        v.delete_checkpoint(cid)
        v.regs_set(dict((r, regs[r]) for r in ("PC", "A", "X", "Y", "SP", "FL") if r in regs))

    prep, flags, off = k["DrivePrep"], k["drvFlags"], k["backupOff"]
    drive = 1
    pointer = bytes(v.mem_get(SPRITE0, SPRITE0 + 62))
    check("the pointer is not the hourglass to begin with", pointer[:42] != glass, True)
    for setting, want in ((0, 0), (F_BACKUP, F_BACKUP)):
        v.mem_set(off, bytes([setting]))
        v.mem_set(flags + drive, b"\x00")
        run([0xA2, drive, 0x20, prep & 0xFF, prep >> 8, 0x8E, RESULT & 0xFF, RESULT >> 8])
        pic = bytes(v.mem_get(SPRITE0, SPRITE0 + 62))
        name = "backup=off" if setting else "default"
        check("%s: the hourglass in sprite 0's picture" % name, (pic[:42] == glass, pic[42:] == bytes(21)),
              (True, True))
        check("%s: the drive's F_BACKUP; X kept" % name,
              (v.mem_get(flags + drive, flags + drive)[0] & F_BACKUP, v.mem_get(RESULT, RESULT)[0]),
              (want, drive))
        v.resume()
        time.sleep(1)                               # (MainLoop's frames: PtrPic)
        v.ping()
        check("%s: the program's pointer back after MainLoop" % name,
              bytes(v.mem_get(SPRITE0, SPRITE0 + 62)) == pointer, True)
    v.mem_set(off, b"\x00")
    v.mem_set(flags + drive, b"\x00")
    g.stop()


if __name__ == "__main__":
    main()
