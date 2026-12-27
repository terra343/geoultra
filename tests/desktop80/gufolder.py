#!/usr/bin/env python3
"""GU Folder on the C128 from gush, in 40 and 80 columns (the user's hand test
G4, 2026-12-27: its header said 40 columns only, so 80 refused it with error
14): it opens, OK closes it, gush is as it was and `exit` ends it (#143).
Usage: tests/desktop80/gufolder.py 40|80 [folder for pictures]
"""
import os
import sys

from gush40 import APP, Shell, screen128, start128, table
from w1 import RETURN
from w3 import reu


def main():
    columns = int(sys.argv.pop(1))
    wide = columns == 80
    with start128.system128(options=["-VDC64KB", "-reuimage", reu("-guf%d" % columns)],
                           columns=columns) as v:
        d = Shell(v, columns)
        d.at_mainloop()
        d.key(RETURN, 4)                                    # /a
        d.call("Gush", s=6)
        gush = table("gush128", "gush.lbl")
        d.lbl = gush

        def shot(name):
            pic = v.screen_pixels(vdc=wide)
            if len(sys.argv) > 1:
                os.makedirs(sys.argv[1], exist_ok=True)
                screen128.save_png(pic, os.path.join(sys.argv[1], "gufolder%d-%s.png" % (columns, name)), wide)

        def program():
            """otherPressVec's owner: gush's own code is where it was."""
            return bytes(v.mem_get(0x0400, 0x05FF, APP))
        before = program()
        d.type('"/e/GU Folder"', s=5)
        shot("open")
        d.check("%d: GU Folder is there, not refused" % columns, program() != before, True)
        d.click(420 if wide else 210, 95)                   # OK
        d.on(5)
        shot("closed")
        now = program()
        d.check("%d: closed: gush as it was" % columns,
                [hex(0x400 + n) for n in range(512) if now[n] != before[n]], [])
        d.type("exit", s=6)
        d.lbl = table("desktop80" if wide else "desktop", "desktop.lbl")
        d.check("%d: exit: the desktop" % columns, int.from_bytes(bytes(v.mem_get(0x849B, 0x849C, APP)), "little"),
                d.lbl["ClockTick"])
        shot("desktop")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
