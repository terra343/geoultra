"""The Companion's PDF of GeoUltra's own PostScript (psread.py).

Always: what is refused (another program's PostScript, damaged and hostile
files) and that no damaged file ends in anything but NotOurs.

With Ghostscript (skipped without): .ps files made by tools/gwtool.py ps,
converted, and compared page by page with Ghostscript's own drawing of the
.ps. The documents: psref.py's features_doc (German too), a document with
all eleven LaserWriter families (both made here) and GeoUTools' manual (the
user's, .env GEOUTOOLS_MANUAL; skipped when not there). Bitmap fonts and
pictures (--bitmap, and the manual) must be the same pixel for pixel at
80 and 160 dpi, where a geoWrite dot is one and two pixels; real fonts
may differ in a few edge pixels, and with MuPDF's mutool (skipped without)
every word must start where Ghostscript starts it.

Usage: tests/companion/test_psread.py   (or make test-companion)
"""
import glob
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile

from fakes import ROOT, check, finish
from companion import psread

sys.path[:0] = [str(ROOT / "tests" / "print"), str(ROOT / "tools" / "dev")]
import gwps                                             # noqa: E402
import gwtool                                           # noqa: E402
import localcfg                                         # noqa: E402

SAMPLE = psread.sample()


def refused(data):
    try:
        psread.convert(data)
    except psread.NotOurs as e:
        return str(e)
    return ""


def refusals():
    check("the sample converts", psread.convert(SAMPLE).pdf[:5], b"%PDF-")
    check("the same bytes each time", psread.convert(SAMPLE).pdf, psread.convert(SAMPLE).pdf)
    for title, data in (
            ("nothing", b""), ("a PDF", b"%PDF-1.4\n%%EOF\n"),
            ("another program's", b"%!PS-Adobe-3.0\n%%Creator: geoLaser\nshowpage\n%%EOF\n")):
        check("refused: %s" % title, "another program" in refused(data))
    old = SAMPLE.replace(b"/M {moveto} bind def", b"/M {moveto} def")
    check("refused: another version's procedures", "another version" in refused(old))
    for title, old, new in (
            ("an operator of its own", b"(GeoUltra) 60 W", b"(GeoUltra) 60 W fill"),
            ("a file operator", b"(GeoUltra) 60 W", b"(/etc/passwd) (r) file"),
            ("a font that is not there", b"/Times-Roman 12 SF", b"/Comic 12 SF"),
            ("a huge picture", b"(GeoUltra) 60 W", b"<00> 0 0 99999 99999 PIC"),
            ("a short picture", b"(GeoUltra) 60 W", b"<00> 0 0 800 800 PIC"),
            ("values left over", b"(GeoUltra) 60 W", b"(GeoUltra) 60 W 1 2"),
            ("too many pages", b"%%Pages: 1", b"%%Pages: 9999"),
            ("a page too few", b"%%Pages: 1", b"%%Pages: 2"),
            ("more after the end", b"%%EOF\n", b"%%EOF\nshowpage\n")):
        check("refused: " + title, bool(refused(SAMPLE.replace(old, new))))
    check("refused: cut off", [n for n in range(600, len(SAMPLE) - 1, 97)
                               if not refused(SAMPLE[:n])], [])
    random.seed(1)
    faults = []
    for n in range(1500):
        data = bytearray(SAMPLE)
        for _i in range(random.randint(1, 4)):
            at = random.randrange(len(data))
            data[at:at + random.randint(0, 3)] = random.choice(
                (b"", b"(", b")", b"\\", b"<", b">", b" ", b"9999999", b"\n", b"/", b"\0",
                 bytes([random.randrange(256)])))
        try:
            psread.convert(bytes(data))
        except psread.CompanionError:
            pass
        except Exception as e:
            faults.append((n, type(e).__name__, str(e)[:60]))
    check("1500 damaged files: a PDF or NotOurs, no fault", faults[:3], [])
    check("substitutes", [psread.substitute(n) for n in (
        "Palatino-BoldItalic", "Bookman-Light", "AvantGarde-DemiOblique", "Helvetica-Narrow",
        "Helvetica-Narrow-Bold", "ZapfChancery-MediumItalic", "Courier", "NewCenturySchlbk-Italic")],
          ["Times-BoldItalic", "Times-Roman", "Helvetica-BoldOblique", "Helvetica", "Helvetica-Bold",
           "Times-Italic", "Courier", "Times-Italic"])


