#!/usr/bin/env python3
"""mkcompanion.py - GeoUltra Companion's pictures, from the start screen's
own drawing in mksplash.py (imported, so a change there follows here):

    splash.png   the start screen's upper part, "Companion" for the tagline
    header.png   the U, the window and "GeoUltra" side by side (Help > Info)
    idi8b.png    the start screen's small idi8b logo, in the logo's own colours
    icon*.png    the U with its shadow; icon.ico (Windows), icon.icns (macOS)

All in the C64's pixels; the Companion enlarges them by whole factors.
Needs Pillow, as mksplash.py does. The files are in git: run it after a
change of the drawing (make companion-pictures); test_parts.py checks that.

Usage: mkcompanion.py [FOLDER]      (default: tools/companion/pictures)
"""
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "..", "..", "companion", "pictures")


def drawing():
    """mksplash.py as a module: importing it draws the screen. Its settings
    come from the arguments and the environment, here none."""
    argv, sys.argv = sys.argv, sys.argv[:1]
    for name in ("SPLASH_LAYOUT", "GU_KERNAL", "GU_VERSION"):
        os.environ.pop(name, None)
    sys.path.insert(0, HERE)
    try:
        import mksplash
    finally:
        sys.argv = argv
        sys.path.remove(HERE)
    return mksplash


gu = drawing()
PAPER = gu.PALETTE[gu.BACKGROUND]
PICTURE_H = gu.BAND_ROW * 8                     # above the black band
WORD_Y = 116                                    # mksplash's "GeoUltra", 24 lines
LOGO_BOX = (gu.U_X - 6, gu.U_Y, gu.WX + gu.WW, gu.U_Y + 60)


def screen():
    """The start screen above its band."""
    image = Image.new("RGB", (gu.W, PICTURE_H))
    image.putdata([gu.PALETTE[(gu.ink if gu.pix[y][x] else gu.paper)[y // 8][x // 8]]
                   for y in range(PICTURE_H) for x in range(gu.W)])
    return image


def big_text(image, text, top):
    """TEXT centred in GeoUltra's system font, bold, twice as large."""
    glyphs, widths = gu.font.GLYPHS, gu.font.WIDTHS
    dots, x = set(), 0
    for c in text:
        for row, line in glyphs[c].items():
            for col, dot in enumerate(line):
                if dot == "#":
                    dots |= {(x + col, row), (x + col + 1, row)}
        x += widths[ord(c) - 32] + 1
    left = (image.width - 2 * (max(x for x, _ in dots) + 1)) // 2
    first = min(y for _, y in dots)
    for x, y in dots:
        image.paste(gu.PALETTE[gu.INK], (left + 2 * x, top + 2 * (y - first),
                                         left + 2 * x + 2, top + 2 * (y - first) + 2))


def splash():
    image = screen()
    image.paste(PAPER, (0, WORD_Y + 24, gu.W, PICTURE_H))       # (the tagline)
    big_text(image, "Companion", WORD_Y + 32)
    return image


def header():
    whole = screen()
    logo = whole.crop(LOGO_BOX)
    left = (gu.W - gu.total) // 2
    word = whole.crop((left, WORD_Y, left + gu.total, WORD_Y + 24))
    image = Image.new("RGB", (logo.width + 16 + word.width, logo.height), PAPER)
    image.paste(logo, (0, 0))
    image.paste(word, (logo.width + 16, (logo.height - word.height) // 2))
    return image


def idi8b():
    colours = {c64: rgb for rgb, c64 in gu.LOGO_COLOURS.items()}
    letters, units = gu.logo()
    image = Image.new("RGB", (sum(w for _, w, _ in letters) + 4 * (len(letters) - 1), units))
    x = 0
    for c, width, dots in letters:
        for px, py in dots:
            image.putpixel((x + px, py), colours[c])
        x += width + 4
    return image


def icon(size):
    """The U with its shadow on a clear ground: the drawing itself in 64
    pixels, its pixels repeated above that; below, a pixel stands for a
    square of them and has what most of these have."""
    if size >= 64:
        image = Image.new("RGBA", (64, 64))
        step, factor = 1, size // 64
    else:
        image = Image.new("RGBA", (size, size))
        step, factor = 64 // size, 1
    dx, dy = 12 - gu.U_X, 4 - gu.U_Y            # (whole squares also in 16 pixels)
    solid = {(x + dx, y + dy) for x, y in gu.solid}
    shadow = {(x + dx, y + dy) for x, y in gu.shadow}
    rim = {(x + a, y + b) for x, y in solid for a, b in ((-1, 0), (0, 1), (-1, 1))}
    blue = gu.PALETTE[gu.LBLUE]
    for y in range(image.height):
        for x in range(image.width):
            square = {(x * step + a, y * step + b) for a in range(step) for b in range(step)}
            if 2 * len(square & solid) >= len(square):
                image.putpixel((x, y), (*blue, 255))
            elif 2 * len(square & (shadow - solid)) >= len(square):
                if step == 4:                   # (too small for the dither)
                    image.putpixel((x, y), (*blue, 128))
                elif (x + y) % 2 == 0 and (step > 1 or (x, y) not in rim):
                    image.putpixel((x, y), (*blue, 255))
    return image.resize((image.width * factor,) * 2, Image.NEAREST)


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else FOLDER
    os.makedirs(folder, exist_ok=True)

    def path(name):
        return os.path.join(folder, name)
    for name, image in (("splash", splash()), ("header", header()), ("idi8b", idi8b())):
        image.save(path(name + ".png"), optimize=True)
    icons = {size: icon(size) for size in (16, 32, 64, 128, 256, 512, 1024)}
    for size in (16, 32, 64, 256):
        icons[size].save(path("icon%d.png" % size), optimize=True)
    windows = [icons[size] for size in (256, 64, 32, 16)]
    windows[0].save(path("icon.ico"), sizes=[i.size for i in windows], append_images=windows[1:])
    icons[1024].save(path("icon.icns"), append_images=[icons[s] for s in icons if s < 1024])


if __name__ == "__main__":
    main()
