#!/usr/bin/env python3
"""GU PostScript on GeoUltra128, in 80 or 40 columns: a geoWrite document on
drive A, "make PostScript" from the desktop, its options box by the mouse, the
file in GEOULTRA128/print on an emulated Ultimate's stick, compared byte for
byte with gwtool ps's (so its lines break as on the 40-column screen, whatever
the width of the system font in use); then the desktop again. The user's hand
test of 2026-12-25 (D16): in 80 columns the desktop was only drawn again.
Usage: tests/uci/ps128.py 80|40 real|c64 [folder for pictures]
"""
import glob
import importlib.util
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import localcfg  # noqa: E402
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import DOWN, HOME, RETURN  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)
desktop, start = _h1.desktop, _h1.start

DOC = localcfg.get("GEOUTOOLS_MANUAL", os.path.join(localcfg.GEOUTOOLS, "docs", "geowrite-manual-en.cvt"))
NAME = "GeoUTools UK"


def first_diff(a, b):
    n = next((i for i in range(min(len(a), len(b))) if a[i] != b[i]), min(len(a), len(b)))
    return " at %d: %r, expected %r" % (n, a[max(0, n - 30):n + 30], b[max(0, n - 30):n + 30])


def main():
    columns, look = int(sys.argv.pop(1)), sys.argv.pop(1)
    if not os.path.exists(DOC):
        print("skip: no GEOUTOOLS_MANUAL")
        return
    tag = "%d %s: " % (columns, look)
    root = vicestick.stick("ps128-%d-%s" % (columns, look))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    disk = os.path.join(home, "a.d81")
    tool = [sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")]
    subprocess.run([*tool, "new", disk, "--name=Letters"], check=True, capture_output=True)
    subprocess.run([*tool, "add", disk, DOC], check=True, capture_output=True)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\n")
    vicestick.use128()
    wide = columns // 40
    with start(root, columns) as v:
        d = t1.Tasks(v, columns)

        def save(name):
            if len(sys.argv) > 1:
                w, h, pix = v.screen_pixels(vdc=True) if columns == 80 else v.screen_pixels()
                t1.w1.screen128.save_png((w, h, pix), os.path.join(sys.argv[1], "ps128-%d-%s-%s.png" % (columns, look, name)),
                                         columns == 80)
        d.check(tag + "the desktop", desktop(d), True)
        d.on(2)
        d.key(HOME)
        d.key(RETURN, 3)                                # drive A
        d.key(HOME)
        d.key(DOWN)
        d.check(tag + "the document", d.text("entryName"), NAME)
        d.call("TaskOrMount", s=6)                      # (the context menu's item 1)
        save("options")
        if look == "c64":
            d.click(150 * wide, 104)
        d.click(220 * wide, 84)                         # OK
        done, last = None, -1
        for n in range(80):
            d.on(1)
            if n == 3:
                save("busy")
            files = glob.glob(os.path.join(home, "print", "*.ps"))
            size = os.path.getsize(files[0]) if files else -1
            if size > 0 and size == last and open(files[0], "rb").read().rstrip().endswith(b"%%EOF"):
                done = files[0]
                break
            last = size
        d.check(tag + "the file written", done is not None, True)
        save("report")
        pc = os.path.join(root, "pc.ps")
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "gwtool.py"), "ps", disk, pc, NAME]
                       + (["--bitmap"] if look == "c64" else []), check=True, capture_output=True)
        a, b = open(done, "rb").read() if done else b"", open(pc, "rb").read()
        d.check(tag + "the same as gwtool ps's (%d bytes)%s" % (len(b), "" if a == b else first_diff(a, b)), a == b, True)
        d.on(2)
        d.click(220 * wide, 112)                        # its last box: OK
        d.check(tag + "the desktop again", desktop(d), True)
        d.on(2)
        save("after")
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
