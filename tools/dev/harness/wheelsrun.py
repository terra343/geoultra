#!/usr/bin/env python3
"""Run programs on Wheels 64 in headless VICE: the Wheels reference (the
user's suggestion of 2026-12-17; harness.py --oracle wheels for routine
comparisons). Wheels from the master disk (GEOS_WHEELS, default
WHEELS1.D64 in GEOS_DEV; the user's own, never committed) on drive 8,
a 16 MB REU (Wheels makes its RAM drives C and D at the boot), drive B
a 1581 or 1541 with a copy of IMAGE.

  wheelsrun.py start [IMAGE]   VICE with Wheels (stays running: start it
                               in the background); its log
                               build/harness/wheels-run.log
  wheelsrun.py ACTION ...      on the running VICE, in order, then its
                               screen in build/harness/wheels-run.png:
      wait:S       let it run S seconds (the boot: about 45 in warp)
      click:X,Y    a click (press and release, each taken by MainLoop)
      dclick:X,Y   a double click (as Wheels's Dashboard needs to open)
      key:C        a key (a character, or #N for code N)
      poke:A=HEX   bytes HEX written at hex address A (e.g. the date:
                   poke:8516=1a0c11 for 17-12-2026)
  wheelsrun.py stop            VICE ended

WHEELS_SYSTEM=PATH uses another Wheels system disk on drive 8 (a copy is
run; an updated master, e.g. Wheels 4.4 made with SysUpdate64).

The Dashboard (warp): drive B's icon at 28,82; in its window the first
file at 88,58, the next ones 64 pixels to the right. A restored snapshot
in another VICE hangs Wheels's drives (their turbo code is not saved), so
each start boots afresh. Found with it on 2026-12-17: geoPublish 1.1
(#62) starts on Wheels and then fills a dialog box with letters, also
with a 2 MB REU and without warp.
"""
import os
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import vicemon  # noqa: E402
from vicemon import Vice  # noqa: E402
import localcfg  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness")
PORT = 6640
WHEELS = os.environ.get("WHEELS_SYSTEM") or localcfg.disk("GEOS_WHEELS", "WHEELS1.D64")
PRESS_FLAG, MOUSE_DATA, MOUSE_X = 0x39, 0x8505, 0x3A
KEY_TAIL, KEY_QUEUE = 0x87D8, 0x87DA          # (GEOS 2.0's queue of 16 keys, Wheels' too)
MOUSE_BIT, KEY_BIT = 0x20, 0x80               # (geos.inc: MOUSE_BIT, KEYPRESS_BIT)


def start(image):
    os.makedirs(OUT, exist_ok=True)
    system = os.path.join(OUT, "wheels-run.d64")
    shutil.copyfile(WHEELS, system)
    args = [localcfg.X64SC_HEADLESS, "-default", "+sound", "-sounddev", "dummy", "-warp",
            "-binarymonitor", "-binarymonitoraddress", "127.0.0.1:%d" % PORT,
            "-drive8truedrive", "-drive8type", "1541", "-reu", "-reusize", "16384"]
    if image:
        ext = os.path.splitext(image)[1].lower()
        b = os.path.join(OUT, "wheels-run-b" + ext)
        shutil.copyfile(image, b)
        args += ["-drive9type", "1581" if ext == ".d81" else "1541", "-9", b]
    args += ["-autostart-delay", "3", "-autostart", system]
    log = open(os.path.join(OUT, "wheels-run.log"), "w")
    vicemon.launch(args, PORT, stdout=log, stderr=subprocess.STDOUT).wait()


def act(actions):
    v = Vice(port=PORT)

    def run(s):
        end = time.time() + s
        while time.time() < end:
            v.resume()
            time.sleep(0.5)
            v.ping()

    def event(flag, mouse=None):
        """One input event, until MainLoop has taken it (its flag cleared)."""
        if mouse is not None:
            v.mem_set(MOUSE_DATA, mouse)
        v.mem_set(PRESS_FLAG, bytes([v.mem_get(PRESS_FLAG, PRESS_FLAG)[0] | flag]))
        for _ in range(40):
            v.resume()
            time.sleep(0.02)
            v.ping()
            if not v.mem_get(PRESS_FLAG, PRESS_FLAG)[0] & flag:
                break

    for a in actions:
        kind, _, val = a.partition(":")
        if kind == "wait":
            run(float(val))
        elif kind in ("click", "dclick"):
            x, y = map(int, val.split(","))
            v.mem_set(MOUSE_X, bytes([x & 0xFF, x >> 8, y]))
            for _ in range(2 if kind == "dclick" else 1):
                event(MOUSE_BIT, mouse=b"\x00")
                event(MOUSE_BIT, mouse=b"\x80")
            run(2)
        elif kind == "poke":
            addr, _, data = val.partition("=")
            v.mem_set(int(addr, 16), bytes.fromhex(data))
        elif kind == "key":                 # (through the key queue: Wheels does not look at keyData)
            at = v.mem_get(KEY_TAIL, KEY_TAIL)[0]
            v.mem_set(KEY_QUEUE + at, bytes([int(val[1:]) if val.startswith("#") else ord(val)]))
            v.mem_set(KEY_TAIL, bytes([(at + 1) & 15]))
            event(KEY_BIT)
            run(1)
        else:
            sys.exit("wheelsrun: unknown action %s" % a)
    path = os.path.join(OUT, "wheels-run.png")
    v.display(path)
    v.resume()
    print(path)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    if sys.argv[1] == "start":
        start(sys.argv[2] if len(sys.argv) > 2 else None)
    elif sys.argv[1] == "stop":
        Vice(port=PORT).quit()
    else:
        act(sys.argv[1:])


if __name__ == "__main__":
    main()
