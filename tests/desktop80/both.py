#!/usr/bin/env python3
"""The C128's desktop and Settings are one file each for both screens
(src/start128/start.s): the core for the screen in use runs, Settings starts
from that desktop, and Cancel brings the desktop back.
Usage: tests/desktop80/both.py 40|80 [folder for pictures]
"""
import sys

from t1 import Tasks
from w1 import APP, start128, table


def main():
    columns = int(sys.argv.pop(1))
    wide = "80" if columns == 80 else ""
    desk, sett = table("desktop" + wide, "desktop.lbl"), table("settings" + wide, "settings.lbl")
    t = "%d: " % columns
    with start128.system128(options=["-VDC64KB"], columns=columns) as v:
        d = Tasks(v, columns)

        def word(a):
            return int.from_bytes(bytes(v.mem_get(a, a + 1, APP)), "little")

        def byte(a):
            return v.mem_get(a, a, APP)[0]
        d.on(8)
        d.check(t + "this screen's desktop runs", word(0x849B), desk["ClockTick"])
        d.check(t + "its overlays are there", byte(desk["ovlOk"]), 1)
        d.lbl = desk
        d.call("Settings", s=6)
        d.check(t + "Settings: this screen's core", word(0x84A9), sett["Press"])      # otherPressVec
        d.check(t + "Settings: its overlays", byte(sett["ovlOk"]), 1)
        d.save("both-%d-settings" % columns)
        d.click(480 if wide else 240, 188)              # Cancel
        d.on(8)
        d.check(t + "Cancel: the desktop again", word(0x849B), desk["ClockTick"])
        d.save("both-%d-desktop" % columns)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
