#!/usr/bin/env python3
"""A theme's save cut short (issue #94; src/desktop/themetmp.s), in VICE.
The home folder is a DNP on drive C here (gushvice.py, home=), with a
THEMES folder as a power cut can leave it:
- "Lost.tmp" alone (cut between deleting the old file and renaming the
  new one): the theme Lost, listed again, its .tmp gone;
- "Kept.ini" and an incomplete "Kept.tmp" (cut while writing): Kept.ini
  as it was, the .tmp left alone;
- the same for two built-in themes: "GeoUltra.tmp" alone keeps its
  changes (not written anew as a missing built-in theme).
SETTINGS.TMP alone becomes SETTINGS.INI at the same start (#92).
Usage: tests/desktop/d62.py
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT  # noqa: E402
import apprun  # noqa: E402

GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
WHOLE = b"[theme]\r\nname=%s\r\nborder=red\r\ndesk=black on light grey\r\n"
FILES = {"Lost.tmp": WHOLE % b"Lost", "Kept.ini": WHOLE % b"Kept", "Kept.tmp": b"[theme]\r\nna",
         "GeoUltra.tmp": WHOLE % b"GeoUltra"}
SETTINGS = b"[geoultra]\r\nformat=1\r\n[system]\r\nversion=0.9.4\r\n[desktop]\r\ntheme=Lost\r\n"
NAME_MAX = 15                                       # (themefile.s)


def geosdisk(*args):
    return subprocess.run([sys.executable, GEOSDISK] + list(args), check=True, capture_output=True,
                          text=True).stdout


def main():
    work = os.path.join(OUT, "d62")
    os.makedirs(work, exist_ok=True)
    dnp = os.path.join(work, "home.dnp")
    if os.path.exists(dnp):
        os.remove(dnp)
    geosdisk("new", dnp, "--name=home", "--tracks=4")
    geosdisk("mkdir", dnp, "THEMES")
    for name, data in list(FILES.items()) + [("SETTINGS.TMP", SETTINGS)]:
        path = os.path.join(work, name)
        open(path, "wb").write(data)
        folder = "" if name == "SETTINGS.TMP" else "THEMES"
        geosdisk("add", dnp, path, "--seq", *(["--folder=" + folder] if folder else []))
        geosdisk("rename", dnp, os.path.join(folder, name.split(".")[0]), name)     # (it drops the ".tmp")
    os.environ["APPRUN_DRIVE_C"] = dnp
    lbl = {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        lbl.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d62", 6684, home="/c/")
    check, v = g.check, g.v

    def themes():
        n = v.mem_get(lbl["themeCount"], lbl["themeCount"])[0]
        raw = bytes(v.mem_get(lbl["themeNames"], lbl["themeNames"] + NAME_MAX * max(n, 1) - 1))
        return [raw[i * NAME_MAX:(i + 1) * NAME_MAX].split(b"\0")[0].decode("latin1") for i in range(n)]

    try:
        g.runsys("GeoUltra Desktop", wait=15)
        cur = lbl["curName"]
        used = g.until(lambda: bytes(v.mem_get(cur, cur + 14)).split(b"\0")[0], b"Lost", timeout=60)
        check("the theme in use (SETTINGS.TMP's)", used, b"Lost")
        names = themes()
        check("Lost, Kept and GeoUltra listed, once each",
              [names.count(n) for n in ("Lost", "Kept", "GeoUltra")], [1, 1, 1])
        g.png("desktop-d62")
        base = v.mem_get(0x88C9, 0x88C9)[0]
        v.resume()
        time.sleep(3)
        v.ping()
    finally:
        g.stop()
    after = os.path.join(work, "after.dnp")
    size = os.path.getsize(dnp)
    with open(apprun.REU_IMAGE, "rb") as f:
        f.seek(base << 16)
        open(after, "wb").write(f.read(size))
    listing = geosdisk("list", after)
    for name, src in (("Lost.ini", "Lost.tmp"), ("Kept.ini", "Kept.ini"), ("Kept.tmp", "Kept.tmp"),
                      ("GeoUltra.ini", "GeoUltra.tmp")):
        out = os.path.join(work, "out")
        os.makedirs(out, exist_ok=True)
        for old in os.listdir(out):
            os.remove(os.path.join(out, old))
        try:
            geosdisk("extract", after, "THEMES/" + name, "--out=" + out)
            got = open(os.path.join(out, os.listdir(out)[0]), "rb").read()
        except (subprocess.CalledProcessError, IndexError):
            got = None
        check("THEMES/%s: %s as it was" % (name, src), got, FILES[src])
    check("Lost.tmp, GeoUltra.tmp and SETTINGS.TMP gone",
          [n for n in ("Lost.tmp", "GeoUltra.tmp", "SETTINGS.TMP") if n in listing], [])
    print("d62: all passed" if g.ok else "d62: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
