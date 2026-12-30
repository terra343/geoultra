#!/usr/bin/env python3
"""The desktop's own picture buttons (PIC_ in lang/texts.txt) in VICE, in
English and in German: each found on the screen dot for dot as mkicons.py
draws it with the language's word, and a click on it does its work: "Yes to
all" (tree.s Ask3), the splash button of GeoUltra info, pause, resume and
close in the print queue's window. That window's cancel button needs a job:
only its picture in memory is compared.
Screens: build/harness/gush/btn-<language>-*.png.
Usage: tests/lang/buttons.py [en|de]
"""
import os
import sys
import time

from langvice import ROOT, Lang, mktexts

PORT = {"en": 6752, "de": 6753}
STUB, SYS_DB_DATA, ANS_ALL = 0x033C, 0x851D, 20     # (STUB: the cassette buffer)


def test(lang):
    u = Lang(lang, "btn-" + lang, PORT.get(lang, PORT["de"]))
    k, g, v = u.k, u.g, u.v
    size = {name: room for _, name, room, _, _ in u.texts}

    def picture(name):
        """(cards wide, the 16 rows' bytes) of the button."""
        font, mktexts.mkicons.font = mktexts.mkicons.font, mktexts.letters.WithLetters(mktexts.letters.EN, lang)
        cards = size[name] // 8
        data = bytes(mktexts.mkicons.icon(u.words[u.number[name]].decode("latin-1"), size[name]))
        mktexts.mkicons.font = font
        return cards, [data[i:i + cards] for i in range(0, len(data), cards)]

    def find(name):
        """The middle of the button on the screen, or None."""
        cards, want = picture(name)
        data = bytes(v.mem_get(0xA000, 0xA000 + 7999))
        row = lambda y, x: bytes(data[(y >> 3) * 320 + c * 8 + (y & 7)] for c in range(x, x + cards))
        for y in range(0, 200 - 15):
            for x in range(0, 41 - cards):
                if row(y, x) == want[0] and all(row(y + n, x) == want[n] for n in range(16)):
                    return x * 8 + cards * 4, y + 7
        return None

    def button(name, screen):
        at = find(name)
        g.png("btn-%s-%s" % (lang, screen))
        g.check("%s: the button %s on the screen" % (lang, u.words[u.number[name]].decode("latin-1")), bool(at), True)
        return at

    def settle(t):
        v.resume()
        time.sleep(t)
        v.ping()

    def press(at):
        if at:
            g.click(*at)
        settle(3)

    try:
        u.start()
        # GeoUltra info
        u.call(k["About"], settle=4)
        press(button("PIC_SPLASH", "about"))
        g.check("%s: the splash after a click on it" % lang, find("PIC_SPLASH"), None)
        g.png("btn-%s-splash" % lang)
        splash = bytes(v.mem_get(0xA000, 0xBF3F))
        for _ in range(4):                              # (a click can be lost on a busy PC)
            g.click(300, 100)
            settle(4)
            if bytes(v.mem_get(0xA000, 0xBF3F)) != splash:
                break
        # Yes to all: Ask3 in overlay 2, asked from a stub of our own
        go, ask = k["OvlGo"], k["Ask3"]
        v.mem_set(STUB, bytes([0xA9, k["path"] & 0xFF, 0xA2, k["path"] >> 8,
                               0x20, go & 0xFF, go >> 8, 2, ask & 0xFF, ask >> 8]))
        u.call(STUB, settle=4)
        at = button("PIC_YESALL", "yesall")
        press(at)
        g.check("%s: the answer after a click on it" % lang, v.mem_get(SYS_DB_DATA, SYS_DB_DATA)[0], ANS_ALL)
        u.call(k["Back"], settle=4)
        # The print queue
        u.call(k["QueueWin"], settle=4)
        room = mktexts.PIC_ROOM
        want = mktexts.picture("PIC_CANCEL", size["PIC_CANCEL"], next(
            t for _, n, _, t in mktexts.translated(u.texts, "en" if lang == "en" else os.path.join(ROOT, "lang", lang + ".po"))[0]
            if n == "PIC_CANCEL"), lang)
        got = bytes(v.mem_get(k["CancelIcon"], k["CancelIcon"] + room - 1))
        g.check("%s: the cancel button's picture in memory" % lang, got[:len(want)] == want, True)
        press(button("PIC_PAUSE", "queue"))
        press(button("PIC_RESUME", "queue-paused"))
        button("PIC_PAUSE", "queue-resumed")
        press(button("PIC_CLOSE", "queue-close"))
        g.check("%s: the window closed" % lang, find("PIC_CLOSE"), None)
    finally:
        g.stop()
    return g.ok


if __name__ == "__main__":
    ok = [test(lang) for lang in (sys.argv[1:] or ["en", "de"])]
    sys.exit(0 if all(ok) else 1)
