#!/usr/bin/env python3
"""GeoUltra128 in 80 columns, x128 with an emulated Ultimate: a program that
leaves the VDC's registers changed (VDC Solitaire and VDC Tet: 24 and 26,
the picture reversed; MahJong VDC: 2, #157) ends; the desktop's picture is
as before.
Usage: tests/uci/vdcregs128.py
"""
import importlib.util
import os
import sys

import vicestick
import t1  # noqa: E402  (tests/desktop80)
from t1 import APP, HOME  # noqa: E402

# (not tests/desktop80's module of that name)
spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(os.path.dirname(os.path.abspath(__file__)), "h1.py"))
h1 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(h1)

PROGRAM = 0x0400
# (every register but the light pen's and those of a transfer: GEOS 128 2.0
# puts all of these back when a program ends, tried 2026-12-28)
ALL = {0: 0x5F, 1: 0x55, 2: 0x47, 3: 0x68, 4: 0x23, 5: 0x03, 6: 0x1C, 7: 0x23, 8: 0x03, 9: 0x05, 10: 0x61,
       11: 0x04, 12: 0x10, 13: 0x20, 14: 1, 15: 1, 20: 0x50, 21: 0x20, 22: 0x59, 23: 0x0A, 24: 0x20, 25: 0x86,
       26: 0x0E, 27: 2, 28: 0x2F, 29: 0x1B, 34: 0x5C, 35: 0x45, 36: 0x06}
ENTER_DESKTOP = 0xC22C


def leave(d, values):
    """A program that writes VALUES (register: value) and ends."""
    v = d.v
    code = [0x78, 0xAD, 0x00, 0xFF, 0x48,               # sei, the I/O area on: lda $FF00, pha
            0x29, 0xFE, 0x8D, 0x00, 0xFF]               # and #$FE, sta $FF00
    for reg, value in values.items():
        code += [0xA2, reg, 0x8E, 0x00, 0xD6,           # ldx #reg, stx $D600
                 0x2C, 0x00, 0xD6, 0x10, 0xFB,          # bit $D600, bpl
                 0xA9, value, 0x8D, 0x01, 0xD6]         # lda #value, sta $D601
    code += [0x68, 0x8D, 0x00, 0xFF, 0x58, 0x4C, ENTER_DESKTOP & 0xFF, ENTER_DESKTOP >> 8]
    d.at_mainloop()
    v.mem_set(PROGRAM, bytes(code), APP)
    v.mem_set(0x849B, bytes(2), APP)                    # (the desktop's clock: set when it is there)
    v.regs_set({"PC": PROGRAM})
    d.check("the desktop after it", h1.desktop(d, 20), True)
    d.on(2)
    d.key(HOME, 1)


def main():
    root = vicestick.stick("vdcregs128")
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with h1.start(root, 80) as v:
        d = t1.Tasks(v, 80)
        d.check("the desktop", h1.desktop(d), True)

        def picture():                  # (without the clock's line)
            w, h, pix = v.screen_pixels(vdc=True)
            return w, h, bytes(pix[w * h // 4:])
        leave(d, {})
        before = picture()
        for title, values in (("24 and 26 (VDC Solitaire)", {24: 0x20, 26: 0x0E}), ("2 (MahJong VDC)", {2: 0x20}),
                              ("28 (the RAM's type)", {28: 0x2F}), ("0 to 36", ALL)):
            leave(d, values)
            d.check("the picture after a program changed register " + title, picture() == before, True)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
