#!/usr/bin/env python3
"""gush in VICE: cat and more with geoWrite documents and text scraps (#84;
src/gush/view.s). Documents made for the test: a 2.x one with rulers, fonts,
a picture, an empty page and a page longer than a block (its escapes over a
block's end), a 1.x one (a page starts with its ruler), a text scrap. On the
screen wrapped at words, into a file and a pipe whole; more's question; an
empty document; a document whose block links nowhere; a missing one; another
VLIR file; the drive and folder afterwards.
Usage: tests/gush/g32.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cvtfile  # noqa: E402
from gushvice import Gush, OUT, ROOT  # noqa: E402

RULER = bytes([17]) + bytes(range(26))          # (bytes that would be text or a CR)
FONT = bytes([23, 65, 66, 67])
PICTURE = bytes([16, 13, 65, 13, 64])
LONG = "The quick brown fox jumps over the lazy dog while the shell wraps its lines at words."


def at(track, sector):
    return ((track - 1) * 40 + sector) * 256


def damage(image, scrap):
    """BROKEN's page starts on a track that does not exist; the scrap ended after
    its SCRAP bytes."""
    cvtfile.trim(image, {"Text Scrap": scrap})
    track, sector = 40, 3
    while track:
        d = at(track, sector)
        for e in range(d, d + 256, 32):
            if image[e + 5:e + 21].rstrip(b"\xA0") == b"BROKEN":
                index = at(image[e + 3], image[e + 4])
                image[index + 2:index + 4] = bytes((99, 0))
                return
        track, sector = image[d], image[d + 1]
    raise ValueError("BROKEN: not on the disk")


def main():
    work = os.path.join(OUT, "g32")
    os.makedirs(work, exist_ok=True)

    def write(name, records, version="V2.1", cls="Write Image", **more):
        return cvtfile.make(os.path.join(work, name.lower() + ".cvt"), name, records, cls=cls, version=version,
                            parent="geoWrite    V2.1", **more)
    start = RULER + FONT
    many = b"".join(b"line %02d\r" % i for i in range(60))
    edge = start + b"x" * (250 - len(start)) + b"\r" + RULER + b"after\r"     # (the ruler over the block's end)
    pages = [start + b"Page one\r" + LONG.encode() + b"\r" + PICTURE + b"\rBold " + FONT + b"word\x0c", None,
             edge + FONT + b"the end\r"]
    scrap = RULER + FONT + b"A scrap's text\rof two lines"
    scrap = bytes((len(scrap), 0)) + scrap
    files = [write("LETTER", pages + [None] * 58 + [start + b"HEADER\r", start + b"FOOTER\r"]),
             write("OLD", [bytes(20) + b"Old page\r" + FONT + b"second line\r", bytes(20) + b"Page two\r"], "V1.1"),
             write("EMPTY", [None]), write("BROKEN", [start + b"gone\r"]), write("MANY", [start + many]),
             write("Text Scrap", scrap, "V2.0", "Text  Scrap "),
             write("OTHER", [b"data"], "V1.0", "Other Doc"),
             os.path.join(ROOT, "build", "cmds", "wc.cvt")]
    g = Gush("g32", 6895, files, patch=lambda image: damage(image, len(scrap)))
    check, answer = g.check, g.answer
    wrapped = ["The quick brown fox jumps over the lazy dog while the", "shell wraps its lines at words."]
    body = ["x" * 53] * 4 + ["x" * (250 - len(start) - 4 * 53), "after", "the end"]
    try:
        g.start()
        g.run("cd /b")
        check("a 2.x document", answer("cat LETTER"), ["Page one"] + wrapped + ["", "Bold word"] + body)
        g.png("g32")
        check("a 1.x document", answer("cat OLD"), ["Old page", "second line", "Page two"])
        check("a text scrap", answer("cat 'Text Scrap'"), ["A scrap's text", "of two lines"])
        check("two files", answer("cat OLD 'Text Scrap'"),
              ["Old page", "second line", "Page two", "A scrap's text", "of two lines"])
        check("an empty document", answer("cat EMPTY; echo $?"), ["0"])
        check("into a file: the paragraph whole", answer("cat LETTER > T; wc T")[-1].split()[:2], ["7", "25"])
        check("through a pipe", answer("cat OLD | wc")[-1].split(), ["3", "6", "30"])
        check("another VLIR file: refused", answer("cat OTHER; echo $?")[-1], "1")
        check("a missing file", answer("cat NOPE; echo $?"), ["gush: cat: NOPE: no such file or folder", "1"])
        rows = answer("cat BROKEN OLD; echo $?")
        check("a broken one: said, the next shown", [rows[0].startswith("gush: cat: BROKEN: ")] + rows[-4:],
              [True, "Old page", "second line", "Page two", "1"])
        g.run("cd /a")
        check("from another drive; still there", answer("cat /b/OLD; pwd"),
              ["Old page", "second line", "Page two", "/a"])
        g.run("cd /b; clear", settle=1)
        g.keys("more MANY\r")
        first = g.until(lambda: "line 21" in g.lines(), True)
        check("more: a page", [first, "line 40" in g.lines()], [True, False])
        g.queue(" ", settle=2)
        check("more: SPACE", g.until(lambda: "line 40" in g.lines(), True), True)
        g.queue("q", settle=2)
        check("more: q", [g.until(lambda: g.lines()[-1], "$"), "line 59" in g.lines()], ["$", False])
        check("the next command", answer("pwd"), ["/b"])
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
