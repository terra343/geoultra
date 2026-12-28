"""The Companion's PDFs straight from a disk image (documents.py): images made
here with GeoUltra's own tools (D64, D81, DNP with folders), a geoWrite
document and a geoPaint picture. With Ghostscript (skipped without) the
picture's page is compared dot for dot with gptool's own export, and the
document's text is read back. Files that are no image, damaged ones and random
bytes must end in BadImage, never in the end of the program.

Usage: tests/companion/test_documents.py   (or make test-companion)
"""
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile

from fakes import ROOT, check, finish
from companion import documents, psread

import gptool                                           # noqa: E402
import gwps                                             # noqa: E402
import gwtool                                           # noqa: E402

TOOL = str(ROOT / "tools" / "geosdisk.py")


def geosdisk(*args):
    subprocess.run([sys.executable, TOOL, *args], check=True, capture_output=True)


def picture():
    """A geoPaint file with every colour and a pattern that tells left from
    right and up from down."""
    bits = [[bytes((c * 7 + r * 3 + y) & 255 for y in range(8)) for c in range(gptool.CARDS)]
            for r in range(gptool.ROWS)]
    colours = [[(c + r) % 16 << 4 | (c * 5 + 1) % 16 for c in range(gptool.CARDS)]
               for r in range(gptool.ROWS)]
    return gptool.make("Colours", gptool.records_of(bits, colours), "", True)


def image(temp, kind):
    path = os.path.join(temp, "disk." + kind)
    text = os.path.join(temp, "letter.md")
    open(text, "w").write("# A letter\n\nThe quick brown fox.\n\nSecond paragraph.\n")
    files = os.path.join(temp, "files-" + kind)
    os.makedirs(files, exist_ok=True)
    subprocess.run([sys.executable, str(ROOT / "tools" / "gwtool.py"), "frommd", text, files, "Dear all"],
                   check=True, capture_output=True)
    gwtool.output([picture()], files)
    cvts = [os.path.join(files, f) for f in sorted(os.listdir(files)) if f.lower().endswith(".cvt")]
    if os.path.exists(path):
        os.unlink(path)
    geosdisk("new", path, "--name=Documents")
    geosdisk("add", path, *cvts)
    return path


def error(work, *args):
    try:
        work(*args)
    except documents.BadImage:
        return "BadImage"
    return ""


def pdfs(temp, kind):
    t = kind + ": "
    path = image(temp, kind)
    before = open(path, "rb").read()
    disk = documents.Disk(path)
    check(t + "its documents", [(d.name, d.kind, d.pages) for d in disk.documents],
          [("Colours", "paint", 1), ("Dear all", "write", 1)])
    paint, write = disk.documents
    for paper in documents.PAPERS:
        check(t + paper + ": both are PDFs", [disk.pdf(d, paper)[0][:5] for d in disk.documents], [b"%PDF-"] * 2)
    check(t + "the image is not changed", open(path, "rb").read() == before)
    if kind != "d81" or not shutil.which("gs"):
        return
    try:
        from PIL import Image, ImageChops
    except ImportError:
        print("skipped: the comparison (no Pillow)")
        return
    out, want = os.path.join(temp, "p.png"), os.path.join(temp, "want.png")
    for document, name in ((paint, "p.pdf"), (write, "w.pdf")):
        open(os.path.join(temp, name), "wb").write(disk.pdf(document, "letter")[0])
    subprocess.run(["gs", "-q", "-dSAFER", "-dBATCH", "-dNOPAUSE", "-sDEVICE=png16m", "-r80", "-o", out,
                    os.path.join(temp, "p.pdf")], check=True, capture_output=True)
    gptool.export(paint.file, want)
    page, wanted = Image.open(out).convert("RGB"), Image.open(want).convert("RGB")
    left, top = (page.width - 640) // 2, round(documents.EDGE * 80 / 72)
    check("the picture dot for dot, in its colours", ImageChops.difference(
        page.crop((left, top, left + 640, top + 720)), wanted).getbbox(), None)
    r = subprocess.run(["gs", "-q", "-dSAFER", "-dBATCH", "-dNOPAUSE", "-sDEVICE=txtwrite", "-o", "-",
                        os.path.join(temp, "w.pdf")], check=True, capture_output=True, text=True)
    check("the document's text", "quickbrownfox" in "".join(r.stdout.split()))


def folders(temp):
    """Folders of a DNP: the name has them, the file name not."""
    path = image(temp, "dnp")
    geosdisk("mkdir", path, "Letters")
    files = os.path.join(temp, "files-dnp")
    geosdisk("add", path, os.path.join(files, sorted(os.listdir(files))[0]), "--folder=Letters")
    names = [d.name for d in documents.Disk(path).documents]
    check("a document in a folder", [n for n in names if "/" in n] != [], True)


def system_font_record():
    import mkfont
    import system9
    return mkfont.build(system9)


class FontFile:
    """A font file made here: the system font's letters under another name."""

    def __init__(self, name, family, size):
        self.name, self.records = name, [None] * size + [system_font_record()]
        self.header = bytearray(256)
        self.header[0x80] = family


