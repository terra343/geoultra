#!/usr/bin/env python3
"""GeoUltra's desktop in VICE: validate disk (issue #11; src/desktop/
infobox.s Ov_Validate, overlay 10; FE_VALIDATE in the kernal). Drive C: a
GEOS D64 whose BAM has a free block marked used; D: the same disk with
a file's link outside the disk. Checks, the dialog's lines read from
memory:

1. geos > GeoUltra > validate disk (its routine, as the menu calls it)
   in /c: "validate disk", the files and blocks, "1 block freed, 0
   taken"; again: "0 blocks freed, 0 taken";
2. with one pane no "other pane >" (11 items), with two its submenu
   (copy, move); the context menu's last item, "disk >": its submenu beside it, one
   item on a D64 (validate; the resize items only on a DNP drive);
   its validate, in /c: the same;
3. in "/", the cursor on drive D's entry: D's error, its three lines and
   "the disk is left as it was";
4. in "/", the cursor on drive E's entry: refused ("drive E cannot be
   changed");
5. GeoUltra info (About, moved to overlay 3): its version line.
Screens: build/harness/gush/desktop-d52*.png.
Usage: tests/desktop/d52.py
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
import mktexts  # noqa: E402

JOY_IDLE, JOY_UP = 0xFF, 0xFE   # port 1: "up" is the 1351's right button
ITEM_H, OK_XY = 14, (220, 112)  # ctxmenu.s; the dialog's OK
GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
GUSH_CVT = os.path.join(ROOT, "build", "gush", "gush.cvt")
SPT = [0] + [21] * 17 + [19] * 7 + [18] * 6 + [17] * 5


def off(t, s):
    return (sum(SPT[1:t]) + s) * 256


def images(prefix="d52"):
    """C (one free block marked used) and D (notes' first link to 99/0);
    (used blocks of C as made, notes' first block). PREFIX: the files'
    names (boxes.py in tests/lang has its own)."""
    os.makedirs(os.path.join(OUT, prefix + "-files"), exist_ok=True)
    seq = os.path.join(OUT, prefix + "-files", "notes")
    open(seq, "wb").write(bytes(range(256)) * 3)
    base = os.path.join(OUT, prefix + "-base.d64")
    if os.path.exists(base):
        os.remove(base)
    for args in (["new", base, "--name=d52"], ["add", base, seq, "--seq"], ["add", base, GUSH_CVT]):
        subprocess.run([sys.executable, GEOSDISK] + args, check=True, capture_output=True)
    img = bytearray(open(base, "rb").read())
    used = 683 - sum(img[off(18, 0) + 4 * t] for t in range(1, 36))
    c = bytearray(img)
    b = off(18, 0)
    assert c[b + 4 * 30 + 1] & 0x20                 # 30/5 free: marked used
    c[b + 4 * 30] -= 1
    c[b + 4 * 30 + 1] &= ~0x20 & 0xFF
    d = bytearray(img)
    d1 = off(18, 1)
    nt, ns = d[d1 + 3], d[d1 + 4]                   # notes: the first entry
    d[off(nt, ns)], d[off(nt, ns) + 1] = 99, 0
    for name, data in ((prefix + "-c.d64", c), (prefix + "-d.d64", d)):
        open(os.path.join(OUT, name), "wb").write(data)
    return used, (nt, ns)


def main():
    os.makedirs(OUT, exist_ok=True)
    used, notes = images()
    os.environ["APPRUN_DRIVE_C"] = os.path.join(OUT, "d52-c.d64")
    os.environ["APPRUN_DRIVE_D"] = os.path.join(OUT, "d52-d.d64")
    k, kern = {}, {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d52", 6678, [], extra=["-controlport1device", "37"])
    check = g.check
    names = {t[0]: t[1] for t in mktexts.source(os.path.join(ROOT, "lang", "texts.txt"))}
    v = g.v
    v.joyport_set(0, JOY_IDLE)

    def byte(name):
        return v.mem_get(k[name], k[name])[0]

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

    def point(x, y):
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))

    def left(x, y, s=3):
        point(x, y)
        v.mem_set(0x8505, b"\x00")
        pf = v.mem_get(0x39, 0x39)[0]
        v.mem_set(0x39, bytes([pf | 0x20]))
        v.resume()
        for _ in range(60):                     # (the press taken before
            time.sleep(0.25)                    # the pause: a slow long
            v.ping()                            # run, #37)
            if not v.mem_get(0x39, 0x39)[0] & 0x20:
                break
            v.resume()
        v.resume()
        settle(s)

    def right(x, y, s=3):
        point(x, y)
        v.joyport_set(0, JOY_UP)
        v.resume()
        settle(0.5)
        v.joyport_set(0, JOY_IDLE)
        v.resume()
        settle(s)

    def in_menu(tries=15):
        for _ in range(tries):
            if 0x5000 <= v.regs_get()["PC"] < 0x6000:
                return True
            v.resume()
            settle(1)
        return False

    def text(name):
        raw = bytes(v.mem_get(k[name], k[name] + 40)).split(b"\0")[0]
        return bytes(c for c in raw if c >= 0x20).decode("latin1")

    def item(n):
        """The name (lang/texts.txt) of the context menu's text n."""
        at = v.mem_get(k["ItemTexts"] + 2 * n, k["ItemTexts"] + 2 * n + 1)
        return names.get((at[0] | at[1] << 8) - 0xD800)

    def lines():
        return [text("infoLine%d" % i) for i in range(1, 6)]

    def ok():
        left(*OK_XY, s=3)

    try:
        fe = kern["ExtTable"] + 30                          # FE_CD /b, the desktop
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
        v.mem_set(nm, b"/b\0")
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)

        # 1. the menu's routine in /c
        call(k["Drive"], ord("c"))
        call(k["Validate"], s=10)
        files = "2 files, %d blocks in use" % used
        check("the menu, /c: the report", lines(),
              ["validate disk", files, "the BAM written anew:", "1 block freed, 0 taken", ""])
        g.png("desktop-d52")
        ok()
        call(k["Validate"], s=10)
        check("the menu, /c again: nothing to change", lines(),
              ["validate disk", files, "the BAM written anew:", "0 blocks freed, 0 taken", ""])
        ok()

        # 2. the context menu's submenus: with one pane no "other pane >"
        #    (11 items); with two panes "other pane >" (copy, move); then
        #    "disk >" (the last item)
        row = byte("listTop") + 3
        right(150, row)
        check("the context menu open", in_menu(), True)
        check("one pane: \"other pane >\" left out", byte("nItems"), 11)
        right(150, row, s=4)
        call(k["TwoPanes"], s=8)
        row = byte("listTop") + 3
        right(60, row)
        check("two panes: the context menu open", in_menu(), True)
        x0 = byte("x0")
        left(x0 + 20, byte("y0") + 1 + 10 * ITEM_H + 7, s=4)
        check("other pane >: its submenu beside the menu, two items",
              (in_menu(), byte("nItems"), byte("x0") in (x0 + 112, x0 - 112),
               item(10)), (True, 2, True, "CTX_PANE"))
        right(60, row, s=4)
        check("the right button in the submenu: both closed", in_menu(), False)
        call(k["TwoPanes"], s=8)                            # (one pane again)
        row = byte("listTop") + 3
        right(150, row)
        check("the context menu open", in_menu(), True)
        x, y = byte("x0") + 20, byte("y0") + 1 + 10 * ITEM_H + 7   # (disk >: place 10, one pane)
        x0 = byte("x0")
        check("its last item: disk >, the submenu's first: validate",
              (item(11), item(14)), ("CTX_DISK", "CTX_VALIDATE"))
        left(x, y, s=4)
        check("disk >: its submenu beside the menu, one item on a D64",
              (in_menu(), byte("nItems"), byte("x0") in (x0 + 112, x0 - 112)), (True, 1, True))
        left(byte("x0") + 20, byte("y0") + 1 + 7, s=10)
        check("the context menu, /c: the report", lines(),
              ["validate disk", files, "the BAM written anew:", "0 blocks freed, 0 taken", ""])
        ok()

        # 3. "/", the cursor on drive D's entry
        call(k["Root"], s=6)
        v.mem_set(k["cur"], bytes([3, 0]))                  # a, b, c, d
        call(k["Validate"], s=10)
        check("/, drive D's entry: its error", lines(),
              ["notes", "the file is bad", "a link to 99/0, off the disk",
               "the block before it: %d/%d" % notes, "the disk is left as it was"])
        g.png("desktop-d52-error")
        ok()

        # 4. drive E (its entry in "/": with A-D all in use E has no free
        #    slot to be shown in, so /e itself cannot be entered here)
        call(k["Root"], s=6)
        v.mem_set(k["cur"], bytes([4, 0]))                  # a, b, c, d, e
        call(k["Validate"], s=6)
        check("drive E's entry: refused", lines()[:2], ["validate disk", "drive E cannot be changed"])
        ok()

        # 5. About from overlay 3
        call(k["About"], s=5)
        check("GeoUltra info: the version line", text("about").startswith("v0."), True)
        check("its overlay: 3", byte("curOvl"), 3)
        g.png("desktop-d52-about")
        ok()
    finally:
        g.stop()
    print("d52: all passed" if g.ok else "d52: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
