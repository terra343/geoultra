#!/usr/bin/env python3
"""GUlliver's fonts for text files and <pre>: every letter as wide as the next.
For 40 columns a design of its own, 4 dots a letter (glyphs drawn for this
project: 3 columns and a gap; rows 0-6 for capitals and digits, x-height rows
2-6, descenders on row 7); for 80 columns gush's console letters, 8 dots.

    narrow4.py OUT.inc    both as GEOS fonts for ca65 (labels Fixed40, Fixed80):
                          ASCII 32-126, 8 dots high, the baseline in row 6; and the
                          system font in English for both screens (Page40, Page80).
    narrow4.py --show     the 4-dot letters as text, for a look
"""
import os
import sys

import gush6

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import mkfont                                               # noqa: E402

# A glyph: its rows from the top, "/" between them, blank ones left out at the end.
G = {
    ' ': "", '!': ".#./.#./.#./.#./.#./.../.#.", '"': "#.#/#.#", '#': ".../#.#/###/#.#/#.#/###/#.#",
    '$': ".#./.##/#../.#./..#/##./.#.", '%': "#.#/..#/.#./.#./.#./#../#.#", '&': ".#./#.#/#.#/.#./#.#/#.#/.##",
    "'": ".#./.#.", '(': "..#/.#./.#./.#./.#./.#./..#", ')': "#../.#./.#./.#./.#./.#./#..",
    '*': ".../.../#.#/.#./###/.#./#.#", '+': ".../.../.#./.#./###/.#./.#.", ',': ".../.../.../.../.../.#./.#./#..",
    '-': ".../.../.../.../###", '.': ".../.../.../.../.../.../.#.", '/': "..#/..#/.#./.#./.#./#../#..",
    '0': ".#./#.#/#.#/###/#.#/#.#/.#.", '1': ".#./##./.#./.#./.#./.#./###", '2': "##./..#/..#/.#./#../#../###",
    '3': "##./..#/..#/.#./..#/..#/##.", '4': "#.#/#.#/#.#/###/..#/..#/..#", '5': "###/#../#../##./..#/..#/##.",
    '6': ".##/#../#../##./#.#/#.#/.#.", '7': "###/..#/..#/.#./.#./.#./.#.", '8': ".#./#.#/#.#/.#./#.#/#.#/.#.",
    '9': ".#./#.#/#.#/.##/..#/..#/##.", ':': ".../.../.#./.../.../.../.#.", ';': ".../.../.#./.../.../.#./.#./#..",
    '<': ".../..#/.#./#../.#./..#", '=': ".../.../.../###/.../###", '>': ".../#../.#./..#/.#./#..",
    '?': "##./..#/..#/.#./.#./.../.#.", '@': ".#./#.#/###/###/###/#../.##",
    'A': ".#./#.#/#.#/###/#.#/#.#/#.#", 'B': "##./#.#/#.#/##./#.#/#.#/##.", 'C': ".##/#../#../#../#../#../.##",
    'D': "##./#.#/#.#/#.#/#.#/#.#/##.", 'E': "###/#../#../##./#../#../###", 'F': "###/#../#../##./#../#../#..",
    'G': ".##/#../#../#.#/#.#/#.#/.##", 'H': "#.#/#.#/#.#/###/#.#/#.#/#.#", 'I': "###/.#./.#./.#./.#./.#./###",
    'J': "..#/..#/..#/..#/..#/#.#/.#.", 'K': "#.#/#.#/#.#/##./#.#/#.#/#.#", 'L': "#../#../#../#../#../#../###",
    'M': "#.#/###/###/#.#/#.#/#.#/#.#", 'N': "##./#.#/#.#/#.#/#.#/#.#/#.#", 'O': "###/#.#/#.#/#.#/#.#/#.#/###",
    'P': "##./#.#/#.#/##./#../#../#..", 'Q': "###/#.#/#.#/#.#/#.#/#.#/###/..#", 'R': "##./#.#/#.#/##./##./#.#/#.#",
    'S': ".##/#../#../.#./..#/..#/##.", 'T': "###/.#./.#./.#./.#./.#./.#.", 'U': "#.#/#.#/#.#/#.#/#.#/#.#/###",
    'V': "#.#/#.#/#.#/#.#/#.#/#.#/.#.", 'W': "#.#/#.#/#.#/#.#/###/###/#.#", 'X': "#.#/#.#/#.#/.#./#.#/#.#/#.#",
    'Y': "#.#/#.#/#.#/.#./.#./.#./.#.", 'Z': "###/..#/..#/.#./#../#../###",
    '[': ".##/.#./.#./.#./.#./.#./.##", '\\': "#../#../.#./.#./.#./..#/..#", ']': "##./.#./.#./.#./.#./.#./##.",
    '^': ".#./#.#", '_': ".../.../.../.../.../.../.../###", '`': "#../.#.",
    'a': ".../.../##./..#/.##/#.#/.##", 'b': "#../#../##./#.#/#.#/#.#/##.", 'c': ".../.../.##/#../#../#../.##",
    'd': "..#/..#/.##/#.#/#.#/#.#/.##", 'e': ".../.../.#./#.#/###/#../.##", 'f': "..#/.#./###/.#./.#./.#./.#.",
    'g': ".../.../.##/#.#/#.#/.##/..#/##.", 'h': "#../#../##./#.#/#.#/#.#/#.#", 'i': ".#./.../##./.#./.#./.#./###",
    'j': "..#/.../..#/..#/..#/..#/..#/##.", 'k': "#../#../#.#/#.#/##./#.#/#.#", 'l': "##./.#./.#./.#./.#./.#./###",
    'm': ".../.../#.#/###/###/#.#/#.#", 'n': ".../.../##./#.#/#.#/#.#/#.#", 'o': ".../.../.#./#.#/#.#/#.#/.#.",
    'p': ".../.../##./#.#/#.#/##./#../#..", 'q': ".../.../.##/#.#/#.#/.##/..#/..#", 'r': ".../.../#.#/##./#../#../#..",
    's': ".../.../.##/#../.#./..#/##.", 't': ".#./.#./###/.#./.#./.#./..#", 'u': ".../.../#.#/#.#/#.#/#.#/.##",
    'v': ".../.../#.#/#.#/#.#/#.#/.#.", 'w': ".../.../#.#/#.#/###/###/#.#", 'x': ".../.../#.#/#.#/.#./#.#/#.#",
    'y': ".../.../#.#/#.#/#.#/.##/..#/##.", 'z': ".../.../###/..#/.#./#../###",
    '{': "..#/.#./.#./#../.#./.#./..#", '|': ".#./.#./.#./.#./.#./.#./.#./.#.", '}': "#../.#./.#./..#/.#./.#./#..",
    '~': ".../.../.../##./.##",
}
HEIGHT, BASELINE = 8, 6


