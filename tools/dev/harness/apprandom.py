#!/usr/bin/env python3
"""Random use of an old program on GeoUltra in VICE: clicks its icons, menus
and the screen and types keys, always the same ones for a name and a seed, and
tells how it ended. For finding kernal faults that "it starts" does not show
(LogiTron, 2026-12-25). Look at the picture before calling a BUSY run a fault:
a game or a transfer may have a loop of its own.

Usage: tools/dev/harness/apprandom.py DISK NAME SEED OUT
  DISK  image with the program (a copy: drive B)
  OUT   the picture goes to OUT.png, a work file to OUT.reu
Prints one line: ok | left (to the desktop) | returned X=.. (a desk accessory
closed) | BUSY PC $.. (not back in MainLoop in 25 s) | TRAP $.. | ERROR, then
name, seed, disk and the last seven steps. APPRUN_PORT: VICE's monitor port;
at the same time with others: each in its own network namespace.
"""
import os
import random
import struct
import subprocess
import sys
import time

DISK, NAME, SEED, OUT = sys.argv[1:5] if len(sys.argv) == 5 else sys.exit(__doc__)
os.environ["GEOS_APPS_DISK"] = DISK
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]

import apprun                                                   # noqa: E402
import harness                                                  # noqa: E402
from vicemon import RESP_CHECKPOINT, Vice                       # noqa: E402

STEPS = 45
STUB = 0xC0A0                   # types a key (free in the info page)
MOUSE_X, MOUSE_DATA, PRESS_FLAG = 0x3A, 0x8505, 0x39
ICON_TABLE = 0x3F
KEYS = [13, 13, ord("a"), ord("5"), ord("X"), 8, 29]


