"""What a file of a disk image looks like, for the file browser: text of
geoWrite documents and text scraps, pictures of geoPaint, photo scraps, photo
albums and fonts; and the same saved as a file other programs read ("Save as").
No tkinter here. Own code; the formats as in docs/reference/GEOS_REFERENCE.md,
photo albums from looking at albums made with GEOS's Photo Manager.
"""
import os
from dataclasses import dataclass, field

import gptool
import gwdocx
import gwps
import gwtool

from . import documents
from .errors import CompanionError
from .i18n import _

CLASS = slice(0x4D, 0x5D)               # in a header block
SAMPLE = ("ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz", "0123456789 !\"$%&/()=?+-*,.;:@[\\]{|}~")
MARGIN = 4                              # dots round a font's sample
MOST_CARDS, MOST_LINES = 80, 720        # of a picture: a geoPaint page
FONT, NAME_ROOM = 8, 17                 # GEOS file type; an album's names, each


class Unreadable(CompanionError):
    """The file is damaged, or not what its class says."""


@dataclass
class Picture:
    name: str
    width: int
    height: int
    rgb: bytes                          # 3 bytes a dot

    def ppm(self):
        return b"P6 %d %d 255\n" % (self.width, self.height) + self.rgb


@dataclass
class View:
    text: str = None
    pictures: list = field(default_factory=list)
    formats: list = field(default_factory=list)     # what save() can make: "pdf", ...


def class_of(file):
    return bytes(file.header[CLASS]).split(b"\0")[0].decode("latin1") if file.header else ""


def records(file):
    return [r for r in file.records or [] if r not in (None, "end")]


def view(file):
    """The View of a GeoFile, or None when the Companion has none for it."""
    kind = class_of(file).lower()
    try:
        if gwtool.version(file):
            return View(text=document_text(file), formats=["pdf", "docx", "md", "txt"])
        if kind.startswith("paint image") and file.records is not None:
            return View(pictures=[painting(file)], formats=["png", "pdf"])
        if kind.startswith("photo scrap"):
            return View(pictures=[scrap(whole(file), file.name)], formats=["png"])
        if kind.startswith("photo album") and file.records is not None:
            return View(pictures=album(file), formats=["png"])
        if kind.startswith(("text  scrap", "text scrap")):
            return View(text=scrap_text(whole(file)), formats=["txt"])
        if kind.startswith("text album") and file.records is not None:
            return View(text="\n\n".join(scrap_text(r) for r in records(file)), formats=["txt"])
        if file.header and file.entry[0x16] == FONT and file.records is not None:
            return View(pictures=font(file), formats=["png"])
    except CompanionError:
        raise
    except (SystemExit, Exception) as e:
        raise Unreadable(_("{name} cannot be shown: the file is damaged.").format(name=file.name)) from e
    return None


def whole(file):
    """A scrap's data: a sequential file, or the first record."""
    return file.data if file.data is not None else records(file)[0]


# --- text -----------------------------------------------------------------------

def plain(record):
    """A geoWrite page's or scrap's text without its formatting."""
    out = []
    for token in gwps.tokens(record):
        if token[0] == "c":
            out.append(chr(token[1]))
        elif token[0] == "pic":
            out.append("[" + _("picture") + "]")
        else:
            out.append({"tab": "\t", "cr": "\n", "pb": "\n"}.get(token[0], ""))
    return "".join(out)


def document_text(file):
    pages = gwtool.to_v2(file.name, file, lambda text: None)[0]
    return "\n".join(plain(page).rstrip("\n") for page in pages)


def scrap_text(data):
    """A text scrap: its length first, then text as in geoWrite."""
    length = data[0] | data[1] << 8
    return plain(data[2:2 + length])


# --- pictures -------------------------------------------------------------------

def unpack(data, at, size):
    """SIZE bytes of a GEOS compacted bitmap from AT (HG2G: 1-127 repeat a
    byte, 129-219 bytes as they are, 221-255 a group several times).
    Returns them and where the stream went on. A short stream: zeros."""
    out = bytearray()

    def packet(at, left):
        """One packet that is not a group."""
        count = data[at]
        if count < 128:
            out.extend(data[at + 1:at + 2] * min(count, left))
            return at + 2
        out.extend(data[at + 1:at + 1 + min(count - 128, left)])
        return at + 1 + count - 128
    while len(out) < size and at < len(data):
        if data[at] <= 220:
            at = packet(at, size - len(out))
            continue
        end, times = at + 2 + data[at] - 220, data[at + 1] if at + 1 < len(data) else 0
        for _n in range(times):
            inner = at + 2
            while inner < min(end, len(data)) and data[inner] <= 220 and len(out) < size:
                inner = packet(inner, size - len(out))
        at = end
    return bytes(out).ljust(size, b"\0"), at