def rows4(char):
    out = [r + "." for r in G[char].split("/") if r]
    assert all(len(r) == 4 for r in out) and len(out) <= HEIGHT, char
    return out + ["...."] * (HEIGHT - len(out))


def rows8(char):
    return [format(gush6.wide(b), "08b").replace("0", ".").replace("1", "#") for b in gush6.glyph_bytes(gush6.G[char])]


def font(label, rows, width):
    """A GEOS font: baseline, the bytes of a row, height, where its index and its dots are; both follow."""
    chars = [chr(c) for c in range(32, 127)]
    lines = ["".join(rows(c)[y] for c in chars) for y in range(HEIGHT)]
    size = (len(chars) * width + 15) // 16 * 2
    data = [BASELINE, size & 255, size >> 8, HEIGHT]
    index = [i * width for i in range(len(chars) + 2)]          # (127: no width)
    index[-1] = index[-2]
    data += [8, 0, 8 + 2 * len(index) & 255, 8 + 2 * len(index) >> 8]
    for x in index:
        data += [x & 255, x >> 8]
    for line in lines:
        line = line.ljust(size * 8, ".")
        data += [int(line[i:i + 8].replace(".", "0").replace("#", "1"), 2) for i in range(0, size * 8, 8)]
    return "%s:\n" % label + "".join("        .byte " + ", ".join("$%02X" % b for b in data[i:i + 16]) + "\n"
                                     for i in range(0, len(data), 16))


def system(label, name):
    """The system font as it is in English: with a language pack some of its signs are letters."""
    data = mkfont.build(mkfont.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), name)))
    return "%s:\n" % label + "".join("        .byte " + ", ".join("$%02X" % b for b in data[i:i + 16]) + "\n"
                                     for i in range(0, len(data), 16))


def main():
    assert sorted(G) == [chr(c) for c in range(32, 127)]
    seen = {}
    for c in G:
        assert seen.setdefault("/".join(rows4(c)), c) == c, (c, seen["/".join(rows4(c))])
    if sys.argv[1] == "--show":
        for text in sys.argv[2:]:
            for y in range(HEIGHT):
                print("".join(rows4(c)[y] for c in text).replace(".", " "))
        return
    with open(sys.argv[1], "w") as f:
        f.write("; GUlliver's fixed fonts (tools/fonts/narrow4.py; generated, do not edit)\n")
        f.write(font("Fixed40", rows4, 4) + font("Fixed80", rows8, 8) + "Fixed80End:\n" +
                system("Page40", "system9.py") + system("Page80", "system9w.py") + "Page80End:\n")


if __name__ == "__main__":
    main()
