"""PDF from GeoUltra's own PostScript (GU PostScript and tools/gwps.py,
which write the same bytes), without Ghostscript.

This is a reader of exactly that PostScript, not a PostScript interpreter:
the document's frame and the prolog's procedures are compared with
gwps.PROLOG (the writer's own list), the bitmap fonts are read glyph by
glyph, and each page is run on a small stack machine that knows only the
operators gwps writes. Anything else raises NotOurs, and no PDF is made.

What each procedure draws follows its definition in gwps.PROLOG; the PDF
(ISO 32000-1: Type 3 fonts, image masks, the text operators) is written
by this module itself. Own code.

Real fonts (not embedded): Times, Helvetica, Courier, Symbol and Zapf
Dingbats are PDF's own base 14 fonts. The other families are drawn with
the nearest of those (SUBSTITUTES); every word still has its place and
width, only the letters' shapes differ.
"""
import re
import zlib
from dataclasses import dataclass

import gwps

from . import psmetrics
from .errors import CompanionError
from .i18n import _

MAX_SIZE = 64 << 20                     # of a .ps file
MAX_DIM = 8192                          # of a glyph or picture, in dots
MAX_PAGES = 2000

# The standard 35 fonts' families that PDF does not bring: (the family, the
# base 14 family used for it). Bold and italic are kept; "Demi" is bold.
SUBSTITUTES = (("Helvetica-Narrow", "Helvetica"), ("AvantGarde", "Helvetica"),
               ("Bookman", "Times"), ("NewCenturySchlbk", "Times"), ("Palatino", "Times"),
               ("ZapfChancery", "Times"))
STANDARD = sorted({n for names in gwps.PS_FONTS.values() for n in names})
# For the text a PDF reader copies out of a bitmap font.
GLYPH_TEXT = {"section": "§", "Adieresis": "Ä", "Odieresis": "Ö", "Udieresis": "Ü",
              "adieresis": "ä", "odieresis": "ö", "udieresis": "ü", "germandbls": "ß"}


class NotOurs(CompanionError):
    """Not GeoUltra's own PostScript, or a damaged file of it."""


def not_ours(what=""):
    return NotOurs(_("This is not GeoUltra's own PostScript, or the file is damaged ({detail}). "
                     "No PDF was made.").format(detail=what or "?"))


@dataclass
class Result:
    pdf: bytes
    pages: int
    substituted: list                   # [(font asked for, font used)]


@dataclass
class Glyph:
    width: int                          # of the image
    advance: int
    base: int
    height: int
    bits: bytes


def is_geoultra(data):
    """Does the head of DATA say GeoUltra wrote it?"""
    head = data[:600]
    return head.startswith(b"%!PS-Adobe") and b"\n%%Creator: GeoUltra gwtool ps\n" in head


# --- reading ---------------------------------------------------------------

_VECTOR = re.compile(r"/([A-Z]{2,3})V \[(\d{1,3} /[A-Za-z]+(?: \d{1,3} /[A-Za-z]+)*)\] def")
_T3 = re.compile(r"/(G\d{1,4}_\d{1,2}_\d{1,3}) (\d{1,3}) T3")
_G = re.compile(r"(\d{1,3}) (\d{1,4}) (\d{1,4}) (\d{1,4}) (\d{1,4}) <([0-9a-f]*)> G")
_PAGE_SIZE = re.compile(r"<< /PageSize \[(\d{1,5}\.\d\d) (\d{1,5}\.\d\d)\] >> setpagedevice")
_PLACE = re.compile(r"gsave (-?\d{1,5}\.\d\d) (-?\d{1,5}\.\d\d) translate 0\.9 -0\.9 scale")


class _Lines:
    def __init__(self, data):
        self.lines = data.decode("latin-1").split("\n")
        self.at = 0

    def next(self):
        if self.at >= len(self.lines):
            raise not_ours("ends early")
        self.at += 1
        return self.lines[self.at - 1]

    def expect(self, text):
        if self.next() != text:
            raise not_ours("line %d" % self.at)

    def match(self, pattern, line=None):
        m = pattern.fullmatch(self.next() if line is None else line)
        if not m:
            raise not_ours("line %d" % self.at)
        return m


def _bits(hexes, width, height):
    """An image mask's rows; exactly the bytes its size needs."""
    if width > MAX_DIM or height > MAX_DIM or len(hexes) != (width + 7) // 8 * height * 2:
        raise not_ours("image size")
    return bytes.fromhex(hexes)


