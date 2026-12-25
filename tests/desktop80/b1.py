#!/usr/bin/env python3
"""The taller file box (#62) on GeoUltra128, in 40 and 80 columns: a program's
box with a file list, on a disk with twelve files: eight rows and the info
line, a click on the seventh row, the arrow to the end; Cancel: the screen
under the grown part and the program's background screen as before, dot by
dot (filebox.s, modules 158 and 159). A box 400 pixels wide or with its place
high on the screen too (its strip on both halves of the background).
Usage: tests/desktop80/b1.py 40|80 [folder for pictures]
"""
import os
import shutil
import subprocess
import sys
import tempfile

import w1
from t1 import Tasks, start128
from w1 import APP, ROOT, VAR

sys.path.insert(0, os.path.join(ROOT, "samples"))
import shots128  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools"))
from localcfg import C1541  # noqa: E402

STUB, TABLE, BUF, DONE = 0x4E00, 0x4E80, 0x4EA0, 0x4EC0
APP_MAIN, DODLGBOX = 0x849B, 0xC256
GROW, ROWS = 56, 8
# the dialog's place (None: the default), HG2G's DBGETFILES at 4,4 and Cancel at $11,$4C
BOXES = (("the default box", None), ("a box from line 20 on", (20, 115, 64, 255)))


def table(place, wide):
    flag = 0x80 if wide else 0
    head = [0x81] if place is None else [0x01, place[0], place[1], place[2], flag, place[3], flag]
    return bytes(head + [16, 4, 4, 2, 0x11, 0x4C, 0])


