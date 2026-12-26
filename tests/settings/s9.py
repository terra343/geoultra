#!/usr/bin/env python3
"""GeoUltra Settings in VICE: the Serials page (pser.s; docs/design/DESIGN.md
"Serial number", step S3; the user's decisions of 2026-11-19), the
tenth page in the side list (from y 16): "fixed" asks for a number
(typed: 12ab): [system] serial=12AB; "GeoUltra": serial=4755 (GeoUltra's own number); the
bypass switched on: the disclaimer (OK), protection=bypass; add: the
class and the number asked (geoWrite, 4321): [serials] geoWrite=4321
and its line in the list; the line selected and removed: gone; eight
lines (#58) and the scroll bar (#68): its arrows a line, its track a
page; from
disk: drive A's GEOS 2.0 boot disk (GEOS_ORACLE: GEOBOOT, serial 58B5)
found, the class asked (geoCalc): geoCalc=58B5; "boot disk" clicked:
its number stored, serial=58B5 (#78). The File boxes page
(#62): 5 names: boxrows=5, as on disk: boxsort=off, the first options
again: neither key. Screens:
build/harness/gush/settings-s9*.png.
Usage: tests/settings/s9.py
"""
import os
import sys
import time
from pages import goto  # noqa: E402  (the groups and tabs)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

