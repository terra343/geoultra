#!/usr/bin/env python3
"""tools/geosdisk.py (docs/manuals/TOOLS_MANUAL.md; the user's request of
2026-11-18): new GEOS disks in D64, D71 and D81 (free blocks as c1541
counts them, the GEOS signature and a border block), files added from
CVTs (GeoUltra's own: the desktop, a printer driver, gush) and from
another image, listed, extracted again (the same bytes), deleted (the
blocks back), renamed; CVTs exchanged with VICE's c1541 both ways
(c1541 -geoswrite of ours, ours of c1541 -geosread), the content the
same; a DNP with a folder (mkdir, add --folder, extract, rename,
delete); a Lynx archive packed and read back. Run after `make`.
Usage: tests/tools/geosdisk_test.py
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import geosdisk  # noqa: E402
from mkappsdnp import Image, read_cvt  # noqa: E402
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "tools"))
import localcfg  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness", "tools")
C1541 = localcfg.C1541
TOOL = [sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")]
CVTS = [os.path.join(ROOT, "build", p) for p in ("desktop/desktop.cvt", "printer/epson.cvt", "gush/gush.cvt")]


def run(*args):
    r = subprocess.run(TOOL + list(args), capture_output=True, text=True)
    if r.returncode:
        raise SystemExit("geosdisk %s: %s" % (" ".join(args), r.stderr))
    return r.stdout


def content(img, name):
    g = img.gfile(img.find(name))
    return g.header[2:] if g.header else None, \
        [r for r in g.records if r not in (None, "end")] if g.records else g.data


def make_g64(d64, cbmarc):
    """A G64 of D64 (35 tracks), as described above."""
    enc = {v: k for k, v in cbmarc.GCR.items()}
    spt = lambda t: 21 if t <= 17 else 19 if t <= 24 else 18 if t <= 30 else 17

    def gcr(data):
        bits = "".join("{:05b}".format(enc[b >> 4]) + "{:05b}".format(enc[b & 15]) for b in data)
        return bits
    tracks = []
    start = 0
    for t in range(1, 36):
        bits = ""
        for s in range(spt(t)):
            blk = d64[(start + s) * 256:(start + s + 1) * 256]
            hdr = bytes([0x08, s ^ t ^ 0x41 ^ 0x42, s, t, 0x42, 0x41, 0x0F, 0x0F])
            x = 0
            for b in blk:
                x ^= b
            bits += "1" * 40 + gcr(hdr) + "01010101" * 9
            bits += "1" * 40 + gcr(bytes([0x09 if t == 2 else 0x07]) + blk + bytes([x]))
            bits += "0000000000" * 2 + "01010101" * 8       # (not GCR: as on real disks)
        start += spt(t)
        bits += "0" * (-len(bits) % 8)
        raw = bytes(int(bits[i:i + 8], 2) for i in range(0, len(bits), 8))
        if t == 1:                                  # the last sector round the end
            raw = raw[-300:] + raw[:-300]
        tracks.append(raw)
    head = bytearray(b"GCR-1541\0" + bytes([84]) + (7928).to_bytes(2, "little"))
    table = bytearray(84 * 4 * 2)
    body = bytearray()
    at = len(head) + len(table)
    for i, raw in enumerate(tracks):
        table[8 * i:8 * i + 4] = (at + len(body)).to_bytes(4, "little")
        body += len(raw).to_bytes(2, "little") + raw.ljust(7928, b"\x55")
    return bytes(head + table + body)


def main():
    os.makedirs(OUT, exist_ok=True)
    ok = True

    def check(title, good, detail=""):
        nonlocal ok
        ok = ok and good
        print("%s %s%s" % ("pass" if good else "FAIL", title, "" if good else ": %s" % (detail,)))
    names = [read_cvt(p).name for p in CVTS]
    for kind, empty in (("d64", 663), ("d71", 1327), ("d81", 3159)):
        path = os.path.join(OUT, "t." + kind)
        if os.path.exists(path):
            os.remove(path)
        run("new", path, "--name=Test", "--id=GT")
        d = geosdisk.Disk(path)
        c = subprocess.run([C1541, path, "-list"], capture_output=True, text=True).stdout
        check("%s: empty, %d blocks free (c1541 too), GEOS disk" % (kind, empty),
              d.blocks_free() == empty and "%d blocks free" % empty in c and d.border() is not None,
              (d.blocks_free(), c[-60:]))
        run("add", path, *CVTS)
        listed = run("list", path)
        check("%s: three files added and listed" % kind, all(n in listed for n in names), listed)
        xdir = os.path.join(OUT, "x-" + kind)
        run("extract", path, "--out=" + xdir)
        back = all(read_cvt(os.path.join(xdir, n + ".cvt")).records == read_cvt(p).records
                   and read_cvt(os.path.join(xdir, n + ".cvt")).header[2:] == read_cvt(p).header[2:]
                   for p, n in zip(CVTS, names))
        check("%s: extracted again, header and records the same" % kind, back)
        before = geosdisk.Disk(path).blocks_free()
        run("delete", path, names[1])
        run("rename", path, names[2], "Renamed")
        d = geosdisk.Disk(path)
        check("%s: deleted (blocks back) and renamed" % kind,
              d.blocks_free() > before and d.find(names[1]) is None and d.find("Renamed") is not None)
    dnp = os.path.join(OUT, "t.dnp")                    # DNP: a folder
    if os.path.exists(dnp):
        os.remove(dnp)
    run("new", dnp, "--tracks=4")
    empty = geosdisk.Disk(dnp).blocks_free()
    run("mkdir", dnp, "Folder")
    run("add", dnp, CVTS[0], "--folder=Folder")
    run("add", dnp, CVTS[1])
    listed = run("list", dnp)
    check("dnp: a folder, a file in it and one in the root",
          "Folder/" + names[0] in listed and names[1] in listed, listed)
    xdir = os.path.join(OUT, "x-dnp")
    run("extract", dnp, "Folder/" + names[0], "--out=" + xdir)
    got = read_cvt(os.path.join(xdir, "Folder_" + names[0] + ".cvt"))
    check("dnp: the folder's file extracted the same",
          got.records == read_cvt(CVTS[0]).records and len(os.listdir(xdir)) == 1, os.listdir(xdir))
    run("rename", dnp, "Folder/" + names[0], "Renamed")
    run("delete", dnp, "Folder/Renamed", names[1])
    d = geosdisk.Disk(dnp)
    check("dnp: renamed and deleted in the folder, the blocks back (the folder's 2 kept)",
          d.blocks_free() == empty - 2 and d.find("Folder/Renamed") is None, (d.blocks_free(), empty))
    lnx = os.path.join(OUT, "t.lnx")                    # Lynx: pack, read back
    run("pack", lnx, *CVTS)
    _, files = geosdisk.load(lnx)
    check("lynx: GeoUltra's CVTs packed and read back the same",
          [(f.header[2:], f.records) for f in files]
          == [(read_cvt(p).header[2:], read_cvt(p).records) for p in CVTS], [f.name for f in files])
    cdisk = os.path.join(OUT, "c.d81")
    if os.path.exists(cdisk):
        os.remove(cdisk)
    cmd = [C1541, "-format", "cross,cc", "d81", cdisk]
    for n in names:
        cmd += ["-geoswrite", os.path.join(OUT, "x-d81", n + ".cvt")]
    subprocess.run(cmd, capture_output=True)
    ours = Image(os.path.join(OUT, "t.d64"))
    theirs = Image(cdisk)
    check("c1541 reads our CVTs: the same content", content(theirs, names[0]) == content(ours, names[0]))
    vc = os.path.join(OUT, "vc.cvt")
    subprocess.run([C1541, cdisk, "-geosread", names[0], vc], capture_output=True)
    m = os.path.join(OUT, "m.d64")
    if os.path.exists(m):
        os.remove(m)
    run("new", m)
    run("add", m, vc)
    check("we read c1541's CVT: the same content", content(Image(m), names[0]) == content(ours, names[0]))
    import zipfile                                  # an image inside a zip, its
    zp = os.path.join(OUT, "z.zip")                 # name also beside the zip (as
    with zipfile.ZipFile(zp, "w") as z:             # after unpacking it: the tools
        z.write(m, "m.d64")                         # manual's example failed, 2026-11-25)
    here = os.getcwd()
    os.chdir(OUT)
    try:
        out = run("extract", "z.zip:m.d64", "--out=" + os.path.join(OUT, "x-zip"))
    finally:
        os.chdir(here)
    check("extract z.zip:m.d64 (m.d64 beside it too)", names[0] in out, out.strip())
    # G64 (#36): a D64 written as GCR the way originals are: each block's
    # data mark $07, on track 2 $09 (GEOS 2.5's protection); the two bytes
    # after each checksum not GCR; track 1's last sector round the end
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import cbmarc
    d64 = bytes((i * 7 + i // 256) & 255 for i in range(683 * 256))   # (no zeros: a lost
                                                    # sector reads back as zeros)
    g64 = make_g64(d64, cbmarc)
    back, missing = cbmarc.g64_to_d64(g64)
    check("g64: every sector read back (marks $07 and $09, bytes after the checksum, wrap round)",
          (missing, back == d64), (0, True))
    # A "/" inside a name (#48): on a D64 the name taken whole; on a DNP
    # "\\/" inside a name, "/" between folders; a rename stays in its folder
    seq = os.path.join(OUT, "K")
    open(seq, "wb").write(b"photos\r")
    d64 = os.path.join(OUT, "slash.d64")
    for f in (d64, os.path.join(OUT, "slash.dnp")):
        if os.path.exists(f):
            os.remove(f)
    run("new", d64)
    run("add", d64, seq, "--seq")
    run("rename", d64, "K", "MONTH/YEAR")
    check("d64: rename to MONTH/YEAR keeps the whole name", "MONTH/YEAR " in run("list", d64))
    out = run("extract", d64, "MONTH/YEAR", "--out=" + os.path.join(OUT, "x-slash"))
    check("d64: extract MONTH/YEAR", out.strip().endswith("MONTH_YEAR.seq"), out)
    dnp = os.path.join(OUT, "slash.dnp")
    run("new", dnp, "--tracks=2")
    run("mkdir", dnp, "Photos")
    run("add", dnp, seq, "--seq", "--folder=Photos")
    run("rename", dnp, "Photos/K", "Photos/MONTH\\/YEAR")
    check("dnp: rename to MONTH\\/YEAR in a folder", "Photos/MONTH\\/YEAR " in run("list", dnp))
    r = subprocess.run(TOOL + ["rename", dnp, "Photos/MONTH\\/YEAR", "Other/X"],
                       capture_output=True, text=True)
    check("dnp: a rename into another folder refused", r.returncode == 1 and "keeps a file" in r.stderr,
          r.stderr)
    run("delete", dnp, "Photos/MONTH\\/YEAR")
    check("dnp: delete by the escaped name", "MONTH" not in run("list", dnp))
    print("geosdisk_test: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
