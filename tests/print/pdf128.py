#!/usr/bin/env python3
"""GU PDF A4 and Letter on GeoUltra128 (x128): pdf1.py's two pages printed
with drive E's driver and scripts, direct or through the queue. VICE has no
Ultimate, so the test answers the file engine for the Ultimate's paths, as
pdf1.py does, and keeps what is written: the path (GEOULTRA128/print), made
for the first page and appended to for the rest, and mutool reads the PDF
without a repair, two pages, each with the dots as sent. That a file reaches
the stick is for the real C128.
Needs build/samples/geoultra-samples.d81 (make samples).
Usage: tests/print/pdf128.py 40|80 a4|letter|queue
"""
import os
import random
import re
import sys
import time
import time

import ep128
from ep128 import APP, DONE, ORG, ROOT, VARS, Tasks, ep1, shots128, start128
from pdf1 import HANDLE, PAGES, mutool
from vicemon import RESP_CHECKPOINT

ZP = "ram00"
RTS = ORG - 1                           # the answered calls go on here
HOME = "/USB1/GEOULTRA128/"
QUIET = 15                              # s without a call of the print's: done


def engine(d, out, log):
    """Answers the engine's calls until none of the print's has come for QUIET
    seconds (MainLoop's own go on all the time: the queue)."""
    v, tmp, last = d.v, bytearray(), time.monotonic()

    def byte(n):
        return v.mem_get(n, n, ZP)[0]

    def word(n):
        return byte(n) | byte(n + 1) << 8

    def string(a):
        return bytes(v.mem_get(a, a + 80, APP)).split(b"\0")[0].decode("latin1")

    v.checkpoint(d.kernal["FileEngine"], temporary=False)
    while True:
        if time.monotonic() - last > QUIET:
            v.ping()
            return
        v.events.clear()
        v.resume()
        try:
            v.wait_event(RESP_CHECKPOINT, QUIET)
        except Exception:
            v.ping()
            return
        r = v.regs_get()
        f, y, there = r["A"], r["Y"], False
        if f in (8, 13):
            there = string(word(2)).upper().startswith("/USB1")
        answer = 0
        if f == 26:                             # FE_HOME
            v.mem_set(word(4), HOME.encode() + b"\0", APP)
        elif f == 8 and there:                  # FE_MKDIR
            log.append(("mkdir", string(word(2))))
        elif f == 13 and there:                 # FE_OPEN: r2L 1 write, 2 append
            log.append(("open", string(word(2)), byte(6)))
            answer = HANDLE
        elif f == 15 and y == HANDLE:           # FE_WRITE
            n, a = word(6), word(4)
            if n:
                out += bytes(v.mem_get(a, a + n - 1, APP))
        elif f == 4 and y == HANDLE:            # FE_CLOSE
            pass
        elif f == 37 and byte(7) == 0:          # FE_PDFCOL: a band's colours
            rows, c = word(10), word(2)
            if rows == 0:
                tmp = bytearray()
            tmp[rows * 10:rows * 10 + 80] = bytes(v.mem_get(c, c + 79, APP)) if c else bytes([1]) * 80
        elif f == 37 and byte(7) == 3:          # a strip of 80 cards, at the file's length
            c = word(2)
            assert word(8) | byte(6) << 16 == len(out), "a strip not at the file's length"
            b = bytes(v.mem_get(c, c + 639, APP)) if c else bytes(640)
            out += bytes(b[x * 8 + y0] for y0 in range(8) for x in range(80))
        elif f == 37:                           # the page's end: paper, ink
            at = word(2) | byte(6) << 16
            del out[at:]
            out += bytes((b & 15) if byte(7) == 1 else (b >> 4) for b in tmp)
            n = len(out)
            v.mem_set(2, bytes([n & 0xFF, (n >> 8) & 0xFF]), ZP)
            v.mem_set(6, bytes([n >> 16]), ZP)
        else:
            continue                            # (drive E, FE_SPOOL: the real one)
        last = time.monotonic()
        v.regs_set({"PC": RTS, "A": answer, "X": 0})


def main():
    columns, what = int(sys.argv[1]), sys.argv[2]
    queue, name = what == "queue", b"GU PDF Letter" if what == "letter" else b"GU PDF A4"
    os.makedirs(ep128.OUT, exist_ok=True)
    tag = "pdf-%s-%d" % (what, columns)
    pdf = os.path.join(ep128.OUT, tag + ".pdf")
    rnd = random.Random(94)
    data = bytes(rnd.getrandbits(8) for _ in range(ep1.BANDS * 640))
    reu = shots128.reu(os.path.join(ROOT, "build", "samples", "geoultra-samples.d81"), 3)
    out, log = bytearray(), []
    with start128.system128(options=["-VDC64KB", "-reuimage", reu], columns=columns) as v:
        d = Tasks(v, columns)
        d.at_mainloop()
        v.mem_set(RTS, b"\x60" + ep128.program(tag, queue, PAGES), APP)
        v.mem_set(VARS - 1, bytes(4), APP)
        v.mem_set(0x4E00, name + b"\0", APP)
        v.mem_set(0x5000, data, APP)
        v.mem_set(d.kernal["spOn"], bytes([0x80 * queue]), APP)
        v.regs_set({"PC": ORG})
        engine(d, out, log)
        result = tuple(v.mem_get(VARS - 1, VARS + 2, APP))
    os.remove(reu)
    open(pdf, "wb").write(out)
    d.check("%s: the driver found, done, StartPrint's and StopPrint's X" % tag, result, (0, DONE, 0, 0))
    opens = [e for e in log if e[0] == "open"]
    path = opens[0][1] if opens else ""
    d.check("the file's path", bool(re.fullmatch(HOME + r"print/[A-Za-z0-9 ]+-20\d{6}-\d{6}\.pdf", path)) or path, True)
    d.check("made once, then appended to", ([e[2] for e in opens[:1]], {e[2] for e in opens[1:]}, len({e[1] for e in opens})), ([1], {2}, 1))
    code, text, err = mutool("info", pdf)
    pages = re.search(r"Pages: (\d+)", text.decode("latin1"))
    d.check("mutool reads it without a repair", (code, "repair" in err or "error" in err), (0, False))
    d.check("its pages", pages and pages[1], str(PAGES))
    box = re.search(rb"/MediaBox ?\[([^\]]*)\]", bytes(out))
    print("      %d bytes, page %s" % (len(out), box and box[1].decode()))
    rows = bytes(data[band * 640 + c * 8 + r] for band in range(ep1.BANDS) for r in range(8) for c in range(80))
    for obj, page in ((3, 1), (8, 2)):
        code, got, err = mutool("show", "-b", pdf, str(obj))
        d.check("page %d: the dots as sent, the rest blank" % page, (got[:len(rows)] == rows, got[len(rows):].strip(b"\0")), (True, b""))
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