def main():
    columns = int(sys.argv[1])
    out = sys.argv[2] if len(sys.argv) > 2 else None
    wide = columns == 80
    names = ["F%02d" % (i + 1) for i in range(12)]
    work = tempfile.mkdtemp()
    disk = os.path.join(work, "b1.d81")
    todo = ["-format", "b1,b1", "d81", disk]
    for n in names:
        with open(os.path.join(work, n.lower()), "w") as f:
            f.write(n)
        todo += ["-write", os.path.join(work, n.lower()), n.lower() + ",s"]
    subprocess.run([C1541, *todo], check=True, stdout=subprocess.DEVNULL)
    os.makedirs(os.path.join(ROOT, "build", "samples"), exist_ok=True)      # (shots128.reu's place)
    reu = shots128.reu(disk, 3)
    try:
        with start128.system128(options=["-VDC64KB", "-reuimage", reu], columns=columns) as v:
            d = Tasks(v, columns)
            d.at_mainloop()
            d.picture()
            d.call("Neutral")                             # the desktop's colours put away, as before any program
            k = d.kernal
            back = ((0x6000, 0x7F3F), (0xA040, 0xBF7F)) if wide else ((0x6000, 0x7F3F),)

            def background():
                return b"".join(bytes(v.mem_get(a, b, APP)) for a, b in back)

            def chosen():
                return bytes(v.mem_get(BUF, BUF + 16, APP)).split(b"\0")[0].decode("latin1")

            scale = columns // 40
            code = [0xA9, 8, 0x20, 0xB0, 0xC2, 0x20, 0xA1, 0xC2,        # SetDevice, OpenDisk: drive A
                    0xA9, 0x80, 0x85, 0x2F,                             # dispBufferOn: the screen only
                    0xA9, 0, 0x85, 0x10, 0x85, 0x16, 0x85, 0x17,        # files that are not GEOS's
                    0xA9, BUF & 0xFF, 0x85, 0x0C, 0xA9, BUF >> 8, 0x85, 0x0D,
                    0xA9, TABLE & 0xFF, 0x85, 0x02, 0xA9, TABLE >> 8, 0x85, 0x03,
                    0xA9, 0, 0x8D, 0xB1, 0x84, 0x8D, 0xB2, 0x84,        # RecoverVector 0: a plain ground
                    0x20, DODLGBOX & 0xFF, DODLGBOX >> 8, 0xA5, 0x02, 0x8D, DONE & 0xFF, DONE >> 8]
            for name, place in BOXES:
                top, bottom, left, right = place or (32, 127, 64, 255)
                loop = k["MainLoop"]                    # (without the desktop's appMain: nothing else is drawn)
                v.mem_set(STUB, bytes(code + [0x4C, loop & 0xFF, loop >> 8]), APP)
                v.mem_set(TABLE, table(place, wide), APP)
                v.mem_set(BUF, bytes(17), APP)
                v.mem_set(DONE, bytes(1), APP)
                d.move(30 * scale, 190)
                d.at_mainloop()
                v.mem_set(APP_MAIN, bytes(2), APP)
                before = d.picture()
                d.at_mainloop()                         # (picture() let it run on)
                for a, b in back:                       # (a pattern there: a program may use it for itself)
                    v.mem_set(a, bytes((i * 7 + (i >> 8)) & 0xFF for i in range(b - a + 1)), APP)
                planted = background()
                v.regs_set({"PC": STUB})
                d.on(3)
                d.move(30 * scale, 190)
                d.on(0.5)
                if out:
                    w1.screen128.save_png(v.screen_pixels(vdc=wide), os.path.join(out, "b1-%d-%d.png" % (columns, top)), wide)
                d.check("%s: eight rows, 56 lower" % name,
                        (v.mem_get(k["gfRows"], k["gfRows"], APP)[0], v.mem_get(k["dbGrow"], k["dbGrow"], APP)[0]), (ROWS, GROW))
                d.check("%s: the files listed, the first one in the caller's buffer" % name,
                        (v.mem_get(k["gfFound"], k["gfFound"], APP)[0], chosen()), (12, "F01"))
                if wide:
                    d.check("%s: the box in two colours, none of the desktop's below it" % name,
                            len(w1.colours(d.picture(), left * 2, top, right * 2, bottom + GROW)), 2)
                d.click((left + 40) * scale, top + 4 + 6 * 14 + 6)
                d.check("%s: a click on the seventh row" % name, chosen(), "F07")
                d.click((left + 4) // 8 * 8 * scale + (56 + 5 * 10 + 5) * scale, top + 4 + 88 + GROW - 14 + 5)
                d.check("%s: the arrow to the end: the last eight" % name, v.mem_get(k["gfFirst"], k["gfFirst"], APP)[0], 4)
                d.move(30 * scale, 190)
                d.on(0.5)
                if out:
                    w1.screen128.save_png(v.screen_pixels(vdc=wide), os.path.join(out, "b1-%d-%d-end.png" % (columns, top)), wide)
                d.check("%s: the background as the program left it, the box open" % name, background() == planted, True)
                x = left + 8 * 0x11 + 10
                d.click(x * scale, top + 0x4C + 6)            # Cancel
                d.move(30 * scale, 190)
                d.on(0.5)
                d.check("%s: Cancel" % name, v.mem_get(DONE, DONE, APP)[0], 2)
                after = d.picture()
                if out:
                    w1.screen128.save_png(v.screen_pixels(vdc=wide), os.path.join(out, "b1-%d-%d-after.png" % (columns, top)), wide)
                width = columns * 8
                first = 0 if wide else 16               # (picture()'s first line)
                own = range(top - 1, bottom + 10)       # (the dialog's own area: the program's recovery; a line
                                                        # more, as the VIC-II's picture is cut)
                other = [n for n in range(len(before)) if before[n] != after[n]
                         and not (n // width + first in own and left * scale - 1 <= n % width <= (right + 8) * scale + 1)
                         and n // width + first > 14]   # (the clock)
                d.check("%s: dots under the grown part that are not as before (the first: %s)"
                        % (name, divmod(other[0], width) if other else "-"), len(other), 0)
                d.check("%s: the background as before" % name, background() == planted, True)
    finally:
        os.remove(reu)
        shutil.rmtree(work)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
