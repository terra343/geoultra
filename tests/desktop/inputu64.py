#!/usr/bin/env python3
"""The input driver's box (C= I, src/desktop/inputbox.s) on the U64: the kernal's drivers and one from
the stick, SETTINGS.INI's input= read at the next start, and C= Q, the info. The user's GEOULTRA folder
is renamed GEOULTRA.KEEP for the test and renamed back at the end; the test has a folder of its own.
Screens: build/harness/desktop/inputu64-*.png.
Usage: tests/desktop/inputu64.py    (ask before using the U64)
"""
import ftplib
import io
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tests", d) for d in ("engine", "uci")] + [os.path.join(ROOT, "tools")]
from feu64 import U64  # noqa: E402
import vicestick  # noqa: E402
from inputdrv import gud  # noqa: E402

HOME, KEEP = "/USB0/GEOULTRA", "/USB0/GEOULTRA.KEEP"
BASE, CBM, DOWN, RETURN = 0xFE80, 0x80, 17, 13
OUT = os.path.join(ROOT, "build", "harness", "desktop")


def labels(path):
    out = {}
    for line in open(os.path.join(ROOT, "build", path)):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    u, d, k, ok = U64(), labels("desktop/desktop.lbl"), labels("kernal64.lbl"), True
    code = {n: open(os.path.join(ROOT, "build", "input64", n + ".bin"), "rb").read() for n in ("mouse1351", "joystick", "neos")}
    own = code["joystick"][:-1] + b"\x5A"

    def check(title, got, want):
        nonlocal ok
        ok = ok and got == want
        print("%s %s: %s%s" % ("pass" if got == want else "FAIL", title, got, "" if got == want else ", expected %s" % (want,)), flush=True)

    def ftp():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        return f

    def names(f, path):
        try:
            return [n for n, _ in f.mlsd(path) if n not in (".", "..")]
        except ftplib.all_errors:
            return []

    def rmtree(f, path):
        for name, facts in list(f.mlsd(path)):
            if name not in (".", ".."):
                rmtree(f, path + "/" + name) if facts.get("type") == "dir" else f.delete(path + "/" + name)
        f.rmd(path)

    def ini():
        b = io.BytesIO()
        f = ftp()
        f.retrbinary("RETR " + HOME + "/SETTINGS.INI", b.write)
        f.quit()
        return b.getvalue().decode().split("\r\n")

    def key(*codes, s=1.5):
        for c in codes:
            head = u.read(k["qHead"], 1)[0]
            u.write(k["keyQueue"] + head, bytes([c]))
            u.write(k["qHead"], bytes([(head + 1) & 15]))
            u.write(0x39, bytes([u.read(0x39, 1)[0] | 0x80]))
            time.sleep(s)

    def which():
        now = u.read(BASE, len(own))
        if now[-1] == 0x5A:
            return "mine"
        return next((n for n, c in code.items() if sum(a != b for a, b in zip(now, c)) <= 12), "?")

    def shot(name):
        os.makedirs(OUT, exist_ok=True)
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "u64shot.py"), u.ip,
                        os.path.join(OUT, "inputu64-%s.png" % name)], check=False, timeout=60, capture_output=True)

    def start():
        u.write(0xC0E0, b"xx")
        u._req("POST", u.rest + "/runners:run_crt", open(os.path.join(ROOT, "build", "geoultra64.crt"), "rb").read())
        for _ in range(40):
            time.sleep(1)
            if int.from_bytes(u.read(0x849B, 2), "little") == d["ClockTick"]:
                time.sleep(4)
                return True
        return False

    f = ftp()
    if names(f, KEEP):
        sys.exit("inputu64: %s is there already: look at it by hand" % KEEP)
    before = sorted((n, x.get("size")) for n, x in f.mlsd(HOME))
    u.cart_none()
    u._req("PUT", u.rest + "/machine:reboot")
    time.sleep(8)
    f.quit()
    f = ftp()
    f.rename(HOME, KEEP)
    try:
        for p in (HOME, HOME + "/drivers"):
            f.mkd(p)
        f.storbinary("STOR " + HOME + "/drivers/mine.gud", io.BytesIO(gud(b"\x60" * 20, own, name=b"mine")))
        f.storbinary("STOR " + HOME + "/SETTINGS.INI", io.BytesIO((
            "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\nhibernate=0\r\n").encode()))
        f.quit()
        check("the desktop", start(), True)
        check("at the start", which(), "mouse1351")
        key(CBM | ord("i"), s=3)
        shot("box")
        key(DOWN, DOWN, RETURN)
        time.sleep(2)
        check("the joystick, kept", (which(), "input=joystick" in ini()), ("joystick", True))
        key(CBM | ord("i"), s=3)
        key(*[DOWN] * 4, RETURN)                # (the pointer is on the second: round to the first ...)
        time.sleep(2)
        first = which()
        key(CBM | ord("i"), s=3)
        shot("again")
        key(22)
        print("  four down from the second of four:", first)
        u.write(0x3A, bytes([134, 0, 41 + 3 * 14 + 7]))
        key(CBM | ord("i"), s=3)
        print("  pointer, item under it:", u.read(0x3A, 3).hex(), u.read(d["hover"], 1).hex(), flush=True)
        shot("mine")
        key(RETURN)
        time.sleep(3)
        shot("taken")
        check("the driver from the stick, kept", (which(), "input=mine" in ini()), ("mine", True))
        check("the next start", (start(), which()), (True, "mine"))
        key(CBM | ord("q"), s=3)
        shot("info")
    finally:
        u._req("PUT", u.rest + "/machine:reboot")
        time.sleep(8)
        f = ftp()
        if names(f, KEEP):
            if names(f, HOME):
                rmtree(f, HOME)
            f.rename(KEEP, HOME)
        after = sorted((n, x.get("size")) for n, x in f.mlsd(HOME))
        f.quit()
        check("the user's folder as it was", after == before, True)
        u.cart_back()
    print("inputu64: all passed" if ok else "inputu64: FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
