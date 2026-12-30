#!/usr/bin/env python3
"""The desktop's menus with their texts by number (docs/design/
LOCALISATION.md) in VICE, in English and in German: each menu opened by a
click, its items on the screen dot for dot as this test draws them from
the font (langvice.py): the text at the left, its key
({right}) right-aligned 4 pixels before the menu's edge; the menus under
their titles, each as wide as its texts; view > view with "*" before the
view in use. Screens:
build/harness/gush/menu-<language>-<menu>.png.
Usage: tests/lang/menus.py [en|de]
"""
import sys

from langvice import Lang, mktexts

BASE, PORT = 0xD800, {"en": 6742, "de": 6743}
MENUS = ("geosMenu", "fileMenu", "viewMenu", "goMenu", "clipMenu")


def test(lang):
    u = Lang(lang, "menu-" + lang, PORT.get(lang, PORT["de"]))
    k, texts, words, g, v = u.k, u.texts, u.words, u.g, u.v
    check, screen, drawn, says, shown = g.check, u.screen, u.drawn, u.says, u.shown

    def table(name):
        t = bytes(v.mem_get(k[name], k[name] + 7 + 13 * 5))
        return {"top": t[0], "bottom": t[1], "left": t[2] | t[3] << 8, "right": t[4] | t[5] << 8, "n": t[6] & 31,
                "texts": [t[7 + 5 * i] | t[8 + 5 * i] << 8 for i in range(t[6] & 31)]}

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
        u.start()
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


if __name__ == "__main__":
    ok = [test(lang) for lang in (sys.argv[1:] or ["en", "de"])]
    sys.exit(0 if all(ok) else 1)
