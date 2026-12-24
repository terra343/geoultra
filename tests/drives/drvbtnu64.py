#!/usr/bin/env python3
"""geoWrite on the U64 with drives B and D empty (issue #62, the user's
hand test of 2026-12-18, list 1, test 2c: after letter C the button
stayed on C).

Found with this test (2026-12-18): the apps DNP's Writing/GEOWRITE
(geoWrite 2.1, dated 03-01-99) is a copy adapted for MegaPatch 3, not
Berkeley's: its file box asks for MegaPatch's drive icons (bit 6 of the
box's command), its code takes their answers ($88 + the drive) and has
no drive switch of its own left (Berkeley's ldx docDrive / inx / cpx #9,
mist64/geowrite swapDrive, is not in it), so its button is "Disk", which
reads the current drive again. GeoUltra answers the icons with its
letters (drvlist.s, gfDrvOn $40) and leaves the program as it is
(drvAnswer 0). So the button staying on C is that program's own way;
the letters choose the drive.

The user's set-up: drive A the test copy of the English apps DNP
(/USB0/GEOULTRA/test/geoultra-apps.dnp), drive C the test copy
filebox-100.d81, B and D empty. MOUNTS.INI must name test copies only;
drives kept from the REU at the start (unsaved changes) are written back
and unmounted, C mounted by the test; the user's MOUNTS.INI and
HIBERNAT.BIN are put back at the end. geoWrite started from A in a new
task (FE_TASK), then: the start box's Open, letter C, the button twice.
Checked: MegaPatch's box (letters), no change of GeoUltra's, letter C
goes to C, the Disk button stays there. Nothing is written to the disks.
Screens: build/e2e/drvbtn/*.png (VIC stream, GeoUTools' shot.py).
Usage: tests/drives/drvbtnu64.py [build/geoultra64.crt]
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

OUT = os.path.join(ROOT, "build", "e2e", "drvbtn")
SHOT = localcfg.GEOUTOOLS_SHOT
HOME = "/USB0/GEOULTRA/"
MOUNTS = ("[geoultra]\nformat=1\n[drives]\n"
          "A=/usb0/GEOULTRA/test/geoultra-apps.dnp\n"
          "C=/usb0/GEOULTRA/test/filebox-100.d81\n")
KEEP = ("MOUNTS.INI", "HIBERNAT.BIN")
FE_TASK, FE_MOUNT, FE_UMOUNT = 32, 17, 18
TEST = "/usb0/GEOULTRA/test/"
CUR_DRIVE, DRIVE_TYPE, DOC_DRIVE = 0x8489, 0x848E, 0xD8
START_OPEN = (102, 86)                          # the English start box's Open
DRIVE_BTN = (223, 98)                           # the file box's Drive
LETTER_C = (101, 172)                           # the taller box's letter C


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    kern = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    os.makedirs(OUT, exist_ok=True)
    u = U64()
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    def shot(name):
        subprocess.run([sys.executable, SHOT, "--device", u.ip, os.path.join(OUT, name + ".png")],
                       check=True, capture_output=True, timeout=60)

    def press(xy, t=4.0):
        x, y = xy
        u.write(0x3A, bytes([x & 0xFF, x >> 8, y]))
        for data in (0x00, 0x80):
            u.write(0x8505, bytes([data]))
            u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x20]))
            time.sleep(0.4)
        time.sleep(t)

    def state(step):
        s = {"cur": u.read(CUR_DRIVE, 1)[0], "doc": u.read(DOC_DRIVE, 1)[0],
             "pick": u.read(kern["drvPick"], 1)[0], "answer": u.read(kern["drvAnswer"], 1)[0],
             "types": list(u.read(DRIVE_TYPE, 4))}
        print("  %s: %s" % (step, s), flush=True)
        return s

    u.require_test_drives("A")                  # (what is mounted now: test copies only,
    data = io.BytesIO()                         # as kept drives are written back below)
    f = ftplib.FTP(u.ip, timeout=60)
    f.login()
    f.retrbinary("RETR " + HOME + "MOUNTS.INI", data.write)
    for line in data.getvalue().decode("latin1").splitlines():
        if len(line) > 2 and line[1] == "=" and not line[2:].lower().startswith(TEST.lower()):
            raise SystemExit("stopped: %s is not a test copy" % line)
    kept = {}
    for name in KEEP:
        data = io.BytesIO()
        try:
            f.retrbinary("RETR " + HOME + name, data.write)
            kept[name] = data.getvalue()
        except ftplib.error_perm:
            pass
    try:
        f.delete(HOME + "HIBERNAT.BIN")
    except ftplib.error_perm:
        pass
    f.storbinary("STOR " + HOME + "MOUNTS.INI", io.BytesIO(MOUNTS.encode("latin1")))
    f.quit()
    try:
        u.boot(crt)
        time.sleep(20)
        for letter in "bcd":                    # drives kept from the REU (a drive
            u.fe(FE_UMOUNT, s0="/" + letter, timeout=120)   # with unsaved changes is kept at
        x = u.fe(FE_MOUNT, s0="/c", s1=TEST + "filebox-100.d81", timeout=120)[0]
        t = list(u.read(DRIVE_TYPE, 4))         # the start; FE_UMOUNT writes them back)
        check("C mounted by the test, B and D empty", (x, t[1], t[2] != 0, t[3]), (0, 0, True, 0))
        try:                                    # (the program loads over the
            u.fe(FE_TASK, y=2, s0="/a/Writing/GEOWRITE", timeout=15)   # call's result
        except TimeoutError:                    # area: its X is not readable)
            pass
        time.sleep(25)
        s = state("started")
        check("MegaPatch's geoWrite: GeoUltra leaves its drive code alone (drvAnswer 0)",
              (s["answer"], s["types"][1], s["types"][3]), (0, 0, 0))
        press(START_OPEN, 5)
        shot("box")
        check("its box asks for MegaPatch's drive icons: GeoUltra's letters",
              u.read(kern["gfDrvOn"], 1)[0], 0x40)
        press(LETTER_C)
        shot("letter-c")
        s = state("letter C")
        check("letter C: drive C", s["cur"], 10)
        steps = []
        for i in range(2):
            press(DRIVE_BTN)
            shot("disk-%d" % (i + 1))
            s = state("Disk %d" % (i + 1))
            steps.append(s["cur"])
        check("its Disk button: drive C read again, twice", steps, [10, 10])
    finally:
        u.boot()
        time.sleep(5)
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        for name in KEEP:
            try:
                f.delete(HOME + name)
            except ftplib.error_perm:
                pass
            if name in kept:
                f.storbinary("STOR " + HOME + name, io.BytesIO(kept[name]))
        f.quit()
    print("drvbtnu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
