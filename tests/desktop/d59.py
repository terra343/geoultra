#!/usr/bin/env python3
"""GeoUltra's desktop in VICE: the count while a folder is read (issue
#65; src/desktop/list.s ReadList, sort.s Sorting). Drive C: a D64 with
100 small files. Opening /c (".." and the 100 files: 101 entries), the
status line's text (stBuf) at each StatusShow:

1. "reading... 32", "reading... 64", "reading... 96" (every 32 entries,
   ".." counted, as the table holds it);
2. then "sorting..." (64 entries or more);
3. afterwards the status line as before ("100 entries" in the screen
   shot; stBuf then holds its right part, so only checked to be no
   longer the count);
4. a folder of fewer than 32 entries (/b) shows no count.
Screen: build/harness/gush/desktop-d59.png (at "reading... 64": the
first count drawn).
Usage: tests/desktop/d59.py
"""
import os
import socket
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
FILES = 100


def image():
    """Drive C: FILES one-block SEQ files, file000 to file099."""
    src = os.path.join(OUT, "d59-files")
    os.makedirs(src, exist_ok=True)
    names = []
    for i in range(FILES):
        p = os.path.join(src, "file%03d" % i)
        open(p, "wb").write(b"x")
        names.append(p)
    img = os.path.join(OUT, "d59-c.d64")
    if os.path.exists(img):
        os.remove(img)
    subprocess.run([sys.executable, GEOSDISK, "new", img, "--name=d59"], check=True, capture_output=True)
    subprocess.run([sys.executable, GEOSDISK, "add", img] + names + ["--seq"], check=True, capture_output=True)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    os.environ["APPRUN_DRIVE_C"] = image()
    k, kern = {}, {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d59", 6679, [])
    check = g.check
    v = g.v

    def settle(s=3):
        time.sleep(s)
        v.ping()

    def start(routine, a=0):
        """routine(A) from MainLoop (the key vector, as d52's call)."""
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))

    def status():
        raw = bytes(v.mem_get(k["stBuf"], k["stBuf"] + 40)).split(b"\0")[0]
        return raw.decode("latin1")

    def shown(routine, a, hits, shot=None):
        """routine(A) run with a checkpoint at StatusShow: stBuf at each
        of up to hits stops, then left to finish."""
        cid = v.checkpoint(k["StatusShow"], temporary=False)
        start(routine, a)
        texts = []
        v.resume()
        for n in range(hits):
            try:
                v.wait_event(RESP_CHECKPOINT, timeout=20)
            except (socket.timeout, TimeoutError):
                break
            texts.append(status())
            if shot and n == 1:                     # the first count drawn
                g.png(shot)
            v.resume()
        v.delete_checkpoint(cid)
        v.resume()
        settle(6)
        return texts

    try:
        fe = kern["ExtTable"] + 30                          # FE_CD /b, the desktop
        tramp = harness.TRAMPOLINE
        nm, desk = 0x4F00, 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
                0xA9, nm & 0xFF, 0x85, 0x02, 0xA9, nm >> 8, 0x85, 0x03,
                0xA9, 11, 0x20, fe & 0xFF, fe >> 8,
                0xA9, desk & 0xFF, 0x85, 0x02, 0xA9, desk >> 8, 0x85, 0x03,
                0xA9, 22, 0x20, fe & 0xFF, fe >> 8]
        end = tramp + len(code)
        code += [0x4C, end & 0xFF, end >> 8]
        v.resume()
        settle(5)
        jt = v.mem_get(0xC1C3, 0xC1C5)
        cid = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        v.mem_set(tramp, bytes(code))
        v.mem_set(nm, b"/b\0")
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": tramp})
        v.resume()
        settle(8)

        # 1-2. /c: the count, then sorting
        texts = shown(k["Drive"], ord("c"), 5, shot="desktop-d59")
        check("/c: the count every 32, then sorting", texts,
              ["reading... 32", "reading... 64", "reading... 96", "sorting..."])
        # 3. the status line afterwards
        left = status()                             # (Status reuses stBuf for its right part)
        check("/c: the status line drawn again (no count, no sorting)",
              left.startswith("reading") or left.startswith("sorting"), False)
        g.png("desktop-d59-end")

        # 4. /b, a few files: no count
        texts = shown(k["Drive"], ord("b"), 2)
        check("/b (fewer than 32): no count", texts, [])
    finally:
        g.stop()
    print("d59: all passed" if g.ok else "d59: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
