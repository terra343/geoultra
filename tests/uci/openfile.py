#!/usr/bin/env python3
"""GeoUltra128 with an emulated Ultimate: a VLIR file that task 0 has open
cannot be opened, renamed or deleted in task 1 by GEOS's own calls (task.s,
TaskOpen; filewrite.s, in block 0); once closed it can, and a missing file is
still "not found". The C64's: tests/desktop/d23.py.
Usage: tests/uci/openfile.py 40|80
"""
import os
import subprocess
import sys

import vicestick
import t1
from example import h1
from t1 import APP, DOWN, RETURN, UP

ROOT = vicestick.ROOT
NAME, NEWN, RES = 0x7F40, 0x7F60, 0x7F80       # (free above GEOS's background screen)
FE_IN_TASK, FILE_NOT_FOUND = 0x52, 5


def main():
    columns = int(sys.argv.pop(1))
    t = "%d: " % columns
    root = vicestick.stick("openfile-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    disk = os.path.join(home, "work.d64")
    for cmd in (["new", disk], ["add", disk, "build/settings/settings.cvt"]):
        subprocess.run([sys.executable, "tools/geosdisk.py", *cmd], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/work.d64\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n")
    vicestick.use128()
    with h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)

        def geos(routine, r0=NAME, r6=None):
            """A GEOS call with drive A's disk open: its X."""
            v.mem_set(NAME, b"GU Settings\0", APP)
            v.mem_set(NEWN, b"renamed\0", APP)
            v.mem_set(RES, b"\xEE", APP)
            code = [0xA9, 8, 0x20, 0xB0, 0xC2, 0x20, 0xA1, 0xC2]                # SetDevice, OpenDisk
            for reg, value in ((0x02, r0), (0x0E, r6)):
                if value is not None:
                    code += [0xA9, value & 255, 0x85, reg, 0xA9, value >> 8, 0x85, reg + 1]
            d.call(None, code + [0x20, routine & 255, routine >> 8, 0x8E, RES & 255, RES >> 8], 3)
            return v.mem_get(RES, RES, APP)[0]

        def task(*codes, s=5):
            d.popup()
            d.press(*codes[:-1])
            d.press(codes[-1], s=s)

        def opened():
            return geos(0xC274)

        def closed():
            return geos(0xC277)

        def renamed(old=NAME, new=NEWN):
            return geos(0xC259, new, old)

        def deleted(name=NAME):
            return geos(0xC238, name)

        d.check(t + "the desktop", h1.desktop(d), True)
        d.on(2)
        d.check(t + "task 0 opens the file", opened(), 0)
        task(DOWN, RETURN, s=8)
        d.check(t + "task 1", (d.kbyte("taskCur"), h1.desktop(d)), (1, True))
        d.check(t + "OpenRecordFile refused", opened(), FE_IN_TASK)
        d.check(t + "RenameFile refused", renamed(), FE_IN_TASK)
        d.check(t + "DeleteFile refused", deleted(), FE_IN_TASK)
        d.check(t + "a file that is not there: not found", deleted(NEWN), FILE_NOT_FOUND)
        task(UP, RETURN)
        d.check(t + "task 0 closes the file", (d.kbyte("taskCur"), closed()), (0, 0))
        task(DOWN, RETURN)
        d.check(t + "task 1: renamed now", (d.kbyte("taskCur"), renamed()), (1, 0))
        d.check(t + "and deleted by its new name", deleted(NEWN), 0)
        d.check(t + "gone", deleted(NEWN), FILE_NOT_FOUND)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
