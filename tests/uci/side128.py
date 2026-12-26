#!/usr/bin/env python3
"""Two faults of the user's hand test of 2026-12-25 on GeoUltra128's desktop
in 80 columns, with images on A and B and an emulated Ultimate: the mount icon
of a disk image in the list is whole (its right part was cut off), and with B
open and A unmounted one row of the sidebar has the arrow, B's.
Usage: tests/uci/side128.py [folder for pictures]
"""
import importlib.util
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import DOWN, HOME, RETURN  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_h1)


def main():
    columns = 80
    root = vicestick.stick("side128-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    disk = os.path.join(ROOT, "build", "samples", "geoultra-samples.d81")
    for n in "abc":
        shutil.copy(disk, os.path.join(home, n + ".d81"))
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\nB=/usb0/GEOULTRA128/b.d81\r\n")
    vicestick.use128()
    with _h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)
        d.check("%d: the desktop" % columns, _h1.desktop(d), True)
        for downs in (3, 1):                                # /usb0, its GEOULTRA128
            d.key(HOME)
            for _ in range(downs):
                d.key(DOWN)
            d.key(RETURN, 3)
            d.on(2)
        d.save("side128-icons")
        pic = d.picture()

        def inked(x, y0, y1, pic):
            """Lines of y0-y1 with a dot at x unlike the ground (at 600)."""
            return sum(pic[y * 640 + x] != pic[y * 640 + 600] for y in range(y0, y1))
        cols = [x for x in range(601, 631) if inked(x, 82, 92, pic)]
        edges = (inked(cols[0], 82, 92, pic), inked(cols[-1], 82, 92, pic)) if cols else ()
        d.check("a disk image's mount icon: 14 dots wide or more, both edges alike",
                (len(cols) >= 14, len(set(edges))), (True, 1))

        def arrows(rows):
            """The sidebar's drive rows with something left of their icon."""
            pic = d.picture()
            return [r for r in range(rows) if sum(pic[y * 640 + x] != pic[y * 640 + 12]
                    for y in range(42 + 9 * r, 50 + 9 * r) for x in range(3, 11)) > 3]
        d.click(60, 55)                                     # B, in the sidebar
        d.on(3)
        d.check("B open: the arrow at its row", arrows(3), [1])
        d.click(134, 46)                                    # A's unmount button, Yes
        d.on(3)
        d.click(190, 110)
        d.on(5)
        d.save("side128-one")
        d.check("A unmounted: one arrow, at B's new row", arrows(2), [0])
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
