#!/usr/bin/env python3
"""A pointer of the user's own (#43) on the C128: Settings in 80 columns, its
row "Own", with the test answering the file engine for the POINTERS folder as
tests/settings/pointers.py does (the C64's test, with all the cases): the
picture, the hot spot and the colour in use, the keys, the way back to a
design; and the pointer that 80 columns show, 16 x 8 (pointer80.s,
VdcSetMsePic), for files with such a part, without, and for the four designs.
Usage: tests/desktop80/s3.py [picture.png]
"""
import os
import sys

from s2 import Set, start128
from w1 import APP
from vicemon import RESP_CHECKPOINT

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "settings"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
from pointers import FILES, mkpointer, wanted  # noqa: E402
from mkpointers import DESIGNS80, design80  # noqa: E402

HOME, ZP = "/USB1/GEOULTRA128/", "ram00"
OWN_Y = 107                                         # pptr.s; the page's x * 3/2


def wide(name):
    """The 34 bytes 80 columns have to show for the file NAME."""
    own = mkpointer.parse80(FILES[name])
    return bytes(design80(name, own[1], "\n".join(own[0])) if own else design80(*DESIGNS80[0]))


def serve(d, quiet=2):
    """Runs on, the calls for the folder answered, until none for QUIET s."""
    v = d.v

    def word(n):
        lo, hi = v.mem_get(n, n + 1, ZP)
        return lo | hi << 8

    while True:
        v.events.clear()
        v.resume()
        try:
            v.wait_event(RESP_CHECKPOINT, quiet)
        except Exception:
            v.ping()
            return
        r = v.regs_get()
        f, x = r["A"], 0
        if f == 26:                                 # FE_HOME
            v.mem_set(word(4), HOME.encode() + b"\0", APP)
        elif f == 2:                                # FE_OPENDIR
            d.names = iter(FILES)
        elif f == 3:                                # FE_READDIR
            name = next(d.names, None)
            if name is None:
                x = 0x48
            else:
                v.mem_set(word(6), name.encode() + b"\0", APP)
        elif f == 13:                               # FE_OPEN
            path = bytes(v.mem_get(word(2), word(2) + 99, APP)).split(b"\0")[0].decode()
            d.text = {(HOME + "POINTERS/" + n).lower(): t for n, t in FILES.items()}[path.lower()].encode()
        elif f == 14:                               # FE_READ
            v.mem_set(word(4), d.text, APP)
            v.mem_set(6, bytes([len(d.text) & 0xFF, len(d.text) >> 8]), ZP)
        elif f != 4:                                # (FE_POINTER: the real one)
            continue
        v.regs_set({"PC": d.lbl["OvlFail"], "A": 2, "X": x})


def main():
    with start128.system128(options=["-VDC64KB"], columns=80) as v:
        d = Set(v, 80)
        d.picture()
        d.call("Settings", s=6)
        d.settings()
        d.tab(2)
        d.check("the Pointer page", d.bytes("page", 1)[0], 6)

        def ini():
            n = int.from_bytes(d.bytes("iniLen", 2), "little")
            return d.bytes("iniText", n) if n else b""

        def pointer():
            k = d.kernal
            return (bytes(v.mem_get(0x84C1, 0x84FF, APP)),
                    (24 - v.mem_get(k["ptrOffX"] + 1, k["ptrOffX"] + 1, APP)[0],
                     50 - v.mem_get(k["ptrOffY"] + 1, k["ptrOffY"] + 1, APP)[0]),
                    v.mem_get(0xC0F3, 0xC0F3, APP)[0] & 15)

        def shown():
            """The user's pointer in 80 columns, and the hot spot in use."""
            at = {n: d.kernal[n] for n in ("design", "hotX", "ptrPicture")}
            data = bytes(v.mem_get(at["design"], at["design"] + 33, ZP))
            used = bytes(v.mem_get(at["ptrPicture"], at["ptrPicture"] + 31, ZP))
            return data, used + bytes(v.mem_get(at["hotX"], at["hotX"] + 1, ZP))

        def press(x, y):
            d.click(x * 3 // 2, y)

        first = pointer()
        v.checkpoint(d.kernal["FileEngine"], temporary=False)
        d.on = lambda s=2: serve(d, max(s, 1.5))        # (every wait answers the calls)
        press(247, OWN_Y - 2)
        d.check("+: the folder's first pointer in use", pointer(), wanted("Diagonal.ini"))
        d.check("its picture for 80 columns, in use", shown(), (wide("Diagonal.ini"),) * 2)
        d.check("the keys", ini(), b"[system]\r\npointer=Diagonal\r\npointercolour=12\r\n")
        d.check("none of the four boxes", d.bytes("sel", 1)[0], 4)
        press(155, OWN_Y - 2)
        d.check("-: the last", pointer()[:2], wanted("Arrow in 80.ini")[:2])
        d.check("a wrong hot spot in its part for 80 columns: the arrow", shown(), (wide("Arrow in 80.ini"),) * 2)
        press(155, OWN_Y - 2)
        d.check("-: the one before", pointer(), wanted("WWWWWWWWWWWWWWW.INI", 12))
        d.check("written by hand, 80 columns", shown(), (wide("WWWWWWWWWWWWWWW.INI"),) * 2)
        if len(sys.argv) > 1:
            pic = d.rest(400, 150)
            from PIL import Image
            Image.frombytes("L", (640, 200), pic).point(lambda c: (c & 15) * 17).resize((640, 400)).save(sys.argv[1])
        press(103, 33)
        d.check("classic: the design again", pointer()[:2], first[:2])
        for n in (0, 3, 2, 1):
            press(103 + 56 * n, 33)
            d.check(DESIGNS80[n][0] + " in 80 columns", shown(), (bytes(design80(*DESIGNS80[n])),) * 2)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
