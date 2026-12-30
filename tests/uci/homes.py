#!/usr/bin/env python3
"""The home folder on every device the Ultimate lists (mount.s FindHome,
HomeSwitch, module 171; #14): behind a USB hub, in a card reader, chosen
with [system] home=, among more devices than are kept. Each case is a start
of its own with an emulated Ultimate: GeoUltra 64's home path from the file
engine; with 128 GeoUltra128 to its desktop with that home's drive. ask (on
GeoUltra128): no home folder anywhere, "Make a new one?" makes it behind the
hub and starts afresh from it. settings: the Start page's home row offers
what is there, and what the INI text names; a click is written.
Usage: tests/uci/homes.py 64 [case number] | 128 | ask | settings
"""
import importlib.util
import os
import shutil
import sys

import vicestick

ROOT = vicestick.ROOT
FE_HOME, FE_FOLDER, FE_BAD_PATH = 26, 45, 0x49
BUF = 0x6C00
PAGE_START = 7                                  # settings.inc
HOME_Y = 42 + 8 * 10 + 13                       # pstart.s
YES = (90, 111)
# devices; {home folder's device: its home=}; the home expected
CASES = [
    ("behind a hub", ("Usb12", "SD"), {"Usb12": None}, "USB12"),
    ("in a card reader's second slot", ("Usb0L0", "Usb0L1"), {"Usb0L1": None}, "USB0L1"),
    ("a stick on the hub before the SD card", ("Usb12", "SD"), {"Usb12": None, "SD": None}, "USB12"),
    ("usb0 before the hub's", ("Usb0", "Usb12"), {"Usb0": None, "Usb12": None}, "USB0"),
    ("home=usb12 on usb0", ("Usb0", "Usb12"), {"Usb0": "usb12", "Usb12": None}, "USB12"),
    ("home=usb12 on usb0, home=first there", ("Usb0", "Usb12"), {"Usb0": "usb12", "Usb12": "first"}, "USB0"),
    ("home=sd on the hub's", ("Usb12", "SD"), {"Usb12": "sd", "SD": None}, "SD"),
    ("home=usb27, not there", ("Usb0", "Usb12"), {"Usb0": "usb27", "Usb12": None}, "USB0"),
    ("seven devices", ("Usb01", "Usb02", "Usb03", "Usb04", "Usb05", "Usb06", "SD"), {"SD": None}, "SD"),
    ("a long name", ("Usb0", "Usb123L1"), {"Usb123L1": None}, "USB123L1"),
]


def make(root, folder, homes, letter, d81):
    for top, home in homes.items():
        path = os.path.join(root, top, folder)
        os.makedirs(path, exist_ok=True)
        shutil.copy(d81, os.path.join(path, "x.d81"))
        with open(os.path.join(path, "MOUNTS.INI"), "w", newline="") as f:
            f.write("[geoultra]\r\nformat=1\r\n[drives]\r\n%s=/%s/%s/x.d81\r\n" % (letter, top.upper(), folder))
        with open(os.path.join(path, "SETTINGS.INI"), "w", newline="") as f:
            f.write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n" + ("home=%s\r\n" % home if home else ""))


def case64(n):
    sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
    import feharness as fh
    title, tops, homes, want = CASES[n]
    root = vicestick.stick("homes-%d" % n, tops)
    if "Usb0" not in tops:
        assert not os.path.exists(os.path.join(root, "Usb0"))
    e = fh.Engine("homes-%d" % n, int(os.environ.get("C128_PORT", "6881")) + n, os.path.join(vicestick.BIN, "x64sc"),
                  vicestick.options(root), lambda d81: make(root, "GEOULTRA", homes, "B", d81))
    try:
        e.start()
        x, _, _ = e.fe(FE_HOME, r1=BUF)
        got = bytes(e.v.mem_get(BUF, BUF + 31)).split(b"\0")[0].decode("latin1")
        e.check(title, (x, got.upper()), (0, "/%s/GEOULTRA/" % want))
        e.check(title + ": a file there", e.stat("/%s/geoultra/mounts.ini" % want.lower())[:1], (0,))
        for name, kind, folder in (("gulliver", 0, "data"), ("gulliver", 0, "data"), ("shared", 0, "data"), ("gulliver", 1, "temp")):
            e.v.mem_set(BUF, bytes([0xEE] * 64))
            x, _, _ = e.fe(FE_FOLDER, s0=name, r1=BUF, y=kind)
            path = "/%s/GEOULTRA/%s/%s/" % (want, folder, name)
            got = bytes(e.v.mem_get(BUF, BUF + 63)).split(b"\0")[0].decode("latin1")
            made = [d for d in os.listdir(root) if d.upper() == want]
            e.check(title + ": the folder %s/%s" % (folder, name), (x, got.upper(), os.path.isdir(os.path.join(
                root, made[0], "GEOULTRA", folder, name))), (0, path.upper(), True))
        x, _, _ = e.fe(FE_FOLDER, s0="thirteenchars", r1=BUF)
        e.check(title + ": a name too long", (x, os.path.exists(os.path.join(root, made[0], "GEOULTRA", "data", "thirteenchars"))),
                (FE_BAD_PATH, False))
    finally:
        e.stop()
    return e.ok


