#!/usr/bin/env python3
"""GeoUltra128 takes the serial number from the user's own GEOS 128 boot disk
(GEOBOOT128, issue #126) at the start, and Settings > Serials > boot disk
stores it; from a GEOS 64 one (GEOBOOT) as before. In x128 with an emulated
Ultimate, 80 columns. The disks are the user's (GEOS_DEV: GEOS128.D64,
GEOS64.D64), used as copies; the numbers are not printed.
Usage: tests/uci/serial128.py GEOS128.D64|GEOS64.D64
"""
import importlib.util
import os
import shutil
import sys

import vicestick
import t1
from t1 import APP
import localcfg

spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(os.path.dirname(os.path.abspath(__file__)), "h1.py"))
h1 = importlib.util.module_from_spec(spec)          # (tests/desktop80 has another h1)
spec.loader.exec_module(h1)

PLACE = {"GEOS128.D64": (b"GEOBOOT128", 84, 231), "GEOS64.D64": (b"GEOBOOT", 82, 183)}
COL1, Y0 = 132, 36                      # pser.s: the first option (as s9.py)


def on_disk(path, name, block, at):
    """The number at its place in the file, read here."""
    data = open(path, "rb").read()

    def sector(t, s):
        n = sum(21 if x < 18 else 19 if x < 25 else 18 if x < 31 else 17 for x in range(1, t)) + s
        return data[n * 256:n * 256 + 256]
    t, s = 18, 1
    while t:
        d = sector(t, s)
        for i in range(0, 256, 32):
            if d[i + 5:i + 21].rstrip(b"\xa0") == name:
                b = sector(d[i + 3], d[i + 4])
                for _ in range(block):
                    b = sector(b[0], b[1])
                return b[at:at + 2]
        t, s = d[0], d[1]
    raise SystemExit("no %s on the disk" % name.decode())


def main():
    disk = sys.argv.pop(1)
    source = os.path.join(localcfg.get("GEOS_DEV", ""), disk)
    if not os.path.exists(source):
        print("skip: no %s in GEOS_DEV (the user's own)" % disk)
        return
    want = on_disk(source, *PLACE[disk])
    root = vicestick.stick("serial128-" + disk[:-4])
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    shutil.copy(source, os.path.join(home, "boot.d64"))
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nB=/usb0/GEOULTRA128/boot.d64\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with h1.start(root, 80) as v:
        d = t1.Tasks(v, 80)
        t = disk + ": "
        d.check(t + "the desktop", h1.desktop(d), True)
        n = d.kernal["serialNumber"]
        d.check(t + "the kernal has the disk's number", bytes(v.mem_get(n, n + 1, APP)) == want, True)
        d.call("Settings", s=6)
        lbl = d.lbl = t1.table("settings80", "settings.lbl")

        def byte(a):
            return v.mem_get(a, a, APP)[0]
        d.click(40, 16 * 4 + 24)                        # its group, then its tab
        d.on(1)
        d.click((byte(lbl["tabX"] + 1) + 256 * byte(lbl["tabXH"] + 1) + 8) * 3 // 2, 8)
        d.on(1)
        d.check(t + "the Serials page", byte(lbl["page"]), 9)
        d.click((COL1 + 3) * 3 // 2, Y0 - 3)            # boot disk
        d.on(4)
        d.save("serial128")
        text = bytes(v.mem_get(lbl["iniText"], lbl["iniText"] + 299, APP)).split(b"\0")[0]
        d.check(t + "boot disk: serial= stored", b"serial=%02X%02X\r\n" % (want[1], want[0]) in text, True)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
