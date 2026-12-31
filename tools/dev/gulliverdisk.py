#!/usr/bin/env python3
"""A D81 to try GUlliver and GUru with: gulliverdisk.py OUT.d81 (make gulliver guru first).
Read back: the save box, GUru and GUlliver must be on it by their names (a disk with a test
program in the box's place once went to a real machine).
"""
import os
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg                                             # noqa: E402
import mkappsdnp                                            # noqa: E402

FILES = {"GU Place Box": "placebox/placebox", "GUru": "guru/guru", "GUlliver": "gulliver/gulliver"}


def main():
    out = sys.argv[1]
    name = os.path.splitext(os.path.basename(out))[0].lower()[:16]
    args = [localcfg.C1541, "-format", name + ",gu", "d81", out]
    for f in FILES.values():                                # (a VLIR file last: c1541 writes only one block of
        args += ["-geoswrite", os.path.join(ROOT, "build", f + ".cvt")]     # a sequential one behind it)
    subprocess.run(args, check=True, capture_output=True)
    there = [bytes(e)[3:19].rstrip(b"\xa0").decode("latin1") for e in mkappsdnp.Image(out).entries()]
    if there != list(FILES):
        sys.exit("%s has %s" % (out, there))
    print(out, there)


if __name__ == "__main__":
    main()