def smooth(temp):
    """Smooth letters: the printer's font of each text font, every word
    where the dots have it, fonts for symbols and pictures left in dots."""
    check("smooth: fonts by name", [gwps.smooth_font(n) for n in ("California", "ROMA", "LeConte", "University_GE")],
          [(28, False, False, False), (27, False, False, False), (28, True, False, False), (28, False, False, True)])
    check("smooth: these stay in dots", [gwps.smooth_font(n) for n in ("Evans", "Dwinelle", "University_FR", "Romana")],
          [None] * 4)

    def word(family, size, style, text):
        fid = family << 6 | size
        return bytes([gwps.ESC_NEWCARDSET, fid & 255, fid >> 8, style]) + text
    page = (word(0, 9, 0, b"The quick ") + word(1, 10, gwps.BOLD, b"brown {fox ") + word(2, 12, 0, b"jumps\r") + b"\0")
    got = []
    for on in (False, True):
        path = os.path.join(temp, "smooth.ps")
        fonts = gwps.Fonts([FontFile("Roma_GE", 1, 10), FontFile("Evans", 2, 12)])
        gwps.write(path, [page], None, None, {}, fonts, smooth=on)
        with open(path, "rb") as f:
            data = f.read()
        check("smooth %s: a PDF" % on, psread.convert(data).pdf[:5], b"%PDF-")
        got.append(data.decode("latin-1").split("%%Page: 1 1")[1])
    check("smooth: the fonts of the page", re.findall(r"/([A-Z]\S+) \d+ SG|/(\S+) \d+ SF", got[1]),
          [("", "Helvetica"), ("Times-Bold", ""), ("", "G2_12_0")])
    dots = {t: int(x) for x, t in re.findall(r"(\d+) \d+ M \((\S+)", got[0])}
    text = {t: int(x) for x, t in re.findall(r"(\d+) \d+ M \((\S+?)\)", got[1])}
    check("smooth: words where the dots have them", [text["The"], text["brown"]], [dots["The"], dots["brown"]])
    # a word's stretched width: the bitmap's, to the next word
    f = gwps.system_font()
    check("smooth: a word's width", "(quick) %d W" % sum(f.real(c, 0) for c in b"quick") in got[1])


def names():
    doc = documents.Document("Letters/A: b/c", "write", 1, None)
    check("a file name every system takes", documents.file_name(doc), "c.pdf")
    doc.name = 'What? "Yes"*\x01'
    check("signs that Windows refuses", documents.file_name(doc), "What_ _Yes___.pdf")
    doc.name = " .. "
    check("nothing left of it", documents.file_name(doc), "document.pdf")


def entry(data, name):
    """Where NAME's directory entry is in a D64's directory."""
    base = sum(21 for _ in range(17)) * 256
    return data.index(name.encode() + b"\xa0", base) - 3


def one_bad(temp):
    """A file that cannot be read does not keep the others back; one with a
    "/" in its name keeps it all; blocks shared by many files: refused, soon."""
    good = open(image(temp, "d64"), "rb").read()
    path = os.path.join(temp, "one.d64")
    data = bytearray(good)
    at = entry(data, "Colours")
    data[at + 1], data[at + 2] = 99, 99
    open(path, "wb").write(data)
    disk = documents.Disk(path)
    check("one file not readable: the other is there", ([d.name for d in disk.documents], disk.unread),
          (["Dear all"], ["Colours"]))
    check("and becomes a PDF", disk.pdf(disk.documents[0])[0][:5], b"%PDF-")
    data = bytearray(good)
    at = entry(data, "Dear all")
    data[at + 3:at + 11] = b"No 1/2 x"
    open(path, "wb").write(data)
    found = [d for d in documents.Disk(path).documents if d.kind == documents.WRITE]
    check("a name with a slash", [documents.file_name(d) for d in found], ["No 1_2 x.pdf"])
    image_ = documents._Image(path)
    image_.left = 0
    check("the same blocks again and again: refused", error(image_.gfile, bytes(good[entry(good, "Dear all"):][:30])),
          "BadImage")


def damaged(temp):
    path = os.path.join(temp, "bad.d81")
    for title, data in (("empty", b""), ("a text", b"hello"), ("a size of no image", bytes(1000))):
        open(path, "wb").write(data)
        check("refused: " + title, error(documents.Disk, path), "BadImage")
    check("refused: no such file", error(documents.Disk, path + "x"), "BadImage")
    good = open(image(temp, "d64"), "rb").read()
    dice, others = random.Random(5), []
    for n in range(60):
        data = bytearray(good)
        if n % 6 == 0:
            data = bytearray(dice.randbytes(len(good)))
        for _ in range(40):
            data[dice.randrange(len(data))] = dice.randrange(256)
        for _ in range(4):              # (the directory and the files' first blocks)
            data[(18 - 1) * 21 * 256 + dice.randrange(19 * 256)] = dice.randrange(256)
        open(path, "wb").write(data)
        try:
            disk = documents.Disk(path)
            for d in disk.documents:
                disk.pdf(d)
        except documents.BadImage:
            pass
        except psread.CompanionError:
            pass
        except BaseException as e:      # noqa: B902 (SystemExit too)
            others.append(repr(e))
    check("60 damaged images: no other error", others, [])


if __name__ == "__main__":
    names()
    with tempfile.TemporaryDirectory() as temp:
        for kind in ("d64", "d81"):
            pdfs(temp, kind)
        folders(temp)
        smooth(temp)
        one_bad(temp)
        damaged(temp)
    finish()
