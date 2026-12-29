"""For the language tests (menus.py, boxes.py): GeoUltra's desktop in VICE
in a language, its texts as this module draws them from the font
(tools/gwps.py Font), to be found on the screen dot for dot. The
language's letters (codes 129 and up) come from its table by the kernal's
LangFont, called as the cold start does (VICE has no SETTINGS.INI); drawn
here from tools/fonts/letters.py."""
import os
import re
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

GU_LANG, GU_DATES, GU_HOURS, ENTER_DESKTOP = 0xC0ED, 0xC0EE, 0xC0F0, 0xC22C
BANK = {"en": 12, "de": 13, "nl": 13}                    # (reumap.inc REU_TEXTS, REU_TEXTS_DE)


def labels(*path):
    """The first address of each name in a label file under build/."""
    out = {}
    for line in open(os.path.join(ROOT, "build", *path)):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


class Lang:
    def __init__(self, lang, name, port, **options):
        self.words_of(lang, name)
        self.k, self.kern = labels("desktop", "desktop.lbl"), labels(os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")
        self.g = Gush(name, port, [], **options)
        self.v = self.g.v

    def words_of(self, lang, name):
        self.lang = lang
        self.texts = mktexts.source(os.path.join(ROOT, "lang", "texts.txt"))
        path = "en" if lang == "en" else os.path.join(ROOT, "lang", lang + ".po")
        self.words = {n: mktexts.encode(t, name) for n, name, _, t in mktexts.translated(self.texts, path)[0]}
        self.number = {name: n for n, name, _, _, _ in self.texts}
        self.font = gwps.Font(mkfont.build(letters.WithLetters(letters.EN, lang)))

    @classmethod
    def on(cls, g, lang="en"):
        """The texts on the screen of a Gush that runs already."""
        self = cls.__new__(cls)
        self.words_of(lang, "on")
        self.g, self.v = g, g.v
        return self

    def start(self):
        """The desktop on the screen, in the language."""
        v = self.v
        v.resume()
        time.sleep(14)
        v.ping()
        if self.lang != "en":                           # the desktop started again in it
            v.mem_set(GU_LANG, bytes([BANK[self.lang]]))
            app = bytes(v.mem_get(0x849B, 0x849C))
            sub, ovl = KEY_STUB + 16, self.kern["OvlCall"]      # (LangFont's stub: init.s)
            v.mem_set(KEY_STUB, bytes([0xA9, app[0], 0x8D, 0x9B, 0x84, 0xA9, app[1], 0x8D, 0x9C, 0x84,
                                       0x20, sub & 0xFF, sub >> 8, 0x4C, ENTER_DESKTOP & 0xFF, ENTER_DESKTOP >> 8,
                                       0x20, ovl & 0xFF, ovl >> 8, 170, 3]))
            v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
            v.resume()
            time.sleep(12)
            v.ping()

    def call(self, routine, a=0, settle=6):
        """A routine of the desktop's core, from its MainLoop (appMain)."""
        tick, v = self.k["ClockTick"], self.v
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        time.sleep(settle)
        v.ping()

    def screen(self):
        """A function: the dot at x, y (1 set)."""
        data = bytes(self.v.mem_get(0xA000, 0xA000 + 7999))
        return lambda x, y: data[(y >> 3) * 320 + (x >> 3) * 8 + (y & 7)] >> (7 - (x & 7)) & 1

    def drawn(self, text):
        """The columns of a text: a list of 9-dot columns."""
        cols, style = [], 0
        for c in text:
            if c in (24, 27):
                style = gwps.BOLD if c == 24 else 0
            elif c >= 32:
                w, rows, _ = self.font.cell(c, style)
                cols += [[r[x] for r in rows] for x in range(w)]
        return cols

    def says(self, name, *parts):
        """Text NAME with its %1, %2, %3."""
        return re.sub(rb"%([123])", lambda m: (lambda p: p if isinstance(p, bytes) else str(p).encode())(
            parts[int(m[1]) - 1]), self.words[self.number[name]])

    def shown(self, text, x0, x1, y0, y1):
        """The text (plain or bold, also inverted) somewhere in the area."""
        dot = self.screen()
        rows = [int("".join(str(dot(x, y)) for x in range(320)), 2) for y in range(y0, y1)]
        for style in (b"", bytes([24])):
            cols = self.drawn(style + text)
            n, full = len(cols), (1 << len(cols)) - 1
            glyphs = [int("".join(str(c[r]) for c in cols), 2) for r in range(1, 8)]
            for flip in (0, full):
                for y in range(len(rows) - 6):
                    if any(all((rows[y + r] >> (320 - x - n) & full) == glyphs[r] ^ flip for r in range(7))
                           for x in range(x0, x1 - n + 1)):
                        return True
        return False
