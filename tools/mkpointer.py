#!/usr/bin/env python3
"""A mouse pointer for GeoUltra from a picture: a pointer file for the
folder POINTERS in GeoUltra's folder on the Ultimate, chosen in Settings >
Look > Pointer ("Own").

Usage: mkpointer.py PICTURE.png [OUT.ini] [--hotspot X,Y] [--colour N]
       mkpointer.py --show FILE.ini

PICTURE: at most 24 x 21 pixels. A pixel belongs to the pointer when it is
dark; with transparency, when it is not transparent. A smaller picture
goes to the top left. --hotspot: the pixel that points, counted from 0,0
at the top left (without it 0,0). --colour: 0-15, the C64's colours, which
Settings takes over when the pointer is chosen. OUT: without it, the
picture's name with .ini. The file's name is the pointer's: at most 15
letters, digits, spaces, - or _, a letter first. --show prints what
GeoUltra would make of a file, also of one written by hand.
Needs Pillow for pictures (pip install pillow).
"""
import argparse
import os
import re
import sys

W, H = 24, 21
NAME = re.compile(r"[A-Za-z][A-Za-z0-9 _-]{0,14}")


def rows_of(path):
    """The picture's rows as lists of 0 and 1."""
    from PIL import Image
    im = Image.open(path)
    if im.width > W or im.height > H:
        sys.exit("%s is %d x %d pixels; a pointer is at most %d x %d" % (path, im.width, im.height, W, H))
    im = im.convert("RGBA")
    px = [[im.getpixel((x, y)) for x in range(im.width)] for y in range(im.height)]
    if any(p[3] < 128 for row in px for p in row):
        return [[int(p[3] >= 128) for p in row] for row in px]
    return [[int(p[0] * 299 + p[1] * 587 + p[2] * 114 < 128000) for p in row] for row in px]


def text_of(rows, name, hot, colour):
    out = ["[pointer]", "format=1", "name=" + name, "hotspot=%d,%d" % hot]
    if colour is not None:
        out.append("colour=%d" % colour)
    for y in range(H):
        row = rows[y] if y < len(rows) else []
        out.append("".join("#" if x < len(row) and row[x] else "." for x in range(W)))
    return "\r\n".join(out) + "\r\n"


def parse(text):
    """(rows, hot spot, colour) as src/kernal/ptrfile.s reads them; ValueError."""
    if len(text) > 1023:
        raise ValueError("longer than 1023 bytes")
    rows, hot, colour, sect = [], (0, 0), None, False
    for line in re.split(r"\r?\n", text):
        low = line.lower()
        if line.startswith("["):
            sect = low.startswith("[pointer]")
        elif not sect:
            continue
        elif line[:1] in ("#", "."):
            if len(rows) < H:
                rows.append([int(c == "#") for c in re.match(r"[#.]*", line)[0][:W].ljust(W, ".")])
        elif low.startswith("format="):
            if not re.match(r"0*1(\D|$)", low[7:]):
                raise ValueError("another format than 1")
        elif low.startswith("hotspot="):
            m = re.match(r"(\d+),(\d+)", low[8:])
            if not m or int(m[1]) >= W or int(m[2]) >= H:
                raise ValueError("the hot spot is not in the picture")
            hot = int(m[1]), int(m[2])
        elif low.startswith("colour="):
            m = re.match(r"\d+", low[7:])
            if m and int(m[0]) < 16:
                colour = int(m[0])
    if not any(map(any, rows)):
        raise ValueError("no picture")
    return rows, hot, colour


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source")
    ap.add_argument("out", nargs="?")
    ap.add_argument("--hotspot", default="0,0")
    ap.add_argument("--colour", type=int, choices=range(16), metavar="0-15")
    ap.add_argument("--show", action="store_true")
    a = ap.parse_args()
    if a.show:
        try:
            rows, hot, colour = parse(open(a.source, encoding="latin-1", newline="").read())
        except ValueError as e:
            sys.exit("%s is not a pointer file: %s" % (a.source, e))
        print("\n".join("".join("#" if c else "." for c in r) for r in rows))
        print("hot spot %d,%d, colour %s" % (*hot, "as it is" if colour is None else colour))
        return
    out = a.out or os.path.splitext(a.source)[0] + ".ini"
    name, ext = os.path.splitext(os.path.basename(out))
    if ext.lower() != ".ini" or not NAME.fullmatch(name):
        sys.exit("%s: name it NAME.ini, at most 15 letters, digits, spaces, - or _, a letter first" % out)
    m = re.fullmatch(r"(\d+),(\d+)", a.hotspot)
    if not m or int(m[1]) >= W or int(m[2]) >= H:
        sys.exit("--hotspot X,Y: X 0-%d, Y 0-%d" % (W - 1, H - 1))
    text = text_of(rows_of(a.source), name, (int(m[1]), int(m[2])), a.colour)
    try:
        parse(text)
    except ValueError as e:
        sys.exit("%s: %s" % (a.source, e))
    open(out, "w", encoding="latin-1", newline="").write(text)
    print("%s: pointer %s; put it in GeoUltra's folder POINTERS" % (out, name))


if __name__ == "__main__":
    main()
