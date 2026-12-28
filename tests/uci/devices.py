#!/usr/bin/env python3
"""The Ultimate's storage devices by the names it gives them (docs/design/
PHASES.md, "The Ultimate's devices"), in x64sc with an emulated Ultimate:
sticks behind a USB hub, a card reader's slots. The listing of "/", paths,
and what is not a device.
Usage: tests/uci/devices.py
"""
import os
import shutil
import sys

import vicestick

sys.path.insert(0, os.path.join(vicestick.ROOT, "tests", "engine"))
import feharness as fh                                      # noqa: E402

PORT = int(os.environ.get("C128_PORT", "6871"))
TOPS = ("Usb0", "Usb12", "Usb2L1", "SD")
FILE_NOT_FOUND = 5


def main():
    root = vicestick.stick("devices", TOPS)
    home = os.path.join(root, "Usb0", "GEOULTRA")
    os.makedirs(home)
    for top in (*TOPS, "Temp", "Flash"):
        open(os.path.join(root, top, "where.txt"), "w").write(top)
    os.makedirs(os.path.join(root, "Usb12", "Letters", "Old"))

    def mounts(d81):
        shutil.copy(d81, os.path.join(home, "b.d81"))
        open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
            "[geoultra]\r\nformat=1\r\n[drives]\r\nB=/usb0/GEOULTRA/b.d81\r\n")

    e = fh.Engine("devices", PORT, os.path.join(vicestick.BIN, "x64sc"), vicestick.options(root), mounts)
    try:
        e.start()
        check = e.check
        names = e.listing("/")
        check("the devices, USB first, then SD", names,
              ["b", "e", "usb0", "usb12", "usb2l1", "sd"])
        check("and again", e.listing("/"), names)
        for top in TOPS:
            check("%s: a file on it" % top, e.stat("/%s/where.txt" % top.lower())[:1], (0,))
        check("either case", e.stat("/USB12/Where.TXT")[:1], (0,))
        check("a folder behind the hub", e.listing("/usb12/Letters"), ["Old"])
        x, _, _ = e.fe(fh.FE_CD, s0="/usb12/letters/old")
        check("cd there", (x, e.pwd().lower()), (0, "/usb12/letters/old"))
        for path in ("/temp/where.txt", "/flash/where.txt", "/ftp", "/usb", "/usbx", "/us", "/s", "/x1"):
            check("no device: " + path, e.stat(path), (FILE_NOT_FOUND,))
        check("not there: /usb7", isinstance(e.listing("/usb7"), int), True)
        check("copied from one to another", e.fe(fh.FE_COPY, s0="/sd/where.txt", s1="/usb12/letters/copy.txt")[0], 0)
        check("the copy", open(os.path.join(root, "Usb12", "Letters", "copy.txt")).read(), "SD")
    finally:
        e.stop()
    sys.exit(0 if e.ok else 1)


if __name__ == "__main__":
    main()
