#!/usr/bin/env python3
"""The home folder at power-on (#108), on the U64: the device that home=
names comes late. Uses its own folders: a copy of the cartridge that calls
the home folder GEOULTST, made on /USB0 and /SD here and removed at the
end; GeoUltra's own folders, the flash and the settings stay as they are.
"Late": the stick's folder is there under another name until 4 s after the
start (a device cannot be made late from here; a real power cycle is a hand
test, docs/design/HANDTESTS.md).

    homeu64.py
"""

import ftplib
import io
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feu64 import ROOT, U64  # noqa: E402

NAME, AWAY = "GEOULTST", "GEOULTSX"
FE_HOME = 26
ok = True


def ftp(u, fn):
    f = ftplib.FTP(u.ip, timeout=30)
    f.login()
    try:
        return fn(f)
    finally:
        f.close()


def quiet(fn, *args):
    try:
        fn(*args)
    except ftplib.all_errors:
        pass


def put(f, path, text):
    f.storbinary("STOR " + path, io.BytesIO(text.encode()))


def wipe(f, d):
    """Folder D of this test with all in it (GeoUltra makes subfolders)."""
    assert NAME in d or AWAY in d
    lines = []
    try:
        f.retrlines("LIST " + d + "/", lines.append)
    except ftplib.all_errors:
        return
    for line in lines:
        name = line.split(None, 8)[8]
        if line[0] == "d":
            wipe(f, d + "/" + name)
        else:
            quiet(f.delete, d + "/" + name)
    quiet(f.rmd, d)


def clean(f):
    for d in ("/USB0/" + NAME, "/USB0/" + AWAY, "/SD/" + NAME):
        wipe(f, d)


def shot(u, name):
    """The bitmap to build/NAME.pbm."""
    bm = b"".join(u.read(0xA000 + i * 1000, 1000) for i in range(8))
    rows = bytes(bm[(y >> 3) * 320 + x * 8 + (y & 7)] for y in range(200) for x in range(40))
    open(os.path.join(ROOT, "build", name + ".pbm"), "wb").write(b"P4 320 200\n" + rows)


def case(u, crt, title, usb, sd, late, want):
    """USB, SD: the home= of each folder's SETTINGS.INI (None: no key, "-":
    no folder); LATE: seconds before the stick's folder appears."""
    global ok

    def make(f):
        clean(f)
        for dev, home in (("/USB0/" + (AWAY if late else NAME), usb), ("/SD/" + NAME, sd)):
            if home != "-":
                f.mkd(dev)
                put(f, dev + "/SETTINGS.INI", "[system]\r\nversion=0.9.5\r\n"
                    + ("home=%s\r\n" % home if home else "") + "pointer=%d\r\n" % (1 if "USB" in dev else 2))
    u._req("PUT", u.rest + "/machine:reboot")          # (a running GeoUltra has files open there)
    time.sleep(4)
    ftp(u, make)
    u._req("POST", u.rest + "/runners:run_crt", crt)
    if late:
        time.sleep(late)
        ftp(u, lambda f: f.rename("/USB0/" + AWAY, "/USB0/" + NAME))
    time.sleep(22 - late)
    for attempt in range(3):            # (the stub lies in the overlay slot:
        u.write(0x5100, bytes(40))      # an overlay fetched just then takes
        try:                            # its place)
            u.fe(FE_HOME, r1=0x5100, timeout=6)
            break
        except TimeoutError:
            a = u.read(0x8515, 8)
            time.sleep(3)
            print("  no answer; the clock", a.hex(), u.read(0x8515, 8).hex(), "appMain",
                  u.read(0x849B, 2).hex(), flush=True)
            shot(u, "homeu64-%d" % attempt)
    got = u.read(0x5100, 32).split(b"\0")[0].decode("latin1").upper()
    good = got.startswith(want)
    ok = ok and good
    print("%s %s: %s" % ("pass" if good else "FAIL", title, got), flush=True)