def coloured(cards, height, dots, colours):
    """The RGB of a bitmap (rows of bytes) with a colour byte a card."""
    pairs = {c: tuple(bytes(gptool.PALETTE[n]) for n in (c & 15, c >> 4)) for c in set(colours)}
    out = bytearray()
    for y in range(height):
        for x in range(cards):
            pair, byte = pairs[colours[y // 8 * cards + x]], dots[y * cards + x]
            for bit in (128, 64, 32, 16, 8, 4, 2, 1):
                out += pair[1 if byte & bit else 0]
    return bytes(out)


def scrap(data, name):
    """A photo scrap: cards wide, height, the compacted bitmap; from V1.1 on
    the cards' colours after it, compacted too."""
    cards, height = data[0], data[1] | data[2] << 8
    if not 0 < cards <= MOST_CARDS or not 0 < height <= MOST_LINES:
        raise ValueError("size")
    dots, at = unpack(data, 3, cards * height)
    count = cards * ((height + 7) // 8)
    colours = unpack(data, at, count)[0] if at < len(data) else bytes([gptool.BLANK_COLOUR]) * count
    return Picture(name, 8 * cards, height, coloured(cards, height, dots, colours))


def album(file):
    """The pictures of a photo album; from V2 on its last record has their
    names: how many, then 17 bytes each."""
    recs, names = records(file), []
    if class_of(file)[13:14] >= "2" and recs:
        table = recs.pop()
        names = [table[1 + n * NAME_ROOM:1 + (n + 1) * NAME_ROOM].split(b"\0")[0].decode("latin1").strip()
                 for n in range(table[0])]
    out = []
    for n, rec in enumerate(recs):
        try:
            out.append(scrap(rec, names[n] if n < len(names) else ""))
        except (ValueError, IndexError):        # (one damaged picture: the others are shown)
            continue
    if not out:
        raise ValueError("no picture")
    return out


def painting(file):
    bits, colours = gptool.cards_of(file)
    dots = b"".join(bytes(card[y] for card in row) for row in bits for y in range(8))
    return Picture(file.name, gptool.W, gptool.H, coloured(gptool.CARDS, gptool.H, dots,
                                                         bytes(c for row in colours for c in row)))


def font(file):
    """A picture with all signs for each size of a font."""
    out = []
    for size, rec in enumerate(file.records):
        if rec in (None, "end") or len(rec) < 8:
            continue
        f = gwps.Font(rec)
        width = max(sum(f.width(ord(c)) for c in line) for line in SAMPLE) + 2 * MARGIN
        rows = [bytearray(b"\xff" * 3 * width) for _n in range(MARGIN)]
        for line in SAMPLE:
            for y in range(f.height):
                row, x = bytearray(b"\xff" * 3 * width), MARGIN
                for c in line:
                    for col in range(f.width(ord(c))):
                        if f.bit(ord(c), y, col):
                            row[3 * (x + col):3 * (x + col) + 3] = b"\0\0\0"
                    x += f.width(ord(c))
                rows.append(row)
            rows += [bytearray(b"\xff" * 3 * width) for _n in range(MARGIN)]
        out.append(Picture(_("{n} points").format(n=size), width, len(rows), b"".join(rows)))
    if not out:
        raise ValueError("no size")
    return out


# --- saved for other programs ------------------------------------------------------

def save(image, file, kind, path, picture=None):
    """FILE (of the disk image IMAGE, for its fonts) as PATH. KIND: "pdf",
    "docx", "md", "txt", "png" (PICTURE of its view). Returns what to tell."""
    notes, part = [], path + ".part"
    try:
        if kind == "png":
            rows = [picture.rgb[y * 3 * picture.width:(y + 1) * 3 * picture.width] for y in range(picture.height)]
            data = png(picture.width, picture.height, rows)
        elif kind == "txt":
            data = (view(file).text.replace("\n", os.linesep)).encode("utf-8")
        elif kind == "pdf":
            data, notes = documents.pdf_of(image.path, file)
        else:
            return convert(image, file, kind, path)
        with open(part, "wb") as f:
            f.write(data)
        os.replace(part, path)
    except OSError as e:
        raise CompanionError(str(e)) from e
    return notes


def pictures_folder(path):
    """Where a Markdown text's pictures go (tools/gwmd.py, write)."""
    return os.path.splitext(path)[0] + "_files"


def png(width, height, rows):
    """A PNG of RGB rows."""
    import struct
    import zlib

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(b"".join(b"\0" + r for r in rows), 9)) + chunk(b"IEND", b""))


def convert(image, file, kind, path):
    """A geoWrite document as Word or Markdown, as tools/gwtool.py does it.
    Markdown puts the pictures in files beside it."""
    warnings = []
    try:
        parts = [gwtool.to_v2(file.name, file, warnings.append)]
        recs = gwtool.build("out", parts, warnings.append).records
        recs = recs + [None] * (gwtool.PIC_LAST + 1 - len(recs))
        pages = [r for r in recs[:gwtool.PAGES] if r]
        pics = {r: recs[r] for r in range(gwtool.PIC_FIRST, gwtool.PIC_LAST + 1) if recs[r]}
        head, foot = recs[gwtool.HEADER_REC], recs[gwtool.FOOTER_REC]
        if kind == "docx":
            fonts = {f.header[0x80] | f.header[0x81] << 8: f.name
                     for f in gwtool.font_files(documents.Image(image.path), gwtool.fonts_of(parts))}
            gwdocx.write(path, pages, head, foot, pics, fonts)
        else:
            import gwmd
            gwmd.write(path, pages, head, foot, pics, title=file.name)
    except OSError as e:
        raise CompanionError(str(e)) from e
    except (SystemExit, Exception) as e:
        raise Unreadable(_("{name} cannot be converted: the document is damaged.").format(name=file.name)) from e
    return warnings
