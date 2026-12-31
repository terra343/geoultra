#!/usr/bin/env python3
"""The PC's characters (code page 437) for GUru's ANSI screen, letters of 8 x 8: a table
that says for each of the 256 where it comes from, and those that no Commodore has, drawn
here (the lines from which way their arms go; the others below, own drawings).
Usage: tools/dev/mkcp437.py OUT.s [PICTURE.png]

The table `Pc`: $80 and up: the machine's character ROM, second set (small letters), screen
code & $7F; below: number n of `PcOwn`, 8 bytes each. `PcAscii`: what n is in a text.
"""
import os
import sys

DRAWN = {   # code: (eight rows, the letter in a text)
    0x01: ("7E81A581BD99817E", ":"), 0x02: ("7EFFDBFFC3E7FF7E", ":"), 0x03: ("6CFEFEFE7C381000", "*"), 0x04: ("10387CFE7C381000", "*"),
    0x05: ("38387CFEFE543800", "*"), 0x06: ("10387CFEFE543800", "*"), 0x07: ("0000183C3C180000", "*"), 0x08: ("FFFFE7C3C3E7FFFF", "*"),
    0x09: ("003C664242663C00", "o"), 0x0A: ("FFC399BDBD99C3FF", "o"), 0x0B: ("0F070F7DCCCCCC78", "+"), 0x0C: ("3C6666663C187E18", "+"),
    0x0D: ("3F333F303070F0E0", "&"), 0x0E: ("7F637F636367E6C0", "&"), 0x0F: ("185A3CE7E73C5A18", "*"), 0x10: ("80E0F8FEF8E08000", ">"),
    0x11: ("020E3EFE3E0E0200", "<"), 0x12: ("183C7E18187E3C18", "|"), 0x13: ("6666666666006600", "!"), 0x14: ("7FDBDB7B1B1B1B00", "P"),
    0x15: ("3E613C66663C867C", "S"), 0x16: ("000000007E7E7E00", "="), 0x17: ("183C7E187E3C18FF", "|"), 0x18: ("183C7E1818181800", "^"),
    0x19: ("181818187E3C1800", "v"), 0x1A: ("00180CFE0C180000", ">"), 0x1B: ("003060FE60300000", "<"), 0x1C: ("0000C0C0C0FE0000", "L"),
    0x1D: ("002466FF66240000", "-"), 0x1E: ("00183C7EFFFF0000", "^"), 0x1F: ("00FFFF7E3C180000", "v"),
    0x5C: ("C06030180C060200", "\\"), 0x5E: ("10386CC600000000", "^"), 0x5F: ("00000000000000FF", "_"), 0x60: ("30180C0000000000", "`"),
    0x7B: ("0E18187018180E00", "{"), 0x7C: ("1818181818181818", "|"), 0x7D: ("7018180E18187000", "}"), 0x7E: ("76DC000000000000", "~"),
    0x7F: ("0010386CC6C6FE00", "^"), 0x9B: ("18187EC0C07E1818", "c"), 0x9D: ("CCCC78FC30FC3030", "Y"),
    0xA8: ("180018306066663C", "?"), 0xA9: ("000000FEC0C00000", "-"), 0xAA: ("000000FE06060000", "-"), 0xAB: ("63E66C7E33660C0F", "2"),
    0xAC: ("63E66C7A366A1F06", "4"), 0xAD: ("1800181818181800", "!"), 0xAE: ("003366CC66330000", "<"), 0xAF: ("00CC663366CC0000", ">"),
    0xB0: ("2288228822882288", "."), 0xB1: ("55AA55AA55AA55AA", ":"), 0xB2: ("77DD77DD77DD77DD", "#"),
    0xDB: ("FFFFFFFFFFFFFFFF", "#"), 0xDC: ("00000000FFFFFFFF", "_"), 0xDD: ("F0F0F0F0F0F0F0F0", "|"), 0xDE: ("0F0F0F0F0F0F0F0F", "|"),
    0xDF: ("FFFFFFFF00000000", "^"), 0xE0: ("000076DCC8DC7600", "a"), 0xE2: ("00FCCCC0C0C0C000", "G"), 0xE3: ("00FE6C6C6C6C6C00", "p"),
    0xE4: ("FCCC603060CCFC00", "S"), 0xE5: ("00007ED8D8D87000", "s"), 0xE7: ("0076DC1818181800", "t"), 0xE8: ("FC3078CCCC7830FC", "F"),
    0xE9: ("386CC6FEC66C3800", "O"), 0xEA: ("386CC6C66C6CEE00", "O"), 0xEB: ("1C30187CCCCC7800", "d"), 0xEC: ("00007EDBDB7E0000", "8"),
    0xEE: ("3860C0F8C0603800", "E"), 0xEF: ("78CCCCCCCCCCCC00", "n"), 0xF0: ("00FC00FC00FC0000", "="), 0xF2: ("6030183060 00FC00", ">"),
    0xF3: ("1830603018 00FC00", "<"), 0xF4: ("0E1B1B1818181818", "|"), 0xF5: ("1818181818D8D870", "|"), 0xF1: ("3030FC303000FC00", "+"),
    0xF6: ("303000FC00303000", "/"), 0xF7: ("0076DC0076DC0000", "~"), 0xF8: ("386C6C3800000000", "o"), 0xF9: ("0000001818000000", "."),
    0xFA: ("0000000018000000", "."), 0xFB: ("0F0C0C0CEC6C3C1C", "V"), 0xFC: ("786C6C6C6C000000", "n"), 0xFD: ("7018306078000000", "2"),
    0xFE: ("00003C3C3C3C0000", "#"),
}
# the lines: up, right, down, left: 1 one, 2 two
LINES = {0xB3: "1010", 0xB4: "1011", 0xB5: "1012", 0xB6: "2021", 0xB7: "0021", 0xB8: "0012", 0xB9: "2022", 0xBA: "2020", 0xBB: "0022", 0xBC: "2002",
         0xBD: "2001", 0xBE: "1002", 0xBF: "0011", 0xC0: "1100", 0xC1: "1101", 0xC2: "0111", 0xC3: "1110", 0xC4: "0101", 0xC5: "1111", 0xC6: "1210",
         0xC7: "2120", 0xC8: "2200", 0xC9: "0220", 0xCA: "2202", 0xCB: "0222", 0xCC: "2220", 0xCD: "0202", 0xCE: "2222", 0xCF: "1202", 0xD0: "2101",
         0xD1: "0212", 0xD2: "0121", 0xD3: "2100", 0xD4: "1200", 0xD5: "0210", 0xD6: "0120", 0xD7: "2121", 0xD8: "1212", 0xD9: "1001", 0xDA: "0110"}
