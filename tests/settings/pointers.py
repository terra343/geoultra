#!/usr/bin/env python3
"""Pointers of the user's own (#43) in VICE: Settings > Look > Pointer's row
"Own" (pptr.s), FE_POINTER with a pointer file's text (pointer.s, ptrfile.s)
and the start's reading of pointer=NAME (autoexec.s, module 93). VICE has no
Ultimate, so the test answers the file engine for the home folder: a POINTERS
folder with files of tools/mkpointer.py, one written by hand, and files that
are no pointer, which must be passed over.
Screens: build/harness/gush/settings-pointer*.png.
Usage: tests/settings/pointers.py
"""
import os
import subprocess
import sys
import tempfile
import time

from pages import goto
from s1 import ROOT, OUT, Gush, harness, KEY_STUB, labels
from vicemon import RESP_CHECKPOINT

sys.path.insert(0, os.path.join(ROOT, "tools"))
import mkpointer  # noqa: E402

HOME = "/USB0/GEOULTRA/"
PAGE_POINTER = 6
X0 = 100                                        # pptr.s: X0, MINUS_X, PLUS_X, OWN_Y
MINUS, PLUS, OWN_Y, Y0 = (X0 + 50 + 5, 105), (X0 + 142 + 5, 105), 107, 36
PICTURE = 0x84C1                                # mousePicData


def files():
    """The folder: name -> text, in its order."""
    from PIL import Image
    out = {}
    with tempfile.TemporaryDirectory() as t:
        im = Image.new("RGB", (24, 21), "white")        # a full picture
        for i in range(21):
            im.putpixel((i, i), (0, 0, 0))
            im.putpixel((23, i), (0, 0, 80))
        im.save(os.path.join(t, "a.png"))
        png, ini = os.path.join(t, "a.png"), os.path.join(t, "Diagonal.ini")
        im = Image.new("RGBA", (16, 8), (0, 0, 0, 0))   # and its own for 80 columns
        for i in range(8):
            im.putpixel((2 * i, i), (0, 0, 0, 255))
            im.putpixel((2 * i + 1, i), (255, 255, 255, 255))
        im.save(os.path.join(t, "b.png"))
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "mkpointer.py"), png, ini,
                        "--hotspot", "23,20", "--colour", "12",
                        "--picture80", os.path.join(t, "b.png"), "--hotspot80", "15,7"], check=True, stdout=subprocess.DEVNULL)
        out["Diagonal.ini"] = open(ini, newline="").read()
    big = "[pointer]\r\nformat=1\r\n"
    out["readme.txt"] = "not a pointer"
    out["Format 2.ini"] = "[pointer]\nformat=2\n###\n"
    out["Outside.ini"] = big + "hotspot=24,0\r\n###\r\n"
    out["Empty.ini"] = big + "...\r\n"
    out["1st.ini"] = big + "###\r\n"                    # (a number first: a design's)
    out["A name that is too long.ini"] = big + "###\r\n"
    out["WWWWWWWWWWWWWWW.INI"] = ("; by hand\n[other]\n######\n[Pointer]\nFormat=1\nname=x\n"
                                  "HotSpot=3,1\n##\n.#.#\n" + "#" * 30 + "\n.\n" + "\n; end\n#"
                                  "\n[Pointer80]\nname=y\nHotSpot=9,2\n#oO.#\n" + "o#" * 12 + "\n\n.#\n[other]\n####")
    out["Arrow in 80.ini"] = big + "###\r\n[pointer80]\r\nhotspot=16,0\r\n####\r\n"
    return out


FILES = files()
SETTINGS = "[pointer]\r\npointer=no\r\n[system]\r\nturbo=40\r\nPointer=diagonal\r\npointercolour=5\r\n"


def wanted(name, colour=None):
    rows, hot, own = mkpointer.parse(FILES[name])
    rows += [[0] * 24] * (21 - len(rows))
    bits = "".join(str(b) for r in rows for b in r)
    return (bytes(int(bits[i:i + 8], 2) for i in range(0, 504, 8)), hot, own if colour is None else colour)


