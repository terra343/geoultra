#!/usr/bin/env python3
"""A drive unmounted in another task (the user's hand test of Beta 5,
2026-12-23: it stayed in the first task's sidebar; src/desktop/taskback.s,
guTaskBack $C0FF, set by module 169 on every switch back). The desktop at
"/", drives A-C. VICE has no Ultimate to unmount from: task 1 empties C's
entry in the REU's mount table (bank 1, $0160), as FE_UMOUNT leaves it.
1. a new task and back: nothing changed, the drives as before;
2. C's entry emptied in task 1, back: one drive less in the sidebar and
   in the list, driveType 0; task 0 was in /c: now at "/";
3. there and back again: nothing read anew (the cursor stays).
Screen: build/harness/gush/desktop-d63.png.
Usage: tests/desktop/d63.py
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, KEY_STUB  # noqa: E402

KEY_UP, KEY_DOWN, CR = 16, 17, 13
CODE, ROOT_PATH = 0x4F40, 0x4F70
TASK_BACK, DRIVE_TYPE = 0xC0FF, 0x848E


def main():
    os.makedirs(OUT, exist_ok=True)
    dnp = os.path.join(OUT, "d63-c.dnp")
    if os.path.exists(dnp):
        os.remove(dnp)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "new", dnp,
                    "--name=d63", "--tracks=4"], check=True, capture_output=True)
    os.environ["APPRUN_DRIVE_C"] = dnp
    k, kern = {}, {}
    for name, labels in (("desktop/desktop.lbl", k), (os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl", kern)):
        for line in open(os.path.join(ROOT, "build", name)):
            p = line.split()
            labels.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d63", 6810, [])
    check, v = g.check, g.v

    def settle(s=3):
        time.sleep(s)
        v.ping()

    def byte(a):
        return v.mem_get(a, a)[0]

    def run(code, s=5):
        """CODE once from MainLoop, the desktop's appMain back first."""
        v.mem_set(CODE, bytes(code))
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                   0x4C, CODE & 0xFF, CODE >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(s)

    def key(c, s=1.5):
        head = byte(kern["qHead"])
        v.mem_set(kern["keyQueue"] + head, bytes([c]))
        v.mem_set(kern["qHead"], bytes([(head + 1) & 15]))
        v.mem_set(0x39, bytes([byte(0x39) | 0x80]))
        v.resume()
        settle(s)

    def switch(to, c):
        v.mem_set(kern["taskReq"], b"\x80")
        v.resume()
        settle(3)
        key(c)
        key(CR, 6)
        check("in task %d" % to, g.until(lambda: byte(kern["taskCur"]), to), to)
        check("the desktop has looked", g.until(lambda: byte(TASK_BACK) & 0x80, 0), 0)
        settle(4)

    def path():
        return bytes(v.mem_get(k["path"], k["path"] + 20)).split(b"\0")[0].decode("latin1")

    def shown():
        return byte(k["sideCount"]), byte(k["count"])
    try:
        g.runsys("GeoUltra Desktop", wait=8)
        v.mem_set(ROOT_PATH, b"/\0")
        into = k["Into"]
        run([0xA9, ROOT_PATH & 0xFF, 0xA2, ROOT_PATH >> 8, 0x4C, into & 0xFF, into >> 8])
        before = shown()
        switch(1, KEY_DOWN)
        settle(6)
        switch(0, KEY_UP)
        check("nothing changed: as before", shown(), before)

        v.mem_set(ROOT_PATH, b"/c\0")               # (task 0 is in C then)
        run([0xA9, ROOT_PATH & 0xFF, 0xA2, ROOT_PATH >> 8, 0x4C, into & 0xFF, into >> 8])
        check("task 0 in /c", path(), "/c")
        switch(1, KEY_DOWN)
        ram = kern["SysRAMOp"]                      # C's entry: four zeros
        v.mem_set(CODE + 0x30, bytes(4))
        at = CODE + 0x30
        run([0xA9, at & 0xFF, 0x85, 0x02, 0xA9, at >> 8, 0x85, 0x03, 0xA9, 0x60, 0x85, 0x04, 0xA9, 0x01, 0x85, 0x05,
             0xA9, 4, 0x85, 0x06, 0xA9, 0, 0x85, 0x07, 0xA9, 1, 0x85, 0x08, 0xA0, 0x90,
             0x4C, ram & 0xFF, ram >> 8], s=2)
        switch(0, KEY_UP)
        check("C gone in task 0 too", byte(DRIVE_TYPE + 2), 0)
        check("its folder is gone with C: at the top", path(), "/")
        check("one less in the sidebar and in the list", shown(), (before[0] - 1, before[1] - 1))
        g.png("desktop-d63")

        key(KEY_DOWN)
        cur = byte(k["cur"])
        switch(1, KEY_DOWN)
        switch(0, KEY_UP)
        check("there and back: the cursor stays", (byte(k["cur"]), cur > 0), (cur, True))
    finally:
        g.stop()
    print("d63: %s" % ("all passed" if g.ok else "FAILED"))
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
