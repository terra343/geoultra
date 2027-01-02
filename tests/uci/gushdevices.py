#!/usr/bin/env python3
"""gush's drive switch with the Ultimate's devices as it names them behind a
USB hub and in a card reader (src/gush/drives.s), in x64sc with an emulated
Ultimate: "usb12:" goes to the folder last used there, its root the first
time; more devices than places: the oldest one's folder is forgotten.
Usage: tests/uci/gushdevices.py
"""
import os
import sys

import vicestick

sys.path[:0] = [os.path.join(vicestick.ROOT, "tests", "gush")]
import harness                                              # noqa: E402
from gushvice import Gush                                   # noqa: E402

PORT = int(os.environ.get("C128_PORT", "6872"))
TOPS = ("Usb0", "Usb12", "Usb2L1", "Usb3", "Usb4", "Usb5", "SD")


def main():
    root = vicestick.stick("gushdevices", TOPS)
    home = os.path.join(root, "Usb0", "GEOULTRA")
    os.makedirs(home)
    for top in TOPS:
        os.makedirs(os.path.join(root, top, "work"))

    def mounts(image):
        open(os.path.join(home, "b.d81"), "wb").write(image)
        open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
            "[geoultra]\r\nformat=1\r\n[drives]\r\nB=/usb0/GEOULTRA/b.d81\r\n")
    harness.VICE = os.path.join(vicestick.BIN, "x64sc")
    g = Gush("gushdevices", PORT, extra=vicestick.options(root), patch=mounts)
    check = g.check

    def out(line, n=1):
        g.run(line, settle=2.5)
        rows = g.lines()
        return rows[-1 - n:-1] if n > 1 else rows[-2]
    try:
        g.start()
        check("usb12: the first time: its root", out("usb12:; pwd"), "/usb12")
        g.run("cd work")
        check("usb2l1: then back", out("usb2l1:; pwd; usb12:; pwd", 2), ["/usb2l1", "/usb12/work"])
        check("in capitals", out("b:; USB12:; pwd"), "/usb12/work")
        check("sd:", out("sd:; pwd"), "/sd")
        check("a command that begins as a device", out("sdx"), "gush: sdx: not found")
        check("usb: is no device", out("usb:"), "gush: usb:: not found")
        g.run("usb7:", settle=2.5)
        check("not there: still where it was", out("pwd"), "/sd")
        g.run("usb0:; usb3:; usb4:; usb5:", settle=4)
        check("more than there is room for", out("pwd; usb12:; pwd", 2), ["/usb5", "/usb12"])
        check("a drive as before", out("b:; pwd"), "/b")
        g.run("ls /b")                          # (its last name stayed as the next one's short name)
        check("ls -l on a stick after a drive's: no other file's name", out("ls -l /usb0").split(), ["d", "0", "work"])
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
