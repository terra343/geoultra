#!/usr/bin/env python3
"""The sidebar's "Programs": apps/ is its top, no way up from there (".." and the
key); the same folder reached through the stick has one. Also after going back in the
history, in the other pane, and after "/".
approot.py 64|40|80 [two] (programs.py's emulated Ultimate)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import programs  # noqa: E402

LEFT, RETURN, CBM = 8, 13, 0x80                         # (LEFT: a folder up; with C=: back in the history)


def main():
    which, part = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ""
    t = which + part + ": "
    images = 2 if part == "two" else 1
    with programs.machine(which, part) as d:
        def mem(name, n=1):
            return d.get(d.lbl[name], d.lbl[name] + n - 1)

        def state():
            """(the folder, in lower case; "..", entries)"""
            return mem("path", 64).split(b"\0")[0].decode("latin1").lower(), mem("hasUp")[0] != 0, mem("count")[0]

        def until(want, seconds=12):
            for _ in range(seconds * 2):
                if state() == want:
                    break
                d.on(0.5)
            return state()

        def line(code):
            codes = list(mem("sideLetters", mem("sideCount")[0]))
            d.click(30, mem("sideTops", 16)[codes.index(code)] + 3)

        home = "/usb0/geoultra" + "128" * (which != "64")
        apps, image = (home + "/apps", False, images), (home + "/apps/network.dnp", True, 3)
        line(programs.CODE_APPS)
        if images == 1:
            d.check(t + "Programs: the only image", until(image), image)
            d.key(LEFT)
        d.check(t + "apps/: no ..", until(apps), apps)
        d.shot("approot-" + which + part)
        d.key(LEFT, 3)
        d.check(t + "up from there: stays", state(), apps)
        d.key(RETURN)                                   # (the first entry: the image)
        d.check(t + "into the image", until(image), image)
        d.key(LEFT)
        d.check(t + "and up again: apps/, no ..", until(apps), apps)
        if which == "64":                               # the path line: "apps" in it, from the image
            d.key(RETURN)
            until(image)
            d.click(170, mem("pathY")[0] - 3)
            d.check(t + "a click on apps in the path: no ..", until(apps), apps)
        line(1)                                         # usb0
        d.on(3)
        d.check(t + "usb0: has ..", state()[:2], ("/usb0", True))
        (d.press if which != "64" else d.key)(LEFT | CBM)
        d.check(t + "back in the history: apps/, no ..", until(apps), apps)
        line(1)
        d.on(3)
        d.key(LEFT, 3)
        d.check(t + "up from usb0: /", state()[:2], ("/", False))
        line(1)
        for name in ("/usb0", home, home + "/apps"):    # through the stick
            if name != "/usb0":
                top = state()[0]
                for n in range(1, state()[2]):
                    d.v.mem_set(d.lbl["cur"], bytes([n, 0]), *([programs.APP] if which != "64" else []))
                    d.key(RETURN, 3)
                    if state()[0] == name:
                        break
                    if state()[0] != top:
                        d.key(LEFT, 3)
            else:
                d.on(3)
        want = (home + "/apps", True, images + 1)
        d.check(t + "apps/ through the stick: with ..", state(), want)
        d.key(LEFT, 3)
        d.check(t + "and up from there", state()[:2], (home, True))
    sys.exit(not d.ok)


if __name__ == "__main__":
    main()
