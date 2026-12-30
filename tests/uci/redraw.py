#!/usr/bin/env python3
"""What is drawn after a small change is what the whole page would show (#141,
#142), in x128 with an emulated Ultimate: Settings' Drives browser and Start's
(a line clicked, a folder entered, up again: the path and the list only), and
the desktop's icon view (the cursor moved: two cells). After every step the
picture is compared with the one after DrawPage or ListDraw, which must not
have run before.
Usage: tests/uci/redraw.py 80|40
"""
import importlib.util
import os
import shutil
import sys

import vicestick
import t1
from t1 import APP, DOWN

spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(os.path.dirname(os.path.abspath(__file__)), "h1.py"))
h1 = importlib.util.module_from_spec(spec)          # (tests/desktop80 has another h1)
spec.loader.exec_module(h1)

COUNT, DRAWN = 0x03E0, 0x03EF                       # (free: the programs begin at $0400)
LIST_X, LIST_TOP, ROW_H = 96, 42, 11                # (pdrives.s, pstart.s)


def main():
    cols = int(sys.argv.pop(1))
    root = vicestick.stick("redraw-%d" % cols)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    for d in ("Alpha", "Beta gypq", "Gamma/Delta"):
        os.makedirs(os.path.join(home, d))
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    disks = os.path.join(root, "Usb0", "disks")     # drives C and D, for Start's browser
    os.makedirs(disks)
    for n in "cd":
        shutil.copy(os.path.join(vicestick.ROOT, "build", "samples", "geoultra-samples.d81"),
                    os.path.join(disks, n + ".d81"))
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nC=/usb0/disks/c.d81\r\nD=/usb0/disks/d.d81\r\n")
    vicestick.use128()
    with h1.start(root, cols) as v:
        d = t1.Tasks(v, cols)
        d.check("the desktop", h1.desktop(d), True)

        def byte(name, off=0):
            return v.mem_get(d.lbl[name] + off, d.lbl[name] + off, APP)[0]

        def click(x, y):
            d.click(x * 3 // 2 if cols == 80 and d.lbl is settings else x * cols // 40, y)
            d.on(1.5)

        pix_h = [0]

        def rest():
            """The picture once it stands still, without the menu bar, the
            pointer below."""
            last = None
            for _ in range(20):
                d.move(100, 196)
                d.on(0.7)
                w, h, pix = v.screen_pixels(vdc=cols == 80)
                pix_h[0] = h
                now = bytes(pix[51 * w:]) if cols == 40 else b"".join(bytes(pix[(39 + r) * w + 112:(39 + r) * w + 752])
                                                             for r in range(16, 190))
                if now == last:
                    return now
                last = now
            return last

        def step(title, act, whole):
            """act(), WHOLE (its routine) not run; the same picture after it."""
            a = d.lbl[whole]
            kept = bytes(v.mem_get(a, a + 2, APP))
            v.mem_set(DRAWN, b"\0", APP)
            v.mem_set(COUNT, bytes([0xEE, DRAWN & 255, DRAWN >> 8, 0x60]), APP)
            d.at_mainloop()
            v.mem_set(a, bytes([0x4C, COUNT & 255, COUNT >> 8]), APP)
            before = rest()
            act()
            shown = rest()
            n = v.mem_get(DRAWN, DRAWN, APP)[0]
            d.at_mainloop()
            v.mem_set(a, kept, APP)
            d.call(whole, s=3)
            anew = rest()
            if shown != anew:                       # where, for a failure
                line = len(shown) // (pix_h[0] - 51 if cols == 40 else 174)
                at = [i for i in range(len(shown)) if shown[i] != anew[i]]
                print("differ: lines %d-%d, x %d-%d" % (at[0] // line, at[-1] // line,
                                                        min(i % line for i in at), max(i % line for i in at)))
            d.check(title + ": something changed", shown != before, True)
            d.check(title + ": as drawn anew, %s not used" % whole, (shown == anew, n), (True, 0))

        settings = None
        rest()                                      # (its first jobs done: a click before that is lost)
        d.click(30 * cols // 40, byte("sideTops", 2) + 4)   # drive E, the third in the sidebar
        d.on(2)
        d.check("a folder with files", byte("count") > 5, True)
        d.at_mainloop()
        v.mem_set(d.lbl["viewMode"], b"\1", APP)
        d.call("Derive", s=1)
        d.call("Back", s=4)
        for i in range(byte("step") + 1):
            step("icons, the cursor on (%d)" % i, lambda: d.key(DOWN, 1), "ListDraw")
        d.save("redraw-icons-%d" % cols)
        d.at_mainloop()
        v.mem_set(d.lbl["viewMode"], b"\0", APP)
        d.call("Derive", s=1)
        d.call("Back", s=4)
        d.call("Settings", s=6)
        settings = d.lbl = t1.table("settings80" if cols == 80 else "settings", "settings.lbl")

        def goto(group, tab):
            click(27, 16 * group + 24)
            click(byte("tabX", tab) + 256 * byte("tabXH", tab) + 8, 8)

        def row(n):
            return lambda: click(LIST_X + 30, LIST_TOP + 1 + n * ROW_H + 5)
        for name, group, tab, page, button in (("Drives", 2, 0, 4, (236, 24)), ("Start", 1, 1, 7, (100, 157))):
            goto(group, tab)
            d.check(name + ": its page", byte("page"), page)
            click(*button)
            d.on(2)
            d.save("redraw-%s-%d" % (name, cols))
            lines = (1, 2) if name == "Drives" else (1, 0)
            for i in lines:
                step("%s, line %d clicked" % (name, i), row(i), "DrawPage")
            step(name + ", a folder entered", row(lines[1]), "DrawPage")
            step(name + ", up again", lambda: (row(0)(), row(0)()), "DrawPage")
            d.save("redraw-%s-up-%d" % (name, cols))
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
