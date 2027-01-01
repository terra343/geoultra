#!/usr/bin/env python3
"""Programs from an image in the home folder's apps/ (docs/design/PROGRAMS.md), on
GeoUltra 64 (64) or GeoUltra128 in 40 or 80 columns, in VICE with an emulated
Ultimate: the sidebar's line "Programs" (none without the folder), straight into the
only image there, GUlliver and GUru started from it by the desktop, the drives
afterwards as they were; 64 and 80 with all four drives in use, 40 with two.
Usage: tests/uci/programs.py 64|40|80 [none|two]
none: no apps/; two: two images there, so the folder is shown.
"""
import contextlib
import os
import shutil
import subprocess
import sys
import time

import vicestick
import t1
from example import h1
from t1 import APP, DOWN, HOME, RETURN

ROOT = vicestick.ROOT
PORT = {"64": 6811, "40": 6812, "80": 6813}
if os.environ.get("C128_PORT"):
    PORT = dict.fromkeys(PORT, int(os.environ["C128_PORT"]))
CODE_APPS, DRIVE_TYPES, RAM_BASE, CUR_DRIVE = ord("z"), 0x848E, 0x88C7, 0x8489


def stick(machine, part):
    root = vicestick.stick("programs-" + machine + part + os.environ.get("C128_PORT", ""))
    folder = "GEOULTRA" + "128" * (machine != "64")
    home = os.path.join(root, "Usb0", folder)
    os.makedirs(home)
    if part != "none":
        os.makedirs(os.path.join(home, "apps"))
        for name in ("NETWORK.DNP", "OTHER.DNP")[:1 + (part == "two")]:
            shutil.copy(os.path.join(ROOT, "build", "NETWORK.DNP"), os.path.join(home, "apps", name))
    drives = ""
    for x in "AC" if machine == "40" else "ABCD":
        subprocess.run([vicestick.localcfg.C1541, "-format", "drive %s,gu" % x.lower(), "d64", os.path.join(home, x + ".d64")],
                       check=True, capture_output=True)
        drives += "%s=/usb0/%s/%s.d64\r\n" % (x, folder, x)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write("[geoultra]\r\nformat=1\r\n[drives]\r\n" + drives)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n")
    return root


class C64:
    """GeoUltra 64's desktop, with the calls t1.Tasks has for the C128."""
    check = t1.Tasks.check

    def __init__(self, part):
        sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
        import gushvice
        root = stick("64", part)
        self.home = os.path.join(root, "Usb0", "GEOULTRA")
        gushvice.harness.VICE = os.path.join(vicestick.BIN, "x64sc")
        self.g = gushvice.Gush("programs" + part, PORT["64"], [], vicestick.options(root))
        self.v, self.ok = self.g.v, True
        self.lbl = t1.table("desktop", "desktop.lbl")
        self.g.runsys("GeoUltra Desktop", wait=8)

    def engine(self, function, path, mode):
        """A call of the file engine from MainLoop, r0 = PATH, r2L = MODE: its X."""
        kernal = t1.table("kernal64.lbl")
        fe, old = kernal["ExtTable"] + 30, self.get(0x849B, 0x849C)
        self.v.mem_set(0x7F40, path.encode() + b"\0")
        self.v.mem_set(0x02F0, b"\xEE")
        code = [0xA9, old[0], 0x8D, 0x9B, 0x84, 0xA9, old[1], 0x8D, 0x9C, 0x84, 0xA9, 0x40, 0x85, 2, 0xA9, 0x7F, 0x85, 3,
                0xA9, mode, 0x85, 6, 0xA9, function, 0x20, fe & 255, fe >> 8, 0x8E, 0xF0, 2, 0x60]
        self.v.mem_set(0x0280, bytes(code))
        self.v.mem_set(0x849B, b"\x80\x02")
        self.on(3)
        return self.get(0x02F0, 0x02F0)[0]

    def files(self):
        """The images on the stick."""
        out = {}
        for folder in (self.home, os.path.join(self.home, "apps")):
            for name in os.listdir(folder) if os.path.isdir(folder) else ():
                if name[-4:].lower() in (".d64", ".dnp"):
                    out[name] = open(os.path.join(folder, name), "rb").read()
        return out

    def get(self, a, b):
        return bytes(self.v.mem_get(a, b))

    def on(self, s=1.0):
        self.v.resume()
        time.sleep(s)
        self.v.ping()

    def key(self, code, s=1.0):
        self.g.queue([code], s)

    def click(self, x, y):
        self.g.click(x, y)

    def shot(self, name):
        os.replace(self.g.png(name), os.path.join(ROOT, "build", "uci", name + ".png"))