# letters with something on them, and what else a letter stands for
AS = {}
for code, letter in ((0x80, "C"), (0x81, "u"), (0x82, "e"), (0x83, "a"), (0x84, "a"), (0x85, "a"), (0x86, "a"), (0x87, "c"), (0x88, "e"), (0x89, "e"),
                     (0x8A, "e"), (0x8B, "i"), (0x8C, "i"), (0x8D, "i"), (0x8E, "A"), (0x8F, "A"), (0x90, "E"), (0x91, "a"), (0x92, "A"), (0x93, "o"),
                     (0x94, "o"), (0x95, "o"), (0x96, "u"), (0x97, "u"), (0x98, "y"), (0x99, "O"), (0x9A, "U"), (0x9C, "\xa3"), (0x9E, "P"), (0x9F, "f"),
                     (0xA0, "a"), (0xA1, "i"), (0xA2, "o"), (0xA3, "u"), (0xA4, "n"), (0xA5, "N"), (0xA6, "a"), (0xA7, "o"), (0xE1, "B"), (0xE6, "u"),
                     (0xED, "o"), (0x00, " "), (0xFF, " ")):
    AS[code] = letter

# what stands on them at 8 x 8: 1 acute, 2 grave, 3 circumflex, 4 two dots, 5 ring, 6 tilde, 7 cedilla; $80: a capital, which moves down
MARKED = 0x80
MARKS = [7, 4, 1, 3, 4, 2, 5, 7, 3, 4, 2, 4, 3, 2, 0x84, 0x85, 0x81, 0, 0, 3, 4, 2, 3, 2, 4, 0x84, 0x84, 0, 0, 0, 0, 0, 1, 1, 1, 1, 6, 0x86]


