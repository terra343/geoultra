#!/usr/bin/env python3
"""gush's lp in VICE (src/cmds/lp.s, /e/bin; #84): text printed with GU Epson
FX-80 (drive E's) on VICE's printer, its bytes read back (tests/print/
epsonstream.py) and compared, dot for dot, with the lines as they should
stand on the page in gush's letters (build/gen/gushfont.inc): wrapped at a
word in 80 columns, a tab, a word longer than the line, letters the font has
not, CR, LF and CR LF, a form feed, 71 lines (two pages); a pipe, two files
(a page each), an empty one; without input, a missing file, no driver, no
printer, a VLIR file; gush whole afterwards (its screen's text lies where the driver
runs). Through the print queue (part "queue"): the same dots. With GU PDF A4
(part "pdf"): each page's image.
Usage: tests/gush/g34.py [direct|queue|errors|pdf]
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT, ROOT  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tests", "print"))
import epsonstream  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

DRIVER = b"GU Epson FX-80"
PRNT_FILENAME = 0x8465
COLUMNS, PITCH, TOP, LEFT, LINES = 80, 10, 24, 80, 70       # as lp.s: letters, dots, dots, dots, lines
FONT = [int(x, 16) for x in re.findall(r"\$([0-9A-F]{2})", open(os.path.join(ROOT, "build", "gen", "gushfont.inc")).read())]

LONG = "The quick brown fox jumps over the lazy dog, and then once more over the same lazy dog, because eighty columns are not many."
FILES = {
    "TEXT": ("Hello GeoUltra\r\n\r\n" + LONG + "\n  indented\tand a tab\r" + "x" * 100 + " end\r"
             + "12345678 " * 9 + "\r" + "a \x01b\xfe {}~\\|\r" + "last, no return"),
    "FEED": "one\r\x0ctwo\r",
    "ROWS": "".join("line %d\r" % n for n in range(1, LINES + 2)),
    "NONE": "",
}


def wrap(text):
    """The text's pages, each a list of lines as they should be printed."""
    pages, page, line = [], [], ""

    def end():
        nonlocal line, page
        page.append(line)
        line = ""
        if len(page) == LINES:
            pages.append(page)
            page = []
    text = text.replace("\r\n", "\r").replace("\n", "\r")
    for c in text:
        if c == "\r":
            end()
            continue
        if c == "\x0c":
            if line:
                end()
            if page:
                pages.append(page)
                page = []
            continue
        if c < " " and c != "\t":
            continue
        for c in " " * (8 - len(line) % 8) if c == "\t" else c:
            if len(line) == COLUMNS:
                at = COLUMNS if c == " " else line.rfind(" ")
                rest = line[at + 1:] if at > 0 else ""
                line = line[:at] if at > 0 else line
                end()
                line = rest
                if c == " " and not line:
                    continue
            line += c
    if line:
        end()
    return pages + ([page] if page else [])


def pixels(page):
    """The page's dots, 640 across: (x, y)."""
    out = set()
    for n, line in enumerate(page):
        for i, c in enumerate(line):
            g = ord(c) - 32
            if not (0 <= g < 95 or 97 <= g < 104):
                g = ord("?") - 32
            for r in range(8):
                for k in range(6):
                    if FONT[g * 8 + r] & 0x80 >> k:
                        out.add((LEFT + i * 6 + k, TOP + n * PITCH + r))
    return out


