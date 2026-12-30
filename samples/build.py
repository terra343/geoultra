#!/usr/bin/env python3
"""GeoUltra's sample documents (make samples): the brochure, the quick
start guide and a short letter as geoWrite 2.1 documents (tools/gwgen.py
from samples/*.toml), the GeoUltra logo as a geoPaint picture
(tools/gptool.py, from the start picture), on one D81 image, and the
brochure and the guide as PDFs (gwgen's PostScript, ps2pdf):

    build/samples/geoultra-samples.d81
    build/samples/brochure.pdf, build/samples/quickstart.pdf

The same in German (samples/de/*.toml, charset = "de": the letters as
German GEOS stores them, #32), with the fonts they use (GU Serif GE, GU
Sans GE, GU Mono GE, make fonts) on the disk: fonts on the document's
disk come first in a program's font list (geoWrite's menu has room for
seven):

    build/samples/geoultra-samples-de.d81
    build/samples/brochure-de.pdf, build/samples/quickstart-de.pdf

The C128's (GeoUltra128: a brochure and a quick start guide of its own,
samples/c128, 8 inches wide for the 80-column screen), in both languages:

    build/samples/geoultra128-samples.d81, geoultra128-samples-de.d81
    build/samples/brochure128.pdf, quickstart128.pdf (and -de)

The national GU fonts (tools/dev/mkgufonts.py NATIONAL), all on one disk,
for the release's lang folder:

    build/samples/geoultra-fonts.d81

The screenshots the documents show are in samples/shots (made by
samples/shots.py and shots128.py in VICE, committed). Needs c1541 (VICE) and ps2pdf
(ghostscript).
Usage: samples/build.py
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build", "samples")
CVT = os.path.join(BUILD, "cvt")
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
import mkgufonts  # noqa: E402
C1541 = localcfg.C1541
FONTS = os.path.join(ROOT, "build", "fonts")
DOCS = (("letter", "Letter"), ("brochure", "Brochure"), ("quickstart", "Quick start"))
DOCS_DE = (("letter", "Brief"), ("brochure", "Brosch}re"), ("quickstart", "Schnellstart"))
DOCS128 = {"": (("brochure", "Brochure 128"), ("quickstart", "Quick start 128")),
           "de": (("brochure", "Brosch}re 128"), ("quickstart", "Schnellstart 128"))}
FONTS_DE = ("guserifge", "gusansge", "gumonoge")
FONTS_NATIONAL = [(f + " " + n[0]).lower().replace(" ", "") for n in mkgufonts.NATIONAL for f in mkgufonts.GE]


def splash():
    """build/samples/splash.png (the start picture, tools/dev/splash/mksplash.py)
    and logo.png (its upper part: the logo, the name, the line under it)."""
    os.makedirs(BUILD, exist_ok=True)
    tmp = os.path.join(BUILD, "splash")
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "splash", "mksplash.py"),
                    tmp + ".bin", tmp + "_col.bin", tmp + ".png", "Graphical desktop for the Ultimate"],
                   env=dict(os.environ, GU_KERNAL=os.path.join(ROOT, "build", "kernal64.bin")), check=True)
    from PIL import Image
    im = Image.open(tmp + ".png")
    im.crop((0, 0, im.width, im.height * 500 // 600)).save(os.path.join(BUILD, "logo.png"))


def gwgen(stem, ps=None, lang="", folder=""):
    cmd = [sys.executable, os.path.join(ROOT, "tools", "gwgen.py"),
           os.path.join(ROOT, "samples", folder, lang, stem + ".toml"), CVT]
    subprocess.run(cmd + (["--ps=" + ps] if ps else []), check=True)


def logo_picture():
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "gptool.py"), "import",
                    os.path.join(BUILD, "logo.png"), CVT, "GeoUltra logo", "--colour"],
                   check=True)          # (its shapes as set pixels in their
                                        # colours: right with and without colour)


def disk(path, names, title="GeoUltra samples", fonts=()):
    """A D81 named TITLE with the CVTs NAMES (from CVT), then the font
    CVTs FONTS (from build/fonts)."""
    if os.path.exists(path):
        os.remove(path)
    cmd = [C1541, "-format", title + ",gu", "d81", path]
    for n in names:
        cmd += ["-geoswrite", os.path.join(CVT, n + ".cvt")]
    for f in fonts:
        cmd += ["-geoswrite", os.path.join(FONTS, f + ".cvt")]
    subprocess.run(cmd, capture_output=True, check=True)
    return path


def main():
    if os.path.exists(CVT):
        shutil.rmtree(CVT)
    splash()
    logo_picture()
    for lang, docs in (("", DOCS), ("de", DOCS_DE)):
        for stem, _ in docs:
            name = stem + ("-" + lang if lang else "")
            ps = os.path.join(BUILD, name + ".ps") if stem != "letter" else None
            gwgen(stem, ps, lang)
            if ps:
                subprocess.run(["ps2pdf", ps, ps[:-3] + ".pdf"], check=True)
    print(disk(os.path.join(BUILD, "geoultra-samples.d81"), [n for _, n in DOCS] + ["GeoUltra logo"]))
    print(disk(os.path.join(BUILD, "geoultra-samples-de.d81"), [n for _, n in DOCS_DE] + ["GeoUltra logo"],
               "GU Beispiele", FONTS_DE))
    print(disk(os.path.join(BUILD, "geoultra-fonts.d81"), [], "GeoUltra fonts", FONTS_NATIONAL))
    for lang, docs in DOCS128.items():
        tag = "-" + lang if lang else ""
        for stem, _ in docs:
            ps = os.path.join(BUILD, stem + "128" + tag + ".ps")
            gwgen(stem, ps, lang, "c128")
            subprocess.run(["ps2pdf", ps, ps[:-3] + ".pdf"], check=True)
        print(disk(os.path.join(BUILD, "geoultra128-samples%s.d81" % tag),
                   [n for _, n in docs] + [(DOCS_DE if lang else DOCS)[0][1], "GeoUltra logo"],
                   "GU128 Beispiele" if lang else "GU128 samples", FONTS_DE if lang else ()))


if __name__ == "__main__":
    main()
