#!/usr/bin/env python3
"""GU PDF's text pages for real (pdf.s StartASCII, PrintASCII; pdftext.inc,
enginepdf.s): the driver from drive E, two pages printed through the print queue into a
PDF on the emulated Ultimate; mutool reads the text back.
Usage: tests/uci/pdftext.py [de|128|long]     (de: programs in German, the umlauts;
128: GeoUltra128 in 40 columns; long: outside the queue, a string of more than
255 characters, which spool.s would pass on in parts)
"""
import glob
import os
import shutil
import subprocess
import sys
import time

import vicestick

sys.path.insert(0, os.path.join(vicestick.ROOT, "tests", "engine"))
import feharness as fh  # noqa: E402

GET_FILE, CODE, RESULT = 0xC208, 0x7000, 0x02F0
SET_DEVICE, OPEN_DISK = 0xC2B0, 0xC2A1
DE = sys.argv[1:] == ["de"]
C128 = sys.argv[1:] == ["128"]
LONG = sys.argv[1:] == ["long"]
# (the page's strings as geoWrite sends them: a CR ends a line)
PAGES = [["GeoUltra (text) with a \\ in it\r" if not DE else "[\\]{|}~@\r", "two ", "parts\r", "\r\r", "x" * 80 + "\r", "last"],
         ["page two\r"] + ["line %02d\r" % n for n in range(2, 67)]]
WANT = [["GeoUltra (text) with a \\ in it" if not DE else "ÄÖÜäöüß§", "two parts", "x" * 80, "last"],
        ["page two"] + ["line %02d" % n for n in range(2, 67)]]

if LONG:                                        # (lines of 60: the page's width)
    rows = ["%03d " % n + "abcdefghij" * 5 for n in range(1, 12)]
    PAGES[0], WANT[0] = ["\r".join(rows) + "\r", "last"], rows + ["last"]


def program(tick):
    """GetFile, InitForPrint, both pages, then on with the desktop's clock."""
    code, data, at = [], b"GU PDF A4\0", CODE + 0x400

    def ldw(value, zp):
        code.extend([0xA9, value & 0xFF, 0x85, zp, 0xA9, value >> 8, 0x85, zp + 1])

    def jsr(a):
        code.extend([0x20, a & 0xFF, a >> 8])

    n = 0

    def result():
        nonlocal n
        code.extend([0x8E, (RESULT + n) & 0xFF, RESULT >> 8])       # stx
        n += 1

    code.extend([0xA9, 9])                      # (drive B; the driver is on E, GetFile looks there too)
    jsr(SET_DEVICE)
    jsr(OPEN_DISK)
    code.extend([0xA9, 0, 0x85, 2])
    ldw(at, 0x0E)
    jsr(GET_FILE)
    result()
    jsr(0x7900)
    for page in PAGES:
        ldw(0x6000, 4)
        jsr(0x7912)
        result()
        ldw(0x6000, 4)
        jsr(0x7915)
        for text in page:
            ldw(at + len(data), 2)
            ldw(0x6000, 4)
            jsr(0x790F)
            data += text.encode("latin1") + b"\0"
        ldw(0x6000, 2)
        ldw(0x6000, 4)
        jsr(0x7909)
        result()
    code.extend([0x4C, tick & 0xFF, tick >> 8])
    return bytes(code), at, data, n


def t_label(name):
    for line in open(os.path.join(vicestick.ROOT, "build", "kernal64.lbl")):
        p = line.split()
        if p[2] == "." + name:
            return int(p[1], 16)


def page_test(v, check, home, tick, bank=()):
    """The program from MainLoop (TICK: the desktop's clock), and its PDF."""
    global CODE
    code, at, data, n = program(tick)
    if len(code) > 0x400:                   # (page two has many strings)
        CODE = at - len(code)
    cid = v.checkpoint(tick, temporary=False)
    v.resume()
    v.wait_event(fh.RESP_CHECKPOINT)
    v.delete_checkpoint(cid)
    if LONG:
        v.mem_set(t_label("spOn"), b"\0")       # (drivers not caught)
    v.mem_set(CODE, code, *bank)
    v.mem_set(at, data, *bank)
    v.mem_set(RESULT, b"\xEE" * n, *bank)
    v.regs_set({"PC": CODE})
    tmp = os.path.join(home, "print", "gupdf.tmp")
    seen = False
    end = time.time() + 45
    size = -1
    while time.time() < end:
        v.resume()
        time.sleep(1)
        v.ping()
        seen = seen or os.path.exists(tmp)
        files = glob.glob(os.path.join(home, "print", "*.pdf"))
        now = os.path.getsize(files[0]) if files else -1
        if now > 0 and now == size and open(files[0], "rb").read().count(b"%%EOF") == 2:
            break
        size = now
    check("GetFile, StartASCII, StopPrint: X", list(v.mem_get(RESULT, RESULT + n - 1, *bank)), [0] * n)
    files = glob.glob(os.path.join(home, "print", "*.pdf"))
    check("one PDF in the print folder", len(files), 1)
    check("gupdf.tmp gone at the end", os.path.exists(tmp), False)
    if files:
        r = subprocess.run(["mutool", "info", files[0]], capture_output=True, text=True)
        check("mutool reads it without repairing", "repair" in r.stderr or "error" in r.stderr, False)
        for k, want in enumerate(WANT):
            r = subprocess.run(["mutool", "draw", "-q", "-F", "txt", files[0], str(k + 1)], capture_output=True)
            got = [x.strip() for x in r.stdout.decode().splitlines() if x.strip()]
            check("page %d's text" % (k + 1), got, want)


def ini(home):
    os.makedirs(home)
    shutil.copy(os.path.join(vicestick.ROOT, "build", "samples", "geoultra-samples.d81"), os.path.join(home, "b.d81"))
    folder = os.path.basename(home)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nB=/usb0/%s/b.d81\r\n" % folder)
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n"
        + ("charset=de\r\n" if DE else ""))


def c128():
    import t1
    from example import h1
    root = vicestick.stick("pdftext128")
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    ini(home)
    vicestick.use128()
    with h1.start(root, 40) as v:
        d = t1.Tasks(v, 40)
        d.check("the desktop", h1.desktop(d), True)
        page_test(v, d.check, home, t1.table("desktop", "desktop.lbl")["ClockTick"], (t1.APP,))
        return d.ok


def c64():
    name = "pdftext" + ("de" if DE else "")
    root = vicestick.stick(name + ("-long" if LONG else ""))
    home = os.path.join(root, "Usb0", "GEOULTRA")
    ini(home)
    fh.part81.basic_on = lambda *args: None
    e = fh.Engine(name, 6797 + DE, os.path.join(vicestick.BIN, "x64sc"), vicestick.options(root), lambda d81: None)
    try:
        e.start()
        with open(os.path.join(vicestick.ROOT, "build", "desktop", "desktop.lbl")) as f:
            tick = next(int(p[1], 16) for p in map(str.split, f) if p[2] == ".ClockTick")
        page_test(e.v, e.check, home, tick)
        return e.ok
    finally:
        e.stop()


if __name__ == "__main__":
    sys.exit(0 if (c128() if C128 else c64()) else 1)
