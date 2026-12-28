"""geoWrite documents and geoPaint pictures from a disk image (D64, D71, D81,
DNP) as PDFs, without GEOS (docs/design/COMPANION.md). The image is only read.

A geoWrite document goes the way of tools/gwtool.py ps: GeoUltra's own
PostScript, then psread.py's PDF. A geoPaint picture (tools/gptool.py) is one
page, in its colours: 640 x 720 dots at 80 a point inch, made a little smaller
where the paper is not wide enough. Own code.
"""
import os
import tempfile
from dataclasses import dataclass

import gptool
import gwtool
import mkappsdnp

from . import psread
from .errors import CompanionError
from .i18n import _

WRITE, PAINT = "write", "paint"
MAX_IMAGE = 17 << 20                    # (a DNP has at most 255 tracks of 64 KB)
PAPERS = {"a4": (595.28, 841.89), "letter": (612.0, 792.0)}
EDGE = 18                               # points of paper left white at least


class BadImage(CompanionError):
    """Not a disk image, or a damaged one."""


@dataclass
class Document:
    name: str                           # with its folders: "Letters/Dear all"
    kind: str                           # WRITE, PAINT
    pages: int
    file: object                        # (mkappsdnp.GeoFile)


class Image(gwtool.Image):
    """An image that may be damaged: a file that cannot be read is empty (its
    name in `unread`), and blocks that belong to many files at once do not
    keep it reading for hours: `left` counts down."""

    def __init__(self, path):
        self.unread = []
        super().__init__(path)
        self.start()

    def start(self):
        self.left = 4 * (len(self.data) // 256)     # (a sound image: each block twice at most)

    def chain(self, t, s):
        blocks = super().chain(t, s)
        self.left -= len(blocks)
        if self.left < 0:
            raise BadImage("the same blocks in many files")
        return blocks

    def gfile(self, en):
        try:
            return super().gfile(en)
        except BadImage:
            raise
        except (SystemExit, Exception):
            empty = mkappsdnp.GeoFile(bytes(en), None, None, None)
            if empty.name not in self.unread:
                self.unread.append(empty.name)
            return empty


class Disk:
    """The documents of the image PATH. The tools under it end the program
    (SystemExit) or stumble over a damaged image: both are BadImage here."""

    def __init__(self, path):
        self.path = path
        bad = BadImage(_("{file} is no disk image the Companion can read (D64, D71, D81 or DNP), "
                         "or it is damaged.").format(file=os.path.basename(path)))
        try:
            if os.path.getsize(path) > MAX_IMAGE or not os.path.getsize(path):
                raise bad
            self.image = Image(path)
            self.write = dict(gwtool.documents(self.image))
            found = [Document(n, WRITE, len(gwtool.pages(f)), f) for n, f in self.write.items()]
            found += [Document(n, PAINT, 1, f) for n, f in gptool.pictures(self.image)]
        except OSError as e:
            raise BadImage(str(e)) from e
        except (SystemExit, Exception) as e:
            raise bad from e
        self.documents = sorted(found, key=lambda d: (d.name.lower(), d.kind))
        self.unread = list(self.image.unread)

    def pdf(self, document, paper="a4", real=True, smooth=False):
        """The PDF of DOCUMENT, and what to tell about it. SMOOTH: a printer's
        letters for GEOS's text fonts (gwps.SMOOTH), words and lines stay."""
        self.image.start()
        try:
            if document.kind == PAINT:
                return picture(document, paper), []
            return self._text(document, paper, real, smooth)
        except CompanionError:
            raise
        except (SystemExit, Exception) as e:
            raise BadImage(_("{name} cannot be read: the document is damaged.")
                           .format(name=document.name)) from e

    def _text(self, document, paper, real, smooth):
        handle, path = tempfile.mkstemp(suffix=".ps")
        os.close(handle)
        try:
            _count, missing = gwtool.postscript(self.image, self.write, [document.name], path,
                                                lambda text: None, paper=paper, real=real, smooth=smooth)
            with open(path, "rb") as f:
                result = psread.convert(f.read())
        finally:
            os.unlink(path)
        notes = [_("{name}: the PDF has {used} in place of {asked}; lines and "
                   "words are where they were, the letters look different.")
                 .format(name=document.name, used=used, asked=asked)
                 for asked, used in result.substituted]
        if missing:
            notes.append(_("{name}: a font is not on the disk; its text has the system font.")
                         .format(name=document.name))
        return result.pdf, notes


def pdf_of(path, file, paper="a4"):
    """The PDF of one GeoFile of the image PATH, and what to tell about it."""
    disk = Disk.__new__(Disk)
    disk.path = path
    disk.image = Image(path)                    # (the document's fonts are there)
    kind = WRITE if gwtool.version(file) else PAINT
    disk.write = {file.name: file}
    return disk.pdf(Document(file.name, kind, 1, file), paper)


def self_test():
    """Raises when a part the documents need is not in the standalone program."""
    import gwps
    gwps.system_font()


def picture(document, paper="a4"):
    """The PDF of a geoPaint picture."""
    bits, colours = gptool.cards_of(document.file)
    rows = bytearray()                  # a palette picture, 4 bits a dot
    for cards, inks in zip(bits, colours):
        for y in range(8):
            for card, colour in zip(cards, inks):
                ink, ground, byte = colour >> 4, colour & 15, card[y]
                for pair in (byte >> 6, byte >> 4, byte >> 2, byte):
                    rows.append((ink if pair & 2 else ground) << 4 | (ink if pair & 1 else ground))
    width, height = PAPERS[paper]
    scale = min(0.9, (width - 2 * EDGE) / gptool.W, (height - 2 * EDGE) / gptool.H)
    w, h = gptool.W * scale, gptool.H * scale
    pdf = psread.Pdf()
    root, tree = pdf.reserve(), pdf.reserve()
    info = pdf.add(b"<< /Title <feff" + document.name.encode("utf-16-be").hex().encode()
                   + b"> /Producer (GeoUltra Companion) >>")
    image = pdf.stream(bytes(rows), " /Type /XObject /Subtype /Image /Width %d /Height %d "
                       "/BitsPerComponent 4 /ColorSpace [/Indexed /DeviceRGB 15 <%s>]"
                       % (gptool.W, gptool.H, bytes(v for c in gptool.PALETTE for v in c).hex()))
    content = pdf.stream(b"q %.2f 0 0 %.2f %.2f %.2f cm /P Do Q\n"
                         % (w, h, (width - w) / 2, height - EDGE - h))
    page = pdf.add("<< /Type /Page /Parent %d 0 R /MediaBox [0 0 %s %s] /Resources << /ProcSet "
                   "[/PDF /ImageI] /XObject << /P %d 0 R >> >> /Contents %d 0 R >>"
                   % (tree, width, height, image, content))
    pdf.set(root, "<< /Type /Catalog /Pages %d 0 R >>" % tree)
    pdf.set(tree, "<< /Type /Pages /Count 1 /Kids [%d 0 R] >>" % page)
    return pdf.bytes(root, info)


def file_name(document):
    """A name for DOCUMENT's PDF that every system takes."""
    # (a GEOS name may have a "/" itself; without the file: the last part)
    name = document.file.name if document.file else document.name.rpartition("/")[2]
    name = "".join(c if c.isprintable() and c not in '\\/:*?"<>|' else "_" for c in name)
    return (name.strip(" .") or "document") + ".pdf"
