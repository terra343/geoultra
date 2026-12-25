#!/usr/bin/env python3
"""GeoUltra's Epson and MPS drivers on GeoUltra128 (x128): the page of
ep1.py printed from drive E's driver to the emulator's printer on the
serial bus, the bytes read back: the same bytes on both screens (at 1 MHz in
80 columns too: InitForIO), and for the Epson every dot in its place
(ep1.py's `expected`). The same through the print queue (queue), and without a printer (absent):
DEV_NOT_FOUND.
Needs build/samples/geoultra-samples.d81 (make samples).
Usage: tests/print/ep128.py 40|80 epson|mps|queue|absent
"""
import os
import random
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, *p) for p in (("tests", "desktop80"), ("tests", "print"),
                                                ("tools", "dev", "harness"), ("tools",), ("samples",))]
import ep1  # noqa: E402
import epsonstream  # noqa: E402
import harness  # noqa: E402
import shots128  # noqa: E402
from t1 import Tasks, start128  # noqa: E402
from w1 import APP  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness", "print128")
NAMES = {"epson": b"GU Epson FX-80", "mps": b"GU Commodore MPS", "absent": b"GU Epson FX-80", "queue": b"GU Epson FX-80"}
ORG, VARS = 0x4C00, 0x7FF0          # (the results behind the driver: the desktop does not write there)
DONE = 0xAA


def program(tag, queue, pages=1):
    """epcall.s for the C128: in the application's space, drive A current (the
    samples, without a driver: GetFile takes it from drive E)."""
    text = open(os.path.join(ROOT, "tests", "print", "epcall.s")).read()
    for old, new in ((".org $0340", ".org $%04X" % ORG), ("$02EF", "$%04X" % (VARS - 1)), ("$02F", "$%03X" % (VARS >> 4)),
                     ("lda #$30\n        sta $01", "nop"), ("lda #9\n", "lda #8\n")):
        assert old in text, old
        text = text.replace(old, new)
    src = os.path.join(OUT, tag + ".s")
    open(src, "w").write(text)
    jt = harness.jumptab()
    subprocess.run(["ca65", "-o", src[:-1] + "o"]
                   + [a for n in ("SetDevice", "OpenDisk", "GetFile", "MainLoop") for a in ("-D", "%s=$%04X" % (n, jt[n]))]
                   + ["-D", "BANDS=%d" % ep1.BANDS, "-D", "COLSTEP=0", "-D", "ASCII=0", "-D", "SPOOLED=%d" % queue, "-D", "PAGES=%d" % pages, src], check=True)
    subprocess.run(["ld65", "-t", "none", "-o", src[:-1] + "bin", src[:-1] + "o"], check=True)
    return open(src[:-1] + "bin", "rb").read()


def main():
    columns, what = int(sys.argv[1]), sys.argv[2]
    os.makedirs(OUT, exist_ok=True)
    queue = what == "queue"
    tag = "%s-%d" % (what, columns)
    raw = os.path.join(OUT, tag + ".raw")
    if os.path.exists(raw):
        os.remove(raw)
    rnd = random.Random(80)
    data = bytes(rnd.getrandbits(8) for _ in range(ep1.BANDS * 640))
    colr = bytes(rnd.getrandbits(8) for _ in range(ep1.BANDS * 80))
    printer = [] if what == "absent" else ["-devicebackend4", "1", "-busdevice4", "-pr4drv", "raw", "-pr4output", "text",
                                           "-pr4txtdev", "1", "-prtxtdev2", raw]
    reu = shots128.reu(os.path.join(ROOT, "build", "samples", "geoultra-samples.d81"), 3)
    with start128.system128(options=["-VDC64KB", "-reuimage", reu] + printer, columns=columns) as v:
        d = Tasks(v, columns)
        d.at_mainloop()
        v.mem_set(ORG, program(tag, queue), APP)
        v.mem_set(VARS - 1, bytes(4), APP)
        v.mem_set(0x4E00, NAMES[what] + b"\0", APP)
        v.mem_set(0x5000, data, APP)
        v.mem_set(d.kernal["spOn"], bytes([0x80 * queue]), APP)
        v.regs_set({"PC": ORG})
        for _ in range(240):
            v.resume()
            time.sleep(0.25)
            v.ping()
            if v.mem_get(VARS, VARS, APP)[0] == DONE or v.mem_get(VARS - 1, VARS - 1, APP)[0]:
                break
        found, done, start, stop = v.mem_get(VARS - 1, VARS + 2, APP)
        if queue:                       # (played from MainLoop, after the program)
            d.on(25)
        v.quit()                        # (the printer's file is written out)
        time.sleep(2)
    os.remove(reu)
    stream = open(raw, "rb").read() if os.path.exists(raw) else b""
    want = 0x0D if what == "absent" else 0
    d.check("%s: the driver found, done, StartPrint's and StopPrint's X" % tag, (found, done, start, stop), (0, DONE, want, want))
    if what == "absent":
        d.check("%s: nothing sent" % tag, stream, b"")
    elif what != "mps":
        got = epsonstream.parse(stream)
        d.check("%s: one page, ended, nothing unexpected" % tag,
                (len(got["pages"]), stream[-1:], len(got["unknown"])), (1, b"\x0c", 0))
        d.check("%s: every dot in its place" % tag, got["pages"][:1] == [ep1.expected(data, colr, False)], True)
    print("      %d bytes" % len(stream))
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
