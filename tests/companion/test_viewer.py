"""What the file browser shows of a file (tools/companion/viewer.py): files made
here, every kind; packets of compacted bitmaps; damaged files end in Unreadable.

Usage: tests/companion/test_viewer.py   (or make test-companion)
"""
import os
import random
import subprocess
import sys
import tempfile

from fakes import ROOT, check, finish
from companion import diskimage, viewer

import geosdisk                                          # noqa: E402
import gptool                                            # noqa: E402
import gwps                                              # noqa: E402
import mkfont                                            # noqa: E402
import system9                                           # noqa: E402
from mkappsdnp import GeoFile                            # noqa: E402

DOTS = bytes((0x81, 0x42, 0x24, 0x18) * 6)               # 3 cards wide, 8 lines


def made(name, kind, geos=7, data=None, records=None):
    entry = bytearray(30)
    entry[0], entry[0x15], entry[0x16] = 0x83, int(records is not None), geos
    entry[3:19] = geosdisk.pad(name)
    entry[0x17:0x1C] = bytes((26, 12, 27, 1, 5))
    header = bytearray(256)
    header[1] = 0xFF
    header[0x4D:0x4D + len(kind)] = kind
    return GeoFile(bytes(entry), bytes(header), data, records)


def scrap(colour=None):
    out = bytes((3, 8, 0, 128 + 24)) + DOTS
    return out if colour is None else out + bytes((3, colour))


def album():
    names = bytes((2,)) + b"First".ljust(17, b"\0") + b"Second".ljust(17, b"\0")
    return made("Album", b"photo album V2.1", records=[scrap(), None, scrap(0x26), names])


def letter(temp):
    text = os.path.join(temp, "letter.md")
    open(text, "w").write("# A letter\n\nThe quick brown fox.\n\nSecond paragraph.\n")
    subprocess.run([sys.executable, str(ROOT / "tools" / "gwtool.py"), "frommd", text, temp, "Letter"],
                   check=True, capture_output=True)
    path = next(os.path.join(temp, f) for f in os.listdir(temp) if f.lower().endswith(".cvt"))
    return diskimage.from_pc([path])[0]


def fill(image):
    """A document and an album onto a disk image (for test_window.py)."""
    with tempfile.TemporaryDirectory() as temp:
        image.add([letter(temp), album()])


def kinds(temp):
    doc = letter(temp)
    view = viewer.view(doc)
    check("geoWrite: its text", ("quick brown fox." in view.text, "Second paragraph" in view.text), (True, True))
    path = os.path.join(temp, "disk.d81")
    image = diskimage.create(path, "Viewer")
    image.add([doc])
    for kind, start in (("pdf", b"%PDF-"), ("docx", b"PK"), ("md", b"<!--"), ("txt", b"A letter")):
        out = os.path.join(temp, "out." + kind)
        viewer.save(image, doc, kind, out)
        check("geoWrite saved as " + kind, open(out, "rb").read(len(start)), start)
    pictures = viewer.view(album()).pictures
    check("album: names and sizes", [(p.name, p.width, p.height) for p in pictures],
          [("First", 24, 8), ("Second", 24, 8)])
    ink, paper = bytes(gptool.PALETTE[2]), bytes(gptool.PALETTE[6])
    want = b"".join(ink if DOTS[y * 3 + x // 8] & 0x80 >> x % 8 else paper for y in range(8) for x in range(24))
    check("album: a picture dot for dot, in its colours", pictures[1].rgb == want)
    one = viewer.view(made("Photo Scrap", b"Photo Scrap V1.1", 4, data=scrap(0x26))).pictures
    check("photo scrap: the same", one[0].rgb == want)
    viewer.save(image, None, "png", os.path.join(temp, "p.png"), one[0])
    try:
        from PIL import Image
        with Image.open(os.path.join(temp, "p.png")) as im:
            check("its PNG has the same dots", (im.size, im.convert("RGB").tobytes() == want), ((24, 8), True))
    except ImportError:
        print("skipped: the PNG read back (no Pillow)")
    escapes = b"\x17\0\0\0" + b"One\tTwo\rThree" + b"\x10\3\x08\0\x40"
    text = made("Text  Scrap", b"Text  Scrap V2.0", 4, data=len(escapes).to_bytes(2, "little") + escapes + b"rest")
    check("text scrap", viewer.view(text).text, "One\tTwo\nThree[picture]")
    font = made("Font", b"Font V1.0", 8, records=[None] * 9 + [mkfont.build(system9)])
    sizes = viewer.view(font).pictures
    f = gwps.system_font()
    check("font: a sample a size", ([p.name for p in sizes], sizes[0].height),
          (["9 points"], 4 * viewer.MARGIN + 3 * f.height))
    bits = [[bytes((r + c + y) & 255 for y in range(8)) for c in range(gptool.CARDS)] for r in range(gptool.ROWS)]
    colours = [[(r * c) & 255 for c in range(gptool.CARDS)] for r in range(gptool.ROWS)]
    paint = viewer.view(gptool.make("Paint", gptool.records_of(bits, colours), "", True)).pictures[0]
    x, y = 8 * 11 + 3, 8 * 40 + 5
    at = 3 * (y * 640 + x)
    colour = colours[40][11] >> 4 if bits[40][11][5] & 0x80 >> 3 else colours[40][11] & 15
    check("geoPaint: a page, a dot of it", (paint.width, paint.height, tuple(paint.rgb[at:at + 3])),
          (640, 720, tuple(gptool.PALETTE[colour])))
    check("a program: nothing to show", viewer.view(made("Prog", b"Program V1.0", 6, data=b"x")), None)


def packets():
    data = bytes((3, 7, 128 + 2, 1, 2, 220 + 4, 2, 2, 9, 129, 5, 4, 0))
    check("packets: repeat, as they are, a group twice", viewer.unpack(data, 0, 15),
          (bytes((7, 7, 7, 1, 2, 9, 9, 5, 9, 9, 5, 0, 0, 0, 0)), len(data)))
    check("packets: a short stream: zeros", viewer.unpack(b"\x02", 0, 4)[0], bytes(4))


def damaged(temp):
    dice, others = random.Random(3), []
    whole = [letter(temp), album(), made("Photo Scrap", b"Photo Scrap V1.1", 4, data=scrap(0x26)),
             made("Font", b"Font V1.0", 8, records=[None] * 9 + [mkfont.build(system9)]),
             made("Text  Scrap", b"Text  Scrap V2.0", 4, data=b"\5\0Hello")]

    def harm(data):
        data = bytearray(data[:dice.randrange(len(data) + 1)] if dice.random() < 0.3 else data)
        for _n in range(min(len(data), 3)):
            data[dice.randrange(min(len(data), 40))] = dice.randrange(256)
        return bytes(data)
    for n in range(400):
        f = whole[n % len(whole)]
        bad = GeoFile(f.entry, f.header, harm(f.data) if f.data is not None else None,
                      [harm(r) if r not in (None, "end") else r for r in f.records] if f.records else None)
        try:
            viewer.view(bad)
        except viewer.Unreadable:
            pass
        except BaseException as e:              # noqa: B902 (SystemExit too)
            others.append(repr(e))
    check("400 damaged files: no other error", others, [])


if __name__ == "__main__":
    packets()
    with tempfile.TemporaryDirectory() as temp:
        kinds(temp)
    with tempfile.TemporaryDirectory() as temp:
        damaged(temp)
    finish()
