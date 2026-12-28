#!/usr/bin/env python3
"""A release collage: four Ultimate 64 screenshots (OBS captures of the
VIC stream, 1920x1080) in a 2x2 grid in the style of the social preview
(gen_social_preview.py): dark background, each C64 screen cropped out of
the frame in a green border with a caption, a header with the idi8b logo
(C64 colours), the name and version, and the repository URL.

Usage: gen_collage.py OUT.png [--mask=N:x0,y0,x1,y1 ...] SHOT1 CAP1 SHOT2 CAP2 SHOT3 CAP3 SHOT4 CAP4
  SHOT may also be a 384x272 frame of the VIC stream (shot.py)
  SHOT '-'   an empty tile ("screenshot to come")
  --mask     blurs a box of tile N's screenshot (0-3; coordinates in the
             1920x1080 capture), e.g. the network address in gufetch
VERSION in the environment sets the header's version (default below).
TAGLINE the line under it.
Made for 0.9.2 Beta 3 (2026-12-12).
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = "/usr/share/fonts/truetype/ubuntu/UbuntuMono[wght].ttf"
BG, CYAN, YELLOW, WHITE, GREEN = (16, 16, 16), (16, 235, 235), (235, 235, 16), (235, 235, 235), (15, 235, 16)
TW, TH = 800, 500                       # a tile: the C64 screen 320x200 at 2.5x
GAP, M, HEAD, CAP = 32, 40, 150, 52
W = M * 2 + TW * 2 + GAP
H = HEAD + (TH + CAP + GAP) * 2 + M - GAP + 50


MASKS = {}                              # path -> [(x0, y0, x1, y1)] in the 1920x1080 shot


def screen(path):
    im = Image.open(path).convert("RGB")
    for box in MASKS.get(path, []):     # network details blurred (strong enough
        part = im.crop(box)             # that the text cannot be read back)
        im.paste(part.filter(ImageFilter.GaussianBlur(9)), box[:2])
    if im.size == (384, 272):           # a VIC stream frame (GeoUTools' shot.py)
        im = im.crop((32, 35, 352, 235)).resize((TW * 2, TH * 2), Image.NEAREST)
        return im.resize((TW, TH), Image.LANCZOS)
    # the C64's 320x200 screen inside the OBS frame (border cut off)
    return im.crop((362, 132, 1562, 932)).resize((TW, TH), Image.LANCZOS)


def main():
    out, args = sys.argv[1], sys.argv[2:]
    masks = []
    while args and args[0].startswith("--mask="):   # --mask=N:x0,y0,x1,y1
        n, box = args[0][7:].split(":")
        masks.append((int(n), tuple(int(v) for v in box.split(","))))
        args = args[1:]
    for n, box in masks:
        MASKS.setdefault(args[2 * n], []).append(box)
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    logo = Image.open(ROOT + "/tools/dev/splash/idi8b-logo.png").convert("RGBA")
    logo = logo.resize((logo.width, logo.height), Image.NEAREST)
    img.paste(logo, (M, (HEAD - logo.height) // 2), logo)
    ft, fv, fc, fu = (ImageFont.truetype(FONT, s) for s in (64, 40, 30, 28))
    x0 = M + logo.width + 40
    d.text((x0, 22), "GeoUltra", font=ft, fill=CYAN)
    d.text((x0 + d.textlength("GeoUltra ", font=ft), 40), os.environ.get("VERSION", "0.9.5 Beta 6"), font=fv, fill=YELLOW)
    d.text((x0, 98), os.environ.get("TAGLINE", "GEOS for the Commodore 64 with an Ultimate"), font=fc, fill=WHITE)
    for i in range(4):
        shot, cap = args[2 * i], args[2 * i + 1]
        x = M + (i % 2) * (TW + GAP)
        y = HEAD + (i // 2) * (TH + CAP + GAP)
        if shot == "-":
            d.rectangle((x, y, x + TW - 1, y + TH - 1), fill=(60, 60, 60))
            d.text((x + TW // 2, y + TH // 2), "(screenshot to come)", font=fc, fill=WHITE, anchor="mm")
        else:
            img.paste(screen(shot), (x, y))
        d.rectangle((x - 4, y - 4, x + TW + 3, y + TH + 3), outline=GREEN, width=4)
        d.text((x + TW // 2, y + TH + 12), cap, font=fc, fill=WHITE, anchor="mt")
    url = "github.com/xahmol/geoultra"
    d.text((W - M, H - 20), url, font=fu, fill=GREEN, anchor="rb")
    img.save(out)
    print(out, img.size)


if __name__ == "__main__":
    main()
