#!/usr/bin/env python3
"""GeoUltra128 in 80 columns, two reports from Werner on forum64.de
(2026-12-27), in x128 with an emulated Ultimate.
save: a mouse click on Save in Settings writes the change. Its icon starts at
pixel 512, where the kernal found none (icon.s FindIcon, #150).
up, down: "reboot fresh" comes back in 80 columns with the 40/80 DISPLAY key
up and down (startpic.inc KEEP_MARK, #151).
Usage: tests/uci/save128.py save|up|down
"""
import importlib.util
import os
import sys

import vicestick
import t1
from t1 import APP, DOWN, RETURN, VAR

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(HERE, "h1.py"))
h1 = importlib.util.module_from_spec(spec)          # (tests/desktop80 has another h1)
spec.loader.exec_module(h1)

FRESH = 0x84                            # the task list's item (task.s)
PAGE_LANG, LANG_TAB = 11, 3             # (settings.inc)


def main():
    part = sys.argv.pop(1)
    root = vicestick.stick("save128-" + part)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    ini = os.path.join(home, "SETTINGS.INI")
    open(ini, "w", newline="").write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with h1.start(root, 80) as v:
        d = t1.Tasks(v, 80)
        d.check(part + ": the desktop", h1.desktop(d), True)
        if part == "save":
            d.call("Settings", s=6)
            lbl = d.lbl = t1.table("settings80", "settings.lbl")
            d.click(40, 40)                             # System, its last tab
            d.on(1)
            x = v.mem_get(lbl["tabX"] + LANG_TAB, lbl["tabX"] + LANG_TAB, APP)[0]
            x += 256 * v.mem_get(lbl["tabXH"] + LANG_TAB, lbl["tabXH"] + LANG_TAB, APP)[0]
            d.click((x + 8) * 3 // 2, 8)
            d.on(1)
            d.check("save: the Language page", d.byte("page"), PAGE_LANG)
            for y in range(80, 125, 4):                 # numbers: the comma
                d.click(251 * 3 // 2, y)
                if d.byte("dirty"):
                    break
            d.check("save: changed, not written yet", (d.byte("dirty"), "decimal=" in open(ini).read()), (1, False))
            d.click(565, 187)
            d.on(2)
            d.check("save: a click on Save writes it", (d.byte("dirty"), "decimal=comma" in open(ini).read()), (0, True))
        else:
            v.resource_set("C128ColumnKey", 1 if part == "up" else 0)
            d.popup()
            for _ in range(d.items().index(FRESH)):
                d.press(DOWN)
            d.press(RETURN, s=4)
            v.mem_set(0x849B, b"\0\0", APP)              # (the clock's routine: set by the new desktop)
            d.click(190, 111)                           # Yes
            d.on(8)
            d.check(part + ": reboot fresh: the 80-column desktop", h1.desktop(d), True)
            d.check(part + ": graphMode", v.mem_get(0x3F, 0x3F, VAR)[0], 0x80)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
