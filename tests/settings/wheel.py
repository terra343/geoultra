#!/usr/bin/env python3
"""The mouse wheel (#69; docs/design/WHEEL.md) in GeoUltra Settings, in VICE
with port 1's lines set by the test: the Serials page's list goes a line per
click, as its arrows; the Pointer page's row "Wheel": off writes wheel=off and
stops the clicks at once (guMouse2's bit 4), on takes the key away again.
Screens: build/harness/gush/settings-wheel*.png.
Usage: tests/settings/wheel.py
"""
import os
import sys
import time

from pages import goto
from s1 import ROOT, OUT, Gush, KEY_STUB, labels

PAGE_DRIVES, PAGE_POINTER, PAGE_SERIALS = 4, 6, 9
KEYDATA, WHEEL_UP, WHEEL_DOWN = 0x8504, 0xFE, 0xFF
UP, DOWN = 0x04, 0x08
MOUSE2, WHEEL_OFF = 0xC0E6, 0x10
COUNT, DRAWN = 0x03E0, 0x03EF                       # (free: Settings begins at $0400)
PAGE_LEFT = 90
ON_X = PAGE_LEFT + 10 + 50                          # (pptr.s MINUS_X, STEP, WHEEL_Y)
OFF_X, WHEEL_Y = ON_X + 56, 16 + 20 + 10 + 21 + 20 + 20 + 20
NEW_IMAGE, FORM_CANCEL = (90 + 20 + 10, 157 + 5), (90 + 20 + 48 + 10, 157 + 5)     # (pdrives.s BtnDefs)
DOWN_ARROW = (244 + 4, 16 + 20 + 3 * 14 + 4 + 3 + 5 * 11 + 2 - 4)     # (s9.py)


def main():
    os.makedirs(OUT, exist_ok=True)
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    s = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"))
    g = Gush("settings-wheel", 6869, [], extra=["-controlport1device", "37"])
    check, v = g.check, g.v

    def settle(t):
        time.sleep(t)
        v.ping()

    def press(x, y, t=3):
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        for button in (0x00, 0x80):
            v.mem_set(0x8505, bytes([button]))
            if not button:
                v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
            v.resume()
            settle(t if button else 0.5)

    def wheel(line):
        for value in (0xFF - line, 0xFF):
            v.joyport_set(0, value)
            v.resume()
            settle(1)

    def text():
        n = int.from_bytes(bytes(v.mem_get(s["iniLen"], s["iniLen"] + 1)), "little")
        return bytes(v.mem_get(s["iniText"], s["iniText"] + n - 1)) if n else b""

    def page():
        """The page's part of the bitmap."""
        return b"".join(bytes(v.mem_get(0xA000 + r * 320 + 88, 0xA000 + r * 320 + 319)) for r in range(2, 21))

    def go(n):
        goto(press, lambda a: v.mem_get(a, a)[0], s, n, t=5)
        check("page %d" % n, v.mem_get(s["page"], s["page"])[0], n)

    try:
        v.joyport_set(0, 0xFF)
        g.runsys("GeoUltra Desktop", wait=6)
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C, 0x84,
                                   0xA9, 0, 0x4C, k["Settings"] & 0xFF, k["Settings"] >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(8)
        go(PAGE_SERIALS)
        many = b"[serials]\r\n" + b"".join(b"app%d=%04d\r\n" % (i, 1000 + i) for i in range(8))
        v.mem_set(s["iniText"], many)
        v.mem_set(s["iniLen"], len(many).to_bytes(2, "little"))
        go(PAGE_POINTER)
        go(PAGE_SERIALS)
        first = page()
        v.mem_set(DRAWN, b"\0")                     # (counts the whole page drawn: DrawPage's
        kept = bytes(v.mem_get(s["DrawPage"], s["DrawPage"] + 2))       # first bytes to a stub)
        v.mem_set(COUNT, bytes([0xEE, DRAWN & 0xFF, DRAWN >> 8]) + b"\x60")
        v.mem_set(s["DrawPage"], bytes([0x4C, COUNT & 0xFF, COUNT >> 8]))
        wheel(DOWN)
        second = page()
        wheel(UP)
        check("a click down: other lines; up: the first ones", (second != first, page() == first), (True, True))
        check("the page itself not drawn again", v.mem_get(DRAWN, DRAWN)[0], 0)
        press(110, 103)                             # (the list's second line, then its first)
        one = page()
        press(110, 92)
        two = page()
        press(110, 92)
        check("a line clicked, another, that one again: marked, moved, none; the page not drawn",
              (one != first, two not in (one, first), page() == first, v.mem_get(DRAWN, DRAWN)[0]),
              (True, True, True, 0))
        v.mem_set(s["DrawPage"], kept)
        press(*DOWN_ARROW)
        check("the down arrow does as the click did", page() == second, True)
        go(PAGE_POINTER)
        g.png("settings-wheel")
        shown = page()
        wheel(DOWN)
        check("a page without a list: nothing", page() == shown, True)
        press(OFF_X + 3, WHEEL_Y - 3)
        g.png("settings-wheel-off")
        check("off: wheel=off, and the bit", (b"wheel=off" in text(), v.mem_get(MOUSE2, MOUSE2)[0] & WHEEL_OFF),
              (True, WHEEL_OFF))
        go(PAGE_SERIALS)
        first = page()
        wheel(DOWN)
        check("off: the list stays", (page() == first, v.mem_get(MOUSE2, MOUSE2)[0] & 0x0C), (True, 0))
        go(PAGE_POINTER)
        press(ON_X + 3, WHEEL_Y - 3)
        check("on: no key, no bit", (b"wheel=" in text(), v.mem_get(MOUSE2, MOUSE2)[0] & WHEEL_OFF), (False, 0))
        go(PAGE_SERIALS)
        wheel(DOWN)
        check("on: the list goes again", page() != first, True)
        # a wheel's key code left over from the program before: a click is a click
        for code in (WHEEL_UP, WHEEL_DOWN):
            go(PAGE_DRIVES)
            rows = page()
            v.mem_set(KEYDATA, bytes([code]))
            press(*NEW_IMAGE, t=5)
            form = page()
            check("$%02X left over: the Drives page's \"new image\" opens its form" % code, form != rows, True)
            v.mem_set(KEYDATA, bytes([code]))
            press(*FORM_CANCEL, t=5)
            check("$%02X left over: its Cancel goes back" % code, page() == rows, True)
    finally:
        g.stop()
    print("wheel: all passed" if g.ok else "wheel: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
