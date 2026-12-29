#!/usr/bin/env python3
"""CVT files as other programs write them (found 2026-12-29 in 88 real ones): "PRG
formatted GEOS file" also before a sequential file, and without " V1.0" after
it. GeoUltra reads one as its data (FE_READ) and copies it to a GEOS drive as
a GEOS file; a file that only starts alike stays a file. An emulated Ultimate, C64.
Usage: tests/uci/cvtread.py
"""
import os
import shutil
import subprocess
import sys

import vicestick

sys.path.insert(0, os.path.join(vicestick.ROOT, "tests", "engine"))
import feharness as fh  # noqa: E402

FE_CLOSE, FE_OPEN, FE_READ = 4, 13, 14
PORT = 6793
STRUCT_MISMAT = 10
DATA = b"The data of a sequential file."
SIGNS = (b"SEQ formatted GEOS file V1.0", b"PRG formatted GEOS file V1.0", b"PRG formatted GEOS file")


def cvts(folder):
    """One sequential CVT by geosapp.py, with each signature; one marked VLIR."""
    raw, spec = os.path.join(folder, "raw.bin"), os.path.join(folder, "raw.toml")
    open(raw, "wb").write(DATA)
    open(spec, "w").write('[file]\nname = "RAW"\ntype = "DATA"\nclass = "Raw"\n')
    out = os.path.join(folder, "s0.cvt")
    subprocess.run([sys.executable, os.path.join(vicestick.ROOT, "tools", "dev", "geosapp.py"), spec, raw, out],
                   check=True, stdout=subprocess.DEVNULL)
    whole = bytearray(open(out, "rb").read())
    for n, sign in enumerate(SIGNS):
        whole[30:58] = sign.ljust(28, b"\0")
        whole[3:19] = (b"SIGN%d" % n).ljust(16, b"\xa0")
        open(os.path.join(folder, "s%d.cvt" % n), "wb").write(whole)
    whole[21] = 1
    open(os.path.join(folder, "vlir.cvt"), "wb").write(whole)
    whole[21], whole[30:53] = 0, b"PRG formatted GEOS disk"
    open(os.path.join(folder, "other.cvt"), "wb").write(whole)
    return bytes(whole)


def main():
    root = vicestick.stick("cvtread")
    home = os.path.join(root, "Usb0", "GEOULTRA")
    os.makedirs(home)
    other = cvts(os.path.join(root, "Usb0"))

    def mounts(d81):
        shutil.copy(d81, os.path.join(home, "b.d81"))
        open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
            "[geoultra]\r\nformat=1\r\n[drives]\r\nB=/usb0/GEOULTRA/b.d81\r\n")

    e = fh.Engine("cvtread", PORT, os.path.join(vicestick.BIN, "x64sc"), vicestick.options(root), mounts)

    def content(path):
        """FE_OPEN's error, or 0 and the first 64 bytes FE_READ gives."""
        x, h, _ = e.fe(FE_OPEN, s0=path, r2=0)
        if x:
            return x, b""
        x, _, r = e.fe(FE_READ, r1=fh.PWDBUF, r2=64, y=h)
        got = bytes(e.v.mem_get(fh.PWDBUF, fh.PWDBUF + 63))[:r[2]]
        e.fe(FE_CLOSE, y=h)
        return x, got

    try:
        e.start()
        for n, sign in enumerate(SIGNS):
            x, got = content("/usb0/s%d.cvt" % n)
            e.check("%s: its data" % sign.decode(), (x, got[:len(DATA)]), (0, DATA))
            e.check("copied to a GEOS drive", e.fe(fh.FE_COPY, s0="/usb0/s%d.cvt" % n, s1="/b/SIGN%d" % n)[0], 0)
            info = e.info("/b/SIGN%d" % n)
            e.check("a GEOS file there", (info[0], info[1][0], info[1][2]), (0, 3, 0))
        e.check("a VLIR one has no data as one piece", content("/usb0/vlir.cvt")[0], STRUCT_MISMAT)
        e.check("another file: read from its start", content("/usb0/other.cvt"), (0, other[:64]))
    finally:
        e.stop()
    sys.exit(0 if e.ok else 1)


if __name__ == "__main__":
    main()
