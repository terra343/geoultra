#!/usr/bin/env python3
"""geoWrite 2.1 opens the documents GUlliver saves (src/gulliver/save.s): the disk that
tests/uci/gulliver.py ("saving") left in build/uci/gulliver-MACHINE.d81. Drives and geoWrite as in
pastepic.py; the document opened from the list, the next page, a letter typed.
Screens: build/harness/apps/opengull-*.png (to look at); checked: each differs, no crash.
Usage: tests/apps/opengull.py MACHINE [ROW]    (ROW: the document's in the file box, from 0)
"""
import os
import shutil
import subprocess
import sys

from pastepic import OUT, ROOT, localcfg


def main():
    machine, row = sys.argv[1], int((sys.argv + ["0"])[2])
    os.makedirs(OUT, exist_ok=True)
    tag = os.path.join(OUT, "opengull-%d" % row)
    d81, sys81, toml = tag + ".d81", tag + "-geos.d81", tag + ".toml"
    shutil.copyfile(os.path.join(ROOT, "build", "uci", "gulliver-%s.d81" % machine), d81)
    shutil.copyfile(localcfg.disk("GEOS_ORACLE81", "GEOS64.D81"), sys81)
    open(toml, "w").write('[dnp]\nout = "opengull-%d.dnp"\nname = "Apps test"\nid = "AT"\ntracks = 8\nstrict = true\n\n'
                          '[sources]\ng = "%s"\n\n[[folder]]\npath = "Writing"\nfiles = ["g:GEOWRITE"]\n' % (row, sys81))
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "mkappsdnp.py"), toml], cwd=OUT, check=True, capture_output=True)
    env = dict(os.environ, APPRUN_DRIVE_A=sys81, APPRUN_DRIVE_C=d81, GEOS_APPS_DISK=tag + ".dnp", PYTHONPATH=os.path.join(ROOT, "tools", "dev", "harness"))
    click = lambda x, y, s: ["%d,%d,p" % (x, y), "w:1", "%d,%d,r" % (x, y), "w:%d" % s]
    names = ("box", "doc", "typed", "end")
    shot = lambda n: ["s:" + tag + "-%s.png" % n]
    ev = (click(103, 86, 4) + click(223, 98, 4) + click(100, 47 + 14 * row, 2) + shot("box") + click(223, 63, 14) + shot("doc") +
          ["k:!", "w:3"] + shot("typed") + ["k:#206", "w:10"] + shot("end"))
    r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"), "--wait", "12",
                        "--select", "/b/Writing/GEOWRITE", "--out", tag + ".png", "GEOWRITE"] + ev,
                       env=env, capture_output=True, text=True, timeout=600)
    print(r.stdout.strip()[-200:])
    data = [open(tag + "-%s.png" % n, "rb").read() for n in names]
    ok = r.returncode == 0 and len(set(data[:3])) == 3
    print("%s row %d opened, a letter typed" % ("pass" if ok else "FAIL", row))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