def screen_code(c):
    """The letter c in the ROM's second set."""
    n = ord(c)
    return 28 if c == "\xa3" else n - 96 if "a" <= c <= "z" else n if 0x20 <= n < 0x5B else {"@": 0, "[": 27, "]": 29}[c]


def lines(arms, width=8):
    """The dots of a line character, 8 or 4 wide. One stroke: `one`; two: the edges of `two`, `gap` between them."""
    one, two, gap = (((3, 4), (3, 3)), ((1, 6), (2, 5)), ((3, 4), (3, 4))) if width == 8 else (((1, 1), (3, 3)), ((0, 2), (2, 4)), ((1, 1), (3, 3)))
    up, right, down, left = (int(a) for a in arms)
    dots = [[0] * width for _ in range(8)]

    def put(x0, x1, y0, y1, v=1):
        for y in range(y0, y1 + 1):
            dots[y][x0:x1 + 1] = [v] * (x1 + 1 - x0)
    tall, wide = max(up, down), max(left, right)
    # where the strokes along meet the others: the middle's edges
    x0, x1 = two[0] if tall == 2 else one[0]
    y0, y1 = two[1] if wide == 2 else one[1]
    edge = width - 1
    if tall:                                    # up and down
        a = 0 if up else (y0 if not (wide == 2 and tall == 1 and left and right) else y1)
        b = 7 if down else (y1 if not (wide == 2 and tall == 1 and left and right) else y0)
        put(x0, x1, a, b)
    if wide:
        a = 0 if left else (x0 if not (tall == 2 and wide == 1 and up and down) else x1)
        b = edge if right else (x1 if not (tall == 2 and wide == 1 and up and down) else x0)
        put(a, b, y0, y1)
    if tall == 2:                               # hollow, but for a single stroke through it
        put(*gap[0], 0 if up else y0 + (wide == 2), 7 if down else y1 - (wide == 2), 0)
        if wide == 1 and (left and right or not (up and down)):
            put(0 if left else x0, edge if right else x1, *one[1])
    if wide == 2:
        put(0 if left else gap[0][0] if tall == 2 else x0, edge if right else gap[0][1] if tall == 2 else x1, *gap[1], 0)
        if tall == 1 and (up and down or not (left and right)):
            put(*one[0], 0 if up else y0, 7 if down else y1)
        if tall == 2:                           # (the corners of two and two)
            put(*gap[0], 0 if up else gap[1][0], 7 if down else gap[1][1], 0)
    return bytes(int("".join(map(str, r)), 2) for r in dots)


LOW = "\u263a\u263b\u2665\u2666\u2663\u2660\u2022\u25d8\u25cb\u25d9\u2642\u2640\u266a\u266b\u263c\u25ba\u25c4\u2195\u203c\u00b6\u00a7\u25ac\u21a8\u2191\u2193\u2192\u2190\u221f\u2194\u25b2\u25bc"
HALVES = {0xB0: (8, 2) * 4, 0xB1: (10, 5) * 4, 0xB2: (7, 13) * 4, 0xDB: (15,) * 8, 0xDC: (0,) * 4 + (15,) * 4, 0xDD: (12,) * 8, 0xDE: (3,) * 8,
          0xDF: (15,) * 4 + (0,) * 4, 0xFE: (0, 0, 14, 14, 14, 14, 0, 0)}


