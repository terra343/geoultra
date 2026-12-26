#!/usr/bin/env python3
"""Programs' file boxes with the list in the REU, on the U64 (issue #62,
stage 1; src/kernal/filebox.s; tests/drives/filebox.py is the VICE
counterpart). From the desktop, a DBGETFILES box is opened through
appMain (code in the cassette buffer, $0340-$03FF) on drive C, the test
copy of the apps DNP, whose root holds many folders: they are listed
first, so the list is longer than the box's 5 rows (boxrows=5 for
the test; the taller box is filebox.py's). Checked: the
generation byte in REU bank 17 is 0 after the cold start and set by the
box, the folders listed with the box's own folder count, four of the six
arrow parts (top, up, down, the end) moving the window with the selection in
view, the down part held for a second repeating at the real 50 frames a
second (no button on the port: the driver leaves mouseData alone), a
row clicked (a folder row gives the caller an empty name), Cancel.
The user's HIBERNAT.BIN is set aside first (a fresh start) and put back;
drive C must be a test copy (require_test_drives).
Usage: tests/drives/fileboxu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

HOME = "/USB0/GEOULTRA/"
APP_MAIN, FILE_TAB = 0x849B, 0x8300
CODE, PROBE, TABLE, BUF, DATA = 0x0340, 0x0376, 0x03B8, 0x03C0, 0x03D8
DONE, PROBED = 0x03FF, 0x03FE                 # the box's end, the probe's
OTHER_PRESS_VEC = 0x84A9
SET_DEVICE, OPEN_DISK, DO_DLG_BOX = 0xC2B0, 0xC2A1, 0xC256
DRIVE_C = 10
DOC_TYPE = 7                                    # APPL_DATA: documents
BOX_LEFT, BOX_TOP = 64 + 4, 32 + 4              # DEF_DB_POS + the offsets
ICON_X = (BOX_LEFT // 8 + 7) * 8                # filebox.s ARROW_CARD; six parts of 10 pixels
ICON_Y = BOX_TOP + 88 - 14 + 5
CANCEL_XY = (8 * (8 + 0x11) + 8, 32 + 0x4C + 6)
GF_BANK, GF_GEN = 17, 0xF1EF


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    u = U64()
    u.require_test_drives("C")
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)))

    def ftp():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        return f

    def get(name):
        out = io.BytesIO()
        try:
            f = ftp()
            f.retrbinary("RETR " + HOME + name, out.write)
            f.quit()
        except ftplib.error_perm:
            return None
        return out.getvalue()

    def put(name, data):
        f = ftp()
        if data is None:
            try:
                f.delete(HOME + name)
            except ftplib.error_perm:
                pass
        else:
            f.storbinary("STOR " + HOME + name, io.BytesIO(data))
        f.quit()

    def word(name):
        b = ram(kern[name], 2)
        return b[0] | b[1] << 8

    def tab():
        data = u.read(FILE_TAB, 15 * 17)
        return [bytes(data[i * 17:(i + 1) * 17]).split(b"\0")[0].decode("latin1") for i in range(15)]

    def name():
        return bytes(u.read(BUF, 17)).split(b"\0")[0].decode("latin1")

    def jsr(addr):
        return [0x20, addr & 0xFF, addr >> 8]

    def ldw(value, zp):
        return [0xA9, value & 0xFF, 0x85, zp, 0xA9, value >> 8, 0x85, zp + 1]

    def probe(body):
        """BODY run once from appMain with the RAM under I/O banked in
        ($01 = $30, interrupts off); its own code place: the box's stub
        waits in DoDlgBox meanwhile."""
        old = u.read(APP_MAIN, 2)
        code = [0xA9, old[0], 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8,
                0xA9, old[1], 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8,
                0x08, 0x78, 0xA5, 0x01, 0x48, 0xA9, 0x30, 0x85, 0x01]
        code += body
        code += [0x68, 0x85, 0x01, 0x28, 0xA9, 1, 0x8D, PROBED & 0xFF, PROBED >> 8, 0x60]
        assert PROBE + len(code) <= TABLE, len(code)
        u.write(PROBED, [0])
        u.write(PROBE, bytes(code))
        u.write(APP_MAIN, [PROBE & 0xFF, PROBE >> 8])
        end = time.time() + 20
        while u.read(PROBED, 1)[0] != 1:
            if time.time() > end:
                raise TimeoutError("the appMain probe did not run")
            time.sleep(0.1)

    def ram(addr, n):
        """N bytes at ADDR as the kernal sees them (IODATA: the RAM under
        I/O, which a read from outside does not show)."""
        if not 0xD000 <= addr < 0xE000:
            return u.read(addr, n)
        probe([0xA2, n - 1, 0xBD, addr & 0xFF, addr >> 8, 0x9D, DATA & 0xFF, DATA >> 8, 0xCA, 0x10, 0xF7])
        return u.read(DATA, n)

    def gen():
        """Bank 17's generation byte (SysRAMOp to DATA)."""
        probe(ldw(DATA, 0x02) + ldw(GF_GEN, 0x04) + ldw(1, 0x06) + [0xA9, GF_BANK, 0x85, 0x08]
              + [0xA0, 0x91] + jsr(kern["SysRAMOp"]))
        return u.read(DATA, 1)[0]

    def press(x, y, hold=0.0):
        """A press and a release at x, y (pointer, mouseData, pressFlag)."""
        u.write(0x3A, [x & 0xFF, x >> 8, y])
        u.write(0x8505, [0x00])
        u.write(0x39, [u.read(0x39, 1)[0] | 0x20])
        time.sleep(0.05 + hold)
        u.write(0x8505, [0x80])
        u.write(0x39, [u.read(0x39, 1)[0] | 0x20])
        time.sleep(1.0)

    keep = get("HIBERNAT.BIN")
    ini = get("SETTINGS.INI")
    rows5 = (ini or b"").replace(b"[system]", b"[system]\r\nboxrows=5", 1)
    if rows5 == (ini or b""):
        rows5 += b"\r\n[system]\r\nboxrows=5\r\n"
    try:
        put("SETTINGS.INI", rows5)                  # (the arrows' places are the 5-row box's)
        put("HIBERNAT.BIN", None)
        u.boot(crt)
        time.sleep(20)
        check("after the cold start: the generation byte 0", gen(), 0)
        old = u.read(APP_MAIN, 2)
        table = bytes([0x81, 16, 4, 4, 2, 0x11, 0x4C, 0])     # DBGETFILES, CANCEL
        code = [0xA9, old[0], 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8,
                0xA9, old[1], 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8,
                0xA9, DRIVE_C] + jsr(SET_DEVICE) + jsr(OPEN_DISK)
        code += [0xA9, DOC_TYPE, 0x85, 0x10, 0xA9, 0, 0x85, 0x16, 0x85, 0x17]   # r7L, r10
        code += ldw(BUF, 0x0C) + ldw(TABLE, 0x02) + jsr(DO_DLG_BOX)
        code += [0xA5, 0x02, 0x8D, DONE & 0xFF, DONE >> 8, 0x60]
        assert CODE + len(code) <= PROBE, len(code)
        u.write(TABLE, table)
        u.write(BUF, bytes(17))
        u.write(DONE, [0xFF])
        u.write(CODE, bytes(code))
        u.write(APP_MAIN, [CODE & 0xFF, CODE >> 8])
        time.sleep(6)
        found, dirs = word("gfFound"), word("gfDirs")
        print("drive C: %d entries, %d folders; rows %s" % (found, dirs, tab()[:5]))
        b = u.read(OTHER_PRESS_VEC, 2)
        check("the box is open (otherPressVec = GfPress)", b[0] | b[1] << 8, kern["GfPress"])
        check("more entries than rows, the folders first", (found > 5, dirs > 0, tab()[0].startswith("/")),
              (True, True, True))
        check("fileTrScTab: the first rows' names", len([n for n in tab() if n]), min(found, 15))
        press(ICON_X + 35, ICON_Y)                              # down
        check("down: one row on, the selection kept in view", (word("gfFirst"), word("gfSel")), (1, 1))
        press(ICON_X + 55, ICON_Y)                              # the end
        check("the end: the last rows", (word("gfFirst"), word("gfSel")), (found - 5, found - 5))
        press(ICON_X + 25, ICON_Y)                              # up
        check("up: one row back", word("gfFirst"), found - 6)
        press(ICON_X + 5, ICON_Y)                               # top
        check("top: the first row", word("gfFirst"), 0)
        press(ICON_X + 35, ICON_Y, hold=1.0)                    # down, held 1 s
        held = word("gfFirst")
        print("down held 1 s: %d rows" % held)
        check("down held a second: it repeats (50 frames: 1 + about 10 steps)",
              2 < held <= min(found - 5, 14), True)
        press(BOX_LEFT + 20, BOX_TOP + 5)                       # the first row
        sel = word("gfSel")
        check("a row clicked: selected", sel, held)
        want = "" if sel < dirs else tab()[0]
        check("its name in the caller's buffer (a folder row: empty)", name(), want)
        g = gen()
        check("the box's generation in bank 17 (not 0, as the box's)", (g != 0, g == ram(kern["gfGen"], 1)[0]),
              (True, True))
        press(*CANCEL_XY)
        time.sleep(1)
        check("Cancel closes the box", u.read(DONE, 1)[0], 2)
    finally:
        u.stop()                                    # (first: a running GeoUltra
        put("SETTINGS.INI", ini)
        put("HIBERNAT.BIN", keep)                   # would save over it)
    print("fileboxu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
