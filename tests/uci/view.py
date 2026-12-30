#!/usr/bin/env python3
"""SETTINGS.INI's view= in 40 and 80 columns (the user, 2026-12-27: the
information panel came unasked): "list", the plain list of 40 columns, is the
wide list in 80; "panel" the list with the information panel in 80, the
plain list in 40. In x128 with an emulated Ultimate (vicestick.py). In 80
the toolbar's view button then writes "panel", and with two panes "detailed".
Usage: tests/uci/view.py 40|80 [folder for pictures]
"""
import importlib.util
import os
import sys

import vicestick
from vicestick import stick

import t1  # noqa: E402  (tests/desktop80)

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(os.path.dirname(os.path.abspath(__file__)), "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)
desktop, start = _h1.desktop, _h1.start

LIST, ICONS, DETAILED = 0, 1, 2
CASES = {40: (("list", LIST), ("panel", LIST), ("detailed", DETAILED)),
         80: (("list", DETAILED), ("detailed", DETAILED), ("panel", LIST), ("icons", ICONS))}
VIEW, PANES = (254, 22), (286, 22)              # the toolbar's buttons


def main():
    columns = int(sys.argv.pop(1))
    vicestick.use128()
    ok = True
    for word, mode in CASES[columns]:
        root = stick("view-%d" % columns)
        home = os.path.join(root, "Usb0", "GEOULTRA128")
        ini = os.path.join(home, "SETTINGS.INI")
        os.makedirs(home)
        open(ini, "w", newline="").write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\nview=%s\r\n" % word)

        def saved(d, want):
            for _ in range(20):
                lines = open(ini, newline="").read().split("\r\n")
                if want in lines:
                    break
                d.on(1)
            return [x for x in lines if x.startswith("view=")]
        with start(root, columns) as v:
            d = t1.Tasks(v, columns)
            t = "%d: view=%s: " % (columns, word)
            d.check(t + "the desktop", desktop(d), True)
            d.on(3)
            d.check(t + "the view", d.byte("viewMode"), mode)
            if columns == 80 and word == "icons":       # (the last case)
                for _ in range(3):
                    if d.byte("viewMode") == LIST:
                        break
                    d.click(*VIEW)
                    d.on(3)
                d.check("80: the view button: the panel, saved", (d.byte("viewMode"), saved(d, "view=panel")),
                        (LIST, ["view=panel"]))
                d.click(*PANES)
                d.on(3)
                for _ in range(3):
                    d.click(*VIEW)
                    d.on(3)
                    if d.byte("viewMode") == LIST:
                        break
                d.check("80: the list of two panes: saved as the wide list",
                        (d.byte("panes"), d.byte("viewMode"), saved(d, "view=detailed")), (1, LIST, ["view=detailed"]))
            ok = ok and d.ok
    print("all pass" if ok else "FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
