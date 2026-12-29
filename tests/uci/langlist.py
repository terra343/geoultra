#!/usr/bin/env python3
"""Settings' Language page with language packs on the stick (pcompat.s Scan),
on GeoUltra128 in 40 columns with an emulated Ultimate: the list has English,
German and each lang/*.gul, a known one by its name; Dutch chosen sets dates and
numbers too; saved, "Reboot fresh now?" with Yes: GeoUltra starts in Dutch.
Usage: tests/uci/langlist.py
"""
import os
import shutil
import sys

import vicestick
import t1
from example import h1
from homes import shot

ROOT = vicestick.ROOT
PAGE_LANG = 11                                  # settings.inc
GU_LANG, SECOND = 0xC0ED, 13                    # (reumap.inc REU_TEXTS_DE)
LANG_X, LANG_Y = 172, 36                        # pcompat.s COL1, ROW0
YES = (95, 111)


def main():
    root = vicestick.stick("langlist")
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(os.path.join(home, "lang"))
    pack = os.path.join(ROOT, "build", "packs128", "nl.gul")
    for name in ("nl", "sv", "pl", "x", "abcdefghij"):
        shutil.copy(pack, os.path.join(home, "lang", name + ".gul"))
    open(os.path.join(home, "lang", "README.txt"), "w").write("no pack\r\n")
    ini = os.path.join(home, "SETTINGS.INI")
    open(ini, "w", newline="").write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n")
    vicestick.use128()
    with h1.start(root, 40) as v:
        d = t1.Tasks(v, 40)
        d.check("the desktop", h1.desktop(d), True)
        d.call("Settings", s=6)
        lbl = d.lbl = t1.table("settings", "settings.lbl")
        for group in (24, 40, 56, 72, 88):
            for tab in range(4):
                if d.byte("page") != PAGE_LANG:
                    d.click(40, group)
                    d.on(1)
                    d.click(v.mem_get(lbl["tabX"] + tab, lbl["tabX"] + tab, t1.APP)[0] + 8, 8)
                    d.on(1)
        d.check("the Language page", d.byte("page"), PAGE_LANG)
        d.on(2)
        count = d.byte("langCount")
        codes = bytes(v.mem_get(lbl["codes"], lbl["codes"] + 8 * 10 - 1, t1.APP))
        got = [codes[8 * n:8 * n + 8].split(b"\0")[0].decode() for n in range(2, count)]
        d.check("the packs of lang/, nothing else", sorted(got), ["nl", "pl", "sv"])
        d.click(LANG_X + 40, LANG_Y - 3)
        d.on(2)
        shot(v, "langlist-open")
        d.click(LANG_X + 40, LANG_Y + 4 + 12 * (2 + got.index("nl")) + 6)
        d.on(3)
        shot(v, "langlist-chosen")
        d.click(282, 187)                                      # Save
        d.on(3)
        text = open(ini).read().split()
        d.check("saved", sorted(x for x in text if x.split("=")[0] in ("language", "dates", "decimal", "charset")),
                ["dates=dot", "decimal=comma", "language=nl"])
        shot(v, "langlist-ask")
        d.click(*YES)
        d.on(33)
        d.check("a fresh start in it", v.mem_get(GU_LANG, GU_LANG, t1.APP)[0], SECOND)
        shot(v, "langlist-dutch")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
