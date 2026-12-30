#!/usr/bin/env python3
"""The place box (src/placebox, docs/design/PLACEBOX.md) with an emulated Ultimate: places,
folders in and out, a long folder, names, a new folder, replace, Cancel, and what a program
finds afterwards. tests/placebox/pbtest.s asks with it.
Usage: tests/uci/placebox.py 64|40|80   (make placebox first)
"""
import contextlib
import os
import subprocess
import sys
import time

import vicestick
import t1
from t1 import APP, HOME, RETURN

ROOT = vicestick.ROOT
OUT = os.path.join(ROOT, "build", "placebox")
DOWN, UP, STOP, DELETE, PAGE, UPDIR, WHEEL = 17, 16, 22, 29, 30, 20, 0xFF
MANY = ["file%03d.txt" % n for n in range(120)]
# the box (placebox.s): units of 2 dots, lines
IN_L, IN_R, PLACE_Y, LIST_T, ROW_H, ROWS, BUT_Y = 12, 147, 48, 72, 10, 7, 179


def stick(t, letter):
    root = vicestick.stick("placebox-" + t, ("Usb0", "Usb1"))
    home = os.path.join(root, "Usb0", "GEOULTRA" + "128" * (t != "64"))
    for d in (home, os.path.join(root, "Usb0", "Downloads", "Old things"), os.path.join(root, "Usb0", "many"), os.path.join(root, "Usb1", "games")):
        os.makedirs(d)
    open(os.path.join(root, "Usb0", "Downloads", "manual.pdf"), "wb").write(bytes(120000))
    open(os.path.join(root, "Usb0", "Downloads", "Zebra.txt"), "wb").write(b"1")
    for n in MANY:
        open(os.path.join(root, "Usb0", "many", n), "wb").write(b"x")
    subprocess.run([vicestick.localcfg.C1541, "-format", "box,gu", "d81", os.path.join(home, "x.d81"), "-geoswrite",
                    os.path.join(OUT, "pbtest.cvt"), "-geoswrite", os.path.join(OUT, "placebox.cvt")], check=True, capture_output=True)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\n%s=/usb0/%s/x.d81\r\n" % (letter, os.path.basename(home)))
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n")
    return root


@contextlib.contextmanager
def machine(t):
    letter = "B" if t == "64" else "A"
    root = stick(t, letter)
    if t == "64":
        sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
        import gushvice
        gushvice.harness.VICE = os.path.join(vicestick.BIN, "x64sc")
        g = gushvice.Gush("placebox", int(os.environ.get("C128_PORT", "6894")), [], vicestick.options(root))
        try:
            g.start(8, "AAA")
            yield Box(t, g.v, lambda k, s: g.queue([k], s), g.click,
                      lambda name: os.replace(g.png(name), os.path.join(ROOT, "build", "uci", name + ".png")), letter, root)
        finally:
            g.stop()
        return
    import importlib.util
    spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
    h1 = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(h1)
    import screen128
    vicestick.use128()
    with h1.start(root, int(t)) as v:
        d = t1.Tasks(v, int(t))
        d.check("%s: the desktop" % t, h1.desktop(d), True)
        for key, s in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.5), (RETURN, 5)):
            d.key(key, s)
        d.lbl = {"Key": 0}                      # (keys go to whoever has keyVector now)

        def key(code, s=1.5):
            old = d.v.mem_get(0x84A3, 0x84A4, APP)
            d.lbl["Key"] = old[0] | old[1] << 8
            d.key(code, s)

        def shot(name):
            screen128.save_png(v.screen_pixels(vdc=t == "80"), os.path.join(ROOT, "build", "uci", name + ".png"), t == "80")
        yield Box(t, v, key, d.click, shot, letter, root)


