#!/usr/bin/env python3
"""GU Folder's and GU PostScript's texts in VICE, in English and in German
(docs/design/LOCALISATION.md; src/tools/gufolder.s, src/psw), on the
screen dot for dot as langvice.py draws them:
- GU Folder: the drive's line, "No folders" on a disk without any;
- GU PostScript started with a document: the options' title with the
  document's name, the four lines of paper and look by their buttons,
  the progress box, the report (psent.py answers for the Ultimate).
Screens: build/harness/gush/tools-<language>-*.png.
Usage: tests/lang/tools.py [en|de]
"""
import os
import sys
import time

from langvice import BANK, GU_LANG, ROOT, Lang, labels

sys.path.insert(0, os.path.join(ROOT, "tools"))
from gushvice import Gush, KEY_STUB  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tests", "print"))
import localcfg  # noqa: E402
from psent import answer  # noqa: E402

PORT = {"en": 6756, "de": 6757, "nl": 6757}
DOC = localcfg.get("GEOUTOOLS_MANUAL", os.path.join(localcfg.GEOUTOOLS, "docs", "geowrite-manual-en.cvt"))
NAME = "GeoUTools UK"
BOX = (64, 256, 32, 128)
A4, LETTER, REAL, C64 = (92, 84), (148, 84), (92, 104), (148, 104)  # (options.s box: cards 1 and 8, lines 44, 64)


def language(g, lang):
    """The texts and the font of LANG, by gush's MainLoop (LangFont: init.s)."""
    v = g.v
    v.ping()
    v.mem_set(GU_LANG, bytes([BANK[lang]]))
    app, ovl = bytes(v.mem_get(0x849B, 0x849C)), labels(os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")["OvlCall"]
    sub = KEY_STUB + 13
    v.mem_set(KEY_STUB, bytes([0xA9, app[0], 0x8D, 0x9B, 0x84, 0xA9, app[1], 0x8D, 0x9C, 0x84,
                               0x4C, sub & 0xFF, sub >> 8, 0x20, ovl & 0xFF, ovl >> 8, 170, 3]))
    v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
    v.resume()
    time.sleep(1)


def test(lang):
    g = Gush("tools-" + lang, PORT[lang], [os.path.join(ROOT, "build", "tools", "gufolder.cvt"), DOC])
    check, u = g.check, Lang.on(g, lang)

    def shown(title, name, *parts, area=BOX):
        g.v.ping()
        text = u.says(name, *parts)
        check("%s %s: %s" % (lang, title, text), u.shown(text, *area), True)
        g.v.resume()

    try:
        g.start()
        if lang != "en":
            language(g, lang)
        g.v.ping()
        under = bytes(g.v.mem_get(0x0400, 0x0800))      # (gush's code; GU Folder loads over it)
        g.run('"/b/GU Folder"', settle=4)
        g.png("tools-%s-gufolder" % lang)
        drive = chr(ord("A") - 8 + g.v.mem_get(0x8489, 0x8489)[0])
        shown("GU Folder", "GUF_DRIVE", drive)
        shown("GU Folder", "GUF_NONE")
        g.click(224, 95, settle=5)                      # (OK: line 55)
        g.v.ping()
        check("%s GU Folder gives all the memory under it back" % lang, bytes(g.v.mem_get(0x0400, 0x0800)) == under, True)
        g.run('"/e/GU PostScript" "/b/%s"' % NAME, settle=6)
        g.png("tools-%s-options" % lang)
        shown("GU PostScript", "PSW_TITLE", NAME)
        shown("GU PostScript", "PSW_A4_REAL")
        for button, name in ((C64, "PSW_A4_C64"), (LETTER, "PSW_LETTER_C64"), (REAL, "PSW_LETTER_REAL"),
                             (A4, "PSW_A4_REAL")):
            g.click(*button, settle=1)
            shown("GU PostScript's buttons", name)
        seen = set()

        def wrote():                                    # the progress box, at a write
            for name, parts in (("PSW_WRITING", ()), ("PSW_READING", ()), ("PSW_PAGE", (1,)), ("PSW_PAGE", (2,))):
                text = u.says(name, *parts)
                if text not in seen and u.shown(text, 72, 247, 64, 112):
                    seen.add(text)
                    g.png("tools-%s-%s" % (lang, "page" if name == "PSW_PAGE" else "writing"))
        answer(g.v, os.path.join(ROOT, "build", "harness", "gush", "tools-%s.ps" % lang), wrote)
        check("%s GU PostScript: the progress box" % lang, sorted(seen),
              sorted([u.says("PSW_WRITING"), u.says("PSW_READING"), u.says("PSW_PAGE", 1), u.says("PSW_PAGE", 2)]))
        g.v.resume()
        time.sleep(2)
        g.png("tools-%s-report" % lang)
        shown("GU PostScript's report", "PSW_DONE")
    finally:
        g.stop()
    return g.ok


if __name__ == "__main__":
    ok = [test(lang) for lang in (sys.argv[1:] or ["en", "de"])]
    sys.exit(0 if all(ok) else 1)
