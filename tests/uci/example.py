#!/usr/bin/env python3
"""The developer guide's example (docs/examples/guinfo.s), built as the guide
says, started from a disk on GeoUltra128 in x128 with an emulated Ultimate:
it runs, and it has written its lines (the picture).
Usage: tests/uci/example.py 40|80 [folder for pictures]
"""
import importlib.util
import os
import subprocess
import sys

import vicestick
import screen128
import t1
from t1 import APP, DOWN, HOME, RETURN

ROOT = vicestick.ROOT
spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(os.path.dirname(os.path.abspath(__file__)), "h1.py"))
h1 = importlib.util.module_from_spec(spec)          # (tests/desktop80 has another h1)
spec.loader.exec_module(h1)


def build(folder):
    """The guide's commands; a D64 with guinfo on it."""
    ex = os.path.join(ROOT, "docs", "examples", "guinfo")
    out = os.path.join(folder, "guinfo")
    disk = os.path.join(folder, "guinfo.d64")
    for cmd in (["ca65", "-o", out + ".o", ex + ".s"],
                ["ld65", "-C", ex + ".cfg", "-o", out + ".bin", out + ".o"],
                [sys.executable, "tools/dev/geosapp.py", ex + ".toml", out + ".bin", out + ".cvt"],
                [sys.executable, "tools/geosdisk.py", "new", disk],
                [sys.executable, "tools/geosdisk.py", "add", disk, out + ".cvt"]):
        subprocess.run(cmd, cwd=ROOT, check=True, stdout=subprocess.DEVNULL)


def main():
    columns = int(sys.argv.pop(1))
    t = "%d: " % columns
    root = vicestick.stick("example-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    build(home)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/guinfo.d64\r\n")
    vicestick.use128()
    with h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)
        d.check(t + "the desktop", h1.desktop(d), True)
        d.on(3)
        d.key(HOME)
        d.key(RETURN, 1.5)                      # drive A opened
        d.on(1.5)
        d.key(HOME)
        d.key(DOWN)
        d.key(RETURN)
        d.on(6)
        start = open(os.path.join(home, "guinfo.bin"), "rb").read(16)
        d.check(t + "guinfo is in memory", bytes(v.mem_get(0x0400, 0x040F, APP)) == start, True)
        d.check(t + "the clock is not the desktop's", int.from_bytes(bytes(v.mem_get(0x849B, 0x849C, APP)), "little") != d.lbl["ClockTick"], True)
        if len(sys.argv) > 1:
            d.on(0)
            screen128.save_png(v.screen_pixels(vdc=columns == 80), os.path.join(sys.argv[1], "example-%d.png" % columns), columns == 80)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