def narrow():
    """All 256 at 4 x 8, a list of eight rows of 4 dots each. The letters: 4x6.bdf, misc-fixed 4x6 by
    Janne V. Kujala, public domain (X11, Markus Kuhn's ucs-fonts), a row down; the lines and blocks our own; what
    that font has not: ours of 8 dots, two and two together."""
    font, code, rows = {}, None, None
    for line in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fonts", "src", "4x6.bdf")):
        word = line.split()
        if word[0] == "ENCODING":
            code = int(word[1])
        elif word[0] == "BITMAP":
            rows = []
        elif word[0] == "ENDCHAR":
            font[code], rows = [0] + rows + [0], None
        elif rows is not None:
            rows.append(int(word[0], 16) >> 4)
    out = []
    for c in range(256):
        u = ord(LOW[c - 1]) if 0 < c < 32 else 0x2302 if c == 127 else ord(bytes([c]).decode("cp437")) if c else 32
        if c in LINES:
            out.append(list(lines(LINES[c], 4)))
        elif c in HALVES:
            out.append(list(HALVES[c]))
        elif u in font:
            out.append(font[u])
        elif c == 255:
            out.append([0] * 8)
        else:
            out.append([sum(8 >> i for i in range(4) if b >> (6 - 2 * i) & 3) for b in bytes.fromhex(DRAWN[c][0])])
    if any(len(g) != 8 for g in out):
        sys.exit("mkcp437.py: 4 x 8")
    return out


def tables():
    pc, own, text = [], [], ""
    for code in range(256):
        if code in LINES or code in DRAWN:
            pc.append(len(own))
            if code in LINES:
                own.append(lines(LINES[code]))
                text += {"1010": "|", "2020": "|", "0101": "-", "0202": "="}.get(LINES[code], "+")
            else:
                own.append(bytes.fromhex(DRAWN[code][0]))
                text += DRAWN[code][1]
        else:
            pc.append(0x80 | screen_code(AS.get(code) or chr(code)))
    if len(own) > 128 or any(len(o) != 8 for o in own):
        sys.exit("mkcp437.py: at most 128 of 8 rows")
    return pc, own, text


def main():
    pc, own, text = tables()
    with open(sys.argv[1], "w") as f:
        f.write('; Made by tools/dev/mkcp437.py: do not edit.\n        .export Pc, PcOwn, PcAscii, PcNarrow, PcMarks\n        .segment "RODATA"\nPc:\n')
        for n in range(0, 256, 16):
            f.write("        .byte " + ", ".join("$%02X" % b for b in pc[n:n + 16]) + "\n" * (n == 240) + "\n" * (n != 240))
        f.write("PcAscii:\n")
        for n in range(0, len(text), 16):
            f.write("        .byte " + ", ".join("$%02X" % ord(c) for c in text[n:n + 16]) + "\n")
        f.write('; What only the making of the letters needs (guru.cfg).\n        .segment "PCFONT"\nPcOwn:\n')
        for o in own:
            f.write("        .byte " + ", ".join("$%02X" % b for b in o) + "\n")
        f.write("; What stands on the letters from $%02X on (draw80.s Marks).\nPcMarks:\n" % MARKED)
        for n in range(0, len(MARKS), 16):
            f.write("        .byte " + ", ".join("$%02X" % b for b in MARKS[n:n + 16]) + "\n")
        f.write("; 4 x 8: two rows a byte, the upper one high.\nPcNarrow:\n")
        for g in narrow():
            f.write("        .byte " + ", ".join("$%X%X" % (g[i], g[i + 1]) for i in range(0, 8, 2)) + "\n")
    if sys.argv[2:]:
        from PIL import Image
        im = Image.new("L", (16 * 8, 16 * 8))
        for code, p in enumerate(pc):
            if p < 128:
                for y, row in enumerate(own[p]):
                    for x in range(8):
                        im.putpixel((code % 16 * 8 + x, code // 16 * 8 + y), 255 * (row >> (7 - x) & 1))
        im.resize((16 * 8 * 5, 16 * 8 * 10), 0).save(sys.argv[2])


if __name__ == "__main__":
    main()
