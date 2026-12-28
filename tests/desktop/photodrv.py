#!/usr/bin/env python3
"""Drive letters in Photo Manager's and Text Manager's file box
(src/kernal/docfold.s DaDrives, drvlist.s Here). The two accessories use the
current drive all the time and have no drive choice.

In VICE, from GeoUltra's desktop, the accessories on drive B with one album
there and two on drive C. Photo Manager opens the one on B itself; file >
close, Open: the box has the letters; a click on C: the list of C in the same
box; the second album opened from C; file > quit: the desktop, drive B current
again. Text Manager without a text album: an empty box, a click on C and it
goes on; Cancel, Quit: drive B again.
The accessories and albums are the user's own (GEOS_MP_DISK, default
private/geoultra-apps.dnp; skipped when missing).
Screens: build/harness/gush/desktop-photodrv-*.png.
Usage: tests/desktop/photodrv.py
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tests", "gush"), os.path.join(ROOT, "tools", "dev", "harness"),
                os.path.join(ROOT, "tools")]
APPS = os.environ.get("GEOS_MP_DISK", os.path.join(ROOT, "private", "geoultra-apps.dnp"))
ALBUMS = "Publishing/MegaPatch versio/"
DOWN, HOME, CR = 17, 18, 13
CUR_DRIVE = 0x8489


def disk(path, name, files):
    tool = [sys.executable, os.path.join(ROOT, "tools", "geosdisk.py")]
    cvts = path + ".files"
    os.makedirs(cvts, exist_ok=True)
    for f in [path] + [os.path.join(cvts, f) for f in os.listdir(cvts)]:
        if os.path.exists(f):
            os.remove(f)
    subprocess.run(tool + ["extract", APPS] + files + ["--out=" + cvts], check=True, capture_output=True)
    subprocess.run(tool + ["new", path, "--name=" + name], check=True, capture_output=True)
    subprocess.run(tool + ["add", path] + [os.path.join(cvts, f) for f in sorted(os.listdir(cvts))],
                   check=True, capture_output=True)


def main():
    if not os.path.exists(APPS):
        print("skip: no %s (the user's own)" % APPS)
        return
    import harness
    harness.use_disk_set("d81")
    out = os.path.join(ROOT, "build", "harness", "gush")
    os.makedirs(out, exist_ok=True)
    b, c = os.path.join(out, "photodrv-b.d81"), os.path.join(out, "photodrv-c.d64")
    disk(b, "drvb", ["photo manager", "text manager", ALBUMS + "Holidays"])
    disk(c, "drvc", [ALBUMS + "Emilio", ALBUMS + "Fantasy"])
    os.environ["APPRUN_DRIVE_C"] = c
    from gushvice import Gush
    k = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    path = next(int(line.split()[1], 16) for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
                if line.split()[2] == ".path")
    g = Gush("desktop-photodrv", 6659, disk=b)
    check, v = g.check, g.v

    def byte(at):
        return v.mem_get(at, at)[0]

    def state():
        """The current drive, the letters in the box, the names listed."""
        return byte(CUR_DRIVE), byte(k["gfDrvOn"]), byte(k["gfFound"])

    def go(fn, want, what):
        """Until fn() gives want, at most 20 s."""
        for _ in range(20):
            if fn() == want:
                break
            v.resume()
            time.sleep(1)
            v.ping()
        check(what, fn(), want)

    def click(x, y):
        g.click(x, y, settle=1)
        v.ping()
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        g.keys([HOME, DOWN, CR], settle=0.5)                    # "/": a, b
        go(lambda: bytes(v.mem_get(path, path + 2)), b"/b\0", "the desktop shows /b")
        v.resume()
        time.sleep(2)
        v.ping()
        g.keys([HOME, DOWN, DOWN, CR], settle=0.5)              # "..", Holidays, photo manager
        go(lambda: byte(k["drvAnswer"]), 0x7F, "Photo Manager: known for the letters")
        v.resume()
        time.sleep(3)
        v.ping()
        click(45, 30)                                           # file
        click(45, 43)                                           # close
        click(105, 99)                                          # Open
        go(state, (9, 1, 1), "its box: drive B, the letters, one album")
        g.png("desktop-photodrv-b")
        click(102, 177)                                         # C
        go(state, (10, 1, 2), "a click on C: drive C's two albums in the same box")
        g.png("desktop-photodrv-c")
        click(120, 68)                                          # Fantasy
        click(223, 53)                                          # Open
        v.resume()
        time.sleep(2)
        v.ping()
        name = bytes(v.mem_get(0x4A98, 0x4A9F)).split(b"\0")[0]
        check("the album opened from C (its name in Photo Manager)", name, b"Fantasy")
        g.png("desktop-photodrv-album")
        click(45, 30)
        click(45, 57)                                           # quit
        go(lambda: (byte(CUR_DRIVE), byte(k["drvAnswer"]), byte(k["daDrive"])), (9, 0, 0),
           "quit: drive B again")
        v.resume()
        time.sleep(3)
        v.ping()
        g.keys([HOME, DOWN, DOWN, DOWN, CR], settle=0.5)        # text manager
        go(lambda: byte(k["drvAnswer"]), 0x7F, "Text Manager: known for the letters")
        v.resume()
        time.sleep(3)
        v.ping()
        click(105, 99)                                          # Open
        go(state, (9, 1, 0), "its box: the letters, nothing listed")
        click(102, 177)
        go(state, (10, 1, 0), "a click on C: drive C, nothing listed")
        g.png("desktop-photodrv-text")
        click(223, 117)                                         # Cancel
        click(105, 122)                                         # Quit
        go(lambda: (byte(CUR_DRIVE), byte(k["drvAnswer"])), (9, 0), "Cancel, Quit: drive B again")
        g.png("desktop-photodrv-end")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
