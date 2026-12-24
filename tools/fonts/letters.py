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

LETTERS = {"en": "", "de": "\u00e4\u00f6\u00fc\u00df\u00c4\u00d6\u00dc"}

# a letter: its width and rows, as in system9.py
SHAPES = dict((c, (DE.WIDTHS[ord(d) - 32], DE.GLYPHS[d]))
              for c, d in zip(LETTERS["de"], "{|}~[\\]"))


class WithLetters:
    """BASE (EN or DE) with LANGUAGE's letters (SHAPES), for mkfont.build."""
    def __init__(self, base, language, shapes=SHAPES):
        extra = LETTERS[language]
        self.HEIGHT, self.BASELINE = base.HEIGHT, base.BASELINE
        self.SET_WIDTH = getattr(base, "SET_WIDTH", 0)
        self.WIDTHS = list(base.WIDTHS) + [shapes[c][0] for c in extra]
        self.GLYPHS = dict(base.GLYPHS)
        self.GLYPHS.update((chr(FIRST + i), shapes[c][1]) for i, c in enumerate(extra))
