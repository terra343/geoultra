#!/usr/bin/env python3
"""The mouse wheel in geoWrite (docs/design/WHEEL.md, "geoWrite") in VICE: the
German geoWrite 2.1 with a new document of 24 lines, port 1's lines set as the
wheel sets them: a click up scrolls the text a line, as many clicks down
bring the picture back, the pointer stays where it was, a click under an open
menu does nothing; and a click at the page's top changes nothing.
The disk is the user's own German GEOS 2.5 application disk (GEOS_DE_DIR, as
germanapps.py; never committed): without it the test is skipped.
Screens: build/harness/gww/*.png. Usage: tests/apps/gwwheel.py
"""
import json
import os
import subprocess
import sys

from PIL import Image, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "harness", "gww")
DE = os.environ.get("GEOS_DE_DIR", os.path.expanduser("~/geos-dev/german"))
GW_DISK = os.path.join(DE, "GEOS64_V2.5_DE_installiert", "Geos25D1S2.D64")
APPRUN = os.path.join(ROOT, "tools", "dev", "harness", "apprun.py")
TEXT = (0, 74, 640, 400)            # under the ruler (2x pixels)
CLICKS = 5

HOOK = '''
import json, time
UP, DOWN = 0x04, 0x08
v.resource_set("JoyPort1Device", 37)
v.joyport_set(0, 0xFF)
out = []
for line in %r:
    before = bytes(v.mem_get(0x3A, 0x3C))
    for value in (0xFF - line, 0xFF):
        v.joyport_set(0, value)
        v.resume()
        time.sleep(0.15 if value != 0xFF else 0.6)
        v.ping()
    out.append(bytes(v.mem_get(0x3A, 0x3C)) == before and v.mem_get(0x30, 0x30)[0] & 0x80 == 0x80)
out.append(v.mem_get(0xC0E6, 0xC0E6)[0] & 0x0C == 0)
open(%r, "w").write(json.dumps(out))
v.resume()
'''


def main():
    if not os.path.exists(GW_DISK):
        print("gwwheel: skipped (no %s)" % GW_DISK)
        return
    os.makedirs(OUT, exist_ok=True)
    disk = os.path.join(OUT, "apps.d64")
    open(disk, "wb").write(open(GW_DISK, "rb").read())      # (a copy: it is written)
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    def wheel(name, lines):
        path = os.path.join(OUT, name + ".py")
        open(path, "w").write(HOOK % (lines, os.path.join(OUT, name + ".json")))
        return "h:" + path

    def shot(name):
        return "s:" + os.path.join(OUT, name + ".png")

    names = []
    events = ["186,63,p", "186,63,r", "w:2", "k:w", "k:#13", "w:8"]    # "erstellen"
    for i in range(24):
        events += ["k:%d" % (i + 10), "k:#13"]
    events += ["w:4", "160,120,-", "w:1", shot("end")]
    for name, lines in (("up1", [4]), ("up5", [4] * (CLICKS - 1)), ("down5", [8] * CLICKS), ("more", [8] * 2),
                        ("top", [4] * 22), ("top2", [4])):
        events += [wheel(name, lines), "w:1", shot(name)]
        names.append(name)
    events += ["60,6,p", "w:2", shot("menu"), wheel("menuclick", [8]), "w:1", shot("menuclick")]
    names.append("menuclick")
    env = dict(os.environ, GEOS_APPS_DISK=disk, APPRUN_PORT=os.environ.get("APPRUN_PORT", "6818"))
    r = subprocess.run([sys.executable, APPRUN, "--wait", "10", "--bypass", "--out", os.path.join(OUT, "last.png"),
                        "GEOWRITE"] + events, env=env, capture_output=True, text=True)
    check("geoWrite runs", "application running" in r.stdout, True)
    if r.returncode:
        print(r.stdout[-500:], r.stderr[-1500:])
    im = {n: Image.open(os.path.join(OUT, n + ".png")).convert("RGB").crop(TEXT) for n in ["end", "menu"] + names}

    def same(a, b):
        return ImageChops.difference(im[a], im[b]).getbbox() is None

    check("a click up: the text moved", same("end", "up1"), False)
    check("more clicks: further", same("up1", "up5"), False)
    check("as many down: the picture as before", same("end", "down5"), True)
    check("many up: another part", same("up5", "top"), False)
    check("at the top: nothing more", same("top", "top2"), True)
    check("under an open menu: nothing", same("menu", "menuclick"), True)
    for n in names:
        check(n + ": the pointer's place and mouseOn kept, no click left",
              set(json.load(open(os.path.join(OUT, n + ".json")))), {True})
    print("gwwheel: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
