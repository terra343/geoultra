#!/usr/bin/env python3
"""Names with "/" on the desktop (issue #26; list.s EntryR0, EscCh;
enginepath.s Part): drive C a D64 with a SEQ file named MONTH/YEAR
(Bruce Thomas's Photo Album case). In /c: copy it (C=C), paste it in /b
(C=V; tree.s builds both paths with the name's "/" as NAME_SLASH);
rename the copy (C=R) to another name with a "/" (A/B); its info
dialog (the context menu's FE_STAT); delete it (DEL, YES). Names read
back through the desktop's Fetch. Screens: build/harness/gush/desktop-d54*.png.
Usage: tests/desktop/d54.py
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

KEY_DOWN, KEY_HOME, CR, DEL = 17, 18, 13, 29
C = 0x80
YES_XY = (90, 110)              # the dialog's left icon (DBI_X_0, DBI_Y_2)
GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
SPT = [0] + [21] * 17 + [19] * 7 + [18] * 6 + [17] * 5


def off(t, s):
    return (sum(SPT[1:t]) + s) * 256


def image():
    """d54-c.d64: MONTH/YEAR (added as MONTHxYEAR, its name patched)."""
    seq = os.path.join(OUT, "MONTHxYEAR")
    open(seq, "wb").write(b"twelve photos\r")
    d64 = os.path.join(OUT, "d54-c.d64")
    if os.path.exists(d64):
        os.remove(d64)
    for args in (["new", d64, "--name=d54"], ["add", d64, seq, "--seq"]):
        subprocess.run([sys.executable, GEOSDISK] + args, check=True, capture_output=True)
    img = bytearray(open(d64, "rb").read())
    d = off(18, 1)
    assert bytes(img[d + 5:d + 15]) == b"MONTHxYEAR"
    img[d + 10] = ord("/")
    open(d64, "wb").write(img)
    return d64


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
    g = Gush("desktop-d54", 6806, [])
    check = g.check
    v = g.v

    def word(name):
        return int.from_bytes(bytes(v.mem_get(k[name], k[name] + 1)), "little")

    def settle(s=3):
        time.sleep(s)
        v.ping()

    def call(routine, a=0, s=6):
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(s)

    def press(x, y, s=3):
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00")
        pf = v.mem_get(0x39, 0x39)[0]
        v.mem_set(0x39, bytes([pf | 0x20]))
        v.resume()
        time.sleep(0.5)
        v.ping()
        v.mem_set(0x8505, b"\x80")
        v.resume()
        settle(s)

    def names():
        """The list's names in order (the desktop's Fetch, A/X = the entry)."""
        out = []
        tick, fetch = k["ClockTick"], k["Fetch"]
        for i in range(word("count")):
            v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                       0x84, 0xA9, i & 0xFF, 0xA2, i >> 8, 0x4C, fetch & 0xFF, fetch >> 8]))
            v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
            v.resume()
            settle(0.6)
            out.append(bytes(v.mem_get(k["entryName"], k["entryName"] + 16)).split(b"\0")[0].decode("latin1"))
        return out

    def here():
        return bytes(v.mem_get(k["path"], k["path"] + 20)).split(b"\0")[0].decode("latin1")
    try:
        fe = kern["ExtTable"] + 30                          # FE_CD /c, the desktop
        start = harness.TRAMPOLINE
        nm, desk = 0x4F00, 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
                0xA9, nm & 0xFF, 0x85, 0x02, 0xA9, nm >> 8, 0x85, 0x03,
                0xA9, 11, 0x20, fe & 0xFF, fe >> 8,
                0xA9, desk & 0xFF, 0x85, 0x02, 0xA9, desk >> 8, 0x85, 0x03,
                0xA9, 22, 0x20, fe & 0xFF, fe >> 8]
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
        v.mem_set(nm, b"/c\0")
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)
        check("/c: \"..\" and MONTH/YEAR", (here(), names()), ("/c", ["..", "MONTH/YEAR"]))
        g.keys([KEY_HOME, KEY_DOWN, C | ord("c")], settle=0.5)
        settle(1)
        check("C=C: on the clipboard", word("clipCount"), 1)
        call(k["Drive"], ord("b"))
        before = word("count")
        g.keys([C | ord("v")], settle=1)
        settle(6)
        got = names()
        check("C=V in /b: MONTH/YEAR copied", ("MONTH/YEAR" in got, word("count")), (True, before + 1))
        g.png("desktop-d54")
        at = got.index("MONTH/YEAR")
        g.keys([KEY_HOME] + [KEY_DOWN] * at + [C | ord("r")], settle=0.5)   # rename it
        settle(2)
        g.keys([DEL] * 12, settle=0.1)
        g.keys("A/B\r", settle=0.3)
        settle(5)
        got = names()
        check("C=R to A/B: renamed", ("A/B" in got, "MONTH/YEAR" in got), (True, False))
        at = got.index("A/B")
        g.keys([KEY_HOME] + [KEY_DOWN] * at, settle=0.3)
        settle(1)
        call(k["Info"], s=5)
        g.png("desktop-d54-info")
        line = bytes(v.mem_get(k["infoLine1"], k["infoLine1"] + 20)).split(b"\0")[0]
        check("its info: the name (FE_STAT found it)", b"A/B" in line, True)
        press(220, 112, s=3)                                # (the dialog's OK)
        g.keys([KEY_HOME] + [KEY_DOWN] * at + [DEL], settle=1)
        settle(3)
        press(*YES_XY, s=5)
        got = names()
        check("DEL, YES: A/B deleted", ("A/B" in got, word("count")), (False, before))
        call(k["Drive"], ord("c"))
        check("the original still in /c", names(), ["..", "MONTH/YEAR"])
    finally:
        g.stop()
    print("d54: all passed" if g.ok else "d54: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