def metrics(temp):
    """psmetrics.py is what mkpsmetrics.py writes."""
    out = os.path.join(temp, "m.py")
    subprocess.run([sys.executable, ROOT / "tools" / "dev" / "mkpsmetrics.py", out], check=True)
    with open(out, encoding="utf-8") as a, open(ROOT / "tools" / "companion" / "psmetrics.py",
                                                encoding="utf-8") as b:
        check("psmetrics.py as mkpsmetrics.py makes it", a.read() == b.read())


# --- against Ghostscript ----------------------------------------------------

def families_doc(temp):
    """A document with every LaserWriter family, plain, bold, italic, both."""
    import psref
    text = b"Wizards jump quickly over the lazy dog, AVA 0123456789 (x) \\ end.\r"
    records = []
    for families in (range(27, 33), range(33, 38)):
        page = psref.ruler(20, 460)
        for family in families:
            for style in (0, 0x40, 0x10, 0x58):         # (the last: bold italic outline)
                page += psref.card(family << 6 | 12, style) + text
        records.append(page)
    out = os.path.join(temp, "families")
    gwtool.save_new(out, "Families", records, None, None, {}, "The Companion's test.")
    return glob.glob(os.path.join(out, "*.cvt"))[0]


def make_ps(temp, name, cvt, options):
    """CVT onto an image, then gwtool ps: the .ps."""
    image = os.path.join(temp, name + ".dnp")
    if not os.path.exists(image):
        for command in (["new", image, "--tracks=16"], ["add", image, cvt]):
            subprocess.run([sys.executable, ROOT / "tools" / "geosdisk.py"] + command,
                           check=True, capture_output=True)
    document = gwtool.documents(gwtool.Image(image))[0][0]
    out = os.path.join(temp, "%s%s.ps" % (name, "".join(options).replace("--", "-")))
    subprocess.run([sys.executable, ROOT / "tools" / "gwtool.py", "ps", image, out, document,
                    "--clock=2026-12-23-10-15"] + list(options), check=True, capture_output=True)
    return out


def pages(path, dpi, temp):
    """[(size, bits as a number)] of Ghostscript's drawing."""
    stem = os.path.join(temp, "page")
    for old in glob.glob(stem + "*.pbm"):
        os.remove(old)
    run = subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-dSAFER", "-dPDFSTOPONERROR",
                          "-sDEVICE=pbmraw", "-r%d" % dpi, "-sOutputFile=" + stem + "%03d.pbm",
                          path], capture_output=True, text=True)
    if run.returncode or "Error" in run.stdout + run.stderr:
        raise RuntimeError("Ghostscript: %s %s" % (run.stdout[-300:], run.stderr[-300:]))
    out = []
    for name in sorted(glob.glob(stem + "*.pbm")):
        with open(name, "rb") as f:
            data = f.read()
        m = re.match(rb"P4\s+(?:#[^\n]*\n\s*)*(\d+)\s+(\d+)\s", data)
        out.append(((int(m[1]), int(m[2])), int.from_bytes(data[m.end():], "big")))
    return out


def pixels(title, ps, pdf, dpi, temp, share):
    """At most SHARE of the inked pixels differ."""
    theirs, ours = pages(ps, dpi, temp), pages(pdf, dpi, temp)
    if [p[0] for p in theirs] != [p[0] for p in ours]:
        check("%s: the pages at %d dpi" % (title, dpi), [p[0] for p in ours],
              [p[0] for p in theirs])
        return
    ink = sum(bin(p[1]).count("1") for p in theirs)
    apart = sum(bin(a[1] ^ b[1]).count("1") for a, b in zip(theirs, ours))
    print("     %s, %d dpi: %d pages, %d inked pixels, %d differ" % (title, dpi, len(ours), ink,
                                                                   apart))
    check("%s: as Ghostscript at %d dpi" % (title, dpi), ink > 0 and apart <= ink * share)


def characters(pdf):
    """[[(x, y)] per page] of the characters but the spaces, in order."""
    xml = subprocess.run(["mutool", "draw", "-q", "-F", "stext", "-o", "-", pdf],
                         capture_output=True, text=True, check=True).stdout
    return [[(float(x), float(y)) for x, y, c in re.findall(
        r'<char [^>]*?x="([-\d.]+)" y="([-\d.]+)"[^>]*? c="([^"]*)"', page) if c != " "]
            for page in xml.split("<page ")[1:]]


