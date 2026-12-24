#!/usr/bin/env python3
"""The write-back's DOS commands with long names in VICE (issue #102;
src/kernal/writeback.s): this test plays the Ultimate (every command
answered "00"), so the commands can be read as they are sent. Drive B's
image path set to the longest one there is room for (63 characters) and
the home folder to 31: the folder, the copy into BACKUP/, the image opened
and written, each command whole, and no byte of the screen changed (the
copy's command ran up to 23 bytes into it).
Usage: tests/engine/wblong.py
"""
import os
import re
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

HOME = "/usb0/a-home-folder-that-is-31/"
LONG = "/USB0/" + "an image with a name as long as a path may be 1234567.d81"
SHORT = "/USB0/GEOULTRA/test/short.d81"
F_DIRTY, SLOT, RTS, BITMAP = 0x01, 1, 0x033F, 0xA000
CD, COPY, OPEN, CLOSE, DELETE = 0x11, 0x0B, 0x02, 0x03, 0x09


def one(k, cmd, g, title, path):
    """The write-back of drive B with the image PATH."""
    v, check = g.v, g.check
    folder, name = path[:path.rindex("/") + 1].encode(), path[path.rindex("/") + 1:].encode()
    v.ping()
    v.mem_set(RTS, b"\xA9\x00\x60")                      # (Simple's answer: Z set, "00")
    v.mem_set(0x7000, path.encode().ljust(64, b"\0"))
    at = 0x0200 + 64 * SLOT
    app = bytes(v.mem_get(0x849B, 0x849C))
    code = bytes([0xA9, app[0], 0x8D, 0x9B, 0x84, 0xA9, app[1], 0x8D, 0x9C, 0x84,
                  0xA5, 1, 0x48, 0xA9, 0x35, 0x85, 1,    # I/O in: the path to the REU
                  0xA9, 0x00, 0x8D, 2, 0xDF, 0xA9, 0x70, 0x8D, 3, 0xDF,
                  0xA9, at & 255, 0x8D, 4, 0xDF, 0xA9, at >> 8, 0x8D, 5, 0xDF, 0xA9, 1, 0x8D, 6, 0xDF,
                  0xA9, 64, 0x8D, 7, 0xDF, 0xA9, 0, 0x8D, 8, 0xDF, 0x8D, 10, 0xDF, 0xA9, 0x90, 0x8D, 1, 0xDF,
                  0x68, 0x85, 1, 0x4C, k["WriteBackNow"] & 255, k["WriteBackNow"] >> 8])
    stub = 0x7100
    v.mem_set(stub, code)
    v.mem_set(k["uciPresent"], b"\x80")
    v.mem_set(k["drvFlags"] + SLOT, bytes([F_DIRTY]))
    screen = bytes(v.mem_get(BITMAP, BITMAP + 63))
    cid = v.checkpoint(k["Simple"], temporary=False)
    v.mem_set(0x849B, bytes([stub & 255, stub >> 8]))
    sent, end = [], time.time() + 25
    while time.time() < end:
        v.events.clear()
        v.resume()
        try:
            v.wait_event(RESP_CHECKPOINT, 5)
        except Exception:
            break
        n = v.mem_get(k["cmdLen"], k["cmdLen"])[0]
        sent.append(bytes(v.mem_get(cmd, cmd + n - 1)))
        changed = [i for i, (a, b) in enumerate(zip(screen, bytes(v.mem_get(BITMAP, BITMAP + 63)))) if a != b]
        if changed:
            check("%s name: the screen while $%02X is sent" % (title, sent[-1][1]), changed, [])
            v.mem_set(BITMAP, screen)
        v.regs_set({"PC": RTS})
        if sent[-1][1] == CLOSE:
            break
    v.delete_checkpoint(cid)
    v.ping()
    v.mem_set(k["uciPresent"], b"\0")
    v.mem_set(k["drvFlags"] + SLOT, b"\0")
    v.resume()
    backup = HOME.encode() + b"BACKUP/"
    want = [bytes([1, CD]) + backup, bytes([1, DELETE]) + name, bytes([1, CD]) + folder,
            bytes([1, COPY]) + name + b"\0" + backup, bytes([1, OPEN, 3]) + name]
    check("%s name (%d): the folders, the copy, the image" % (title, len(name)), sent[:5], want)
    check("%s name: the image closed at the end" % title, (sent or [b""])[-1][:2], bytes([1, CLOSE]))
    check("%s name: the screen as it was" % title, bytes(v.mem_get(BITMAP, BITMAP + 63)) == screen, True)


def main():
    k = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    text = open(os.path.join(ROOT, "src", "kernal", "writeback.s")).read()
    cmd = int(re.search(r"^cmdBuf\s*= \$(\w+)", text, re.M)[1], 16)
    ok = True
    for title, path in (("short", SHORT), ("the longest", LONG)):   # (a fresh start for each: the
        g = Gush("wblong", 6775, home=HOME)                         # stub overwrites gush's memory)
        try:
            g.start()
            one(k, cmd, g, title, path)
        finally:
            g.stop()
        ok = ok and g.ok
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
