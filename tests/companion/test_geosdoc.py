"""Files of the PC made into GEOS documents (tools/companion/geosdoc.py).

Usage: tests/companion/test_geosdoc.py   (or make test-companion)
"""
import os
import tempfile

from fakes import check, finish
from companion import diskimage, geosdoc, viewer
from companion.errors import CompanionError

import gwdocx                                            # noqa: E402
import gwtool                                            # noqa: E402


def error(path):
    try:
        geosdoc.make(path, lambda text: None)
    except CompanionError as e:
        return str(e)
    return ""


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as temp:
        def file(name, data):
            path = os.path.join(temp, name)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            open(path, "wb").write(data)
            return path
        md = file("A long name for a letter.md", b"# Title\n\nSome text.\n")
        doc = geosdoc.make(md, print)
        check("Markdown: a geoWrite document", (doc.name, gwtool.version(doc)), ("A long name for", "2.0"))
        check("... with its text", "Some text." in viewer.view(doc).text)
        word = os.path.join(temp, "word.docx")
        parts = gwtool.to_v2("x", doc, print)
        gwdocx.write(word, parts[0], None, None, {}, {})
        check("Word: a geoWrite document with its text",
              "Some text." in viewer.view(geosdoc.make(word, lambda text: None)).text)
        plain = file("plain.txt", b"text")
        check("another file: not converted", geosdoc.make(plain, print), None)
        check("damaged: said", ("cannot be converted" in error(file("bad.docx", b"no zip")),
                                error(file("bad.png", b"no picture")) != ""), (True, True))
        inner = file("folder/more/note.md", b"note")
        check("what can be converted, folders too",
              geosdoc.convertible([md, plain, os.path.join(temp, "folder")]), [md, os.path.normpath(inner)])
        image = diskimage.create(os.path.join(temp, "d.dnp"), "Disk", 4)
        image.add(diskimage.from_pc([md, plain, os.path.join(temp, "folder")],
                                    convert=lambda path: geosdoc.make(path, lambda text: None)))
        check("copied: converted and as they are", [(e.name, e.geos) for e in image.entries() if not e.folder],
              [("A long name for", 7), ("PLAIN", 0)])
        check("the image is sound", diskimage.DiskImage(image.path).fault, "")
        try:
            from PIL import Image
        except ImportError:
            print("skipped: pictures (no Pillow)")
            finish()
        picture = os.path.join(temp, "picture.png")
        im = Image.new("RGB", (64, 32), (0, 0, 0))
        im.paste((255, 255, 255), (8, 8, 16, 16))
        im.save(picture)
        shown = viewer.view(geosdoc.make(picture, print)).pictures[0]

        def dot(x, y):
            return tuple(shown.rgb[3 * (y * shown.width + x):][:3])
        check("a picture: a geoPaint page with its dots", (dot(0, 0), dot(8, 8), dot(15, 15), dot(16, 16)),
              ((0, 0, 0), (255, 255, 255), (255, 255, 255), (0, 0, 0)))
    finish()
