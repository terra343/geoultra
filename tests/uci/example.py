#!/usr/bin/env python3
"""The developer guide's examples (docs/examples), built as the guide says and
started from a disk on GeoUltra128 in x128 with an emulated Ultimate: each runs,
does its job (the document's number, the text read, the colours, the clock) and
gives the desktop back.
Usage: tests/uci/example.py 40|80 A|B [folder for pictures]   (A: frame, counter; B: the others)
"""
import importlib.util
import os
import subprocess
import sys

import vicestick
import screen128
import t1
from t1 import APP, DOWN, HOME, RETURN, VAR

ROOT = vicestick.ROOT
spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(os.path.dirname(os.path.abspath(__file__)), "h1.py"))
h1 = importlib.util.module_from_spec(spec)          # (tests/desktop80 has another h1)
spec.loader.exec_module(h1)


NAMES = ("clock", "columns", "counter", "frame", "guinfo", "readtext")      # (as the desktop sorts them)
CFG = {"guinfo": "guinfo.cfg", "clock": "clock.cfg"}
COLOUR_MODE = 0x88BE


def build(folder):
    """The guide's commands; a D64 with the examples on it."""
    ex = os.path.join(ROOT, "docs", "examples")
    disk = os.path.join(folder, "examples.d64")
    cmds = []
    for name in NAMES:
        out = os.path.join(folder, name)
        cmds += [["ca65", "-g", "-o", out + ".o", os.path.join(ex, name + ".s")],
                 ["ld65", "-C", os.path.join(ex, CFG.get(name, "app.cfg")), "-Ln", out + ".lbl", "-o", out + ".bin", out + ".o"],
                 [sys.executable, "tools/dev/geosapp.py", os.path.join(ex, name + ".toml"), out + ".bin", out + ".cvt"]]
    cmds += [[sys.executable, "tools/geosdisk.py", "new", disk],
             [sys.executable, "tools/geosdisk.py", "add", disk, *[os.path.join(folder, n + ".cvt") for n in NAMES]]]
    for cmd in cmds:
        subprocess.run(cmd, cwd=ROOT, check=True, stdout=subprocess.DEVNULL)


def main():
    columns = int(sys.argv.pop(1))
    part = sys.argv.pop(1)
    t = "%d: " % columns
    x = columns // 40                           # (the examples double their x in 80 columns)
    root = vicestick.stick("example-%d%s" % (columns, part))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    build(home)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/examples.d64\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n")
    vicestick.use128()
    with h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)
        labels = {}
        for name in NAMES:
            with open(os.path.join(home, name + ".lbl")) as f:
                labels[name] = {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in f)}

        def look(name):
            if len(sys.argv) > 1:
                d.on(0)
                screen128.save_png(v.screen_pixels(vdc=columns == 80), os.path.join(sys.argv[1], "example-%d-%s.png" % (columns, name)), columns == 80)

        def run(name, seconds=4):
            """The program started by its row (after "../"); is its code in memory?"""
            d.key(HOME, 0.3)
            for _ in range(NAMES.index(name) + 1):
                d.key(DOWN, 0.2)
            d.key(RETURN, seconds)
            at = labels[name]["Start"]
            code = open(os.path.join(home, name + ".bin"), "rb").read(16)
            d.check(t + name + " runs", bytes(v.mem_get(at, at + 15, APP)) == code, True)
            look(name)

        def back(name, px=200, py=150):
            """A click: the desktop again?"""
            d.click(px, py)
            d.check(t + name + " gives the desktop back", h1.desktop(d, 20), True)
            d.on(1)

        def word(name, label):
            at = labels[name][label]
            return int.from_bytes(bytes(v.mem_get(at, at + 1, APP)), "little")

        d.check(t + "the desktop", h1.desktop(d), True)
        d.on(2)
        d.key(HOME)
        d.key(RETURN, 3)                        # drive A opened

        if part == "A":
            run("frame")
            def pick(row):
                """geos > a row. GEOS puts the pointer into the menu it opens: the button
                is let go where it is then."""
                d.mouse(10 * x, 7)
                v.mem_set(0x8505, b"\x80", APP)
                v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39, VAR)[0] | 0x20]), VAR)
                d.on(0.5)
                look("frame-menu")
                d.mouse(20 * x, 22 + 14 * row)

            pick(0)                                 # about
            d.on(1)
            look("frame-about")
            d.click(97 * x, 111)                    # OK
            pick(1)                                 # quit
            d.check(t + "frame gives the desktop back", h1.desktop(d, 20), True)
            d.mouse(200, 150, up=True)
            for n in (1, 2):
                run("counter")
                d.check(t + "counter: the number", word("counter", "count"), n)
                back("counter")
        else:
            run("readtext")
            text = labels["readtext"]["buffer"]
            d.check(t + "readtext: the file's first words", bytes(v.mem_get(text, text + 9, APP)), b"[geoultra]")
            d.check(t + "readtext: no error", v.mem_get(labels["readtext"]["error"], labels["readtext"]["error"], APP)[0], 0)
            back("readtext")
            run("columns")
            if columns == 80:
                d.check("80: columns: its colour mode", v.mem_get(COLOUR_MODE, COLOUR_MODE, APP)[0], 1)
                # its own loop: the driver (mouse1351.s, oldX after four jmps) sees a mouse that
                # moves, only when interrupts run (found on a real C128, 2026-12-30)
                at = bytes(v.mem_get(0x3A, 0x3C, VAR))
                old = v.mem_get(0xFD0C, 0xFD0C, APP)[0]
                v.mem_set(0xFD0C, bytes([(old - 20) & 0xFF]), APP)
                d.on(0.3)
                d.check("80: columns: the mouse moves the pointer", bytes(v.mem_get(0x3A, 0x3C, VAR)) != at, True)
            back("columns")
            run("guinfo")
            back("guinfo")
            run("clock")
            now = labels["clock"]["Time"]
            first = bytes(v.mem_get(now, now + 7, APP))
            d.on(3)
            d.check(t + "clock: the time goes on", bytes(v.mem_get(now, now + 7, APP)) != first and first[2:3] == b":", True)
            back("clock")
        d.check(t + "in the same width", v.mem_get(0x3F, 0x3F, VAR)[0], 0x80 if columns == 80 else 0)
        look("end")
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