def start128(name, tops, homes):
    import t1
    spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
    h1 = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(h1)
    root = vicestick.stick("homes-" + name, tops)
    make(root, "GEOULTRA128", homes, "A", os.path.join(ROOT, "build", "samples", "geoultra-samples.d81"))
    vicestick.use128()
    return t1, h1, root


def shot(v, name):
    import screen128
    screen128.save_png(v.screen_pixels(), os.path.join(ROOT, "build", "uci", name + ".png"), False)


def drives(t1, v):
    """The desktop's sidebar: its first two lines."""
    for line in open(os.path.join(ROOT, "build", "desktop128", "core40.lbl")):
        parts = line.split()
        if parts[2] == ".sideLetters":
            at = int(parts[1], 16)
            return bytes(v.mem_get(at, at + 1, t1.APP))


def case128():
    t1, h1, root = start128("128", ("Usb0", "Usb12", "SD"), {"Usb12": None})
    with h1.start(root, 40) as v:
        d = t1.Tasks(v, 40)
        d.check("128, behind a hub: the desktop", h1.desktop(d), True)
        d.on(3)
        d.check("128, behind a hub: its drive A is there", drives(t1, v), b"ae")
        return d.ok


def ask():
    t1, h1, root = start128("ask", ("Usb12", "SD"), {})
    folder = os.path.join(root, "Usb12", "GEOULTRA128")
    with h1.start(root, 40) as v:
        d = t1.Tasks(v, 40)
        d.check("ask: the question's up (the desktop's clock starts after it)", h1.desktop(d, 25), False)
        shot(v, "homes-ask")
        d.check("ask: none made yet", os.path.exists(folder), False)
        d.click(*YES)
        d.on(8)
        d.check("ask: made on the first device, behind the hub",
                (os.path.exists(folder), os.path.exists(os.path.join(root, "SD", "GEOULTRA128"))), (True, False))
        d.check("ask: the desktop, no question: the folder found", h1.desktop(d), True)
        d.on(3)
        shot(v, "homes-asked")
        return d.ok


def settings():
    t1, h1, root = start128("settings", ("Usb0", "Usb12", "SD"), {"Usb0": "usb27"})
    ini = os.path.join(root, "Usb0", "GEOULTRA128", "SETTINGS.INI")
    with h1.start(root, 40) as v:
        d = t1.Tasks(v, 40)
        d.check("settings: the desktop", h1.desktop(d), True)
        d.call("Settings", s=6)
        lbl = d.lbl = t1.table("settings", "settings.lbl")
        for group in (24, 40, 56, 72, 88):
            for tab in range(4):
                if d.byte("page") != PAGE_START:
                    d.click(40, group)
                    d.on(1)
                    d.click(v.mem_get(lbl["tabX"] + tab, lbl["tabX"] + tab, t1.APP)[0] + 8, 8)
                    d.on(1)
        d.check("settings: the Start page", d.byte("page"), PAGE_START)
        names = bytes(v.mem_get(lbl["UsbTs"], lbl["UsbTs"] + 39, t1.APP))
        names = [names[i:i + 10].split(b"\0")[0].decode("latin1") for i in range(0, 40, 10)]
        d.check("settings: what is there, and the INI's own", names, ["usb0", "usb27", "usb12", "sd"])
        shot(v, "homes-settings")
        for x in range(90 + 140, 90 + 190, 3):                  # usb12's box
            d.click(x, HOME_Y - 3)
            if d.byte("dirty"):
                break
        shot(v, "homes-chosen")
        d.click(282, 187)                                      # Save
        d.on(2)
        d.check("settings: usb12 chosen and written", [x for x in open(ini).read().split() if x.startswith("home=")],
                ["home=usb12"])
        return d.ok


def main():
    machine, *rest = sys.argv[1:]
    del sys.argv[1:]
    if machine != "64":
        ok = {"128": case128, "ask": ask, "settings": settings}[machine]()
    else:
        ok = all([case64(n) for n in ([int(rest[0])] if rest else range(len(CASES)))])
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