def _read_prolog(src):
    """The procedures (they must be gwps's own), the national vectors and
    the Type 3 fonts."""
    src.expect("%%BeginProlog")
    procs = [line for line in gwps.PROLOG if not _VECTOR.fullmatch(line)]
    for line in procs:
        src.expect(line)
    vectors, fonts = {}, {}
    while True:
        line = src.next()
        if line == "%%EndProlog":
            return vectors, fonts
        m = _VECTOR.fullmatch(line)
        if m and not fonts:
            words = m.group(2).split()
            vectors[m.group(1) + "V"] = {int(c): g[1:] for c, g in zip(words[::2], words[1::2])}
            continue
        name = src.match(_T3, line).group(1)
        glyphs = fonts[name] = {}
        while True:
            line = src.next()
            if line == "T3E":
                break
            m = src.match(_G, line)
            code, width, advance, base, height = (int(v) for v in m.groups()[:5])
            if code > 255 or max(advance, base) > MAX_DIM:
                raise not_ours("glyph")
            glyphs[code] = Glyph(width, advance, base, height, _bits(m.group(6), width, height))


_TOKEN = re.compile(r"\s*(?:\((?P<str>(?:\\[()\\]|[^()\\])*)\)|<(?P<hex>[0-9a-f]*)>"
                    r"|/(?P<name>[A-Za-z0-9_-]+)|(?P<num>-?\d{1,7}(?![\w.]))"
                    r"|(?P<op>[A-Za-z]+))(?=\s|$|[(<])")


class _Name(str):
    """A /name on the stack (a string of text is bytes, a picture _Hex)."""


class _Hex(str):
    pass


def _tokens(text):
    at, end = 0, len(text.rstrip())
    while at < end:
        m = _TOKEN.match(text, at)
        if not m:
            raise not_ours("page content")
        at = m.end()
        kind = m.lastgroup
        value = m.group(kind)
        if kind == "str":
            yield "value", re.sub(r"\\(.)", r"\1", value).encode("latin-1")
        elif kind == "num":
            yield "value", int(value)
        elif kind == "hex":
            yield "value", _Hex(value)
        elif kind == "name":
            yield "value", _Name(value)
        else:
            yield "op", value


# --- writing the PDF -------------------------------------------------------

def _num(value):
    text = "%.4f" % value
    return text.rstrip("0").rstrip(".") if "." in text else text


def _string(data):
    return b"(" + re.sub(rb"([()\\\r])", lambda m: b"\\r" if m.group(1) == b"\r"
                         else b"\\" + m.group(1), data) + b")"


class Pdf:
    """A PDF file's objects (also documents.py's)."""

    def __init__(self):
        self.objects = []

    def reserve(self):
        self.objects.append(b"")
        return len(self.objects)

    def set(self, number, body):
        self.objects[number - 1] = body if isinstance(body, bytes) else body.encode("latin-1")

    def add(self, body):
        number = self.reserve()
        self.set(number, body)
        return number

    def stream(self, data, extra=""):
        data = zlib.compress(data, 9)
        return self.add(("<< /Length %d /Filter /FlateDecode%s >>\nstream\n"
                         % (len(data), extra)).encode("latin-1") + data + b"\nendstream")

    def bytes(self, root, info):
        out = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
        places = []
        for number, body in enumerate(self.objects, 1):
            places.append(len(out))
            out += b"%d 0 obj\n" % number + body + b"\nendobj\n"
        xref = len(out)
        out += b"xref\n0 %d\n0000000000 65535 f \n" % (len(places) + 1)
        out += b"".join(b"%010d 00000 n \n" % p for p in places)
        out += (b"trailer\n<< /Size %d /Root %d 0 R /Info %d 0 R >>\nstartxref\n%d\n%%%%EOF\n"
                % (len(places) + 1, root, info, xref))
        return bytes(out)


def substitute(name):
    """The base 14 font for one of the 35 standard fonts."""
    for family, used in SUBSTITUTES:
        if name == family or name.startswith(family + "-"):
            style = name[len(family):].lstrip("-")
            bold = "Bold" in style or "Demi" in style
            slant = "Italic" in style or "Oblique" in style
            if used == "Helvetica":
                tail = ("Bold" if bold else "") + ("Oblique" if slant else "")
                return used + ("-" + tail if tail else "")
            tail = ("Bold" if bold else "") + ("Italic" if slant else "")
            return used + "-" + (tail or "Roman")
    return name


