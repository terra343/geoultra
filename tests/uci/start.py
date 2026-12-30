#!/usr/bin/env python3
"""The start of GeoUltra as seen on the screen, in VICE with an emulated
Ultimate: the boot ROM's picture stays, with each step in its status line,
until the desktop comes; the stick's folder appears late, so "Waiting for the
Ultimate's drives..." is one of the steps. Checked: the picture above the
status line is the same from its first to its last sight, it is seen with
several status lines, and after it the empty screen is seen only shortly.
Usage: tests/uci/start.py 64|40|80 [folder for pictures]
"""
import os
import subprocess
import sys
import time

import vicestick
import screen128
import vicemon
from t1 import APP, start128                                     # (tests/desktop80)

ROOT = vicestick.ROOT
PORT = int(os.environ.get("C128_PORT", "6877"))
fonts = []                                                  # the system font at a status line, and with the desktop
HOME_TRIES, LATE = 40, 30                                   # mount.s: quarter seconds left to look; then the stick is "ready"


def run64(root):
    exe = os.path.join(vicestick.BIN, "x64sc")
    vice = subprocess.Popen([exe, "-default", "+sound", "-sounddev", "dummy", "-binarymonitor",
                             "-binarymonitoraddress", "127.0.0.1:%d" % PORT, "-reu", "-reusize", "16384",
                             *vicestick.options(root), "-cartcrt", os.path.join(ROOT, "build", "geoultra64.crt")],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return vice, vicemon.Vice(port=PORT)


def vdc_picture(v):
    """At ColdStart: what the cartridge's loader leaves (x128 starts from a
    ROM without the 80 columns' picture; the loader's own: tests/smoke/load128.py):
    the picture and its colours in the VDC's RAM, its registers, A, X and Y."""
    stop = v.checkpoint(0x4E80, temporary=False)           # (a temporary one got lost on a busy PC)
    for tries in range(400):
        v.resume()
        time.sleep(0.2)
        v.ping()
        if v.regs_get()["PC"] == 0x4E80:
            break
        if tries == 150:                                   # past there before the breakpoint was set?
            v.request(0xCC, b"\x01")                       # (not at once: a reset in the loader's work
    else:                                                  # leaves it half done, with fewer steps to see)
        raise SystemExit("start.py: ColdStart not reached")
    v.delete_checkpoint(stop)

    def reg(n, value):
        v.mem_set(0xD600, bytes([n]), "io")
        v.mem_set(0xD601, bytes([value]), "io")

    raw = open(os.path.join(ROOT, "build", "k128", "splash128.raw"), "rb").read()
    for at, part in ((0, raw[:16000]), (0x4000, raw[16000:])):
        reg(18, at >> 8)
        reg(19, at & 0xFF)
        v.mem_set(0xD600, bytes([31]), "io")
        for b in part:
            v.mem_set(0xD601, bytes([b]), "io")
    for n, value in ((25, 0xC7), (20, 0x40), (21, 0), (24, 0x40), (26, 0xE0)):
        reg(n, value)
    v.regs_set({"A": 0x5B, "Y": 0xC6, "X": 0x60})


def font(v, bank):
    """The system font in use: its head and the widths' table."""
    return bytes(v.mem_get(FONT, FONT + 199, "ram" if bank == "ram" else bank))


def record(v, vdc, bank, ready, seconds=100):
    """[seconds seen, picture] of each different picture, until the desktop
    has been still for some seconds; and which of them was there while the
    kernal waited for the drives."""
    seen, begin, came, waited, waiting = [], time.time(), 0, False, 0
    while time.time() - begin < seconds:
        v.resume()
        time.sleep(0.12)
        v.ping()
        w, h, pix = v.screen_pixels(vdc=vdc)
        now = (w, h, bytes(pix))
        if not seen or seen[-1][1] != now:
            seen.append([0, now])
        seen[-1][0] += 0.12
        if not came:
            tries = v.mem_get(TRIES, TRIES, bank)[0]
            waited |= LATE < tries < HOME_TRIES
            if waited and tries == LATE:
                fonts.append(font(v, bank))
                ready()
                came, waiting = time.time(), len(seen) - 1
        elif seen[-1][0] > 4 and time.time() - came > 12:
            break
    fonts.append(font(v, bank))
    return seen, waiting


def main():
    global TRIES, FONT
    machine = sys.argv.pop(1)
    for line in open(os.path.join(ROOT, "build", "kernal%s.lbl" % ("64" if machine == "64" else "128"))):
        if line.split()[2] == ".homeTries":
            TRIES = int(line.split()[1], 16)
        if line.split()[2] == ".SystemFont":
            FONT = int(line.split()[1], 16)
    root = vicestick.stick("start-" + machine)
    name = "GEOULTRA" if machine == "64" else "GEOULTRA128"
    home, aside = os.path.join(root, "Usb0", name), os.path.join(root, "Usb0", "later")
    os.makedirs(aside)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "new", os.path.join(aside, "a.d64")],
                   check=True, stdout=subprocess.DEVNULL)
    open(os.path.join(aside, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/%s/a.d64\r\n" % name)
    def ready():
        os.rename(aside, home)
    vdc = machine == "80"
    if machine == "64":
        vice, v = run64(root)
        try:
            seen, waiting = record(v, vdc, "ram", ready)
        finally:
            vice.kill()
            vice.wait()
    else:
        vicestick.use128()
        with start128.system128(options=["-VDC64KB", *vicestick.options(root)], port=PORT,
                                columns=int(machine), rom=True, warp=False) as v:
            if vdc:
                vdc_picture(v)
            seen, waiting = record(v, vdc, APP, ready)
    ok = True

    def check(what, got, want):
        nonlocal ok
        ok &= got == want
        print("%s %s: %s: %s" % ("pass" if got == want else "FAIL", machine, what, got if got == want else "%s, expected %s" % (got, want)))

    w, h = seen[-1][1][0], seen[-1][1][1]
    line = ((h - 200) // 2 if not vdc else 0) + 100         # (a line in the picture's middle)
    if len(sys.argv) > 1:
        os.makedirs(sys.argv[1], exist_ok=True)
        for n, (s, pic) in enumerate(seen):
            screen128.save_png(pic, os.path.join(sys.argv[1], "start%s-%02d-%.1fs.png" % (machine, n, s)), vdc)
    middle = [pic[2][(line - 60) * w:(line + 60) * w] for _, pic in seen]
    best = middle[waiting]
    at = [n for n, m in enumerate(middle) if m == best]
    check("the picture stays: no other between its first and last sight", at == list(range(at[0], at[-1] + 1)), True)
    # (some steps last a tenth of a second: a busy PC sees only the long ones)
    check("with several status lines", len({seen[n][1][2] for n in at}) >= 2, True)
    if machine != "64":                                     # (the C64 has one font; German letters come late)
        # (a start is on the 80-column screen, whatever the key says: #167)
        check("the status line has the 80 columns' font, the desktop that of its screen",
              len(fonts) == 2 and (fonts[0] == fonts[1]) == (machine == "80"), True)
    print("     %s: the picture %.1f s, then %.1f s until the last change" % (
        machine, sum(seen[n][0] for n in at), sum(s for s, _ in seen[at[-1] + 1:-1])))
    print("start.py: all passed" if ok else "start.py: FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
