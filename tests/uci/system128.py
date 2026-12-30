#!/usr/bin/env python3
"""GU System on GeoUltra128 (issue #162): GeoUltra info's "system" button shows
the system at a glance (src/tools/gusystem.s), a click goes back to the desktop,
which finds its folder again; opened from drive E a key ends it. On the emulated
Ultimate, with a network interface of its own.
Screens: build/uci/system128-*.png. Usage: tests/uci/system128.py 40|80 [de]
"""
import importlib.util
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import t1  # noqa: E402
import vicestick  # noqa: E402
from gush40 import screen128  # noqa: E402
from t1 import APP, RETURN  # noqa: E402

spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(_h1)


def labels(*path):
    with open(os.path.join(ROOT, "build", *path)) as f:
        return {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in f)}


def main():
    columns = int(sys.argv[1])
    german = "de" in sys.argv[2:]
    name = "system128-%d%s" % (columns, "-de" if german else "")
    t = "%d%s: " % (columns, " de" if german else "")
    root = vicestick.stick(name)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    shutil.copy(os.path.join(ROOT, "build", "samples", "geoultra-samples.d81"), os.path.join(home, "a long image name.d81"))
    with open(os.path.join(home, "MOUNTS.INI"), "w", newline="") as f:
        f.write("[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a long image name.d81\r\n")
    with open(os.path.join(home, "SETTINGS.INI"), "w", newline="") as f:
        f.write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n%s[time]\r\nntp=pool.ntp.org\r\n"
                "[desktop]\r\ntheme=GeoUltra\r\n" % ("language=de\r\n" if german else ""))
    system = labels("tools", "gusystem.lbl")
    code = open(os.path.join(ROOT, "build", "tools", "gusystem.bin"), "rb").read()[:256]
    vicestick.use128()
    with _h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)

        def shot(what):
            if columns == 80:
                screen128.save_png(v.screen_pixels(vdc=True), os.path.join(ROOT, "build", "uci", "%s-%s.png" % (name, what)), True)
            else:
                v.display(os.path.join(ROOT, "build", "uci", "%s-%s.png" % (name, what)))

        def shown():
            """GU System in memory, its screen done (it then takes the clicks)."""
            for _ in range(20):
                if (bytes(v.mem_get(0x400, 0x4FF, APP)) == code
                        and int.from_bytes(bytes(v.mem_get(0x84A9, 0x84AA, APP)), "little") == system["Click"]):
                    return True
                d.on(1)
            return False

        def path():
            at = d.lbl["path"]
            return bytes(v.mem_get(at, at + 40, APP)).split(b"\0")[0]
        d.check(t + "the desktop", _h1.desktop(d), True)
        d.on(3)
        d.key(RETURN, 4)                                    # into /a
        d.check(t + "drive A open", path(), b"/a")
        d.call("About", s=3)
        shot("info")
        d.click(160 if columns == 40 else 320, 111)         # system
        d.check(t + "the button: GU System", shown(), True)
        shot("screen")
        count = v.mem_get(system["ifCount"], system["ifCount"], APP)[0]
        d.check(t + "network interfaces told", count >= 1, True)
        pen = v.mem_get(system["penY"], system["penY"], APP)[0]
        d.check(t + "all lines on the screen (the next at %d)" % pen, pen <= 208, True)
        d.click(200, 100)
        d.check(t + "a click: the desktop", _h1.desktop(d, 20), True)
        d.on(3)
        d.check(t + "where it was", path(), b"/a")
        shot("back")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
