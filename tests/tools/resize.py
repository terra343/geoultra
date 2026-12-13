#!/usr/bin/env python3
"""tools/geosdisk.py resize (a DNP to another number of tracks, as
GeoUltra resizes one at its mount; the user's DNP work for 1.0,
2026-12-13): a new 8-track DNP with files grown to 20 tracks (the files
the same, the new tracks free, the BAM's last track 20), shrunk to 4
(the same), refused below a used block (track 7 marked in use: "files
lie up to track 7"), --out leaving the image as it was. No VICE needed.
Usage: tests/tools/resize.py
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import geosdisk  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness", "tools")
GD = [sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")]
ok = True


def check(title, got, want):
    global ok
    good = got == want
    ok = ok and good
    print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)))


def gd(*args):
    r = subprocess.run(GD + list(args), capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).strip()


def listing(path):
    return [l for l in gd("list", path)[1].splitlines() if not l.endswith("GEOS disk")]


def main():
    os.makedirs(OUT, exist_ok=True)
    img = os.path.join(OUT, "resize.dnp")
    for p in (img,):
        if os.path.exists(p):
            os.remove(p)
    gd("new", img, "--tracks=8", "--name=Resize test")
    prg = os.path.join(OUT, "rsdata")
    open(prg, "wb").write(bytes([1, 8]) + bytes((i * 7) & 0xFF for i in range(3000)))
    gd("add", img, prg)
    before = listing(img)
    rc, out = gd("resize", img, "--tracks=20")
    d = geosdisk.Disk(img)
    check("grown to 20 tracks: the size, the BAM's last track", (rc, d.tracks, d.get((1, 2))[8]), (0, 20, 20))
    check("grown: the files the same", listing(img), before)
    check("grown: the new tracks free", all(d.free[(t, s)] for t in range(9, 21) for s in range(256)), True)
    rc, out = gd("resize", img, "--tracks=4")
    d = geosdisk.Disk(img)
    check("shrunk to 4: the size, the BAM's last track", (rc, d.tracks, d.get((1, 2))[8]), (0, 4, 4))
    check("shrunk: the files the same", listing(img), before)
    gd("resize", img, "--tracks=8")
    d = geosdisk.Disk(img)
    d.free[(7, 100)] = False                    # a block in use on track 7
    d.save()
    rc, out = gd("resize", img, "--tracks=5")
    check("refused below a used block", (rc != 0, "track 7" in out), (True, True))
    check("refused: the image as it was", geosdisk.Disk(img).tracks, 8)
    copy = os.path.join(OUT, "resize-copy.dnp")
    rc, out = gd("resize", img, "--tracks=12", "--out=" + copy)
    check("--out: the copy 12 tracks, the image still 8",
          (rc, geosdisk.Disk(copy).tracks, geosdisk.Disk(img).tracks), (0, 12, 8))
    rc, out = gd("resize", prg, "--tracks=5")
    check("not a DNP: refused", rc != 0, True)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