PAGE_PRINT = 8
PAGE_SERIALS = 9
PAGE_COMPAT = 10                        # (the bypass row since 2026-12-10)
PAGE_BOXES = 13                         # (pdesk.s, #62: 2026-12-16)
Y0, DY = 16 + 20, 14            # (pser.s: the rows' baselines)
COL1, COL2, COL3 = 132, 196, 240
LIST_X, LIST_TOP = 92, 16 + 20 + 3 * 14 + 4 + 3
BTN_X = 252 + 6
LIST_R, ROW_H, LIST_ROWS = 244, 11, 5   # (pser.s: the scroll bar from LIST_R, #68)
SBAR_X = LIST_R + 4
UP_XY = (SBAR_X, LIST_TOP + 4)
DOWN_XY = (SBAR_X, LIST_TOP + LIST_ROWS * ROW_H + 2 - 4)
TRACK_LOW = LIST_TOP + LIST_ROWS * ROW_H + 2 - 11      # just above the down arrow
TRACK_HIGH = LIST_TOP + 11                             # just below the up arrow
DLG_X, DLG_Y = 64, 32
SIDE_TOP, SIDE_ROW = 16, 16           # (settings.inc; from 16 since 2026-11-19)
ROW_Y = 16 + 20                 # the row's baseline (PAGE_TOP + 20)
MPS_XY = (173 + 3, ROW_Y - 3)   # MPS's box
PDF_XY = (255 + 3, ROW_Y - 3)   # PDF Letter's box
FAST_XY = (208 + 3, ROW_Y + 14 - 3)     # the timing row's "fast"
SYSONLY_XY = (208 + 3, ROW_Y + 28 - 3)  # the fonts row's "system only"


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
    g = Gush("settings-s9", 6744, [])
    check = g.check
    v = g.v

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
        time.sleep(0.5)
        v.ping()
        v.mem_set(0x8505, b"\x80")
        v.resume()
        settle(t)

    def settings_text():
        n = v.mem_get(s["iniLen"], s["iniLen"] + 1)
        n = n[0] | n[1] << 8
        return bytes(v.mem_get(s["iniText"], s["iniText"] + n - 1)) if n else b""

    try:
        fe = kern["ExtTable"] + 30                          # the desktop, as s6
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
        v.mem_set(0x8465, bytes(17))
        v.mem_set(start, bytes(code))
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)
        call(k["Settings"], 0, t=8)
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_SERIALS, t=6)
        check("the Serials page (the tenth)", v.mem_get(s["page"], s["page"])[0], PAGE_SERIALS)
        g.png("settings-s9")
        press(COL2 + 3, Y0 - 3, t=3)                        # fixed: a number asked
        g.png("settings-s9-ask")
        g.queue("12ab\r", settle=3)
        check("fixed: [system] serial=12AB", b"serial=12AB\r\n" in settings_text(), True)
        press(COL3 + 3, Y0 - 3, t=4)                        # GeoUltra
        check("GeoUltra: serial=4755 (its own number)", b"serial=4755\r\n" in settings_text(), True)
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_COMPAT, t=4)   # the bypass:
        press(236 + 3, 16 + 20 + 2 * 20 - 3, t=3)           # Compatibility (pcompat.s)
        g.png("settings-s9-disc")                           # since 2026-12-10: the
        press(DLG_X + 17 * 8 + 20, DLG_Y + 72 + 8, t=3)     # disclaimer, its OK
        check("bypass on: protection=bypass", b"protection=bypass\r\n" in settings_text(), True)
        y_bk = 16 + 20 + 20 - 3                             # the backup row (pcompat.s):
        press(290 + 3, y_bk, t=3)                           # all
        check("backup: all", b"backup=all\r\n" in settings_text(), True)
        press(172 + 3, y_bk, t=3)                           # none
        check("backup: none (backup=off)", b"backup=off\r\n" in settings_text(), True)
        press(212 + 3, y_bk, t=3)                           # small images: the default
        check("backup: small images (no key)", b"backup=" in settings_text(), False)
        inst = next(int(l.split()[1], 16) for l in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
                    if l.split()[2] == ".installOn")
        before = settings_text()
        press(236 + 3, 16 + 20 + 3 * 20 - 3, t=3)           # install mode: on
        g.png("settings-s9-install")
        check("install mode on: the kernal's flag (bypass.s installOn)",
              v.mem_get(inst, inst)[0], 0x80)
        press(DLG_X + 17 * 8 + 20, DLG_Y + 72 + 8, t=3)     # its note's OK
        g.png("settings-s9-install-on")
        check("install mode: not in SETTINGS.INI", settings_text(), before)
        press(172 + 3, 16 + 20 + 3 * 20 - 3, t=3)           # off again
        check("install mode off", v.mem_get(inst, inst)[0], 0)
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_BOXES, t=4)    # File boxes
        check("the File boxes page (Programs' third tab)", v.mem_get(s["page"], s["page"])[0], PAGE_BOXES)
        g.png("settings-s9-boxes")
        box_y = 16 + 20                                     # (pdesk.s: Y0, DY 18)
        press(200 + 3, box_y - 3, t=3)                      # 5 names
        check("file boxes: 5 names (boxrows=5)", b"boxrows=5\r\n" in settings_text(), True)
        press(200 + 3, box_y + 18 - 3, t=3)                 # as on disk
        check("file boxes: as on disk (boxsort=off)", b"boxsort=off\r\n" in settings_text(), True)
        g.png("settings-s9-boxes-set")
        press(130 + 3, box_y - 3, t=3)                      # the defaults: no keys
        press(130 + 3, box_y + 18 - 3, t=3)
        txt = settings_text()
        check("file boxes: 8 names, by name (no keys)", (b"boxrows=" in txt, b"boxsort=" in txt),
              (False, False))
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_SERIALS, t=6)  # (Serials again)
        press(BTN_X + 10, LIST_TOP + 9, t=3)                # add: the class, the number
        g.png("settings-s9-add1")
        g.queue("geoWrite\r", settle=3)
        g.png("settings-s9-add2")
        g.queue("4321\r", settle=3)
        g.png("settings-s9-added")
        check("add: [serials] geoWrite=4321", b"[serials]\r\ngeoWrite=4321\r\n" in settings_text(), True)
        press(LIST_X + 20, LIST_TOP + 6, t=3)               # its line selected, removed
        press(BTN_X + 10, LIST_TOP + 25, t=3)
        check("removed: no geoWrite line", b"geoWrite=" in settings_text(), False)
        press(BTN_X + 10, LIST_TOP + 41, t=12)              # from disk: drive A's GEOBOOT
        g.png("settings-s9-disk")
        g.queue("geoCalc\r", settle=4)
        check("from disk: [serials] geoCalc=58B5 (the GEOS disk on A)",
              b"geoCalc=58B5\r\n" in settings_text(), True)
        press(COL1 + 3, Y0 - 3, t=12)                       # boot disk: its number kept (#78)
        txt = settings_text()
        check("boot disk: [system] serial=58B5 stored (#78)",
              (b"serial=58B5\r\n" in txt, b"serial=4755" in txt), (True, False))
        # a SETTINGS.INI edited on a PC: LF only, a line without "=", no
        # newline at the end; "remove" finds its key with the same line
        # reader the rows are drawn with (pser.s NextLine)
        lf = b"[serials]\nnote\ngeoWrite=4321\ngeoPaint=1234"
        v.mem_set(s["iniText"], lf)
        v.mem_set(s["iniLen"], bytes([len(lf), 0]))
        # (the page is not drawn again: Remove reads the text itself)
        press(LIST_X + 20, LIST_TOP + 6, t=3)               # the first row removed
        press(BTN_X + 10, LIST_TOP + 25, t=3)
        txt = settings_text()
        check("LF text: geoWrite's line removed, the others kept",
              (b"geoWrite=" in txt, b"geoPaint=1234" in txt, b"note" in txt), (False, True, True))
        # more lines than the list's 5 rows (#58), the scroll bar (#68):
        # an arrow a line, the track above or below the thumb a page
        many = b"[serials]\r\n" + b"".join(b"app%d=%04d\r\n" % (i, 1000 + i) for i in range(8))
        v.mem_set(s["iniText"], many)
        v.mem_set(s["iniLen"], bytes([len(many) & 0xFF, len(many) >> 8]))

        def remove_first():                                 # the first row shown
            press(LIST_X + 20, LIST_TOP + 6, t=3)
            press(BTN_X + 10, LIST_TOP + 25, t=3)
            return settings_text()
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_COMPAT, t=4)   # (drawn anew: the arrows
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_SERIALS, t=4)  # draw a list that moves only)
        g.png("settings-s9-many")
        press(*DOWN_XY, t=3)                                # down a line: app1 first
        g.png("settings-s9-many-down")
        txt = remove_first()
        check("8 lines, the down arrow: the first row app1, removed (app0, app2 kept)",
              (b"app1=" in txt, b"app0=1000" in txt, b"app2=1002" in txt), (False, True, True))
        press(SBAR_X, TRACK_LOW, t=3)                       # below the thumb: a page, to
        txt = remove_first()                                # the end (top 2: app3 first)
        check("the track below the thumb: a page down, no further than the end (app3 first)",
              (b"app3=" in txt, b"app2=1002" in txt, b"app4=1004" in txt), (False, True, True))
        press(*UP_XY, t=3)                                  # up a line, then above the
        press(SBAR_X, TRACK_HIGH, t=3)                      # thumb: a page up, to the top
        g.png("settings-s9-many-up")
        txt = remove_first()
        check("the up arrow, the track above the thumb: back at the top (app0 removed)",
              (b"app0=" in txt, b"app2=1002" in txt), (False, True))
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
