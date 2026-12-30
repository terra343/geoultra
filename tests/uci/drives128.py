#!/usr/bin/env python3
"""The drive switch and the year of Berkeley's GEOS 128 programs under GeoUltra128 (80
columns): module 163 (y2k.s) and, for geoPaint 128, module 181 (flip128.s;
the user's hand test of 2026-12-25: no letters in its Open box).

One program a run, started from the desktop by its place in a folder of a
private DNP (skipped when it is missing), with images on A, B and C. Checked:
its switch found (drvTog) and its own Drive answer; in geoPaint's Open box the
letters, the Drive button A, B, C, A and a click on the letter C; the same in
geoPublish (40 columns), with the disk names shown.
With "create" (geoPublish): a new document made instead. geoPublish 1.0 adds 14 to
OpenRecordFile's address in the jump table for that (info.s OpenGate; the
user's hand test of 2026-12-27: "Create" crashed).
Usage: tests/uci/drives128.py en|en64|de FOLDER/PROGRAM ANSWER [create]
"""
import importlib.util
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import localcfg  # noqa: E402
import mkappsdnp  # noqa: E402
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import APP, DOWN, HOME, RETURN  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)
desktop, start = _h1.desktop, _h1.start

DISKS = {"en": "geoultra-apps128-unkeyed.dnp", "en64": "geoultra-apps128.dnp", "de": "geoultra-apps128-de-2.dnp"}
OPEN = {"en": (207, 86), "de": (400, 86)}              # (the German start box: buttons on the right)
CREATE40 = {"en64": (103, 64), "de": (187, 63)}
OPEN40 = {"en64": (103, 86), "de": (200, 86)}            # (geoPublish runs in 40 columns)
DRIVE40, LETTER40_C, NAME = (224, 97), (102, 171), (32 + 194, 35 + 45, 58)
DRIVE, LETTER_C = (445, 97), (205, 173)
CUR_DRIVE = 0x8489


def name(entry):
    return entry[3:19].split(b"\xa0")[0].decode("latin1").lower()


def listed(entries):
    """As the desktop's list has them: folders first, then by name."""
    return sorted(entries, key=lambda e: (e[0] & 7 != 6, name(e)))


