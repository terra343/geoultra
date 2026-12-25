#!/usr/bin/env python3
"""A program for the other screen (its header's 128 byte, $60), started from
the desktop in x128: the desktop asks whether to switch; NO: nothing changes;
YES: the other screen's desktop starts it, or opens the document with it.
The programs are three made here: "Forty" (byte $00: 40 columns only),
"Eighty" ($C0: 80 only) and "Both" ($40, never asked), each writes a mark
and its document's name is kept by the kernal (dataFileName).
Usage: tests/desktop80/o1.py 40|80 [folder for pictures]
"""
import os
import sys

import w1
from t1 import Tasks
from w1 import APP, ROOT, VAR, start128, table

sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import harness                                              # noqa: E402
import mkappsdnp                                            # noqa: E402

OUT = os.path.join(ROOT, "build", "harness", "other128")
BANK = harness.DRIVE_BANK
MARK = 0x7FF0
DATA_FILE = 0x8442                                          # dataFileName
RETURN, DOWN = 13, 17
DESK_ACC, APPLICATION, APPL_DATA = 5, 6, 7
MENU_ITEM = 14                                              # a menu line's height


def geosfile(name, kind, flags=0, cls="", parent="", data=b"\x00"):
    head = bytearray(256)
    head[1:5] = bytes([0xFF, 3, 21, 0xBF])
    head[5:68] = b"\xFF" * 63
    head[0x44:0x4D] = bytes([0x83, kind, 0, 0x00, 0x04, 0xFF, 0x04, 0x00, 0x04])
    head[0x4D:0x4D + len(cls)] = cls.encode()
    head[0x60] = flags
    head[0x75:0x75 + len(parent)] = parent.encode()
    entry = bytearray(30)
    entry[0] = 0x83
    entry[3:19] = mkappsdnp.pad(name)
    entry[0x16:0x1C] = bytes([kind, 86, 1, 1, 12, 0])
    return mkappsdnp.GeoFile(bytes(entry), bytes(head), data, None)


def disk(columns):
    os.makedirs(OUT, exist_ok=True)
    d = mkappsdnp.DNP(4, "Other", "OT")
    for name, flags, mark in (("Forty", 0x00, 0x40), ("Eighty", 0xC0, 0x80), ("Both", 0x40, 0x48)):
        code = bytes([0xA9, mark, 0x8D, MARK & 255, MARK >> 8, 0x60])
        d.add("", geosfile(name, APPLICATION, flags, name + " " * (12 - len(name)) + "V1.0", data=code))
    d.add("", geosfile("Doc40", APPL_DATA, 0, "Note        V1.0", "Forty       V1.0"))
    d.add("", geosfile("Doc80", APPL_DATA, 0, "Note        V1.0", "Eighty      V1.0"))
    for name, flags in (("Acc40", 0x00), ("Acc80", 0xC0)):
        d.add("", geosfile(name, DESK_ACC, flags, name + "       V1.0", data=b"\x60"))
    d.finish()
    img = bytes(d.data)
    reu = bytearray(open(os.path.join(ROOT, "build", "system128.reu"), "rb").read())
    reu[0x010100:0x010105] = b"GUMT\x01"
    reu[0x010120:0x010124] = bytes([4, BANK, len(img) >> 16, 0])
    reu[BANK << 16:(BANK << 16) + len(img)] = img
    path = os.path.join(OUT, "reu%d.bin" % columns)
    open(path, "wb").write(reu)
    return path


def main():
    first = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    out = sys.argv[2] if len(sys.argv) > 2 else None
    other = 120 - first
    ours, theirs = ("Eighty", "Forty") if first == 80 else ("Forty", "Eighty")
    doc = "Doc%d" % other
    failed = 0
    for case, target, answer in (("its own", ours, None), ("both", "Both", None), ("NO", theirs, "NO"),
                                 ("YES", theirs, "YES"), ("a document, YES", doc, "YES"),
                                 ("an accessory, YES", "Acc%d" % other, "YES")):
        with start128.system128(options=["-VDC64KB", "-reuimage", disk(first)], columns=first) as v:
            d = Tasks(v, first)
            d.at_mainloop()
            d.picture()

            def wide():
                return v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80 != 0

            def shot(name):
                if out:
                    w1.screen128.save_png(v.screen_pixels(vdc=wide()), os.path.join(out, "o1-%d-%s.png" % (first, name)),
                                          wide())

            d.key(RETURN, 2)                    # drive A
            d.at_mainloop()
            v.mem_set(MARK, b"\0", APP)
            names = ["Forty", "Eighty", "Both", "Doc40", "Doc80", "Acc40", "Acc80"]
            count = int.from_bytes(v.mem_get(d.lbl["count"], d.lbl["count"] + 1, APP), "little")
            d.check("%s: the files" % case, count, len(names) + 1)     # (and "..")
            order = sorted(names)               # (the desktop's own order: by name)
            if target.startswith("Acc"):        # (the geos menu: the last items before the switch)
                menu = d.lbl["geosMenu"]
                d.mouse(12, 6, s=2)
                n = v.mem_get(menu + 6, menu + 6, APP)[0] & 0x1F
                top = v.mem_get(menu, menu, APP)[0]
                shot("menu")
                last = [0 if a[3:] == target[3:] else 1 for a in ("Acc80", "Acc40")].index(0)
                d.mouse(40, top + MENU_ITEM * (n - 2 - last) + 7, s=4)
                d.check("%s: its name" % case, d.text("entryName"), target)
            else:
                for _ in range(order.index(target) + 1):
                    d.key(DOWN, 0.5)
                d.key(RETURN, 4)
            if answer:
                shot(case.split(",")[0].replace(" ", "-") + "-box")
                d.check("%s: not started, no switch" % case,
                        (v.mem_get(MARK, MARK, APP)[0], wide()), (0, first == 80))
                x = {"YES": 64 + 12, "NO": 64 + 136}[answer]     # (a DBI_X card, doubled in 80 columns)
                d.click(x * (first // 40), 32 + 72 + 8)
                d.on(9)
            marks = {"Forty": 0x40, "Eighty": 0x80, "Both": 0x48}
            ran = {"its own": ours, "both": "Both", "NO": None}.get(case, None if target.startswith("Acc") else theirs)
            d.check("%s: ran" % case, v.mem_get(MARK, MARK, APP)[0], marks.get(ran, 0))
            d.check("%s: the screen" % case, wide(), (other if answer == "YES" else first) == 80)
            if case.startswith("a doc"):
                d.check("%s: the document" % case, bytes(v.mem_get(DATA_FILE, DATA_FILE + 4, APP)), doc.encode())
            shot(case.split(",")[0].replace(" ", "-"))
            failed += not d.ok
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