class _Fonts:
    """The PDF's font objects, made when a page first uses them."""

    def __init__(self, pdf, vectors, type3):
        self.pdf, self.vectors, self.type3 = pdf, vectors, type3
        self.made = {}                  # key -> (resource name, object number, width of bytes)
        self.substituted = {}

    def get(self, name, vector=""):
        """NAME a Type 3 font or a standard font (with VECTOR's letters):
        (resource name, is Type 3, width of a string at size 1)."""
        key = (name, vector)
        if key not in self.made:
            if name in self.type3 and not vector:
                number, width = self.bitmap(name)
            elif name in STANDARD:
                number, width = self.real(name, vector)
            else:
                raise not_ours("font %s" % name[:40])
            self.made[key] = ("F%d" % (len(self.made) + 1), number, width)
        res, _number, width = self.made[key]
        return res, name in self.type3, width

    def real(self, name, vector):
        used = substitute(name)
        if used != name:
            self.substituted[name] = used
        codes = psmetrics.WIDTHS[used]
        differences = self.vectors[vector] if vector else {}
        if differences and any(g not in psmetrics.EXTRA.get(used, ()) for g in differences.values()):
            raise not_ours("letters")
        table = {c: codes[c - 32] for c in range(32, 256)}
        table.update({c: psmetrics.EXTRA[used][g] for c, g in differences.items()})
        extra = ""
        if used not in ("Symbol", "ZapfDingbats"):
            names = "".join(" %d /%s" % kv for kv in sorted(differences.items()))
            if names:
                extra = " /Encoding << /Type /Encoding /Differences [%s] >>" % names[1:]
        number = self.pdf.add("<< /Type /Font /Subtype /Type1 /BaseFont /%s%s >>" % (used, extra))
        return number, lambda data: sum(table.get(c, 0) for c in data) / 1000

    def bitmap(self, name):
        glyphs = self.type3[name]
        if not glyphs:
            raise not_ours("empty font")
        national = gwps.NATIONAL_FAM.get(int(name[1:].split("_")[0]))
        letters = {}
        if national:
            letters = self.vectors.get(national[1] + "V", {})
        procs, text = [], []
        for code, g in sorted(glyphs.items()):
            draw = "%d 0 0 %d %d %d d1\n" % (g.advance, -g.base, g.width, g.height - g.base)
            draw = draw.encode()
            if g.width and g.height:
                draw += (b"q %d 0 0 %d 0 %d cm\nBI /IM true /W %d /H %d /D [1 0] ID\n"
                         % (g.width, -g.height, g.height - g.base, g.width, g.height)
                         + g.bits + b"\nEI\nQ\n")
            procs.append("/g%d %d 0 R" % (code, self.pdf.stream(draw)))
            char = GLYPH_TEXT.get(letters.get(code)) or chr(code)
            if code >= 32 and code != 127:
                text.append("<%02x> <%04x>" % (code, ord(char)))
        cmap = ("/CIDInit /ProcSet findresource begin 12 dict begin begincmap\n"
                "/CMapName /Adobe-Identity-UCS def /CMapType 2 def\n"
                "1 begincodespacerange <00> <ff> endcodespacerange\n")
        for i in range(0, len(text), 100):
            cmap += "%d beginbfchar\n%s\nendbfchar\n" % (len(text[i:i + 100]),
                                                         "\n".join(text[i:i + 100]))
        cmap += "endcmap CMapName currentdict /CMap defineresource pop end end\n"
        first, last = min(glyphs), max(glyphs)
        box = (0, -max(g.base for g in glyphs.values()), max(g.width for g in glyphs.values()) or 1,
               max(g.height - g.base for g in glyphs.values()))
        number = self.pdf.add(
            "<< /Type /Font /Subtype /Type3 /FontBBox [%d %d %d %d] /FontMatrix [1 0 0 -1 0 0]\n"
            "/CharProcs << %s >>\n/Encoding << /Type /Encoding /Differences [%s] >>\n"
            "/FirstChar %d /LastChar %d /Widths [%s]\n"
            "/Resources << /ProcSet [/PDF /ImageB] >> /ToUnicode %d 0 R >>"
            % (box + (" ".join(procs), " ".join("%d /g%d" % (c, c) for c in sorted(glyphs)),
                      first, last,
                      " ".join(str(glyphs[c].advance if c in glyphs else 0)
                               for c in range(first, last + 1)),
                      self.pdf.stream(cmap.encode("latin-1")))))

        def width(data):
            if any(c not in glyphs for c in data):
                raise not_ours("glyph missing")
            return sum(glyphs[c].advance for c in data)
        return number, width


