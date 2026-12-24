#!/usr/bin/env python3
"""gush as the shell in VICE (#81): $FIRST in gushrc; a program that ends
goes to the desktop, with start=gush back to gush, where gushrc starts no
program again; exit gives the desktop until gush is started again; a new task
shows the desktop; SHIFT skips gushrc. VICE has no SETTINGS.INI: the bits
start=gush would set (guSafe, src/inc/shell.inc) are planted.
Usage: tests/gush/g33.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, KEY_STUB, OUT, ROOT  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

GU_SAFE = 0xC0FE
SET, ON, RAN = 0x20, 0x10, 0x08
APP_MAIN = 0x849B
RC = (b"echo first $FIRST\rif test $FIRST = 0\rthen\rgush\recho held\rfi\r")


def table(*path):
    out = {}
    for line in open(os.path.join(ROOT, "build", *path)):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def lower(image):
    """gushrc's name in lower case (c1541 writes capitals)."""
    at = image.index(b"GUSHRC\xA0")
    image[at:at + 6] = b"gushrc"


def main():
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "gushrc")
    open(path, "wb").write(RC)
    g = Gush("g33", 6896, [path + ",s"], home="/b/", patch=lower)
    check, v = g.check, g.v
    desk, kern = table("desktop", "desktop.lbl"), table("kernal64.lbl")

    def shown():
        """What runs, by its appMain."""
        at = int.from_bytes(bytes(v.mem_get(APP_MAIN, APP_MAIN + 1)), "little")
        return {g.lbl["Tick"]: "gush", desk["ClockTick"]: "desktop"}.get(at, "$%04X" % at)

    def bits():
        return v.mem_get(GU_SAFE, GU_SAFE)[0]

    def call(code):
        """CODE run once from MainLoop (it does not come back)."""
        v.mem_set(KEY_STUB, bytes(code))
        v.mem_set(APP_MAIN, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()

    ended = [0x4C, 0x2C, 0xC2]                  # (a program that ends: EnterDeskTop)
    fe = kern["ExtTable"] + 30
    name = KEY_STUB + 16                        # (gush started by hand, from drive E)
    by_hand = ([0xA9, name & 0xFF, 0x85, 0x02, 0xA9, name >> 8, 0x85, 0x03, 0xA9, 22,
                0x20, fe & 0xFF, fe >> 8, 0x4C, 0x2C, 0xC2] + list(b"gush\0"))
    try:
        g.start(wait=6)
        check("gush up", g.until(shown, "gush"), "gush")
        check("the first start: FIRST is 1", "first 1" in g.lines(), True)
        check("without start=gush: only that it ran", bits(), RAN)
        call(ended)
        check("a program ends: the desktop", g.until(shown, "desktop", 40), "desktop")

        v.mem_set(GU_SAFE, bytes([SET | ON | RAN]))
        call(ended)
        check("start=gush, a program ends: gush", g.until(shown, "gush", 40), "gush")
        want = ["first 0", "gushrc: gush starts the first time only", "held", "$"]
        check("FIRST is 0, gushrc starts no program again",
              g.until(lambda: g.lines()[-4:], want), want)
        g.run("exit", settle=0.5)
        check("exit: the desktop", g.until(shown, "desktop", 40), "desktop")
        check("its bit off", bits(), SET | RAN)
        call(ended)
        v.ping()
        v.resume()
        g.until(lambda: shown() == "$%04X" % KEY_STUB, False)
        check("a program ends after exit: the desktop", g.until(shown, "desktop", 40), "desktop")
        call(by_hand)
        check("gush started again", g.until(shown, "gush", 40), "gush")
        check("it is the shell again", bits(), SET | ON | RAN)

        cid = v.checkpoint(g.lbl["RunRc"], temporary=False)
        call(ended)                             # (SHIFT: a test's variable, as VICE's
        v.wait_event(RESP_CHECKPOINT)           # monitor holds no key)
        v.delete_checkpoint(cid)
        v.mem_set(g.lbl["testShift"], b"\1")
        v.resume()
        want = ["gushrc skipped (SHIFT held)", "$"]
        check("SHIFT: gushrc skipped", g.until(lambda: g.lines()[-2:], want), want)

        v.mem_set(kern["taskReq"], b"\xC0")     # (a new task, as FE_TASK)
        v.resume()
        check("a new task: the desktop", g.until(shown, "desktop", 40), "desktop")
        check("in that task only", (bits(), v.mem_get(kern["taskCur"], kern["taskCur"])[0]), (SET | RAN, 1))
        g.png("g33-task")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
