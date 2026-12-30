#!/usr/bin/env python3
"""The question for a home folder on the C128 (src/desktop/home.s) in x128,
40 or 80 columns: "Yes" asks the file engine for GEOULTRA128 on each device
it lists, in turn, not for the C64's GEOULTRA (found on the user's C128, 2026-12-24:
that folder was there, so GeoUltra restarted and asked again, for ever).
VICE has no Ultimate: a recorder in the engine's vector takes the paths and
refuses them. The C64's names: tests/desktop/d60.py.
Usage: tests/desktop80/h1.py 40|80
"""
import sys

from w1 import APP
from t1 import Tasks, start128

RECORDER, LOG = 0x7F40, 0x7F80                  # free: above the background screen
POINTER80 = 10                                  # icons.s: POINTER80 - FE_ENTRY
FE_OPENDIR, FE_READDIR, FE_CLOSE, K_UDIR = 2, 3, 4, 6   # (desktop.inc)
LISTER = 0x7FC8                                 # (after the longest paths in LOG)
NAMES = b"usb0\0usb1\0usb2\0sd\0\xff"
GU_NO_HOME = 0xC0E9
YES_X, YES_Y = 64 + 8 + 20, 32 + 72 + 8         # DBI_X_0, DBI_Y_2


def recorder(engine):
    """FE_MKDIR (8): r0's text to LOG, X = 5 (not found); the list of the
    devices (FE_OPENDIR, FE_READDIR, FE_CLOSE: LISTER) from NAMES; the rest
    passed on, also the pointer's shape, which the 80-column desktop calls
    at its distance from the vector (icons.s Arrow, POINTER80). Two parts:
    (address, bytes); the second after LOG is cleared."""
    n, start = LOG - 1, RECORDER + POINTER80 + 3
    code = bytes([0x4C, start & 255, start >> 8]).ljust(POINTER80, b"\0") + bytes([
        0x4C, engine + POINTER80 & 255, engine + POINTER80 >> 8,
        0xC9, 8, 0xF0, 3, 0x4C, LISTER & 255, LISTER >> 8, 0xA0, 0, 0xAE, n & 255, n >> 8,
        0xB1, 2, 0x9D, LOG & 255, LOG >> 8, 0xE8, 0xC8, 0xC9, 0, 0xD0, 0xF5,
        0x8E, n & 255, n >> 8, 0xA2, 5, 0x60])
    names, at = RECORDER + len(code), LOG - 2                   # AT: how far in NAMES
    code = (code + NAMES).ljust(at - RECORDER, b"\0") + b"\0"
    assert len(code) == at - RECORDER + 1
    lister = bytes([
        0xC9, FE_READDIR, 0xF0, 14, 0xC9, FE_OPENDIR, 0xF0, 7, 0xC9, FE_CLOSE, 0xF0, 3,
        0x4C, engine & 255, engine >> 8,
        0xA2, 0, 0x60,                                          # done: X = 0
        0xAE, at & 255, at >> 8, 0xA0, 0, 0xBD, names & 255, names >> 8, 0x30, 24,      # ($FF: the end, X not 0)
        0x91, 6, 0xE8, 0xC8, 0xC9, 0, 0xF0, 5, 0xBD, names & 255, names >> 8, 0x10, 0xF3,   # to r2
        0x8E, at & 255, at >> 8, 0xA9, K_UDIR, 0xA0, 0, 0x91, 4, 0xA2, 0, 0x60])
    assert LISTER + len(lister) <= 0x8000
    return (RECORDER, code), (LISTER, lister)


def paths(raw, n):
    return [p.decode("latin1") for p in raw[1:1 + raw[0]].split(b"\0")[:n]]


def main():
    columns = int(sys.argv.pop(1))
    with start128.system128(options=["-VDC64KB"], columns=columns) as v:
        d = Tasks(v, columns)
        for _ in range(60):
            d.on(1)
            if int.from_bytes(bytes(v.mem_get(0x849B, 0x849C, APP)), "little") == d.lbl["ClockTick"]:
                break
        before = d.picture()
        vec = d.lbl["feVec"]
        engine = int.from_bytes(bytes(v.mem_get(vec, vec + 1, APP)), "little")
        d.at_mainloop()
        v.mem_set(LOG - 1, bytes(0x80), APP)
        for at, code in recorder(engine):
            v.mem_set(at, code, APP)
        v.mem_set(vec, bytes([RECORDER & 255, RECORDER >> 8]), APP)
        v.mem_set(GU_NO_HOME, b"\x01", APP)
        d.call("HomeNote", s=3)
        for _ in range(20):                     # (until the box is there: a busy PC)
            if d.same(before, d.picture()):
                break
        d.click(YES_X * (2 if d.wide else 1), YES_Y)
        for _ in range(20):
            d.on(1)
            if bytes(v.mem_get(LOG - 1, LOG + 0x7E, APP)).count(b"GEOULTRA") == 4:
                break
        d.check("%d: Yes: the folders asked for" % columns,
                paths(bytes(v.mem_get(LOG - 1, LOG + 0x7E, APP)), 5),
                ["/usb0/GEOULTRA128", "/usb1/GEOULTRA128", "/usb2/GEOULTRA128", "/sd/GEOULTRA128", ""])
        v.mem_set(vec, bytes([engine & 255, engine >> 8]), APP)
        d.check("%d: none made: the desktop as before" % columns, d.same(before, d.picture()), None)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
