#!/usr/bin/env python3
"""GeoUltra's texts by number in VICE (docs/design/LOCALISATION.md): the
kernal's GetText (gettext.s, through guText) for every text of
lang/texts.txt, in English and with guLang on the German table; a text cut
at its buffer, r0-r3 kept; a made-up language pack put in German's bank, as
one from the stick will be, that lacks a text (English then); then the
desktop's error box in both languages. Screens:
build/harness/gush/lang-*.png.
Usage: tests/lang/texts.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
from gushvice import Gush, KEY_STUB  # noqa: E402
import mktexts  # noqa: E402
import reumap  # noqa: E402  (tools/dev/harness: src/inc/reumap.inc)

BUF, REGS = 0x7F42, 0x7FC0
ENGLISH = reumap.TEXTS                              # (German the bank after it)
GERMAN = ENGLISH + 1
GU_TEXT, GU_LANG = 0xC0EB, 0xC0ED


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    texts = mktexts.source(os.path.join(ROOT, "lang", "texts.txt"))
    german = {n: t for n, _, _, t in mktexts.translated(texts, os.path.join(ROOT, "lang", "de.po"))[0]}
    g = Gush("lang", 6741, [])
    check, v = g.check, g.v

    def call(code, t=1.5):
        app = bytes(v.mem_get(0x849B, 0x849C))          # once, from MainLoop
        v.mem_set(KEY_STUB, bytes([0xA9, app[0], 0x8D, 0x9B, 0x84, 0xA9, app[1], 0x8D, 0x9C, 0x84]) + bytes(code))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        time.sleep(t)
        v.ping()

    def text(num, size=mktexts.DRAWN):               # (the longest a text may be)
        """GetText: the text, and whether r0-r3L came back."""
        v.mem_set(BUF, b"\xEE" * 66)
        code = [0xA2, 6, 0xBD, REGS & 0xFF, REGS >> 8, 0x95, 2, 0xCA, 0x10, 0xF8,      # r0-r3L
                0xA9, num & 0xFF, 0xA2, num >> 8, 0x20, 0, 0,
                0xA2, 6, 0xB5, 2, 0x9D, (REGS + 8) & 0xFF, REGS >> 8, 0xCA, 0x10, 0xF8, 0x60]
        here = KEY_STUB + 10 + len(code)
        code[15:17] = [here & 0xFF, here >> 8]
        regs = bytes([BUF & 0xFF, BUF >> 8, 0x12, 0x34, size, 0x56, 0x78])
        v.mem_set(REGS, regs)
        call(code + [0x6C, GU_TEXT & 0xFF, GU_TEXT >> 8], 0.3)
        data = bytes(v.mem_get(BUF, BUF + 65))
        return data[:data.index(0)] if 0 in data else data, bytes(v.mem_get(REGS + 8, REGS + 14)) == regs

    def error(code, name):
        v.mem_set(k["entryName"], b"LETTER\0")
        call([0xA2, code, 0x4C, k["Error"] & 0xFF, k["Error"] >> 8], 4)
        g.png(name)
        got = bytes(v.mem_get(k["textBuf"], k["textBuf"] + 47))
        g.queue("\r", settle=3)
        return got[:got.index(0)]

    pictures = {n for n, name, _, _, _ in texts if name.startswith("PIC_")}    # (buttons.py)
    try:
        v.resume()
        time.sleep(14)
        v.ping()
        for lang, bank, want in (("English", ENGLISH, {n: t for n, _, _, t, _ in texts}), ("German", GERMAN, german)):
            v.mem_set(GU_LANG, bytes([bank]))
            wrong = [n for n in want if n not in pictures and text(n) != (mktexts.encode(want[n], ""), True)]
            check("%s: all %d texts, r0-r3 kept" % (lang, len(want) - len(pictures)), wrong, [])
        check("a text cut at its buffer", text(1, 6), (b"Nicht", True))
        check("no such text: empty", text(2000), (b"", True))
        check("German error box (lang-de.png)", error(3, "lang-de"), mktexts.encode(german[1], ""))
        check("an error by number", error(0x77, "lang-de-number"), b"fehlgeschlagen: Fehler $77")
        pack = mktexts.table([(1, "X", None, "Geen plaats op het station.")], "nl", "0.9.4")
        v.mem_set(0x6000, pack[:0x1040])                # a pack over the German table
        fetch = [0xA9, 0, 0x85, 2, 0x85, 4, 0x85, 5, 0xA9, 0x60, 0x85, 3, 0xA9, 0x40, 0x85, 6, 0xA9, 0x10, 0x85, 7,
                 0xA9, GERMAN, 0x85, 8, 0xA0, 0x90]
        v.mem_set(REGS, b"\0")
        op = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))["SysRAMOp"]
        call(fetch + [0x4C, op & 0xFF, op >> 8])
        check("a pack's text", text(1), (b"Geen plaats op het station.", True))
        check("one it lacks: in English", text(2), (b"The directory is full.", True))
        v.mem_set(GU_LANG, bytes([ENGLISH]))
        check("English error box (lang-en.png)", error(3, "lang-en"), b"Not enough room on the drive.")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