def dots(page):
    """The same as epsonstream gives them: x/240", y/216"."""
    return {(x * 3, (y * 27 + 5) // 10) for x, y in pixels(page)}


def image(page):
    """The same as a page of GU PDF A4: 752 rows of 80 bytes."""
    out = bytearray(752 * 80)
    for x, y in pixels(page):
        out[y * 80 + x // 8] |= 0x80 >> x % 8
    return bytes(out)


def pdf(g):
    """lp with GU PDF A4 (tests/print/pdf1.py: VICE has no Ultimate, so its
    file engine calls for the Ultimate's files are answered here); the file."""
    v, handle = g.v, 0x77
    v.mem_set(PRNT_FILENAME, b"GU PDF A4".ljust(17, b"\0"))
    v.mem_set(0x033F, b"\x60")
    ext = v.mem_get(0xC0E4, 0xC0E5)
    g.keys("lp TEXT FEED")
    v.checkpoint((ext[0] | ext[1] << 8) + 30, temporary=False)

    def word(n):
        b = v.mem_get(n, n + 1)
        return b[0] | b[1] << 8

    def ours(n):
        return bytes(v.mem_get(word(n), word(n) + 40)).split(b"\0")[0].upper().startswith(b"/USB0/GEOULTRA/PRINT")
    out, tmp = bytearray(), bytearray()
    v.events.clear()
    g.keys("\r", settle=0)
    while True:
        v.resume()
        try:
            v.wait_event(RESP_CHECKPOINT, 25)
        except Exception:
            break
        r = v.regs_get()
        f, y, answer = r["A"], r["Y"], None
        if f == 26:                                     # FE_HOME
            v.mem_set(word(4), b"/USB0/GEOULTRA/\0")
            answer = 0
        elif f == 8 and ours(2) or f == 4 and y == handle:      # FE_MKDIR, FE_CLOSE
            answer = 0
        elif f == 13 and ours(2):                       # FE_OPEN
            answer = handle
        elif f == 15 and y == handle:                   # FE_WRITE
            if word(6):
                out += bytes(v.mem_get(word(4), word(4) + word(6) - 1))
            answer = 0
        elif f == 37 and v.mem_get(7, 7)[0] == 0:       # FE_PDFCOL: a band's colours, black
            rows = word(10)
            tmp = (tmp if rows else bytearray()) + bytes([1]) * 80
            answer = 0
        elif f == 37 and v.mem_get(7, 7)[0] == 3:       # a strip of 80 cards
            c = word(2)
            b = bytes(v.mem_get(c, c + 639)) if c else bytes(640)
            out += bytes(b[x * 8 + y0] for y0 in range(8) for x in range(80))
            answer = 0
        elif f == 37:                                   # the page's end: its colours, the new length
            out += bytes((b & 15) if v.mem_get(7, 7)[0] == 1 else b >> 4 for b in tmp)
            v.mem_set(2, bytes([len(out) & 255, len(out) >> 8 & 255]))
            v.mem_set(6, bytes([len(out) >> 16]))
            answer = 0
        if answer is not None:
            v.regs_set({"PC": 0x033F, "A": answer, "X": 0})
        elif out and g.lines()[-1] == "$":              # (done: a call of gush's status line)
            break
        v.events.clear()
    v.ping()
    return bytes(out)


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "direct"
    os.makedirs(OUT, exist_ok=True)
    paths = []
    for name, text in FILES.items():
        paths.append(os.path.join(OUT, name.lower()))
        open(paths[-1], "wb").write(text.encode("latin1"))
    raw = os.path.join(OUT, "g34-%s.raw" % what)
    if os.path.exists(raw):
        os.remove(raw)
    printer = [] if what in ("errors", "pdf") else ["-devicebackend4", "1", "-busdevice4", "-pr4drv", "raw", "-pr4output", "text",
                                           "-pr4txtdev", "1", "-prtxtdev2", raw]
    g = Gush("g34" + what, 6634 + ("direct", "queue", "errors", "pdf").index(what), paths, extra=printer)
    v, check = g.v, g.check
    kernal = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kernal[p[2].lstrip(".")] = int(p[1], 16)

    def out(line, n=1, wait=240):
        g.run(line, settle=2)
        end = time.time() + wait
        while (g.lines()[-1] != "$" or line in g.lines()[-1]) and time.time() < end:
            v.resume()
            time.sleep(1)
            v.ping()
        return g.lines()[-1 - n:-1] if n > 1 else g.lines()[-2]
    want = []
    try:
        g.start()
        g.run("cd /b")
        v.mem_set(PRNT_FILENAME, (DRIVER + bytes(17))[:17])
        v.mem_set(kernal["spOn"], bytes([0x80 if what == "queue" else 0]))
        if what == "errors":
            check("no input: said, failed", out("lp; echo $?", 2), ["gush: lp: files, or an input (| or <)", "1"])
            check("a missing file", out("lp nope"), "gush: lp: nope: no such file or folder")
            check("no printer: said once, failed", out("lp TEXT; echo $?", 3),
                  ["$ lp TEXT; echo $?", "gush: lp: the printer does not answer", "1"])
            check("a VLIR file, as geoWrite's documents: how to print it", out("lp gush; echo $?", 2),
                  ["gush: lp: a document: cat gush | lp", "1"])
            v.mem_set(PRNT_FILENAME, b"no such driver\0")
            check("no driver", out("lp TEXT; echo $?", 2), ["gush: lp: no printer driver (Settings > Printing)", "1"])
        elif what == "pdf":
            path = os.path.join(OUT, "g34.pdf")
            open(path, "wb").write(pdf(g))
            check("GU PDF A4: the pages counted", g.lines()[-2:], ["3 pages", "$"])
            pages = wrap(FILES["TEXT"]) + wrap(FILES["FEED"])
            for n, page in enumerate(pages):            # (objects 3, 8, 13: the pages' images)
                got = subprocess.run(["mutool", "show", "-b", path, str(3 + 5 * n)], capture_output=True).stdout
                check("GU PDF A4, page %d: every dot" % (n + 1), got == image(page), True)
            got = subprocess.run(["mutool", "info", path], capture_output=True)
            check("a whole PDF of 3 pages", (b"Pages: 3" in got.stdout, b"repair" in got.stderr), (True, False))
        else:
            check("a file: its pages counted", out("lp TEXT"), "1 page")
            want += wrap(FILES["TEXT"])
            if what == "direct":
                check("a form feed", out("lp FEED"), "2 pages")
                check("71 lines: two pages", out("lp ROWS"), "2 pages")
                check("two files, an empty one: a page each, none", out("lp FEED NONE TEXT"), "3 pages")
                want += wrap(FILES["FEED"]) + wrap(FILES["ROWS"]) + wrap(FILES["FEED"]) + wrap(FILES["TEXT"])
                check("nothing in it: no page", out("lp NONE"), "0 pages")
            check("from a pipe", out("echo piped words | lp"), "1 page")
            want += [["piped words"]]
        check("gush whole after it", (out("echo $HOME; cat FEED", 3)[-2:], out("pwd")), (["one", "two"], "/b"))
        check("an overlay command after it", out("test 1 -eq 1; echo $?"), "0")
        g.png("g34-" + what)
        if what == "queue":                 # (played from MainLoop)
            size = -1
            while size != (size := os.path.getsize(raw) if os.path.exists(raw) else 0) or not size:
                v.resume()
                time.sleep(15)
                v.ping()
    finally:
        g.stop()
    if want:
        time.sleep(2)
        got = epsonstream.parse(open(raw, "rb").read())
        check("pages on paper", (len(got["pages"]), got["unknown"][:3]), (len(want), []))
        for n, (page, lines) in enumerate(zip(got["pages"], want)):
            have, need = page.get(0, set()), dots(lines)
            check("page %d, %d lines: every dot (%d)" % (n + 1, len(lines), len(need)),
                  (len(need - have), len(have - need), sorted(page)), (0, 0, [0]))
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