def no_home(u, crt):
    """The stick there, no home folder, "Make a new one?" No: an image is
    mounted without an error (Beta 5 after a power-on: "Not found", as it
    could not write MOUNTS.INI; #55) and no MOUNTS.INI lies beside it."""
    global ok
    image = "/USB0/" + AWAY + "/w.d64"

    def make(f):
        clean(f)
        f.mkd("/USB0/" + AWAY)
        f.storbinary("STOR " + image, io.BytesIO(bytes(174848)))
    u._req("PUT", u.rest + "/machine:reboot")
    time.sleep(4)
    ftp(u, make)
    u._req("POST", u.rest + "/runners:run_crt", crt)
    time.sleep(28)
    u.write(0x3A, bytes([212, 0, 112]))         # (a click on No)
    for data in (0, 0x80):
        u.write(0x8505, bytes([data]))
        u.write(0x39, b"\x20")
        time.sleep(0.4)
    time.sleep(4)
    x = u.fe(17, s0="/a", s1=image, timeout=20)[0]         # (FE_MOUNT)
    got = (x, u.read(0x848E, 1)[0] & 15, ftp(u, lambda f: f.nlst("/USB0/" + AWAY)))
    good = got == (0, 1, ["w.d64"])
    ok = ok and good
    print("%s no home folder: an image mounted, no MOUNTS.INI beside it: %s" % ("pass" if good else "FAIL", got), flush=True)


def no_device(u, crt):
    """No stick and no SD card in time after a power-on (#109): the REU
    full of noise, and a kernal that looks for devices that do not exist."""
    global ok
    out = os.path.join(ROOT, "build", "reunoise")
    here = os.path.dirname(os.path.abspath(__file__))
    subprocess.run(["ca65", os.path.join(here, "reunoise.s"), "-o", out + ".o"], check=True)
    subprocess.run(["ld65", "-C", os.path.join(here, "reunoise.cfg"), out + ".o", "-o", out + ".prg"], check=True)
    for code, at in ((rb"\xa9U\x9d\xa1\x4d", 1),            # (mount.s, module 171: First's lda #'U', sta DEVS+1,x;
                     (rb"\xa0\x00\x20..\xc9U\xd0", 6),      # Add's cmp #'U', for what the Ultimate lists;
                     (rb"\x60/SD/\x00", 2)):                # SdName)
        found = [m.start() + at for m in re.finditer(code, crt, re.S)]
        assert len(found) == 1, "mount.s, module 171: %r is there %d times" % (code, len(found))
        crt = crt[:found[0]] + b"Q" + crt[found[0] + 1:]
    u._req("PUT", u.rest + "/machine:reboot")
    time.sleep(5)
    u._req("POST", u.rest + "/runners:run_prg", open(out + ".prg", "rb").read())
    for _ in range(90):                         # (25 s were too few on a busy PC)
        time.sleep(1)
        if u.read(0x428, 1) == b"\xab":
            break
    else:
        raise SystemExit("the REU was not filled")
    u._req("POST", u.rest + "/runners:run_crt", crt)
    time.sleep(32)
    a = u.read(0x8515, 8)
    time.sleep(3)
    b = u.read(0x8515, 8)                       # (GEOS's clock: runs from MainLoop)
    good = a != b
    ok = ok and good
    print("%s no device in time, a noisy REU: the clock runs: %s %s" % ("pass" if good else "FAIL", a.hex(), b.hex()), flush=True)


def main():
    u = U64()
    u.cart_none()
    data = open(os.path.join(ROOT, "build", "geoultra64.crt"), "rb").read()
    head, rom = data[:0x40], data[0x40:]                # (the CRT header has the name too)
    if rom.count(b"\0GEOULTRA\0") != 1:                 # (the kernal's homeName)
        raise SystemExit("the home folder's name is not once in the cartridge")
    crt = head + rom.replace(b"\0GEOULTRA\0", b"\0" + NAME.encode() + b"\0")
    try:
        for _ in range(2):
            no_device(u, crt)
        no_home(u, crt)
        case(u, crt, "both name each other, the stick late", "sd", "usb0", 4, "/USB0/")
        case(u, crt, "both name each other, the stick there", "sd", "usb0", 0, "/USB0/")
        case(u, crt, "the SD card names the stick, which is late", None, "usb0", 4, "/USB0/")
        case(u, crt, "the SD card names a stick that never comes", "-", "usb0", 0, "/SD/")
        case(u, crt, "no home= on the SD card, the stick 2 s late", None, None, 2, "/USB0/")
        case(u, crt, "the SD card alone, no home=", "-", None, 0, "/SD/")
        case(u, crt, "the stick names the SD card", "sd", None, 0, "/SD/")
    finally:
        u._req("PUT", u.rest + "/machine:reboot")
        time.sleep(5)
        ftp(u, clean)
    print("all pass" if ok else "FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
