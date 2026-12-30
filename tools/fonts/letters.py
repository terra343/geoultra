# GeoUltra's extra letters: what a language needs beyond the system font's
# characters, at the codes from 129 on in the order of LETTERS (docs/design/
# LOCALISATION.md). One language is in use at a time, so each starts at 129.
# mktexts.py puts the system font with them into the language's table
# ("fonts" there), once for each character set of programs; the kernal copies
# it over SystemFont at the start (gettext.s LangFont).
#
# The German ones are the glyphs of system9de.py (GeoUltra's own design), there
# in the DIN 66003 places.

import importlib.util
import os

FONT_ROOM = 872     # bytes at SystemFont (tools/mkfont.py --room): the
                    # system font and up to about 14 letters
FIRST = 129


def _load(name):
    spec = importlib.util.spec_from_file_location(
        name, os.path.join(os.path.dirname(os.path.abspath(__file__)), name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


EN, DE = _load("system9"), _load("system9de")

LETTERS = {"en": "", "de": "\u00e4\u00f6\u00fc\u00df\u00c4\u00d6\u00dc",
           # Dutch, French, Swedish, Spanish (2026-12-29): what their texts use
           "nl": "\u00eb\u00ef\u00f6\u00fc\u00e9\u00e8\u00f3\u00c9",
           "fr": "\u00e9\u00e8\u00ea\u00e0\u00e2\u00e7\u00f9\u00fb\u00ee\u00f4\u00c9\u00c0",
           "sv": "\u00e5\u00e4\u00f6\u00c5\u00c4\u00d6\u00e9",
           "es": "\u00e1\u00e9\u00ed\u00f3\u00fa\u00f1\u00bf\u00a1\u00c1\u00c9\u00da\u00cd",
           # Italian, Danish, Norwegian, Finnish, Polish (2026-12-30)
           "it": "\u00e0\u00e8\u00e9\u00ec\u00f2\u00f9\u00c8",
           "da": "\u00e6\u00f8\u00e5\u00c6\u00d8\u00c5\u00e9",
           "no": "\u00e6\u00f8\u00e5\u00c6\u00d8\u00c5\u00e9",
           "fi": "\u00e4\u00f6\u00c4\u00d6",
           "pl": "\u0105\u0107\u0119\u0142\u0144\u00f3\u015b\u017a\u017c\u0141\u015a\u017b"}

accents = _load("accents")


def shapes(base, de, wide=False):
    """Every letter of LETTERS from BASE (system9.py or system9w.py) and its
    German version DE."""
    out = {c: (de.WIDTHS[ord(d) - 32], de.GLYPHS[d]) for c, d in zip(LETTERS["de"], "{|}~[\\]")}
    for c in accents.LETTERS:
        ink, rows = accents.build(c, base.GLYPHS.get, wide)
        out[c] = (ink + 1, rows)
    return out


SHAPES = shapes(EN, DE)


class WithLetters:
    """BASE (EN or DE) with LANGUAGE's letters (SHAPES), for mkfont.build."""
    def __init__(self, base, language, shapes=SHAPES):
        extra = LETTERS[language]
        self.HEIGHT, self.BASELINE = base.HEIGHT, base.BASELINE
        self.SET_WIDTH = getattr(base, "SET_WIDTH", 0)
        self.WIDTHS = list(base.WIDTHS) + [shapes[c][0] for c in extra]
        self.GLYPHS = dict(base.GLYPHS)
        self.GLYPHS.update((chr(FIRST + i), shapes[c][1]) for i, c in enumerate(extra))