class Box:
    def __init__(self, t, v, key, click, shot, letter, root):
        self.t, self.v, self.key, self._click, self._shot, self.letter, self.root = t, v, key, click, shot, letter, root
        self.app, self.box = labels("pbtest.lbl"), labels("placebox.lbl")
        self.passed = 0

    def get(self, a, n=1):
        return bytes(self.v.mem_get(a, a + n - 1, *([APP] if self.t != "64" else [])))

    def colours(self):
        return bytes(self.v.mem_get(0x3E80, 0x3E80 + 1999, "vdc")) if self.t == "80" else self.get(0x8C00, 1000)

    def put(self, a, data):
        self.v.mem_set(a, data, *([APP] if self.t != "64" else []))

    def text(self, lbl, name, n=128):
        return self.get(lbl[name], n).split(b"\0")[0].decode("latin1")

    def shot(self, name):
        self._shot("placebox-%s-%s" % (self.t, name))

    def check(self, title, got, want=True):
        ok = got == want
        print("%s %s: %s: %r%s" % ("pass" if ok else "FAIL", self.t, title, got, "" if ok else ", expected %r" % (want,)), flush=True)
        if not ok:
            self.shot("failed")
            print("   error, result:", self.get(self.app["error"])[0], self.get(self.app["block"] + 5)[0], "stack:", self.v.mem_get(0x1C0, 0x1FF).hex(),
                  "\n   program:", self.get(0x400, 0xF0).hex(), "\n   $6000:", self.get(0x6000, 32).hex(), "a0:", self.get(0xFB, 2).hex(), self.v.regs)
            sys.exit(1)
        self.passed += 1

    def ask(self, how, path):
        """The box, beginning with PATH."""
        self.put(self.app["path"], path.encode("latin1") + b"\0")
        self.done = self.get(self.app["done"])[0]
        self.key(ord(how), 2)

    def answer(self):
        """(the call's error, the result, the path) once the program has it."""
        for _ in range(10):
            if self.get(self.app["done"])[0] != self.done:
                break
            self.wait(0.5)
        return self.get(self.app["error"])[0], self.get(self.app["block"] + 5)[0], self.text(self.app, "path")

    def at(self, u, y, s=1.5):
        self._click(u * (4 if self.t == "80" else 2) + 1, y)
        self.wait(s)

    def double(self, u, y):
        self.at(u, y, 0.2)
        self.put(0x8515, b"\x1e")               # (dblClickCount: warp's frames are short)
        self.at(u, y)

    def wait(self, s):
        self.v.resume()
        time.sleep(s)
        self.v.ping()

    def place(self, name):
        names = self.places()
        left = self.get(self.box["placeL"] + names.index(name))[0]
        self.at(left + 3, PLACE_Y)

    def places(self):
        n = self.get(self.box["places"])[0]
        return [self.get(self.box["placeName"] + 9 * i, 9).split(b"\0")[0].decode() for i in range(n)]

    def number(self, name):
        return int.from_bytes(self.get(self.box[name], 2), "little")


def labels(name):
    return {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in open(os.path.join(OUT, name)))}


