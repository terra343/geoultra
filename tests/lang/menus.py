#!/usr/bin/env python3
"""The desktop's menus with their texts by number (docs/design/
LOCALISATION.md) in VICE, in English and in German: each menu opened by a
click, its items on the screen dot for dot as this test draws them from
the font (tools/gwps.py Font): the text at the left, its key
({right}) right-aligned 4 pixels before the menu's edge; the menus under
their titles, each as wide as its texts; view > view with "*" before the
view in use. The language's letters (codes 129 and up) come from its
table by the kernal's LangFont, called as the cold start does (VICE has no
SETTINGS.INI); the test draws them from tools/fonts/letters.py. Screens:
build/harness/gush/menu-<language>-<menu>.png.
Usage: tests/lang/menus.py [en|de]
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for part in (("tests", "gush"), ("tools", "dev"), ("tools",)):
    sys.path.insert(0, os.path.join(ROOT, *part))
from gushvice import Gush, KEY_STUB  # noqa: E402
import gwps  # noqa: E402
import letters  # noqa: E402  (tools/fonts, by mktexts)
import mkfont  # noqa: E402
import mktexts  # noqa: E402

GU_LANG, ENTER_DESKTOP = 0xC0ED, 0xC22C
BASE, PORT = 0xD800, {"en": 6742, "de": 6743}
MENUS = ("geosMenu", "fileMenu", "viewMenu", "goMenu", "clipMenu")


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def test(lang):
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    texts = mktexts.source(os.path.join(ROOT, "lang", "texts.txt"))
    path = "en" if lang == "en" else os.path.join(ROOT, "lang", lang + ".po")
    words = {n: mktexts.encode(t, name) for n, name, _, t in mktexts.translated(texts, path)[0]}
    image = mkfont.build(letters.WithLetters(letters.EN, lang))
    font = gwps.Font(image)
    kern = labels(os.path.join(ROOT, "build", "kernal64.lbl"))
    g = Gush("menu-" + lang, PORT[lang], [])
    check, v = g.check, g.v

    def table(name):
        t = bytes(v.mem_get(k[name], k[name] + 7 + 13 * 5))
        return {"top": t[0], "bottom": t[1], "left": t[2] | t[3] << 8, "right": t[4] | t[5] << 8, "n": t[6] & 31,
                "texts": [t[7 + 5 * i] | t[8 + 5 * i] << 8 for i in range(t[6] & 31)]}

    def screen():
        data = bytes(v.mem_get(0xA000, 0xA000 + 7999))
        return lambda x, y: data[(y >> 3) * 320 + (x >> 3) * 8 + (y & 7)] >> (7 - (x & 7)) & 1

    def drawn(text):
        """The columns of a text: a list of 9-dot columns."""
        cols, style = [], 0
        for c in text:
            if c in (24, 27):
                style = gwps.BOLD if c == 24 else 0
            elif c >= 32:
                w, rows, _ = font.cell(c, style)
                cols += [[r[x] for r in rows] for x in range(w)]
        return cols

    def compare(name, mark=None):
        """The open menu NAME: (items as drawn here, the ones that differ)."""
        t, dot, same, bad = table(name), screen(), 0, []
        for i, at in enumerate(t["texts"]):
            if at >> 11 == BASE >> 11:
                text = words[at - BASE]
            else:
                raw = bytes(v.mem_get(at, at + 40))
                text = raw[:raw.index(0)]
                if mark is not None:
                    text = (b"* " if i == mark[0] else b"  ") + words[mark[1] + i]
            left, _, key = text.partition(bytes([mktexts.RIGHT]))
            a, b = drawn(left), drawn(key)
            y, right = t["top"] + 14 * i + 3, t["right"] - 4
            got = [[dot(t["left"] + 4 + x, y + r) for r in range(9)] for x in range(right - t["left"] - 4)]
            want = a + [[0] * 9] * (len(got) - len(a) - len(b)) + b
            if got == want:
                same += 1
            else:
                bad.append(text)
        return same, bad

    try:
        v.resume()
        time.sleep(14)
        v.ping()
        if lang != "en":                                # the desktop started again in it
            v.mem_set(GU_LANG, bytes([mktexts_bank(lang)]))
            app = bytes(v.mem_get(0x849B, 0x849C))
            sub, ovl = KEY_STUB + 16, kern["OvlCall"]   # (LangFont's stub: init.s)
            v.mem_set(KEY_STUB, bytes([0xA9, app[0], 0x8D, 0x9B, 0x84, 0xA9, app[1], 0x8D, 0x9C, 0x84,
                                       0x20, sub & 0xFF, sub >> 8, 0x4C, ENTER_DESKTOP & 0xFF, ENTER_DESKTOP >> 8,
                                       0x20, ovl & 0xFF, ovl >> 8, 170, 3]))
            v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
            v.resume()
            time.sleep(12)
            v.ping()
        g.png("menu-%s-bar" % lang)
        x, want = 0, []
        titles = [b"geos"] + [words[n] for n, name, _, _, _ in texts if name.startswith("MENU_")]
        for title in titles:
            want.append(x)
            x += len(drawn(title)) + 8
        check("%s: the menus under their titles" % lang, [table(m)["left"] for m in MENUS], want)
        dot, bar, edge = screen(), [], table("mainMenu")["right"]
        check("%s: the bar's frame at 150 or right of the last title" % lang, edge, max(150, x))
        for title, at in zip(titles, want):             # each title, to the frame at x 150
            cols = drawn(title)
            if [[dot(at + 4 + x, 3 + r) for r in range(9)] for x in range(len(cols))] != cols:
                bar.append(title)
        check("%s: the titles as drawn here, the bar's frame right of them" % lang,
              (bar, [dot(edge, y) for y in range(14)]), ([], [1] * 14))
        def says(name, *parts):                         # text NAME with its %1, %2, %3
            text = words[next(n for n, t, _, _, _ in texts if t == name)]
            for i, part in enumerate(parts):
                text = text.replace(b"%%%d" % (i + 1), str(part).encode())
            return text

        def shown(text, x0, x1, y0, y1):
            """The text (plain or bold, also inverted) somewhere in the area."""
            dot = screen()
            rows = [int("".join(str(dot(x, y)) for x in range(320)), 2) for y in range(y0, y1)]
            for style in (b"", bytes([24])):
                cols = drawn(style + text)
                n, full = len(cols), (1 << len(cols)) - 1
                glyphs = [int("".join(str(c[r]) for c in cols), 2) for r in range(1, 8)]
                for flip in (0, full):
                    for y in range(len(rows) - 6):
                        if any(all((rows[y + r] >> (320 - x - n) & full) == glyphs[r] ^ flip for r in range(7))
                               for x in range(x0, x1 - n + 1)):
                            return True
            return False

        for name in ("SIDE_DRIVES",):
            check("%s: the side panel's heading %s" % (lang, says(name)), shown(says(name), 0, 80, 16, 190), True)
        n = v.mem_get(k["count"], k["count"])[0] - (v.mem_get(k["path"] + 1, k["path"] + 1)[0] != 0)
        for name, parts in (("STAT_ENTRY" if n == 1 else "STAT_ENTRIES", (n,)), ("STAT_TASK", (1,))):
            check("%s: the status line: %s" % (lang, says(name, *parts)), shown(says(name, *parts), 0, 320, 191, 200), True)
        g.keys([0x80 | ord("a")], settle=2)
        name = "STAT_ENTRY_SEL" if n == 1 else "STAT_ENTRIES_SEL"
        check("%s: all selected: %s" % (lang, says(name, n, n)), shown(says(name, n, n), 0, 320, 191, 200), True)
        g.png("menu-%s-status" % lang)
        for m, at in zip(MENUS, want):
            g.click(at + 8, 6)
            g.png("menu-%s-%s" % (lang, m))
            same, bad = compare(m)
            t = table(m)
            check("%s %s: its items as drawn here (%d of %d), %d-%d"
                  % (lang, m, same, t["n"], t["left"], t["right"]), bad, [])
            if m == "clipMenu":                         # its title inverted: not past the frame
                dot = screen()
                check("%s: the last title's highlight inside the bar" % lang,
                      [dot(edge + 1 + n, y) for n in range(8) for y in range(14)], [0] * 112)
            if m == "viewMenu":                         # its second item: view > view
                g.click(at + 10, t["top"] + 14 + 6)
                g.png("menu-%s-viewsMenu" % lang)
                n = next(n for n, name, _, _, _ in texts if name == "VIEWS_LIST")
                same, bad = compare("viewsMenu", (v.mem_get(k["viewMode"], k["viewMode"])[0], n))
                check("%s view > view: \"*\" before the view in use (%d of 3)" % (lang, same), bad, [])
                sub = table("viewsMenu")
                check("%s view > view: beside its menu" % lang, sub["left"], t["right"] - 19)
            g.click(300, 180)                           # closed: a press outside
    finally:
        g.stop()
    return g.ok


def mktexts_bank(lang):
    return {"en": 9, "de": 10}[lang]                    # (reumap.inc REU_TEXTS, REU_TEXTS_DE)


if __name__ == "__main__":
    ok = [test(lang) for lang in (sys.argv[1:] or ["en", "de"])]
    sys.exit(0 if all(ok) else 1)
