"""Files of the PC made into GEOS documents while they are copied to a disk
image: Word and Markdown for geoWrite (tools/docxgw.py, mdgw.py), pictures for
geoPaint (tools/gptool.py; needs Pillow). Own code.
"""
import os

import docxgw
import gptool
import gwtool
import mdgw

from .diskimage import cut_name
from .errors import CompanionError
from .i18n import _

TEXTS, PICTURES = (".docx", ".md"), (".png", ".jpg", ".jpeg", ".gif", ".bmp")
MOST_DOTS = 50_000_000                  # of a picture
SHOWN = 3                               # of a document's notes


def convertible(paths):
    """Those of PATHS, and of the files in its folders, that make() takes."""
    out = []
    for path in paths:
        if os.path.isdir(path):
            for folder, _folders, names in os.walk(path):
                out += convertible(os.path.join(folder, n) for n in names)
        elif path.lower().endswith(TEXTS + PICTURES):
            out.append(path)
    return out


def make(path, say):
    """The GeoFile of a document or picture, None for any other file. SAY
    takes what is different from the original."""
    base = os.path.basename(path)
    stem, ext = os.path.splitext(base)
    ext, name = ext.lower(), cut_name(stem, True)
    if ext not in TEXTS + PICTURES:
        return None
    try:
        if ext in PICTURES:
            return painting(path, name, base)
        *parts, notes = (docxgw if ext == ".docx" else mdgw).convert(path)
        for note in notes[:SHOWN]:
            say("%s: %s" % (base, note))
        return gwtool.new_document(name, *parts, _("Made from {file} by GeoUltra Companion.").format(
            file=cut_name(base, True)).encode("ascii", "replace").decode())
    except CompanionError:
        raise
    except (SystemExit, Exception) as e:
        raise CompanionError(_("{file} cannot be converted. Copy it as it is, or leave it out.")
                             .format(file=base)) from e


def painting(path, name, base):
    try:
        from PIL import Image
    except ImportError:
        raise CompanionError(_("Pictures need Pillow, a part of Python that is not installed "
                               "here (pip install pillow).")) from None
    with Image.open(path) as im:
        if im.width * im.height > MOST_DOTS:
            raise CompanionError(_("{file}: the picture is too large.").format(file=base))
        colour = im.convert("RGB").getcolors(2) is None     # (more than two: in colour)
    bits, colours = gptool.from_picture(path, colour)
    return gptool.make(name, gptool.records_of(bits, colours),
                       "From %s by GeoUltra Companion." % cut_name(base, True), colour)
