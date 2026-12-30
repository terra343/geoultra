#!/usr/bin/env python3
"""GeoUltra128 starts on an NTSC C128, in x128 with an emulated Ultimate: the
start picture goes and the desktop's clock runs. Beta 6 hung there: LoStart
(screen80.s) waited for the raster lines from 256 with interrupts on, and
NTSC has only seven of them (#152; every test before ran with PAL timing).
Usage: tests/uci/ntsc128.py 40|80 16|64 [VDC revision 0-2; 2 = the DCR's]
"""
import importlib.util
import os
import sys

import vicestick
import t1
from t1 import start128

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(HERE, "h1.py"))
h1 = importlib.util.module_from_spec(spec)          # (tests/desktop80 has another h1)
spec.loader.exec_module(h1)


def main():
    columns, ram, *rev = (int(x) for x in sys.argv[1:4])
    del sys.argv[1:4]
    root = vicestick.stick("ntsc128-%d-%d" % (columns, ram))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    options = ["-ntsc", "-VDC%dKB" % ram, "-VDCRevision", str(rev[0] if rev else 1), *vicestick.options(root)]
    with start128.system128(options=options, port=h1.PORT, columns=columns, rom=True) as v:
        d = t1.Tasks(v, columns)
        t = "NTSC, %d columns, VDC %d KB: " % (columns, ram)
        d.check(t + "the desktop", h1.desktop(d, 30), True)
        freq = t1.table("kernal128.lbl")["todFreq"]
        d.check(t + "NTSC seen", v.mem_get(freq, freq, t1.APP).hex(), "00")
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