class Run:
    def __init__(self, v):
        self.v = v
        self.log = []

    def on(self, seconds):
        self.v.resume()
        time.sleep(seconds)
        self.v.ping()

    def mainloop(self, seconds):
        """True when MainLoop comes round within that time."""
        v = self.v
        v.events.clear()
        jt = v.mem_get(0xC1C3, 0xC1C5)
        c = v.checkpoint(jt[1] | jt[2] << 8)
        v.resume()
        try:
            v.wait_event(RESP_CHECKPOINT, timeout=seconds)
            return True
        except OSError:
            v.ping()
            v.delete_checkpoint(c)
            return False

    def start(self, name):
        """GetFile NAME from drive B, as apprun.py does."""
        v, table = self.v, harness.jumptab()

        def jsr(routine):
            return [0x20, table[routine] & 0xFF, table[routine] >> 8]
        self.stub = harness.TRAMPOLINE
        code = ([0x78, 0xA9, 0x30, 0x85, 0x01, 0xA9, 0x09] + jsr("SetDevice") + jsr("OpenDisk")
                + [0xA9, 0x00, 0x85, 0x0E, 0xA9, 0x4F, 0x85, 0x0F, 0xA9, 0x00, 0x85, 0x02]
                + jsr("GetFile") + [0x8E, 0xF0, 0x02])
        self.end = self.stub + len(code)
        code += [0x4C, self.end & 0xFF, self.end >> 8]
        v.mem_set(self.stub, bytes(code))
        v.mem_set(0x4F00, name.encode("latin1") + b"\0")
        v.mem_set(0x02F0, b"\xEE")
        jt = v.mem_get(table["EnterDeskTop"], table["EnterDeskTop"] + 2)
        v.regs_set({"PC": self.stub})
        v.events.clear()
        self.on(7)
        self.desk = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)

    def ended(self):
        v = self.v
        trap = struct.unpack("<H", v.mem_get(0xC0F1, 0xC0F2))[0]
        if trap:
            return "TRAP $%04X" % trap
        x = v.mem_get(0x02F0, 0x02F0)[0]
        if x != 0xEE and self.stub <= v.regs_get()["PC"] < self.end + 3:
            return "returned X=%02X" % x
        if any(t == RESP_CHECKPOINT and struct.unpack_from("<I", d)[0] == self.desk
               for t, d in v.events):
            return "left"
        return None

    def click(self, what, x, y):
        self.log.append("%s %d,%d" % (what, x, y))
        x, y = min(x, 319), min(y, 199)
        for button in (0x00, 0x80):
            self.v.mem_set(MOUSE_X, bytes([x & 0xFF, x >> 8, y]))
            self.v.mem_set(MOUSE_DATA, bytes([button]))
            self.v.mem_set(PRESS_FLAG, bytes([self.v.mem_get(PRESS_FLAG, PRESS_FLAG)[0] | 0x60]))
            self.on(0.25)

    def key(self, code):
        self.log.append("key %d" % code)
        v = self.v
        if v.mem_get(0x84A3, 0x84A4) == b"\0\0":                # no keyVector
            return
        old = v.mem_get(0x849B, 0x849C)
        v.mem_set(STUB, bytes([0xA9, code, 0x8D, 0x04, 0x85,    # keyData
                               0xA9, old[0], 0x8D, 0x9B, 0x84,  # appMain back
                               0xA9, old[1], 0x8D, 0x9C, 0x84,
                               0x6C, 0xA3, 0x84]))              # jmp (keyVector)
        v.mem_set(0x849B, bytes([STUB & 0xFF, STUB >> 8]))
        self.on(0.3)

    def icons(self):
        """The middle of each icon of the program's table."""
        t = struct.unpack("<H", self.v.mem_get(ICON_TABLE, ICON_TABLE + 1))[0]
        if not 0x0200 < t < 0xFF00:
            return []
        n = self.v.mem_get(t, t)[0]
        if not 0 < n < 32:
            return []
        b = self.v.mem_get(t + 4, t + 3 + 8 * n)
        rows = [b[i:i + 8] for i in range(0, 8 * n, 8)]
        return [(r[2] * 8 + (r[4] & 63) * 4, r[3] + r[5] // 2) for r in rows
                if (r[0] or r[1]) and r[2] < 40 and r[3] < 200]

    def step(self, rnd):
        k, icons = rnd.random(), self.icons()
        if k < 0.35:                                            # a menu, an item
            x = rnd.randrange(4, 190)
            self.click("menu", x, 6)
            self.click("item", x + 6, 14 + rnd.randrange(7) * 14)
        elif k < 0.75 and icons:
            self.click("icon", *rnd.choice(icons))
        elif k < 0.88:
            self.click("click", rnd.randrange(320), rnd.randrange(200))
        else:
            self.key(rnd.choice(KEYS))


def main():
    apprun.REU_IMAGE = OUT + ".reu"
    apprun.reu_image()
    rnd = random.Random("%s/%s" % (NAME, SEED))
    proc = subprocess.Popen(
        [harness.VICE, "-default", "+sound", "-sounddev", "dummy", "-warp", "-binarymonitor",
         "-binarymonitoraddress", "127.0.0.1:%d" % apprun.PORT, "-cartcrt", apprun.CARTRIDGE,
         "-reu", "-reusize", "16384", "-reuimage", apprun.REU_IMAGE, "+reuimagerw"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    v = Vice(port=apprun.PORT)
    run = Run(v)
    try:
        run.on(6)
        run.mainloop(60)
        run.start(NAME)
        result = run.ended()
        for _ in range(STEPS):
            if result:
                break
            run.step(rnd)
            result = run.ended()
            if not result and not run.mainloop(25):
                result = run.ended() or "BUSY PC $%04X" % v.regs_get()["PC"]
        apprun.render(v.mem_get(0xA000, 0xBF3F), v.mem_get(0x8C00, 0x8FE7), OUT + ".png")
    except Exception as x:                      # (one line whatever happens)
        result = "ERROR %r" % x
    finally:
        try:
            v.quit()
            proc.wait(timeout=8)
        except Exception:
            proc.kill()
        for f in (OUT + ".reu", OUT + ".reu.src"):
            if os.path.exists(f):
                os.remove(f)
    print("%-20s|%-18s|%s|%s| %s" % (result or "ok", NAME, SEED, os.path.basename(DISK),
                                     "; ".join(run.log[-7:])), flush=True)


if __name__ == "__main__":
    main()
