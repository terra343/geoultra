#!/usr/bin/env python3
"""GeoUltra's start in VICE with a REU and a RAM that hold noise without a
single zero byte, as they may after switching on (#55, #109): whatever is
read from the REU before it was written and searched for its end never ends.
The desktop has to come up with its menu bar and the pointer.
With another cartridge's .crt it shows which start had the fault.
Usage: tests/desktop/d66.py [crt]
"""
import os
import random
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
import gushvice  # noqa: E402
from gushvice import Gush  # noqa: E402

SIZE = 16 << 20
MOUSE_ON = 0x30                         # bit 7 the pointer, bit 6 menus on


def noise(kind):
    if kind == "ff":
        return b"\xff" * SIZE
    r = random.Random(kind)
    return r.randbytes(SIZE).translate(bytes([0x5A]) + bytes(range(1, 256)))


def main():
    ok = True
    real = gushvice.apprun.reu_image
    for n, kind in enumerate(("ff", 1, 2)):
        def fill(data=noise(kind)):
            with open(gushvice.apprun.REU_IMAGE, "wb") as f:
                f.write(data)
        gushvice.apprun.reu_image = fill
        g = Gush("desktop-d66", 6766 + n, extra=["-raminitstartvalue", "255", "-raminitvalueinvert", "0",
                                                "-raminitpatterninvert", "0", "-raminitrandomchance", "0"]
                 + (["-cartcrt", sys.argv[1]] if len(sys.argv) > 1 else []))
        try:
            on = 0
            for _ in range(60):
                on = g.v.mem_get(MOUSE_ON, MOUSE_ON)[0]
                g.v.resume()
                if on & 0xC0 == 0xC0:
                    break
                time.sleep(0.5)
            g.check("a REU and a RAM without a zero byte (%s): menu bar and pointer" % kind, on & 0xC0, 0xC0)
            ok &= g.ok
        finally:
            g.stop()
            gushvice.apprun.reu_image = real
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
