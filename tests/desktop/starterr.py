#!/usr/bin/env python3
"""A program that cannot be started, in VICE (src/desktop/open.s ErrBack; issue
#160: until Beta 7 the desktop was only drawn again, "just a flash"). GetFile's
jump table entry is replaced by one that returns an error: its box, with the
file's name, then the desktop again; one that returns 0, as a desk accessory's
end does: no box. Screen: build/harness/gush/desktop-starterr.png.
Usage: tests/desktop/starterr.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, harness  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

GETFILE, FREE = 0xC208, 0x02D0              # (its jump table entry; scratch bytes)
KEY_DOWN, CR = "\x11", "\r"


def labels(*path):
    out = {}
    for line in open(os.path.join(ROOT, "build", *path)):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    k = labels("desktop", "desktop.lbl")
    kern = labels(os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")
    g = Gush("desktop-starterr", 6771, [os.path.join(ROOT, "build", "settings", "settings.cvt")])
    check, v = g.check, g.v

    def text(name, n=40):
        return bytes(v.mem_get(k[name], k[name] + n)).split(b"\0")[0]

    def idle():                             # the desktop's own appMain: no box up
        return int.from_bytes(bytes(v.mem_get(0x849B, 0x849C)), "little") == k["ClockTick"]

    def start(error):
        v.mem_set(FREE, bytes([0xA2, error, 0x60]))
        v.mem_set(GETFILE + 1, bytes([FREE & 0xFF, FREE >> 8]))
        v.mem_set(k["textBuf"], b"-\0")
        g.queue(CR, settle=6)

    try:
        fe = kern["ExtTable"] + 30          # FE_CD /b, then the desktop (as d25.py)
        at, nm, desk = harness.TRAMPOLINE, 0x4F00, 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
                0xA9, nm & 0xFF, 0x85, 0x02, 0xA9, nm >> 8, 0x85, 0x03, 0xA9, 11, 0x20, fe & 0xFF, fe >> 8,
                0xA9, desk & 0xFF, 0x85, 0x02, 0xA9, desk >> 8, 0x85, 0x03, 0xA9, 22, 0x20, fe & 0xFF, fe >> 8]
        end = at + len(code)
        code += [0x4C, end & 0xFF, end >> 8]
        v.resume()
        time.sleep(5)
        v.ping()
        jt = v.mem_get(0xC1C3, 0xC1C5)
        cid = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        v.mem_set(at, bytes(code))
        v.mem_set(nm, b"/b\0")
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": at})
        v.resume()
        time.sleep(8)
        v.ping()
        g.queue(KEY_DOWN, settle=2)
        old = bytes(v.mem_get(GETFILE + 1, GETFILE + 2))

        start(5)
        g.png("desktop-starterr")
        name = text("entryName", 17)
        check("a failed start: its error in a box", (text("textBuf"), idle()), (b"Not found.", False))
        check("with the program's name", name.startswith(b"GU Settings"), True)
        g.queue(CR, settle=6)
        check("then the desktop again", idle(), True)

        g.queue(KEY_DOWN, settle=2)
        start(0)
        check("no error: no box", idle(), True)

        g.queue(KEY_DOWN, settle=2)
        start(0x21)
        check("an error without words: its number", (text("textBuf"), idle()), (b"failed: error $21", False))
        g.queue(CR, settle=6)

        v.mem_set(GETFILE + 1, old)         # and the program itself still starts
        g.queue(KEY_DOWN, settle=2)
        g.queue(CR, settle=8)
        check("without an error it starts", idle(), False)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
