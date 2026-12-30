#!/usr/bin/env python3
"""tools/gwps.py (gwtool ps) without VICE: geoWrite's line rules on made
pages in the system font (its widths: tools/fonts/system9.py) and the
PostScript ghostscript reads. tests/print/psref.py checks whole pages
against geoWrite itself.
Usage: tests/tools/gwps_test.py
"""
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gwps                                      # noqa: E402

ok = True


def check(title, got, want):
    global ok
    good = got == want
    ok = ok and good
    print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)))


def ruler(left, right, para=None, align=0, spacing=0, tabs=()):
    t = list(tabs) + [right] * (8 - len(tabs))
    b = bytearray([0x11]) + left.to_bytes(2, "little") + right.to_bytes(2, "little")
    for x in t:
        b += x.to_bytes(2, "little")
    b += (left if para is None else para).to_bytes(2, "little") + bytes([align | spacing << 2, 0, 0, 0])
    return bytes(b)


def card(fid=9, style=0):
    return bytes([0x17, fid & 0xFF, fid >> 8, style])


def lines(rec, fonts):
    return gwps.layout(rec, fonts, {"ruler": None, "fid": 9, "style": 0})


def text(ln):
    return "".join(chr(p[2]) for p in ln.pieces)


def main():
    fonts = gwps.Fonts([])
    f = fonts.sys
    w = lambda s: sum(f.width(ord(c)) for c in s)
    words = "aaaa bbbb cccc dddd"
    right = 10 + w("aaaa bbbb c")               # "cccc" does not fit
    ls = lines(ruler(10, right) + card() + words.encode() + b"\r", fonts)
    check("break after the last space", [text(ln) for ln in ls], ["aaaa bbbb", "cccc dddd"])
    check("the next line at the left margin", ls[1].pieces[0][0], 10)
    ls = lines(ruler(10, 10 + w("abc")) + card() + b"abcdefg\r", fonts)
    check("a word longer than the line: cut at the character", [text(ln) for ln in ls], ["abc", "def", "g"])
    ls = lines(ruler(10, 400, para=30) + card() + b"one two\r", fonts)
    check("a paragraph's first line at the paragraph margin", ls[0].pieces[0][0], 30)
    ls = lines(ruler(10, 400, tabs=(100,)) + card() + b"a\tb\r", fonts)
    check("TAB to the stop", ls[0].pieces[1][0], 100)
    ls = lines(ruler(10, 400, tabs=(100 | 0x8000,)) + card() + b"a\t12.5\r", fonts)
    check("decimal stop: the full stop at the stop", ls[0].pieces[1][0] + w("12"), 100)
    ls = lines(ruler(0, 200, align=1) + card() + b"ab\r", fonts)
    check("centred", ls[0].pieces[0][0], (200 - w("ab")) // 2)
    ls = lines(ruler(0, 200, align=2) + card() + b"ab\r", fonts)
    check("right", ls[0].pieces[-1][0] + ls[0].pieces[-1][1], 200)
    right = w("aaaa bbbb c")
    ls = lines(ruler(0, right, align=3) + card() + b"aaaa bbbb cccc\r", fonts)
    check("justified: the line to the right margin", ls[0].pieces[-1][0] + ls[0].pieces[-1][1], right)
    check("justified: not the paragraph's last line", ls[1].pieces[0][0], 0)
    ls = lines(ruler(0, 400, spacing=2) + card() + b"x\r", fonts)
    check("double spacing: twice the height and its leading", ls[0].height, 2 * (f.height + gwps.LEADING))
    ls = lines(ruler(0, 400) + card(style=gwps.BOLD) + b"ab\r", fonts)
    check("bold: one dot wider a character", ls[0].pieces[1][0], w("a") + 1)
    # the styles as the kernal draws them since #52 (#86; tests/print/psref.py
    # holds the whole pages against geoWrite's printout)
    plain = f.cell(ord("g"), 0)[1]
    rows = f.cell(ord("g"), gwps.UNDERLINE)[1]
    check("underline: the row below the baseline inverted, no other",
          rows, [[1 - b for b in r] if k == f.base + 1 else r for k, r in enumerate(plain)])
    width, rows, base = f.cell(ord("l"), gwps.OUTLINE)
    check("outline: 2 wider, 2 higher, the baseline 2 lower",
          (width, len(rows), base), (f.width(ord("l")) + 2, f.height + 2, f.base + 2))
    width, rows, base = f.cell(ord("l"), gwps.ITALIC)
    plain = f.cell(ord("l"), 0)[1]
    check("italic: the advance kept, the top row moved the most, the last two not",
          (width, rows[0][(f.height - 1) // 2:][:width], rows[-2][:width]), (f.width(ord("l")), plain[0], plain[-2]))
    with tempfile.TemporaryDirectory() as d:
        page = (ruler(80, 560) + card() + b"Plain " + card(style=gwps.BOLD) + b"bold\r"
                + card(27 << 6 | 12) + b"Times text\r")
        ps = os.path.join(d, "t.ps")
        gwps.write(ps, [page], None, None, {}, gwps.Fonts([]))
        src = open(ps).read()
        check("ID 27 as Times-Roman, real text", "/Times-Roman 12 SF" in src, True)
        check("the system font as a Type 3 font", "/G0_9_0 1 SF" in src and "/G0_9_64 1 SF" in src, True)
        r = subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=nullpage", ps],
                           capture_output=True, text=True)
        check("ghostscript reads it without an error", (r.returncode, r.stdout + r.stderr), (0, ""))
        # German documents (#32): GU Serif GE (ID 427) keeps the letters in
        # the DIN 66003 places; Times-Roman re-encoded puts the umlauts there
        page = ruler(80, 560) + card(427 << 6 | 12) + b"Gr}~e, Stra~e, [\\] @1\r"
        gwps.write(ps, [page], None, None, {}, gwps.Fonts([]))
        src = open(ps).read()
        check("ID 427 as Times-Roman-DE, real text", "/Times-Roman-DE DEV /Times-Roman 12 SG" in src, True)
        check("the prolog's German vector: the umlauts in the DIN 66003 places",
              "/DEV [64 /section 91 /Adieresis 92 /Odieresis 93 /Udieresis 123 /adieresis "
              "124 /odieresis 125 /udieresis 126 /germandbls] def" in src, True)
        r = subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=txtwrite", "-sOutputFile=-", ps],
                           capture_output=True, text=True)
        check("ghostscript's text: the German letters", r.stdout.strip(), "Gr\u00fc\u00dfe, Stra\u00dfe, \u00c4\u00d6\u00dc \u00a71")
        page = (ruler(80, 560) + card(427 << 6 | 12) + b"[ " + card(427 << 6 | 12, gwps.BOLD) + b"} "
                + card(427 << 6 | 12) + b"{\r")
        gwps.write(ps, [page], None, None, {}, gwps.Fonts([]))
        r = subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=txtwrite", "-sOutputFile=-", ps],
                           capture_output=True, text=True)
        check("Times-Roman-DE again after Times-Bold-DE (made once, then found)",
              r.stdout.strip(), "\u00c4 \u00fc \u00e4")
        # the other countries' (GU Serif DA 527, IT 547 ...)
        for fam, typed, want in ((527, b"[\\] {|}", "\u00c6\u00d8\u00c5 \u00e6\u00f8\u00e5"),
                                (547, b"@[\\] {|}~", "\u00a3\u00e8\u00e9\u00e0 \u00b0\u00ec\u00f2\u00f9"),
                                (487, b"[\\] {|}", "\u00c4\u00d6\u00c5 \u00e4\u00f6\u00e5")):
            gwps.write(ps, [ruler(80, 560) + card(fam << 6 | 12) + typed + b"\r"], None, None, {}, gwps.Fonts([]))
            r = subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=txtwrite", "-sOutputFile=-", ps],
                               capture_output=True, text=True)
            check("ID %d: ghostscript's text of the national letters" % fam, r.stdout.strip(), want)
    # header and footer keywords (#39), as geoWrite 2.1 fills them
    check("keywords: US date and time", gwps.keyword_strings((2026, 12, 10, 15, 7), "en"),
          (b"December 10, 2026", b"3:07 PM"))
    check("keywords: midnight and noon as 12", (gwps.keyword_strings((2026, 1, 1, 0, 5), "en")[1],
          gwps.keyword_strings((2026, 1, 1, 12, 0), "en")[1]), (b"12:05 AM", b"12:00 PM"))
    check("keywords: German date and time (its trailing space too)",
          gwps.keyword_strings((2026, 3, 1, 0, 5), "de"), (b"1. M{rz 2026", b"0:05 "))
    r = ruler(0, 400) + card() + b"PAGE of DATE, TIMEPAGES\r"
    got = gwps.fill_keywords(r, 7, (2026, 12, 10, 15, 7), "en")
    check("keywords: replaced anywhere in the text", got[len(ruler(0, 400)) + 4:],
          b"7 of December 10, 2026, 3:07 PM7S\r")
    rr = bytearray(ruler(0, 400))
    rr[5:9] = b"PAGE"                               # (a ruler's bytes that spell it)
    check("keywords: a ruler passed over whole", gwps.fill_keywords(bytes(rr), 1, (2026, 1, 1, 0, 0)),
          bytes(rr))
    check("keywords: German words; the English ones stay",
          gwps.fill_keywords(b"SEITE DATUM ZEIT PAGE", 2, (2026, 12, 10, 15, 7), "de"),
          b"2 10. Dezember 2026 15:07  PAGE")
    with tempfile.TemporaryDirectory() as d:
        ps = os.path.join(d, "k.ps")
        page = ruler(80, 560) + card() + b"body\r"
        head = ruler(80, 560) + card() + b"page PAGE\r"
        gwps.write(ps, [page, page], head, None, {}, gwps.Fonts([]), start_page=5,
                   clock=(2026, 12, 10, 15, 7))
        src = open(ps).read()
        check("keywords: the start page + the page's index", ("(page 5)" in src, "(page 6)" in src),
              (True, True))
    print("gwps_test: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