class _Page:
    """One page's operators on a stack, drawn into PDF content."""

    def __init__(self, pdf, fonts, pictures):
        self.pdf, self.fonts, self.pictures = pdf, fonts, pictures
        self.stack, self.out, self.used_fonts, self.used_pictures = [], [], {}, {}
        self.point, self.font, self.gray = None, None, 0

    def pop(self, *kinds):
        if len(self.stack) < len(kinds):
            raise not_ours("page content")
        values = self.stack[-len(kinds):]
        del self.stack[-len(kinds):]
        if any(type(v) is not k for v, k in zip(values, kinds)):
            raise not_ours("page content")
        return values

    def line(self, text):
        self.out.append(text if isinstance(text, bytes) else text.encode("latin-1"))

    def text(self, data, width=None, outline=False):
        """DATA at the current point; WIDTH: stretched to that width (W, OW)."""
        if self.point is None or self.font is None:
            raise not_ours("text without a font or a place")
        res, type3, measure, size = self.font
        natural = measure(data) * size
        scale = width / natural if width is not None and natural > 0 else 1
        x, y = self.point
        extra = " %s Tz" % _num(100 * scale) if scale != 1 else " 100 Tz"
        if outline:                     # (charpath, stroked with a line of 0.5)
            if type3:
                raise not_ours("outline of a bitmap font")
            extra += " 1 Tr 0.5 w"
        self.line(b"q BT /%s %d Tf%s 1 0 0 -1 %d %d Tm %s Tj ET Q"
                  % (res.encode(), size, extra.encode(), x, y, _string(data)))
        self.point = (x + (width if width is not None else natural), y)

    def run(self, op):
        if op == "M":
            x, y = self.pop(int, int)
            self.point = (x, y)
        elif op == "S":
            self.text(*self.pop(bytes))
        elif op in ("W", "OW"):
            data, width = self.pop(bytes, int)
            x, y = self.point or (0, 0)
            self.text(data, width, op == "OW")
            self.point = (x, y)         # (grestore)
        elif op == "SF":
            name, size = self.pop(_Name, int)
            self.set_font(name, "", size)
        elif op in self.fonts.vectors:
            self.stack.append(_Vector(op))
        elif op == "SG":
            new, vector, base, size = self.pop(_Name, _Vector, _Name, int)
            if new != "%s-%s" % (base, vector[:-1]):
                raise not_ours("font %s" % new[:40])
            self.set_font(base, str(vector), size)
        elif op == "BOX":
            x, y, w, h = self.pop(int, int, int, int)
            self.line("%d %d %d %d re f" % (x, y, w, h))
        elif op == "PIC":
            bits, x, y, w, h = self.pop(_Hex, int, int, int, int)
            if w < 0 or h < 0:
                raise not_ours("picture")
            data = _bits(bits, w, h)
            if data:
                name = self.picture(w, h, data)
                self.line("q %d 0 0 %d %d %d cm /%s Do Q" % (w, -h, x, y + h, name))
        elif op == "setgray":
            gray, = self.pop(int)
            if gray not in (0, 1):
                raise not_ours("gray")
            self.line("%d g %d G" % (gray, gray))
        else:
            raise not_ours("operator %s" % op[:20])

    def set_font(self, name, vector, size):
        if not 0 < size <= 1000:
            raise not_ours("font size")
        res, type3, measure = self.fonts.get(str(name), vector)
        self.used_fonts[res] = self.fonts.made[(str(name), vector)][1]
        self.font = (res, type3, measure, size)

    def picture(self, width, height, bits):
        key = (width, height, bits)
        if key not in self.pictures:
            number = self.pdf.stream(bits, " /Type /XObject /Subtype /Image /Width %d /Height %d "
                                     "/ImageMask true /BitsPerComponent 1 /Decode [1 0]"
                                     % (width, height))
            self.pictures[key] = ("P%d" % (len(self.pictures) + 1), number)
        name, number = self.pictures[key]
        self.used_pictures[name] = number
        return name