def main():
    disk, path, answer = sys.argv.pop(1), sys.argv.pop(1), int(sys.argv.pop(1), 0)
    create = "create" in sys.argv
    if create:
        sys.argv.remove("create")
    folder, program = path.lower().split("/")
    apps = os.path.join(ROOT, "private", DISKS[disk])
    b_disk = localcfg.disk("GEOS_ORACLE81", "GEOS64.D81")
    if not (os.path.exists(apps) and os.path.exists(b_disk)):
        print("skip: no %s or no GEOS64.D81 (the user's own)" % DISKS[disk])
        return
    root = vicestick.stick("drives128-%s-%s" % (disk, program.replace(" ", "")))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    shutil.copy(apps, os.path.join(home, "a.dnp"))
    for n in "bc":
        shutil.copy(b_disk, os.path.join(home, n + ".d81"))
    if "publish" in program:                            # (B's and C's disks with names of their own)
        for n, disk_name in (("b", "Second"), ("c", "Third")):
            os.remove(os.path.join(home, n + ".d81"))
            subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "new",
                            os.path.join(home, n + ".d81"), "--name=" + disk_name], check=True, capture_output=True)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\n" + "".join(
            "%s=/usb0/GEOULTRA128/%s\r\n" % x for x in (("A", "a.dnp"), ("B", "b.d81"), ("C", "c.d81"))))
    serial = localcfg.get("GEOULTRA128_SERIAL", "")     # (.env: the one the programs were installed under)
    if not serial and "paint" not in program:
        print("skip: no GEOULTRA128_SERIAL in .env")
        return
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n"
        + ("serial=%s\r\n" % serial if serial else "") + "[desktop]\r\n")
    image = mkappsdnp.Image(apps)
    top = listed(image.entries())
    place = [name(e) for e in top].index(folder)
    inside = listed(image.entries(tuple(image.block(top[place][1], top[place][2])[0:2])))
    vicestick.use128()
    with start(root, 80) as v:
        d = t1.Tasks(v, 80)
        title = "%s %s: " % (disk, program)
        d.check(title + "the desktop", desktop(d), True)
        for row in (None, 1 + place, 1 + [name(e) for e in inside].index(program)):
            d.key(HOME)
            for _ in range(row or 0):
                d.key(DOWN, 0.3)
            d.key(RETURN, 6 if row and row != 1 + place else 1.5)
            d.on(1.5)
        d.on(6)

        def word(label):
            return int.from_bytes(bytes(v.mem_get(d.kernal[label], d.kernal[label] + 1, APP)), "little")
        if "publish" in program:                # (its box's part is loaded with the box; 40 columns)
            d.click(188, 111)                   # ("Switch to 40 columns for": yes)
            d.on(12)
            if create:
                d.click(*CREATE40[disk])
                d.on(4)
                for c in "TESTDOC":
                    d.press(ord(c), s=0.4)
                d.press(13, s=10)
                d.on(15)
                w, _, pix = v.screen_pixels()
                page = {pix[(35 + y) * w + 32 + x] for y in range(30, 180) for x in range(205, 300)}
                tools = {pix[(35 + y) * w + 32 + x] for y in range(40, 88) for x in range(33, 85)}
                d.check(title + "a new document: its empty page, the tools beside it", (len(page), len(tools)), (1, 2))
                d.check(title + "OpenRecordFile's entry as it was",
                        int.from_bytes(bytes(v.mem_get(0xC275, 0xC276, APP)), "little"), d.kernal["OpenGate"])
                v.display(os.path.join(ROOT, "build", "uci", "drives128-create-%s.png" % disk))
                sys.exit(0 if d.ok else 1)
            d.click(*OPEN40[disk])
            d.on(5)
        d.check(title + "its switch found, its Drive answer", (word("drvTog") != 0, d.kbyte("drvAnswer")), (True, answer))
        # the century (module 163 too): 1900 ($076C) in what is loaded becomes 2000 ($07D0)
        code = bytes(v.mem_get(0x0400, 0x7FFF, APP))
        old, new = (code.count(bytes([0xAD, 0x16, 0x85, 0x18, 0x69, low, 0x85, 0x08, 0xA9, 0x07])) for low in (0x6C, 0xD0))
        d.check(title + "no year counted from 1900", old, 0)
        if "merge" in program:                  # (its code is in the first part)
            d.check(title + "its year counted from 2000", new, 1)
        if "write" in program:                  # (geoWrite's in a part it loads later)
            d.check(title + "looked at for the year", d.kbyte("y2kOn") >> 7, 1)
        if "paint" in program or "publish" in program:
            wide = "paint" in program

            def drive():
                return v.mem_get(CUR_DRIVE, CUR_DRIVE, APP)[0]

            def shown():
                """The disk name's place in the box (geoPublish: 40 columns)."""
                w, _, pix = v.screen_pixels()
                return [bytes(pix[(NAME[1] + y) * w + NAME[0]:(NAME[1] + y) * w + NAME[0] + NAME[2]]) for y in range(9)]
            if wide:
                d.click(*OPEN[disk])
                d.on(3)
                d.save("drives128-box-" + disk)
            d.check(title + "letters in the Open box", d.kbyte("gfDrvOn"), 1)
            seen, names = [drive()], [shown()]
            for _ in range(3):
                d.click(*(DRIVE if wide else DRIVE40))
                d.on(3)
                seen.append(drive())
                names.append(shown())
            d.check(title + "the Drive button: A, B, C, A", seen, [8, 9, 10, 8])
            if not wide:
                d.check(title + "the disk names of B, of C (another disk), of A (its folder's now)",
                        [names.index(n) for n in names], [0, 1, 2, 3])
            d.click(*(LETTER_C if wide else LETTER40_C))
            d.on(3)
            d.check(title + "the letter C", drive(), 10)
            if not wide:
                d.check(title + "with C's name", shown() == names[2], True)
                v.display(os.path.join(ROOT, "build", "uci", "drives128-publish-box.png"))
        d.save("drives128-%s-%s" % (disk, program.replace(" ", "")))
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
