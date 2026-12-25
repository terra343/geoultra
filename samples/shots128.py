#!/usr/bin/env python3
"""The C128's screenshots of its sample brochure and quick start guide
(samples/c128/*.toml), taken in x128 (headless) from the current build
(make system128): the 80-column desktop with the sample disk on drive A and
GeoUltra's system drive E, in English and German, and GeoLudo (the author's
own game; tests/desktop80/l1.py 80 FOLDER, cropped) in 80 columns. Only GeoUltra's own content is shown.
Writes samples/shots/c128/*.png (the VDC's 640 x 200 with its lines doubled,
or the VIC-II's 320 x 200 doubled), which are committed so the documents
build without VICE. Needs build/samples/geoultra-samples.d81 (make samples).
Usage: samples/shots128.py [en] [de]
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(ROOT, *p) for p in (("tools", "dev", "harness"), ("tools",), ("tests", "desktop80"))]
import harness  # noqa: E402
import screen128  # noqa: E402
import w1  # noqa: E402
from t1 import DOWN, RETURN, Tasks, start128  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
from w1 import APP, INFO, PANES, VAR, table  # noqa: E402

SHOTS = os.path.join(ROOT, "samples", "shots", "c128")
BANK = harness.DRIVE_BANK
GU_LANG, LANGUAGES = 0xC0ED, {"en": 12, "de": 13}      # guLang: the bank of the texts
NATIONALITY = 0xC010
GU_DATES = 0xC0EE                                       # guDates: 1 25.12.2026
CLOCK = ((0xDC0B, 0x83), (0xDC0A, 0x42), (0xDC09, 0), (0xDC08, 0))      # 3:42 pm (CIA 1)


def reu(disk, kind):
    """The system's REU with DISK (KIND: 3 D81, 4 DNP) on drive A."""
    img = open(disk, "rb").read()
    data = bytearray(open(os.path.join(ROOT, "build", "system128.reu"), "rb").read())
    data[0x010100:0x010105] = b"GUMT\x01"
    data[0x010120:0x010124] = bytes([kind, BANK, len(img) >> 16 if kind == 4 else 0, 0])
    data[BANK << 16:(BANK << 16) + len(img)] = img
    path = os.path.join(ROOT, "build", "samples", "shots128-%d.reu" % os.getpid())
    open(path, "wb").write(data)
    return path


def save(v, name):
    """The screen without its border, 640 x 400."""
    from PIL import Image
    wide = v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80 != 0
    tmp = os.path.join(ROOT, "build", "samples", "shot-%d.png" % os.getpid())
    screen128.save_png(v.screen_pixels(vdc=wide), tmp, wide)
    im = Image.open(tmp)
    x, y = (w1.LEFT, w1.TOP * 2) if wide else ((im.width - 640) // 2, (im.height - 400) // 2)
    im.crop((x, y, x + 640, y + 400)).save(os.path.join(SHOTS, name + ".png"), optimize=True)
    os.remove(tmp)
    print(name, flush=True)


def desktop(lang):
    tag = "" if lang == "en" else "-" + lang
    path = reu(os.path.join(ROOT, "build", "samples", "geoultra-samples%s.d81" % tag), 3)
    with start128.system128(options=["-VDC64KB", "-reuimage", path], columns=80) as v:
        d = Tasks(v, 80)
        cid = v.checkpoint(d.kernal["LangFont"], temporary=False)
        v.resume()                                      # (in the start, the settings read:
        v.wait_event(RESP_CHECKPOINT, timeout=60)       # the language's font follows)
        v.mem_set(GU_LANG, bytes([LANGUAGES[lang]]), APP)
        v.mem_set(GU_DATES, bytes([lang == "de"]), APP)
        v.mem_set(NATIONALITY, bytes([lang == "de"]), APP)      # (charset=de: names with umlauts)
        v.delete_checkpoint(cid)
        d.at_mainloop()
        d.picture()
        for a, b in CLOCK:
            v.mem_set(a, bytes([b]), "io")
        d.on(3)

        def shot(name):
            d.move(420, 150)
            d.on(0.7)
            save(v, name + tag)
        d.key(RETURN, 3)                                # drive A's folder
        d.picture()
        shot("list")
        d.key(DOWN)
        d.key(DOWN)
        d.key(INFO, 3)                                  # a document's information box
        d.picture()
        shot("info")
        d.press(RETURN)
        d.picture()
        d.key(PANES, 3)
        d.picture()
        d.picture()
        d.on(2)                                         # (the pointer an arrow again)
        shot("panes")
        d.key(PANES, 3)
        d.picture()
        d.picture()
        d.click(254, 22)                                # the toolbar's view: the information panel
        d.click(300, 78)
        d.on(2)
        d.picture()
        shot("panel")
        while d.byte("viewMode") != 2:                  # back to the wide list
            d.click(254, 22)
            d.picture()
        d.mouse(12, 6, s=2)                             # geos: the last item switches
        save(v, "menu" + tag)
        d.click(420, 190)
        d.picture()
        d.popup()
        save(v, "tasks" + tag)
    os.remove(path)


def main():
    os.makedirs(SHOTS, exist_ok=True)
    for what in sys.argv[1:] or ["en", "de"]:
        desktop(what)


if __name__ == "__main__":
    main()
