#!/usr/bin/env python3
"""The input driver's box in the desktop (C= I; src/desktop/inputbox.s, docs/design/DRIVERS.md): the
kernal's three drivers and the files in the home folder, chosen with the cursor keys and with the
mouse, SETTINGS.INI's input= after it, a file that is refused, a NEOS mouse that is not there; and
C= D, a file's info. With an emulated Ultimate.
Usage: tests/uci/inputbox.py 64|40|80
"""
import os
import sys
import time

import inputdrv
import screen128
import vicestick
import t1
from inputdrv import ROOT, gud
from t1 import APP, DOWN, HOME, RETURN, UP

STOP, CBM = 22, 0x80
BOX_X, BOX_Y, ITEM_H = 104, 40, 14              # (inputbox.s, ctxmenu.s)


def driver(t, name):
    return open(os.path.join(ROOT, "build", "input" + ("64" if t == "64" else "128"), name + ".bin"), "rb").read()


class C64:
    """The desktop of GeoUltra 64, as t1.Tasks has the C128's."""
    check = t1.Tasks.check

    def __init__(self, root):
        sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
        import gushvice
        gushvice.harness.VICE = os.path.join(vicestick.BIN, "x64sc")
        self.g = gushvice.Gush("inputbox", int(os.environ.get("C128_PORT", "6896")), [], vicestick.options(root))
        self.v, self.ok = self.g.v, True
        self.lbl = {}
        for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
            p = line.split()
            self.lbl.setdefault(p[2].lstrip("."), int(p[1], 16))

    def on(self, s=1.0):
        self.v.resume()
        time.sleep(s)
        self.v.ping()

    def press(self, *codes, s=1.0):
        for c in codes:
            self.g.queue([c], s)

    def click(self, x, y):
        self.g.click(x, y)


def main():
    t = sys.argv.pop(1)
    root = vicestick.stick("inputbox-" + t)
    home = os.path.join(root, "Usb0", "GEOULTRA" + "128" * (t != "64"))
    ini = os.path.join(home, "SETTINGS.INI")
    os.makedirs(os.path.join(home, "drivers"))
    own = driver(t, "joystick")[:-1] + b"\x5A"
    mine = gud(own, b"\x60" * 20, name=b"mine") if t != "64" else gud(b"\x60" * 20, own, name=b"mine")
    for name, data in (("mine", mine), ("broken", mine[:200]), ("readme", None)):
        open(os.path.join(home, "drivers", name + (".gud" if data else ".txt")), "wb").write(data or b"text")
    open(ini, "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\nhibernate=0\r\n[desktop]\r\nview=list\r\n")
    vicestick.use128()
    cm = None
    if t == "64":
        d = C64(root)
        base, get = 0xFE80, lambda a, b: bytes(d.v.mem_get(a, b))
    else:
        cm = inputdrv._h1.start(root, int(t))
        d = t1.Tasks(cm.__enter__(), int(t))
        base, get = 0xFD00, lambda a, b: bytes(d.v.mem_get(a, b, APP))
    size = len(own)

    def which():
        now = get(base, base + size - 1)
        for name in ("mouse1351", "joystick", "neos"):
            if sum(a != b for a, b in zip(now, driver(t, name))) <= 12 and now[-1] == driver(t, name)[-1]:
                return name
        return "mine" if now[-1] == 0x5A else "?"

    def saved(want):
        for _ in range(15):
            lines = open(ini, newline="").read().split("\r\n") if os.path.exists(ini) else []
            if want in lines:
                return want
            d.on(1)
        return [x for x in lines if x.startswith("input")]

    def shot(name):
        out = os.path.join(ROOT, "build", "uci", "inputbox-%s-%s.png" % (t, name))
        if t == "64":
            os.replace(d.g.png(name), out)
        elif t == "40":
            d.v.display(out)
        else:
            screen128.save_png(d.v.screen_pixels(vdc=True), out, True)

    def click(item):
        x = BOX_X + 30
        d.click(x * (2 if t == "80" else 1), BOX_Y + 1 + item * ITEM_H + 7)

    def ok():                                   # a dialogue's OK
        d.click((64 + 17 * 8 + 10) * (2 if t == "80" else 1), 32 + 72 + 8)
    try:
        for _ in range(60):
            d.on(1)
            if int.from_bytes(get(0x849B, 0x849C), "little") == d.lbl["ClockTick"]:
                break
        d.on(3)
        T = t + ": "
        d.check(T + "at the start", which(), "mouse1351")
        d.press(CBM | ord("i"), s=2)
        shot("box")
        d.press(DOWN, DOWN, RETURN)
        d.check(T + "C= I, down twice, RETURN: the joystick", which(), "joystick")
        d.check(T + "kept", saved("input=joystick"), "input=joystick")
        d.check(T + "the other lines too", all(x in open(ini, newline="").read() for x in ("hibernate=0", "view=list", "format=1")), True)
        d.press(CBM | ord("i"), s=2)
        shot("joystick")
        d.press(STOP)
        d.check(T + "RUN/STOP: nothing changed", which(), "joystick")
        files = [f[:-4] for f in os.listdir(os.path.join(home, "drivers")) if f.endswith(".gud")]
        d.press(CBM | ord("i"), s=2)
        names = get((d.lbl["text"] + 255 & 0xFF00) + 1024, (d.lbl["text"] + 255 & 0xFF00) + 1024 + 31)
        names = [names[n:n + 16].split(b"\0")[0].decode("latin1") for n in (0, 16)]
        d.check(T + "the drivers' files in the box, not the text", sorted(names), sorted(files))
        click(3 + names.index("mine"))
        d.on(2)
        d.check(T + "a click on a file: in use, kept", (which(), saved("input=mine")), ("mine", "input=mine"))
        d.press(CBM | ord("i"), s=2)
        shot("file")
        click(3 + names.index("broken"))
        d.on(2)
        shot("refused")
        ok()
        d.check(T + "a broken one: refused, as it was", (which(), saved("input=mine")), ("mine", "input=mine"))
        d.press(CBM | ord("i"), s=2)
        d.press(UP, s=0.5)
        click(2)
        d.on(2)
        shot("absent")
        ok()
        d.check(T + "a NEOS mouse that is not there: the 1351's, the choice as it was", (which(), saved("input=mine")), ("mouse1351", "input=mine"))
        d.check(T + "no right button from it", get(0xC0E6, 0xC0E6)[0] & 0xC0, 0x80)
        d.press(HOME)
        d.press(CBM | ord("d"), s=3)
        shot("info")
        ok()
        d.press(CBM | ord("i"), s=2)
        click(0)
        d.on(1)
        d.check(T + "the 1351", (which(), saved("input=1351")), ("mouse1351", "input=1351"))
    finally:
        if cm:
            cm.__exit__(None, None, None)
        else:
            d.g.stop()
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