def places(title, ps, pdf, temp):
    """Every word starts where it starts in Ghostscript's PDF of the .ps.
    (Ghostscript's writes an outlined word, OW, as a path, not as text.)"""
    reference = os.path.join(temp, "reference.pdf")
    subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-dSAFER", "-sDEVICE=pdfwrite",
                    "-sOutputFile=" + reference, ps], check=True, capture_output=True)
    with open(ps, "rb") as f:
        body = f.read().decode("latin-1").split("\n%%EndSetup\n")[1].split("%%Page: ")[1:]
    theirs, ours = characters(reference), characters(pdf)
    worst, words, wrong = 0.0, 0, []
    for number, (text, a, b) in enumerate(zip(body, theirs, ours), 1):
        starts, kept, n_ours, n_theirs = [], [], 0, 0
        for m in re.finditer(r"\(((?:\\.|[^\\)])*)\) (?:(\d+) (W|OW)|S)", text):
            letters = re.sub(r"\\(.)", r"\1", m[1])
            drawn = len(letters.replace(" ", ""))
            if m[3] != "OW":
                if drawn:
                    starts.append((n_theirs, n_ours))
                n_theirs += drawn
            n_ours += drawn
        if (n_theirs, n_ours) != (len(a), len(b)):
            wrong.append((number, n_theirs, len(a), n_ours, len(b)))
            continue
        words += len(starts)
        worst = max([worst] + [max(abs(a[i][0] - b[j][0]), abs(a[i][1] - b[j][1]))
                               for i, j in starts])
    print("     %s: %d words, farthest %.3f points apart" % (title, words, worst))
    check("%s: all the text is there" % title, (wrong, len(theirs) == len(ours) == len(body)),
          ([], True))
    check("%s: words where Ghostscript has them" % title, words > 0 and worst <= 0.05)


def against_ghostscript(temp):
    import psref
    psref.OUT = os.path.join(temp, "ref")
    if not glob.glob(str(ROOT / "build" / "fonts" / "*.cvt")):
        print("note: no build/fonts (make fonts): the GU fonts are drawn in the system font")
    documents = []
    for name, german in (("features", False), ("german", True)):
        kept = os.path.join(temp, name + ".cvt")    # (features_doc's file is one for both)
        shutil.copy(psref.features_doc(german=german), kept)
        documents.append((name, kept, ["--de"] if german else []))
    documents.append(("families", families_doc(temp), []))
    manual = localcfg.get("GEOUTOOLS_MANUAL", os.path.join(localcfg.GEOUTOOLS, "docs",
                                                           "geowrite-manual-en.cvt"))
    if os.path.isfile(manual):
        documents.append(("manual", manual, []))
    else:
        print("skipped: GeoUTools' manual (GEOUTOOLS_MANUAL not there)")
    mupdf = bool(shutil.which("mutool"))
    if not mupdf:
        print("skipped: the words' places (no mutool)")
    for name, cvt, language in documents:
        for look in ([], ["--bitmap"]):
            for paper in ([], ["--letter"]):
                if paper and name == "families":
                    continue
                ps = make_ps(temp, name, cvt, look + paper + language)
                title = "%s%s%s" % (name, " bitmap" if look else "", " letter" if paper else "")
                with open(ps, "rb") as f:
                    result = psread.convert(f.read())
                pdf = ps[:-3] + ".pdf"
                with open(pdf, "wb") as f:
                    f.write(result.pdf)
                exact = bool(look) or name == "manual"      # (the manual: bitmap fonts only)
                if exact:
                    for dpi in (80, 160):
                        pixels(title, ps, pdf, dpi, temp, 0)
                elif name != "families":
                    pixels(title, ps, pdf, 80, temp, 0.005)
                    pixels(title, ps, pdf, 160, temp, 0.005)
                else:                                       # (substitutes: other shapes)
                    check("families: substitutes named", sorted({a.split("-")[0] for a, _u in
                                                                 result.substituted}),
                          ["AvantGarde", "Bookman", "Helvetica", "NewCenturySchlbk", "Palatino",
                           "ZapfChancery"])
                    check("families: pages", len(pages(pdf, 40, temp)), 2)
                if mupdf and not look:
                    places(title, ps, pdf, temp)


if __name__ == "__main__":
    refusals()
    if shutil.which("gs"):
        with tempfile.TemporaryDirectory() as temp:
            metrics(temp)
            against_ghostscript(temp)
    else:
        print("skipped: the comparison with Ghostscript (no gs)")
    finish()
