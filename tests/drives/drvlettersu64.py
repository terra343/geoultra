#!/usr/bin/env python3
"""Drive letters for Werner Weicht's 4-drive German programs on the U64
(issue #62, stage 5b; y2k.s module 163; tests/drives/drvletters.py is the
VICE counterpart). Drive C: the test copy of the German apps DNP with the
4-drive patches (MOUNTS.INI C=, /USB0/GEOULTRA/test/geoultra-apps-de.dnp).
Each of geoWrite V2.2, geoPaint, geoMerge, geoCalc, geoFile and geoChart
is started from C in a new task (FE_TASK, as the desktop's "open in new
task"), after a fresh start each. Checks: its drive routine found and
its Drive answer (drvTog, drvAnswer: geoWrite 21, geoPaint $FF, the
others 23). For geoWrite and geoPaint also: the start box's Open gives
the file box with GeoUltra's letters (gfDrvOn), the Lf-werk button steps
C, A, B, C (curDrive; D has no image), and letter B goes to drive B.
Nothing is written to the disks. Screens: build/e2e/drvletters/*.png
(VIC stream, GeoUTools' tests/e2e/shot.py). The user's HIBERNAT.BIN is
set aside first and put back.
Usage: tests/drives/drvlettersu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402

OUT = os.path.join(ROOT, "build", "e2e", "drvletters")
SHOT = localcfg.GEOUTOOLS_SHOT
HOME = "/USB0/GEOULTRA/"
FE_TASK = 32
CUR_DRIVE = 0x8489
PROGS = [("/c/Schreiben/GEOWRITE", "geowrite", 21), ("/c/Grafik/GEOPAINT", "geopaint", 0xFF),
         ("/c/Schreiben/GEOMERGE", "geomerge", 23), ("/c/Buero/GEOCALC", "geocalc", 23),
         ("/c/Buero/GEOFILE", "geofile", 23), ("/c/Buero/GEOCHART", "geochart", 23)]
START_OPEN = (215, 87)                          # the German start box's Open
LF_WERK = (223, 98)                             # the file box's Lf-werk
LETTER_B = (89, 172)                            # the taller box's letters A, B, C
DEF_FREE = (300, 190)


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    os.makedirs(OUT, exist_ok=True)
    u = U64()
    u.require_test_drives("BC")
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    def shot(name):
        u.write(0x3A, bytes([0x30, 0x01, 196]))
        time.sleep(0.5)
        subprocess.run([sys.executable, SHOT, "--device", u.ip, os.path.join(OUT, name + ".png")],
                       check=True, capture_output=True, timeout=60)

    def press(xy, t=1.0):
        x, y = xy
        u.write(0x3A, bytes([x & 0xFF, x >> 8, y]))
        for data in (0x00, 0x80):
            u.write(0x8505, bytes([data]))
            u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))
            time.sleep(0.4)
        time.sleep(t)

    def byte(name):
        return u.read(kern[name], 1)[0]

    def fresh():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        try:
            f.delete(HOME + "HIBERNAT.BIN")
        except ftplib.error_perm:
            pass
        f.quit()
        u.boot(crt)
        time.sleep(20)

    f = ftplib.FTP(u.ip, timeout=60)
    f.login()
    hib = io.BytesIO()
    try:
        f.retrbinary("RETR " + HOME + "HIBERNAT.BIN", hib.write)
        hib = hib.getvalue()
    except ftplib.error_perm:
        hib = None
    f.quit()
    try:
        for path, name, answer in PROGS:
            fresh()
            try:                            # (the program loads over the
                u.fe(FE_TASK, y=2, s0=path, timeout=15)  # call's result area:
            except TimeoutError:            # its X is not readable, and the
                pass                        # done flag may never come)
            time.sleep(25)
            check("%s: FE_TASK starts it in task 2" % name, byte("taskCur"), 1)
            tog = int.from_bytes(u.read(kern["drvTog"], 2), "little")
            check("%s: its drive routine found, its Drive answer" % name,
                  (tog != 0, byte("drvAnswer")), (True, answer))
            shot(name + "-start")
            if name not in ("geowrite", "geopaint"):
                continue
            press(START_OPEN, 5)
            shot(name + "-box")
            check("%s: the letters in its file box" % name, byte("gfDrvOn"), 1)
            steps = []
            for _ in range(3):
                press(LF_WERK, 4)
                steps.append(u.read(CUR_DRIVE, 1)[0])
            check("%s: Lf-werk from C: A, B, C (D empty)" % name, steps, [8, 9, 10])
            press(LETTER_B, 4)
            shot(name + "-b")
            check("%s: letter B: drive B" % name, u.read(CUR_DRIVE, 1)[0], 9)
    finally:
        u.boot()
        time.sleep(5)
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        if hib is not None:
            f.storbinary("STOR " + HOME + "HIBERNAT.BIN", io.BytesIO(hib))
        f.quit()
    print("drvlettersu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
