#!/usr/bin/env python3
"""Folders in a program's file box on GeoUltra128, in 40 and 80 columns, on a
native drive with folders (a copy of drive E's image): a program that asks for
files that are not GEOS's (type 0) sees each folder once, not again as a file
(until 2026-12-25 it did: a folder's entry has GEOS type 0; the C64 too); a
folder's row has the word "folder" below the list and leaves the box the
program's own (irq.s BoxKey: ENTER and ESC as the program has them).
Usage: tests/desktop80/b2.py 40|80
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, *p) for p in (("tests", "desktop80"), ("tools", "dev", "harness"), ("tools",), ("samples",))]
import shots128  # noqa: E402
from b1 import APP_MAIN, BUF, DODLGBOX, DONE, STUB, TABLE, table  # noqa: E402
from t1 import Tasks, start128  # noqa: E402
from w1 import APP  # noqa: E402

FOLDERS = sum(line.startswith("path = ") and line.strip() != 'path = ""' for line in open(os.path.join(ROOT, "src", "sysdrive.toml")))


def main():
    columns = int(sys.argv[1])
    wide, scale = columns == 80, columns // 40
    os.makedirs(os.path.join(ROOT, "build", "samples"), exist_ok=True)      # (shots128.reu's place)
    reu = shots128.reu(os.path.join(ROOT, "build", "sysdrive-plain.dnp"), 4)
    try:
        with start128.system128(options=["-VDC64KB", "-reuimage", reu], columns=columns) as v:
            d = Tasks(v, columns)
            d.call("Neutral")                             # the desktop's colours put away, as before any program
            d.at_mainloop()
            k = d.kernal

            def byte(name):
                return v.mem_get(k[name], k[name], APP)[0]
            loop = k["MainLoop"]
            v.mem_set(STUB, bytes([0xA9, 8, 0x20, 0xB0, 0xC2, 0x20, 0xA1, 0xC2,     # SetDevice, OpenDisk: drive A
                                   0xA9, 0, 0x85, 0x10, 0x85, 0x16, 0x85, 0x17,     # files that are not GEOS's
                                   0xA9, BUF & 0xFF, 0x85, 0x0C, 0xA9, BUF >> 8, 0x85, 0x0D,
                                   0xA9, TABLE & 0xFF, 0x85, 0x02, 0xA9, TABLE >> 8, 0x85, 0x03,
                                   0x20, DODLGBOX & 0xFF, DODLGBOX >> 8, 0xA5, 0x02, 0x8D, DONE & 0xFF, DONE >> 8,
                                   0x4C, loop & 0xFF, loop >> 8]), APP)
            v.mem_set(TABLE, table(None, wide), APP)
            v.mem_set(BUF, bytes(17), APP)
            v.mem_set(k["boxState"], b"\0", APP)            # (as from a program's start)
            v.mem_set(APP_MAIN, bytes(2), APP)              # (without the desktop's)
            v.regs_set({"PC": STUB})
            d.on(3)
            d.check("%d columns: the folders, each once" % columns, (byte("gfFound"), byte("gfDirs")), (FOLDERS, FOLDERS))
            d.click((64 + 40) * scale, 32 + 4 + 6)          # the first row, a folder
            d.check("%d columns: a folder chosen: the box still the program's" % columns, byte("boxState") & 0x81, 1)
    finally:
        os.remove(reu)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
