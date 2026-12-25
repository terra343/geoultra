#!/usr/bin/env python3
"""Disk images for hand tests of GeoUltra (make test-images), with
GeoUltra's own files only (its samples, fonts and drivers) and the author's
own game GeoLudo when its disks are there (LUDO_DISK, as tests/desktop80/l1.py):

    test-folders.dnp   folders: 250 files in one, five deep, an empty one,
                       names of all 16 characters, a file of each kind
    test-full.d64      a 1541 disk with a few blocks free: "disk full"
    test-1571.d71      a 1571 disk, files on both sides
    test-validate.d81  40 blocks marked used that no file has: Validate
                       gives them back
    GeoLudo.d64, GeoLudo.d81
    README.txt         what each is for

in build/testimages. Needs make samples and c1541 (VICE). Written to by the
tests: copy them again for a fresh start.
Usage: tools/dev/mktestimages.py
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402
from mkappsdnp import DNP, pad, read_cvt  # noqa: E402

OUT = os.path.join(ROOT, "build", "testimages")
CVT = os.path.join(ROOT, "build", "samples", "cvt")
LUDO = os.path.expanduser(localcfg.get("LUDO_DISK", "~/git/ludo/GEOS/GeoLudo.d81"))
MANY, LOST = 250, 40
README = """GeoUltra test images (use copies: GeoUltra writes to what is mounted)

test-folders.dnp   Many files (250): scrolling, sorting, "reading...", select
                   all, copy a lot. Deep/2/3/4/5: a folder in a folder.
                   Empty: nothing in it. Long names: 16 characters. Kinds: a
                   document, a picture, fonts, printer drivers.
test-full.d64      A few blocks free: copy something larger onto it. Expected:
                   a message that the disk is full, nothing half copied.
test-1571.d71      Mount, open, copy to and from it.
test-validate.d81  "validate disk" gives back %d lost blocks; again: none.
GeoLudo.d64/.d81   The author's game: 40 and 80 columns, colour, its own
                   switch in its GEOS menu.
*samples*.d81      GeoUltra's sample documents, English and German (-de);
                   geoultra128: for the Commodore 128, 8 inches wide.
""" % LOST


def cvt(*path):
    return os.path.join(ROOT, "build", *path)


def named(path, name):
    """The file of a CVT under another name."""
    gf = read_cvt(path)
    e = bytearray(gf.entry)
    e[3:19] = pad(name)
    gf.entry = bytes(e)
    return gf


def folders():
    d = DNP(56, "Test folders", "TF")
    letter = os.path.join(CVT, "Letter.cvt")
    for path in ("Many files", "Deep/2/3/4/5", "Empty", "Long names", "Kinds"):
        d.mkdir(path)
    for i in range(1, MANY + 1):
        d.add("Many files", named(letter, "Letter %03d" % i))
    for n, path in enumerate(("Deep", "Deep/2", "Deep/2/3", "Deep/2/3/4", "Deep/2/3/4/5"), 1):
        d.add(path, named(letter, "Level %d" % n))
    for name in ("Sixteen letters!", "A name with (1) ", "UPPER CASE NAME ", "lower case name ", "1234567890123456"):
        d.add("Long names", named(letter, name.rstrip()))
    for name in ("Brochure", "Letter", "GeoUltra logo", "Quick start 128"):
        d.add("Kinds", read_cvt(os.path.join(CVT, name + ".cvt")))
    for name in (("fonts", "gusans"), ("fonts", "guserif"), ("printer", "epson"), ("printer", "mps")):
        d.add("Kinds", read_cvt(cvt(name[0], name[1] + ".cvt")))
    d.finish()
    open(os.path.join(OUT, "test-folders.dnp"), "wb").write(d.data)


def c1541(*args):
    r = subprocess.run([localcfg.C1541, *args], capture_output=True, text=True)
    return r.returncode == 0, r.stdout


def disk(name, kind, title, files):
    path = os.path.join(OUT, name)
    if os.path.exists(path):
        os.remove(path)
    c1541("-format", title + ",gt", kind, path)
    for f in files:
        ok, _ = c1541(path, "-geoswrite", f)
        if not ok:
            sys.exit("%s: %s not written" % (name, f))
    return path


def free(path):
    out = c1541(path, "-list")[1]
    return int(out.split(" blocks free")[0].split()[-1])


def full():
    """Fonts and documents as long as they fit, then letters."""
    fonts = sorted(os.path.join(ROOT, "build", "fonts", f) for f in os.listdir(cvt("fonts")) if f.endswith(".cvt"))
    path = disk("test-full.d64", "d64", "test full", [os.path.join(CVT, "Brochure 128.cvt")])
    for f in fonts + [os.path.join(CVT, "Letter.cvt")]:
        need = -(-os.path.getsize(f) // 254)
        if need + 1 < free(path):
            c1541(path, "-geoswrite", f)
    print("test-full.d64: %d blocks free" % free(path))


def validate():
    """The 1581's BAM (40/1, 40/2; six bytes a track from $10: the free
    blocks, then a bit each, set = free) with LOST blocks taken."""
    path = disk("test-validate.d81", "d81", "test validate",
                [os.path.join(CVT, n + ".cvt") for n in ("Letter", "GeoUltra logo", "Brochure")])
    before = free(path)
    data = bytearray(open(path, "rb").read())
    entry = (39 * 40 + 1) * 256 + 0x10 + 6 * (30 - 1)           # track 30
    if data[entry:entry + 6] != bytes([40, 255, 255, 255, 255, 255]):
        sys.exit("test-validate.d81: track 30 is not empty")
    data[entry:entry + 6] = bytes(6)
    open(path, "wb").write(data)
    if before - free(path) != LOST:
        sys.exit("test-validate.d81: %d blocks fewer" % (before - free(path)))


def main():
    os.makedirs(OUT, exist_ok=True)
    folders()
    full()
    disk("test-1571.d71", "d71", "test 1571", [os.path.join(CVT, n + ".cvt") for n in (
        "Letter", "Brochure", "Quick start", "GeoUltra logo", "Brochure 128", "Quick start 128")]
        + [cvt("fonts", f + ".cvt") for f in ("guserif", "gusans", "gumono", "guschool", "gubook", "guclassic", "guscript")])
    validate()
    for f in (LUDO, LUDO[:-4] + ".d64"):
        if os.path.exists(f):
            shutil.copy(f, OUT)
    for f in os.listdir(os.path.join(ROOT, "build", "samples")):
        if f.startswith("geoultra") and f.endswith(".d81"):
            shutil.copy(os.path.join(ROOT, "build", "samples", f), OUT)
    open(os.path.join(OUT, "README.txt"), "w", newline="\r\n").write(README)
    print("\n".join(sorted(os.listdir(OUT))))


if __name__ == "__main__":
    main()
