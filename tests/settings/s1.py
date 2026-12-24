#!/usr/bin/env python3
"""GeoUltra Settings in VICE (docs/design/SETTINGS.md): started from
the desktop's Settings routine (as geos > settings and the toolbar run
it), the frame on the Desktop page; a page name switches pages; clicks
on the Desktop page's options set keys in the INI text (VICE has no
Ultimate: the text starts empty and nothing is written), checked byte
for byte; Cancel asks first when something changed, and Yes goes back
to the desktop. Screens: build/harness/gush/settings-s1*.png.
Usage: tests/settings/s1.py
"""
import os
import sys
import time
from pages import goto  # noqa: E402  (the groups and tabs)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

PAGE_DESKTOP, PAGE_SYSTEM, PAGE_PRINTING, PAGE_LANG = 1, 2, 8, 11
LANG_X, LANG_X2, LANG_Y = 172, 248, 16 + 20    # the Language page (pcompat.s COL1, LCOL2, ROW0)
SIDE_TOP, SIDE_ROW = 16, 16           # (settings.inc; from 16 since 2026-11-19)
Y0, DY, X1, X2 = 16 + 20, 18, 130, 186         # pdesk.s COL1, COL2
CANCEL_XY = (27 * 8 + 24, 188)
YES_XY = (90, 110)
SORT_SIZE, SORT_DISK = 206, 281      # (pdesk.s SORT3, SORT5: the sort row's five, #54)


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    s = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"))
    kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    g = Gush("settings-s1", 6683, [])
    check = g.check
    v = g.v

    def sbyte(name, off=0):
        return v.mem_get(s[name] + off, s[name] + off)[0]

    def settle(t=3):
        time.sleep(t)
        v.ping()

    def call(routine, a, t=6):
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(t)

    def press(x, y, t=4):
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00")
        pf = v.mem_get(0x39, 0x39)[0]
        v.mem_set(0x39, bytes([pf | 0x20]))
        v.resume()
        time.sleep(0.5)                             # (released, as a real
        v.ping()                                    # click: Drag waits
        for _ in range(60):                         # for it; the press taken
            if not v.mem_get(0x39, 0x39)[0] & 0x20:  # first: a release set
                break                               # before it lost the
            v.resume()                              # click in long runs, #37)
            time.sleep(0.25)
            v.ping()
        v.mem_set(0x8505, b"\x80")
        v.resume()
        settle(t)

    def ini():
        n = v.mem_get(s["iniLen"], s["iniLen"] + 1)
        n = n[0] | n[1] << 8
        return bytes(v.mem_get(s["iniText"], s["iniText"] + n - 1)) if n else b""

    try:
        fe = kern["ExtTable"] + 30                          # the desktop, as d13
        start = harness.TRAMPOLINE
        desk = 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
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
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)
        desk_start = bytes(v.mem_get(0x0400, 0x040F))
        call(k["Settings"], 0, t=8)
        check("started from the desktop: the Desktop page", sbyte("page"), PAGE_DESKTOP)
        check("no Ultimate: nothing to write, an empty text", (sbyte("noFile"), ini()), (1, b""))
        g.png("settings-s1")
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_SYSTEM)
        check("a click on System: that page", sbyte("page"), PAGE_SYSTEM)
        g.png("settings-s1-system")
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_DESKTOP)
        check("and back on Desktop", sbyte("page"), PAGE_DESKTOP)
        press(X2 + 3, Y0 - 3)                               # view: icons
        check("view: icons chosen, marked changed", (sbyte("sel", 0), sbyte("dirty")), (1, 1))
        check("the INI text: [desktop] view=icons", ini(), b"[desktop]\r\nview=icons\r\n")
        press(X1 + 3, Y0 + 3 * DY - 3)                      # panes: one list (the default shown)
        check("a click on the default shown, key absent: written (#74)", ini(),
              b"[desktop]\r\nview=icons\r\npanes=1\r\n")
        press(X1 + 3, Y0 - 3)                               # view: list again
        check("view: list again (replaced)", ini(), b"[desktop]\r\nview=list\r\npanes=1\r\n")
        press(SORT_DISK + 3, Y0 + 4 * DY - 3)               # sort by: disk (#54)
        check("sort by: disk, the disk's own order: [desktop] sort=off", ini(),
              b"[desktop]\r\nview=list\r\npanes=1\r\nsort=off\r\n")
        g.png("settings-s1-sortdisk")
        press(SORT_SIZE + 3, Y0 + 4 * DY - 3)               # sort by: size
        check("sort by size: [desktop] sort=size", ini(), b"[desktop]\r\nview=list\r\npanes=1\r\nsort=size\r\n")
        press(247 + 3, Y0 + 5 * DY - 3)                     # existing: skip
        press(X2 + 3, Y0 + 6 * DY - 3)                      # delete: at once
        check("existing files skipped, deleting at once: copy=skip, delete=now", ini(),
              b"[desktop]\r\nview=list\r\npanes=1\r\nsort=size\r\ncopy=skip\r\ndelete=now\r\n")
        g.png("settings-s1-rows")
        g.png("settings-s1-chosen")
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_LANG)      # System > Language: German
        screen = bytes(v.mem_get(0xA000, 0xA000 + 7999))
        check("the Language page's three notes drawn (card rows 16-18)",
              [any(screen[r * 320 + 12 * 8:r * 320 + 39 * 8]) for r in (16, 17, 18)], [True] * 3)

        def keys():
            return [l for l in ini().split(b"\r\n") if l.partition(b"=")[0] in (b"language", b"charset", b"dates", b"decimal", b"hours")]

        def field(row):                                     # a list's field, its arrow left out
            data = bytes(v.mem_get(0xA000, 0xA000 + 7999))
            return [data[(y >> 3) * 320 + (x >> 3) * 8 + (y & 7)] >> (7 - (x & 7)) & 1
                    for y in range(LANG_Y + 20 * row - 6, LANG_Y + 20 * row + 2) for x in range(174, 256)]

        def page():
            return bytes(v.mem_get(0xA000, 0xA000 + 22 * 320 - 1))

        def pick(row, option):
            press(LANG_X + 40, LANG_Y + 20 * row - 3)
            if option is None:
                press(120, 160)                             # beside it: closed, nothing set
            else:
                press(LANG_X + 40, LANG_Y + 20 * row + 4 + 12 * option + 6)

        first, was = [field(r) for r in range(3)], page()
        pick(2, None)
        check("a list opened, a click beside it: the page as before", (page() == was, keys()), (True, []))
        for text, row, option, key in (("GeoUltra in German", 0, 1, b"language=de"),
                                       ("programs German", 1, 1, b"charset=de"),
                                       ("dates 12.11.1986", 2, 1, b"dates=dot"),
                                       ("dates 1986-11-12", 2, 2, b"dates=iso"),
                                       ("dates 11/12/1986", 2, 3, b"dates=us")):
            pick(row, option)
            check("%s: [system] %s" % (text, key.decode()),
                  [l for l in keys() if l.startswith(key.partition(b"=")[0])], [key])
            check("  the field shows another text", field(row) != first[row], True)
        press(LANG_X2 + 3, LANG_Y + 60 - 3)
        check("numbers 1,5: [system] decimal=comma", sorted(keys()),
              [b"charset=de", b"dates=us", b"decimal=comma", b"language=de"])
        press(LANG_X2 + 3, LANG_Y + 80 - 3)
        check("time 9:42 pm: [system] hours=12", b"hours=12" in keys(), True)
        pick(0, 0)
        check("another language: 24 hours again", b"hours=12" in keys(), False)
        pick(0, 1)
        press(LANG_X2 + 3, LANG_Y + 80 - 3)
        g.png("settings-s1-language")
        press(LANG_X + 40, LANG_Y + 40 - 3)
        g.png("settings-s1-list")
        press(120, 160)
        for row in range(3):
            pick(row, 0)
        press(LANG_X + 3, LANG_Y + 60 - 3)
        press(LANG_X + 3, LANG_Y + 80 - 3)
        check("the first choices again: the keys out, the page as before", (keys(), page() == was), ([], True))
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_PRINTING)  # from the fourth tab
        line = [v.mem_get(a, a)[0] for a in range(0xA000 + 320 + 11 * 8 + 7, 0xA000 + 320 + 39 * 8, 8)]
        check("Language, then Printing: the line under the tabs whole right of the open tab (y 15, x 128-311)",
              line[5:], [0xFF] * 23)     # (x 88-127: the open Printing tab's own gap)
        press(*CANCEL_XY)
        g.png("settings-s1-cancel")
        press(*YES_XY, t=10)
        check("Cancel, Yes: back in the desktop", bytes(v.mem_get(0x0400, 0x040F)), desk_start)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
