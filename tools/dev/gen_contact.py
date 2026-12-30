#!/usr/bin/env python3
"""A contact sheet for a release post: screenshots of any size in a grid with a
caption each, in the style of gen_collage.py (which is for four VIC stream
captures): dark background, green borders, idi8b logo in the C64's colours, name,
version and repository URL.

Usage: gen_contact.py OUT.png NAME VERSION TAGLINE COLUMNS SHOT CAPTION [SHOT CAPTION ...]
C64 and C128 screens (640x400) keep their dots; others are made to fit.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont
from gen_collage import BG, CYAN, FONT, GREEN, ROOT, WHITE, YELLOW

TW, GAP, M, HEAD, CAP = 640, 28, 36, 150, 46


def main():
    out, name, version, tagline, cols = sys.argv[1:6]
    cols, rest = int(cols), sys.argv[6:]
    shots = [(Image.open(f).convert("RGB"), c) for f, c in zip(rest[::2], rest[1::2])]
    rows = [shots[n:n + cols] for n in range(0, len(shots), cols)]
    heights = [400 if all(im.width / im.height > 1.4 for im, _c in row) else 540 for row in rows]
    tops = [HEAD + sum(h + CAP + GAP for h in heights[:n]) for n in range(len(rows) + 1)]
    img = Image.new("RGB", (M * 2 + cols * TW + (cols - 1) * GAP, tops[-1] + 40), BG)
    d = ImageDraw.Draw(img)
    logo = Image.open(ROOT + "/tools/dev/splash/idi8b-logo.png").convert("RGBA")
    img.paste(logo, (M, (HEAD - logo.height) // 2), logo)
    big, mid, small = (ImageFont.truetype(FONT, s) for s in (64, 40, 28))
    x = M + logo.width + 40
    d.text((x, 22), name, font=big, fill=CYAN)
    d.text((x + d.textlength(name + " ", font=big), 40), version, font=mid, fill=YELLOW)
    d.text((x, 98), tagline, font=small, fill=WHITE)
    for n, (im, caption) in enumerate(shots):
        x, y, th = M + n % cols * (TW + GAP), tops[n // cols], heights[n // cols]
        if im.size != (TW, 400):
            f = min(TW / im.width, th / im.height)
            im = im.resize((round(im.width * f), round(im.height * f)), Image.LANCZOS)
        px, py = x + (TW - im.width) // 2, y + (th - im.height) // 2
        img.paste(im, (px, py))
        d.rectangle((px - 3, py - 3, px + im.width + 2, py + im.height + 2), outline=GREEN, width=3)
        assert d.textlength(caption, font=small) <= TW, caption
        d.text((x + TW // 2, y + th + 24), caption, font=small, fill=WHITE, anchor="mm")
    d.text((img.width - M, img.height - 24), "github.com/xahmol/geoultra", font=small, fill=GREEN, anchor="rm")
    img.save(out)


if __name__ == "__main__":
    main()