def main():
    os.makedirs(OUT, exist_ok=True)
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    s = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"))
    kern = labels(os.path.join(ROOT, "build", "kernal64.lbl"))
    g = Gush("settings-pointer", 6683, [])
    check, v = g.check, g.v
    fe = kern["ExtTable"] + 30
    state = {"dir": iter(()), "text": b"", "calls": []}

    def byte(n):
        return v.mem_get(n, n)[0]

    def word(n):
        return byte(n) | byte(n + 1) << 8

    def string(a):
        return bytes(v.mem_get(a, a + 255)).split(b"\0")[0].decode("latin1")

    def answer(f, y):
        """The engine's answer for the home folder: X, or None: the real one."""
        if f == 26:                                             # FE_HOME
            v.mem_set(word(4), HOME.encode() + b"\0")
        elif f == 2 and string(word(2)) == HOME + "POINTERS":   # FE_OPENDIR
            state["dir"] = iter(FILES)
        elif f == 3:                                            # FE_READDIR
            name = next(state["dir"], None)
            if name is None:
                return 0x48
            v.mem_set(word(6), name.encode() + b"\0")
        elif f == 13:                                           # FE_OPEN
            path = string(word(2))
            state["calls"].append(path)
            there = {(HOME + "POINTERS/" + n).lower(): t for n, t in FILES.items()}
            there[(HOME + "SETTINGS.INI").lower()] = SETTINGS
            if path.lower() not in there:
                return 0x05
            state["text"] = there[path.lower()].encode()
        elif f == 14 and y == 2:                                # FE_READ
            got = state["text"][:word(6)]
            v.mem_set(word(4), got)
            v.mem_set(6, bytes([len(got) & 0xFF, len(got) >> 8]))
        elif f == 4 and y == 2:
            pass
        else:
            return None
        return 0

    def serve(quiet=1.5):
        """Runs on, the engine's calls answered, until none for QUIET s."""
        while True:
            v.events.clear()
            v.resume()
            try:
                v.wait_event(RESP_CHECKPOINT, quiet)
            except Exception:
                v.ping()
                return
            r = v.regs_get()
            x = answer(r["A"], r["Y"])
            if x is not None:                                   # (handle 2)
                v.regs_set({"PC": s["OvlFail"], "A": 2, "X": x})

    def press(x, y, t=1.5):
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00")
        v.mem_set(0x39, bytes([byte(0x39) | 0x20]))
        serve(t)
        v.mem_set(0x8505, b"\x80")
        serve(1)

    def ini():
        n = word(s["iniLen"])
        return bytes(v.mem_get(s["iniText"], s["iniText"] + n - 1)) if n else b""

    def pointer():
        """The picture, the hot spot and the colour in use."""
        return (bytes(v.mem_get(PICTURE, PICTURE + 62)),
                (24 - byte(kern["ptrOffX"] + 1), 50 - byte(kern["ptrOffY"] + 1)), byte(0xC0F3) & 15)

    try:
        desk = 0x4F10                                           # the desktop, as s1.py
        code = [0x78, 0xA9, 0x30, 0x85, 0x01, 0xA9, desk & 0xFF, 0x85, 0x02, 0xA9, desk >> 8, 0x85, 0x03,
                0xA9, 22, 0x20, fe & 0xFF, fe >> 8]
        end = harness.TRAMPOLINE + len(code)
        code += [0x4C, end & 0xFF, end >> 8]
        v.resume()
        time.sleep(5)
        v.ping()
        jt = v.mem_get(0xC1C3, 0xC1C5)
        cid = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        v.mem_set(harness.TRAMPOLINE, bytes(code))
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": harness.TRAMPOLINE})
        v.resume()
        time.sleep(8)
        v.ping()
        tick, routine = k["ClockTick"], k["Settings"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                   0xA9, 0, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        time.sleep(8)
        v.ping()
        v.checkpoint(fe, temporary=False)
        goto(press, byte, s, PAGE_POINTER)
        g.png("settings-pointer1")
        first = pointer()
        check("the page: one of the four designs", (byte(s["page"]), byte(s["sel"]), ini()), (PAGE_POINTER, 0, b""))
        press(*PLUS)
        g.png("settings-pointer2")
        check("+: the folder's first pointer, its picture, hot spot and colour", pointer(), wanted("Diagonal.ini"))
        check("the keys", ini(), b"[system]\r\npointer=Diagonal\r\npointercolour=12\r\n")
        check("none of the four boxes", byte(s["sel"]), 4)
        state["calls"].clear()
        press(*PLUS)
        g.png("settings-pointer3")
        check("+: the four that are no pointers passed over", pointer(), wanted("WWWWWWWWWWWWWWW.INI", 12))
        check("the files read", [c.rsplit("/", 1)[1] for c in state["calls"]],
              ["Format 2.ini", "Outside.ini", "Empty.ini", "WWWWWWWWWWWWWWW.ini"])
        check("the key; the colour as it was", ini(), b"[system]\r\npointer=WWWWWWWWWWWWWWW\r\npointercolour=12\r\n")
        press(*PLUS)
        check("+: the last; its part for 80 columns, which is wrong, does not matter here", pointer(),
              wanted("Arrow in 80.ini", 12))
        press(*PLUS)
        check("+ after the last: the first", pointer(), wanted("Diagonal.ini"))
        press(*MINUS)
        check("- before the first: the last", pointer(), wanted("Arrow in 80.ini", 12))
        press(X0 + 3, Y0 - 3)
        g.png("settings-pointer4")
        check("classic: the design again, no own one", (pointer()[:2], byte(s["sel"]), ini()),
              (first[:2], 0, b"[system]\r\npointer=0\r\npointercolour=12\r\n"))
        # Cancel (the user's hand test, 2026-12-25: the pointer chosen last stayed)
        desktop = v.mem_get(0xC22C, 0xC22C)                     # (EnterDeskTop: only back, the desktop
        v.mem_set(0xC22C, b"\x60")                              # would go on calling the engine)
        press(27 * 8 + 24, 188)
        press(90, 110, 3)                                       # (it asks: Yes)
        g.png("settings-pointer5")
        check("Cancel: SETTINGS.INI's pointer again", pointer(), wanted("Diagonal.ini", 5))
        v.mem_set(0xC22C, desktop)
        v.mem_set(PICTURE, bytes(63))                           # (the start has to bring it)
        # the start: module 93 (SETTINGS.INI, then the file), as init.s has it
        state["calls"].clear()
        ovl, at = kern["OvlCall"], KEY_STUB
        v.mem_set(at, bytes([0x20, (at + 9) & 0xFF, (at + 9) >> 8, 0xEA, 0xEA, 0xEA, 0x4C, (at + 6) & 0xFF, (at + 6) >> 8,
                             0x20, ovl & 0xFF, ovl >> 8, 93, 0]))
        v.mem_set(0x849B, bytes([at & 0xFF, at >> 8]))
        serve()
        check("the start: SETTINGS.INI, then the file its [system] names (any case)", state["calls"],
              [HOME + "SETTINGS.INI", HOME + "POINTERS/diagonal.ini"])
        check("the start: the pointer in use, its colour left to pointercolour=", pointer(), wanted("Diagonal.ini", 5))
        text = SETTINGS.encode()
        check("SETTINGS.INI's text left as it is for autoexec=", bytes(v.mem_get(0x4000, 0x4000 + len(text))), text + b"\0")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