class _Vector(str):
    """A national font's vector on the stack."""


def sample():
    """A page as GeoUltra writes one, for the self-test of a standalone
    program: is all that convert() needs in it?"""
    lines = (["%!PS-Adobe-3.0", "%%Title: self-test", "%%Creator: GeoUltra gwtool ps",
              "%%Pages: 1", "%%BoundingBox: 0 0 595 842", "%%EndComments", "%%BeginProlog"]
             + gwps.PROLOG
             + ["%%EndProlog", "%%BeginSetup", "<< /PageSize [595.28 841.89] >> setpagedevice",
                "%%EndSetup", "%%Page: 1 1", "gsave 81.64 759.35 translate 0.9 -0.9 scale",
                "/Times-Roman 12 SF", "10 10 M (GeoUltra) 60 W", "grestore showpage", "%%EOF"])
    return ("\n".join(lines) + "\n").encode("latin-1")


def convert(data):
    """DATA (the bytes of a .ps file GeoUltra wrote) as Result; NotOurs."""
    if len(data) > MAX_SIZE:
        raise not_ours("too large")
    if not is_geoultra(data):
        raise NotOurs(_("This is not GeoUltra's own PostScript (another program wrote it). No PDF "
                        "was made."))
    src = _Lines(data)
    src.expect("%!PS-Adobe-3.0")
    title = src.next()
    if not title.startswith("%%Title: "):
        raise not_ours("title")
    src.expect("%%Creator: GeoUltra gwtool ps")
    count = src.next()
    if not re.fullmatch(r"%%Pages: \d{1,4}", count) or int(count.split()[1]) > MAX_PAGES:
        raise not_ours("page count")
    count = int(count.split()[1])
    if not src.next().startswith("%%BoundingBox: "):
        raise not_ours("bounding box")
    src.expect("%%EndComments")
    procs = [line for line in gwps.PROLOG if not _VECTOR.fullmatch(line)]
    if src.lines[src.at + 1:src.at + 1 + len(procs)] != procs:
        raise NotOurs(_("This PostScript was written by another version of GeoUltra than the "
                        "Companion knows. No PDF was made."))
    vectors, type3 = _read_prolog(src)
    src.expect("%%BeginSetup")
    paper = src.match(_PAGE_SIZE)
    src.expect("%%EndSetup")

    pdf = Pdf()
    root, tree = pdf.reserve(), pdf.reserve()
    info = pdf.add(b"<< /Title <feff" + title[9:].encode("utf-16-be").hex().encode()
                   + b"> /Producer (GeoUltra Companion) >>")
    fonts, pictures, kids = _Fonts(pdf, vectors, type3), {}, []
    for number in range(1, count + 1):
        src.expect("%%%%Page: %d %d" % (number, number))
        place = src.match(_PLACE)
        page = _Page(pdf, fonts, pictures)
        page.line("0.9 0 0 -0.9 %s %s cm" % place.groups())
        while True:
            line = src.next()
            if line == "grestore showpage":
                break
            for kind, value in _tokens(line):
                if kind == "value":
                    page.stack.append(value)
                    if len(page.stack) > 8:
                        raise not_ours("page content")
                else:
                    page.run(value)
        if page.stack:
            raise not_ours("page content")
        content = pdf.stream(b"\n".join(page.out) + b"\n")
        resources = "".join(
            " /%s << %s >>" % (kind, " ".join("/%s %d 0 R" % kv for kv in sorted(used.items())))
            for kind, used in (("Font", page.used_fonts), ("XObject", page.used_pictures)) if used)
        kids.append(pdf.add("<< /Type /Page /Parent %d 0 R /MediaBox [0 0 %s %s] "
                            "/Resources << /ProcSet [/PDF /Text /ImageB]%s >> /Contents %d 0 R >>"
                            % (tree, paper.group(1), paper.group(2), resources, content)))
    src.expect("%%EOF")
    if any(src.lines[src.at:]):
        raise not_ours("text after the end")
    pdf.set(root, "<< /Type /Catalog /Pages %d 0 R >>" % tree)
    pdf.set(tree, "<< /Type /Pages /Count %d /Kids [%s] >>"
            % (len(kids), " ".join("%d 0 R" % k for k in kids)))
    return Result(pdf.bytes(root, info), len(kids), sorted(fonts.substituted.items()))