def main():
    t = sys.argv[1]
    with machine(t) as b:
        me = b.letter
        b.check("the program runs", b.get(b.app["error"])[0], 0xEE)
        
        def zp():                               # ($BA is the KERNAL's: the drive used last)
            return b.get(0x80, 0x3A) + b.get(0xBB, 0x40)
        before = b.get(0x6000, 0x1F40), zp()
        colours = b.colours()
        b.ask("s", "/usb0/Downloads/new.prg")
        b.shot("save")
        b.check("the places", b.places(), [me, "USB0", "USB1"])
        b.check("where it begins", (b.text(b.box, "path"), b.text(b.box, "name"), b.number("count")), ("/usb0/Downloads", "new.prg", 4))
        b.key(RETURN, 2)
        b.check("OK", b.answer(), (0, 1, "/usb0/Downloads/new.prg"))
        b.check("the program's memory and zero page as before", (b.get(0x6000, 0x1F40) == before[0], zp() == before[1]), (True, True))
        b.check("and its colours", b.colours() == colours)
        b.ask("s", "/usb0/Downloads/manual.pdf")
        b.key(RETURN, 2)
        b.shot("replace")
        b.check("there already: it asks", b.get(b.box["mode"])[0], 2)
        b.key(RETURN, 2)
        b.check("replaced", b.answer(), (0, 2, "/usb0/Downloads/manual.pdf"))
        b.ask("s", "/usb0/Downloads/manual.pdf")
        b.key(RETURN, 2)
        b.key(DELETE, 0.5)                                      # (a key: the name again)
        b.key(ord("x"), 0.5)
        b.key(RETURN, 2)
        b.check("or another name", b.answer(), (0, 1, "/usb0/Downloads/manual.pdx"))
        b.ask("s", "/usb0/Nowhere/deep/a.b")
        b.check("a folder that is not there: the nearest one", (b.text(b.box, "path"), b.text(b.box, "name")), ("/usb0", "a.b"))
        b.place("USB1")
        b.check("another place", (b.text(b.box, "path"), b.number("count")), ("/usb1", 2))
        b.double(IN_L + 10, LIST_T + 1 + ROW_H + 5)
        b.check("a double click enters", (b.text(b.box, "path"), b.text(b.box, "name")), ("/usb1/games", "a.b"))
        b.key(UPDIR, 2)
        b.check("up", b.text(b.box, "path"), "/usb1")
        b.key(UPDIR, 2)
        b.shot("drives")
        b.check("the drives", b.text(b.box, "path"), "")
        b.key(RETURN, 1)
        b.check("nothing is saved there", b.get(b.box["mode"])[0], 3)
        b.place(me)
        b.check("a drive", b.text(b.box, "path"), "/" + me.lower())
        for c in "-far.too.long.a.name":
            b.key(ord(c), 0.1)
        b.key(RETURN, 1)
        b.shot("long")
        b.check("too long a name for a drive", b.get(b.box["mode"])[0], 3)
        for _ in "-far.too.long.a.name":
            b.key(DELETE, 0.1)
        b.key(RETURN, 2)
        b.check("a shorter one", b.answer(), (0, 1, "/%s/a.b" % me.lower()))
        b.ask("s", "/usb0/Downloads/a.b")
        b.at(IN_L + 60, BUT_Y)                                  # New folder
        for c in "Mine":
            b.key(ord(c), 0.2)
        b.shot("folder")
        b.key(RETURN, 3)
        b.check("a new folder, and in it", (b.text(b.box, "path"), b.text(b.box, "name")), ("/usb0/Downloads/Mine", "a.b"))
        b.check("it is there", os.path.isdir(os.path.join(b.root, "Usb0", "Downloads", "Mine")))
        b.at(IN_R - 10, BUT_Y)
        b.check("Cancel", b.answer()[:2], (0, 0))
        b.ask("o", "/usb0/many/")
        b.shot("open")
        b.check("a long folder", b.number("count"), 121)
        order = b.get(b.box["order"], 2 * 121)
        b.check("in the names' order", len({order[i:i + 2] for i in range(0, 242, 2)}), 121)
        for _ in range(9):
            b.key(DOWN, 0.3)
        b.shot("down")
        b.check("down: it moves on", (b.number("sel"), b.number("top")), (8, 2))
        b.key(PAGE, 1)
        b.check("a page", b.number("top"), 8)
        b.key(WHEEL, 1)
        b.check("the wheel", b.number("top"), 10)
        for _ in range(25):
            b.key(PAGE, 0.2)
        b.shot("end")
        b.check("the end", b.number("top"), 121 - ROWS)
        b.double(IN_L + 10, LIST_T + 1 + 6 * ROW_H + 5)
        b.check("the last one opened", b.answer(), (0, 1, "/usb0/many/" + MANY[-1]))
        b.check("once more: memory as before", (b.get(0x6000, 0x1F40) == before[0], zp() == before[1]), (True, True))
        print("%d passed" % b.passed)


if __name__ == "__main__":
    main()
