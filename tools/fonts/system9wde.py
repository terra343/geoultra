# GeoUltra128's system font for 80 columns, German (as system9de.py is to
# system9.py): system9w.py with the German letters in the DIN 66003 places,
# for German GEOS programs. The glyphs are GeoUltra's own design; so are the
# widths of the changed characters (German GEOS 128's were not measured).

import importlib.util
import os

_spec = importlib.util.spec_from_file_location(
    "system9w", os.path.join(os.path.dirname(os.path.abspath(__file__)), "system9w.py"))
en = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(en)

HEIGHT, BASELINE, SET_WIDTH = en.HEIGHT, en.BASELINE, en.SET_WIDTH

GERMAN_WIDTHS = {'@': 7, '[': 8, '\\': 8, ']': 7, '{': 7, '|': 8, '}': 7, '~': 7}

WIDTHS = list(en.WIDTHS)
for _c, _w in GERMAN_WIDTHS.items():
    WIDTHS[ord(_c) - 32] = _w

rows = en.rows

GLYPHS = dict(en.GLYPHS)
GLYPHS.update({
    # paragraph sign
    '@': rows(".####.", "##....", ".####.", "##..##", ".####.", "....##", ".####."),
    # capitals: the dots on row 0, the letter on rows 1-6
    '[': rows("##...##", "..###..", ".##.##.", "##...##", "#######", "##...##", "##...##"),
    '\\': rows("##...##", ".#####.", "##...##", "##...##", "##...##", "##...##", ".#####."),
    ']': rows("##..##", "......", "##..##", "##..##", "##..##", "##..##", ".####."),
    # small letters: the dots on row 0, the letter at x-height (rows 2-6)
    '{': rows("##..##", "......", ".####.", "....##", ".#####", "##..##", ".#####"),
    '|': rows(".##.##.", ".......", ".#####.", "##...##", "##...##", "##...##", ".#####."),
    '}': rows("##..##", "......", "##..##", "##..##", "##..##", "##..##", ".#####"),
    # sharp s, with a descender
    '~': rows(".####.", "##..##", "##.##.", "##..##", "##..##", "##..##", "##.##.", "##...."),
})
