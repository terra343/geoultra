#!/usr/bin/env python3
"""GeoLudo (the user's own GEOS game, github.com/xahmol/ludo) on GeoUltra128
in x128, 40 or 80 columns: it looks for GEOS 128 and the VDC's size, sets
colour mode 2 and does its own fills in the VDC's RAM, with GEOS's shadow of
register 24 (scr80polar): dark on light, the pawns in their colours (until
2026-12-25 light on black, the shadow was 0). A game of four computer
players: the board, the file box over it, six throws, its own switch to the other screen, and Exit:
the desktop made for that one.
The disk: LUDO_DISK (.env), a copy in a native image, drive A.
Usage: tests/desktop80/l1.py 40|80 [folder for pictures]
"""
import collections
import os
import subprocess
import sys

import w1
from t1 import Tasks
from w1 import APP, ROOT, VAR, start128

sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import harness                                              # noqa: E402
import localcfg                                             # noqa: E402

OUT = os.path.join(ROOT, "build", "harness", "ludo128")
LUDO_DISK = localcfg.get("LUDO_DISK", "~/git/ludo/GEOS/GeoLudo.d81")
BANK = harness.DRIVE_BANK
FILE_ENGINE, GET_FILE = 0xFF73, 0xC208
FE_SELECT = 21
CODE, PATH, NAME = 0x7F40, 0x4F80, 0x4E00
VIC_COLOURS = {"green": 5, "red": 2, "blue": 6, "yellow": 7}
VDC_COLOURS = {"green": 4, "red": 8, "blue": 2, "yellow": 13}


def disk(tag):
    """The REU of the system with GeoLudo's folder on drive A."""
    os.makedirs(OUT, exist_ok=True)
    toml = os.path.join(OUT, "ludo%s.toml" % tag)
    open(toml, "w").write('[dnp]\nout = "ludo%s.dnp"\nname = "Ludo"\nid = "LU"\ntracks = 8\nstrict = true\n\n'
                          '[sources]\nludo = "%s"\n\n[[folder]]\npath = "Games"\nfiles = ["ludo:GeoLudo"]\n'
                          % (tag, os.path.expanduser(LUDO_DISK)))
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "mkappsdnp.py"), toml], check=True, capture_output=True)
    img = open(os.path.join(OUT, "ludo%s.dnp" % tag), "rb").read()
    reu = bytearray(open(os.path.join(ROOT, "build", "system128.reu"), "rb").read())
    reu[0x010100:0x010105] = b"GUMT\x01"
    reu[0x010120:0x010124] = bytes([4, BANK, len(img) >> 16, 0])
    reu[BANK << 16:(BANK << 16) + len(img)] = img
    path = os.path.join(OUT, "reu%s.bin" % tag)
    open(path, "wb").write(reu)
    return path


def main():
    columns = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    out = sys.argv[2] if len(sys.argv) > 2 else None
    two = columns // 40
    reu = disk("-%d" % columns)
    with start128.system128(options=["-VDC64KB", "-reuimage", reu], columns=columns) as v:
        d = Tasks(v, columns)
        d.at_mainloop()
        d.picture()

        def wide():
            return v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80 != 0

        def shot(name):
            if out:
                w1.screen128.save_png(v.screen_pixels(vdc=wide()),
                                      os.path.join(out, "ludo%d-%s.png" % (columns, name)), wide())

        def pixels():
            """The shown screen's own dots, 320 or 640 by 200 (no border)."""
            w, h, pix = v.screen_pixels(vdc=wide())
            x, y = (w1.LEFT, w1.TOP) if wide() else ((w - 320) // 2, (h - 200) // 2)
            return [bytes(pix[(y + n) * w + x:(y + n) * w + x + (640 if wide() else 320)]) for n in range(200)]

        def missing(dots, least):
            """The players' colours of which there are fewer dots."""
            got = collections.Counter(b"".join(dots))
            return sorted(k for k, c in (VDC_COLOURS if wide() else VIC_COLOURS).items() if got[c] < least)

        def menu(x, item, s=6):
            """The menu title at x, then its item at x = ITEM in the line below
            (menus are not twice as wide in 80 columns)."""
            d.mouse(x, 6, s=2)
            d.mouse(item, 20, s=s)

        v.mem_set(PATH, b"/a/Games/GeoLudo\0", APP)
        d.call("Neutral", s=2)
        d.at_mainloop()
        fe, gf = FILE_ENGINE, GET_FILE
        v.mem_set(CODE, bytes([0xA9, PATH & 255, 0x85, 2, 0xA9, PATH >> 8, 0x85, 3, 0xA9, NAME & 255, 0x85, 4,
                               0xA9, NAME >> 8, 0x85, 5, 0xA9, FE_SELECT, 0x20, fe & 255, fe >> 8,
                               0xA9, NAME & 255, 0x85, 0x0E, 0xA9, NAME >> 8, 0x85, 0x0F, 0xA9, 0, 0x85, 2,
                               0x20, gf & 255, gf >> 8, 0x60]), APP)
        v.mem_set(0x849B, bytes([CODE & 255, CODE >> 8]), APP)
        d.on(14)
        shot("start")
        dots = pixels()
        d.check("%d columns: the pawns' colours" % columns, missing(dots, 50), [])
        d.check("%d columns: the ground is not black" % columns, dots[60][2] != 0, True)
        menu(45, 20)
        shot("menu")
        d.press(29, *b"4", 13, s=2)
        for _ in range(4):
            d.press(13, s=2)
        d.on(13)
        board = pixels()
        shot("board")
        d.check("%d columns: the board: each player's pawns, fields and home" % columns, missing(board, 700 * two), [])
        d.click(300 * two, 190)                         # (the menu closed)
        d.on(2)
        # The taller file box over the board (#135): the board's colours under the
        # rows we add are put away, and come back.
        menu(88 if two == 2 else 68, 12)
        shot("box")
        inside = b"".join(line[66 * two:250 * two] for line in pixels()[36:180])
        d.check("%d columns: the file box: none of the board's colours in it" % columns,
                [c for c in (VDC_COLOURS if wide() else VIC_COLOURS).values() if c in inside], [])
        d.click(220 * two, 113)                         # Cancel
        d.on(4)
        shot("cancelled")
        back = pixels()
        d.check("%d columns: Cancel: the board as before" % columns,
                [n for n in range(36, 200) if back[n][:190 * two] != board[n][:190 * two]], [])
        for _ in range(6):
            d.click(223 * two, 157)
            d.on(5)
        shot("played")
        d.check("%d columns: six throws moved the game on" % columns, pixels() != board, True)
        menu(12, 30, s=12)
        shot("switched")
        d.check("%d columns: GeoLudo's own switch: the other mode" % columns, wide(), columns == 40)
        d.check("%d columns: the board there" % (120 - columns), missing(pixels(), 700), [])
        menu(12, 105 if wide() else 75, s=3)
        shot("ask")
        d.press(13, s=12)               # (OK)
        d.lbl = w1.table("desktop" if columns == 80 else "desktop80", "desktop.lbl")
        d.at_mainloop()
        shot("desktop")
        d.check("%d columns: Exit: the desktop of that mode" % (120 - columns), d.byte("count") > 0, True)
        d.check("%d columns: in monochrome again" % (120 - columns),
                len(set(b"".join(pixels()[30:180]))) <= 5, True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
