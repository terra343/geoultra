"""screen128.py - the two screens of x128, read from their pixels: shared by
tests/smoke/c128.py (the boot ROM's test screen) and harness128.py (the
GEOS 128 oracle). A screen is what Vice.screen_pixels() gives: (width,
height, one colour number a pixel)."""
import os
import sys

import localcfg                         # tools/ (the caller sets sys.path)
import vicemon

# The VDC's 16 colours (RGBI), as numbered by the chip.
RGBI = bytes(c for n in range(16) for c in (
    (0xAA if n & 8 else 0) + (0x55 if n & 1 else 0),
    (0xAA if n & 4 else 0) + (0x55 if n & 1 else 0),
    (0xAA if n & 2 else 0) + (0x55 if n & 1 else 0)))


def glyphs():
    """8 bytes of pixels -> character, from the C128's character ROM as VICE
    has it: the upper/lower case sets of both halves (64 and 128 mode)."""
    near = os.path.join(os.path.dirname(os.path.dirname(localcfg.X128_HEADLESS)), "share", "vice")
    for d in (near, "/usr/share/vice", "/usr/local/share/vice", "/usr/lib/vice"):
        name = os.path.join(d, "C128", "chargen-390059-01.bin")
        if os.path.exists(name):
            break
    else:
        sys.exit("FAIL VICE's C128 character ROM not found")
    rom = open(name, "rb").read()
    out = {}
    for base in (0x0800, 0x1800):
        for code in range(0x7F, -1, -1):
            char = chr(code + 0x60) if 1 <= code <= 26 else chr(code)
            if 0x20 <= ord(char) < 0x7F:
                out[rom[base + code * 8:base + code * 8 + 8]] = char
    return out


def read_text(screen, chars, columns, margin, title_text):
    """The 25 rows of text in a screen's pixels; an unknown cell is ~. Where
    the text starts depends on the machine and the video standard: the
    title (row 1, column 1 after the margin) is looked for."""
    w, h, pix = screen
    ground = max(set(pix), key=pix.count)

    def cell(left, top, row, column):
        at = (top + row * 8) * w + left + column * 8
        return chars.get(bytes(sum((pix[at + y * w + x] != ground) << (7 - x) for x in range(8))
                               for y in range(8)), "~")

    def title(left, top):
        return all(cell(left, top, 1, margin + 1 + i) == c for i, c in enumerate(title_text))

    for top in range(h - 200 + 1):
        for left in range(w - columns * 8 + 1):
            if title(left, top):
                return ["".join(cell(left, top, r, c) for c in range(columns)).rstrip()
                        for r in range(25)]
    return ["title not found in %d x %d pixels" % (w, h)] + [""] * 24


def save_bw(screen, path):
    """Black and white: everything that is not the most common colour is
    white."""
    from PIL import Image
    w, h, pix = screen
    ground = max(set(pix), key=pix.count)
    Image.frombytes("L", (w, h), bytes(0 if p == ground else 255 for p in pix)).save(path)


def save_png(screen, path, vdc):
    """In the screen's own colours."""
    from PIL import Image
    w, h, pix = screen
    img = Image.frombytes("P", (w, h), pix)
    palette = list(RGBI if vdc else vicemon.VICE_PALETTE)
    img.putpalette(palette + [0] * (768 - len(palette)))
    img.convert("RGB").resize((w, h * 2) if vdc else (w * 2, h * 2)).save(path)