@contextlib.contextmanager
def machine(which, part):
    if which == "64":
        d = C64(part)
        try:
            yield d
        finally:
            base = d.get(RAM_BASE, RAM_BASE + 3)
            d.g.stop()
            # a place borrowed for the image: nothing of it in the drives' own banks
            import apprun
            reu = open(apprun.REU_IMAGE, "rb").read()
            for n, x in enumerate("ABCD"):
                name = os.path.join(d.home, x + ".dnp")     # (drivee.py: D a native drive)
                disk = open(name if os.path.exists(name) else name[:-3] + "d64", "rb").read()
                d.check("64%s: drive %s's disk whole in the REU" % (part, x), reu[base[n] << 16:][:len(disk)] == disk, True)
        return
    vicestick.use128()
    h1.PORT = PORT[which]
    with h1.start(stick(which, part), int(which)) as v:
        d = t1.Tasks(v, int(which))
        d.get = lambda a, b: bytes(v.mem_get(a, b, APP))

        def shot(name):
            import screen128
            screen128.save_png(v.screen_pixels(vdc=which == "80"), os.path.join(ROOT, "build", "uci", name + ".png"), which == "80")
        d.shot = shot
        d.check("%s: the desktop" % which, h1.desktop(d), True)
        d.on(2)
        yield d


def main():
    which, part = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    t = which + part + ": "
    with machine(which, part) as d:
        def byte(name):
            return d.get(d.lbl[name], d.lbl[name])[0]

        def text(name, n=64):
            return d.get(d.lbl[name], d.lbl[name] + n - 1).split(b"\0")[0].decode("latin1")

        def lines():
            return list(d.get(d.lbl["sideLetters"], d.lbl["sideLetters"] + byte("sideCount") - 1))

        def drives():
            return d.get(DRIVE_TYPES, DRIVE_TYPES + 3), d.get(RAM_BASE, RAM_BASE + 3), d.get(CUR_DRIVE, CUR_DRIVE)

        def until(fn, seconds=15):
            for _ in range(seconds * 2):
                if fn():
                    return True
                d.on(0.5)
            return False

        d.check(t + "the line in the sidebar", CODE_APPS in lines(), part != "none")
        d.shot("programs-" + which + part)
        if part != "none":
            before = drives()
            if which == "64":                   # no drive free: an image there can be read, never written
                stick_files, inside = d.files(), "/usb0/GEOULTRA/apps/NETWORK.DNP/"
                d.check(t + "a file in the image opened", d.engine(13, inside + "GUru", 0), 0)
                d.check(t + "a new file, a folder in it: refused",
                        (d.engine(13, inside + "new", 1) != 0, d.engine(8, inside + "dir", 0) != 0), (True, True))
                d.check(t + "the drives as before that", drives(), before)
                d.check(t + "no image changed", d.files() == stick_files, True)
            apps = "/usb0/GEOULTRA%s/apps" % ("128" * (which != "64"))
            images = 1 if part == "two" else 2

            def programs():
                at = d.get(d.lbl["sideTops"], d.lbl["sideTops"] + 15)[lines().index(CODE_APPS)]
                d.click(30, at + 3)
                want = apps + "/NETWORK.DNP" * (part != "two")
                until(lambda: text("path").lower() == want.lower(), 6)
                return text("path").lower() == want.lower(), byte("count")

            d.check(t + "a click: its folder, or the only image", programs(),
                    (True, 2 if part == "two" else 3))     # (".." too, but not in apps/: approot.py)
            d.shot("programs-in-" + which + part)

            def enter():
                """With two images: into the first."""
                d.key(HOME)
                d.key(RETURN, 3)
                d.check(t + "into the first image", until(lambda: text("path").lower() == (apps + "/NETWORK.DNP").lower()), True)
            if images == 1:
                enter()
            for n, name in enumerate(("gulliver", "guru")):
                code = open(os.path.join(ROOT, "build", name, name + ".bin"), "rb").read(64)
                d.key(HOME)
                for _ in range(n + 1):
                    d.key(DOWN, 0.5)
                d.key(RETURN, 4)
                d.check(t + name + " runs", until(lambda: d.get(0x400, 0x43F) == code), True)
                d.on(3)
                d.check(t + "the drives as before", drives(), before)
                d.shot("programs-%s-%s" % (name, which + part))
                if which == "64":           # (from here GUlliver is in the machine: its quit, by the C128)
                    break
                until(lambda: d.get(0x84A3, 0x84A4) != b"\0\0")          # (keyVector: it listens)
                d.on(2)
                d.press(ord("q") | (0x80 if name == "gulliver" else 0), s=6)      # (GUru: Q alone)
                back = h1.desktop(d)
                d.shot("programs-back-" + which + part)
                d.check(t + "back in the desktop", back, True)
                d.on(2)
                if name == "gulliver":
                    programs()
                    if images == 1:
                        enter()
    if not d.ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
