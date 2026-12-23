#!/usr/bin/env python3
"""mkpsmetrics.py - tools/companion/psmetrics.py: the character widths of the
PDF base 14 fonts, which the Companion's PostScript converter (psread.py)
needs to give each word the width GeoUltra's PostScript asks for.

The widths are read with Ghostscript from its URW fonts, which have the
same metrics as Adobe's Core 14 AFM files. Only for developers; the file it
writes is kept in git, the Companion needs no Ghostscript. Run again when
gwps.NATIONAL gets letters.

    tools/dev/mkpsmetrics.py [output file]
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import gwps                                             # noqa: E402

TEXT = ["Times-Roman", "Times-Bold", "Times-Italic", "Times-BoldItalic",
        "Helvetica", "Helvetica-Bold", "Helvetica-Oblique", "Helvetica-BoldOblique"]
COURIER = ["Courier", "Courier-Bold", "Courier-Oblique", "Courier-BoldOblique"]  # (all 600)
PI = ["Symbol", "ZapfDingbats"]
EXTRA = sorted({g for _off, glyphs in gwps.NATIONAL.values() for g in glyphs.values()})


def widths():
    """{font: ([widths of codes 32-255], {extra glyph: width})}"""
    ps = ["/w {(x) dup 0 4 -1 roll put stringwidth pop round cvi =} def"]
    for name in TEXT + PI:
        ps.append("/%s findfont 1000 scalefont setfont 32 1 255 {w} for" % name)
    for name in TEXT:                       # the national letters, at code 1
        for glyph in EXTRA:
            ps.append("/%s findfont dup length dict begin {1 index /FID ne {def} {pop pop} ifelse} forall "
                      "/Encoding Encoding 256 array copy def Encoding 1 /%s put currentdict end "
                      "/Tmp exch definefont 1000 scalefont setfont 1 w /Tmp undefinefont" % (name, glyph))
    out = subprocess.run(["gs", "-q", "-dNODISPLAY", "-dBATCH", "-dNOPAUSE", "-"],
                         input="\n".join(ps) + "\n", capture_output=True, text=True, check=True).stdout
    values = iter(int(v) for v in out.split())
    table = {name: ([next(values) for _ in range(224)], {}) for name in TEXT + PI}
    for name in TEXT:
        table[name][1].update((glyph, next(values)) for glyph in EXTRA)
    assert next(values, None) is None
    return table


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "tools", "companion", "psmetrics.py")
    out = ['"""Character widths (1/1000 of the size) of the PDF base 14 fonts: the',
           "metrics of Adobe's Core 14 AFM files, read with Ghostscript from its",
           "metric-compatible URW fonts. Written by tools/dev/mkpsmetrics.py: do not",
           'edit. WIDTHS[font] is for codes 32-255 of the font\'s own encoding',
           '(StandardEncoding for the text fonts); EXTRA[font] for the national',
           'letters. Courier: 600 for every character."""',
           "WIDTHS = {"]
    extra = []
    for name, (codes, glyphs) in widths().items():
        out.append('    "%s": (' % name)
        for i in range(0, 224, 16):
            out.append("        " + " ".join("%d," % v for v in codes[i:i + 16]))
        out.append("    ),")
        if glyphs:
            extra.append('    "%s": {%s},' % (name, ", ".join('"%s": %d' % kv for kv in glyphs.items())))
    out += ["}", "EXTRA = {"] + extra + ["}",
            'for _name in ("%s"):' % '", "'.join(COURIER),
            "    WIDTHS[_name] = (600,) * 95 + (0,) * 129",
            "    EXTRA[_name] = dict.fromkeys(EXTRA[\"Helvetica\"], 600)"]
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
