#!/usr/bin/env python3
"""Record GeoUltra128 for a video: x128 with an emulated Ultimate (the
vice-uci build, tests/uci/vicestick.py), as no Ultimate streams the VDC's
80 columns and the U64 cannot be a C128.

VICE stops at each interrupt of the kernal (InterruptMain, 50 a second): the
pointer goes a step on, the picture is read from the monitor (exact pixels and
colours), and VICE goes on. So a take has 50 frames a second of the C128's own
time however busy the PC is. While interrupts are off (the start, long work with
the Ultimate) pictures are taken by the PC's clock.

A take: DIR/frames.bin (pictures, zlib), DIR/take.json (size, colours, which
picture at which 1/50 s, marks). vice128edit.py makes the video from it."""
import json
import os
import socket
import struct
import sys
import time
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path[:0] = [os.path.join(ROOT, d) for d in ("tests/uci", "tests/desktop80", "tools/dev/harness", "tools")]
import vicemon                                              # noqa: E402
from t1 import APP, VAR                                     # noqa: E402

RATE = 50
OFF = 0.1                       # s without an interrupt: by the PC's clock
POINTER = 0x3A


class Recorder:
    def __init__(self, v, desk, folder, wide):
        os.makedirs(folder, exist_ok=True)
        self.v, self.desk, self.folder, self.wide = v, desk, folder, wide
        self.data = open(os.path.join(folder, "frames.bin"), "wb")
        self.index, self.shown, self.marks, self.last, self.size = [], [], [], None, None
        self.at = (160, 100)
        self.blind = 0
        self.stop = v.checkpoint(desk.kernal["InterruptMain"], temporary=False)
        # (the same address is drawing code in block 0, seen while the RAM at the
        # top is common: as w1.py's at_mainloop; counted, drawing looked slower)
        v.condition(self.stop, "@io:$d506 != $4a")

    def _stop(self):
        """Run on to the next interrupt; True: reached."""
        v = self.v
        v.events = [e for e in v.events if e[0] != vicemon.RESP_STOPPED]
        v.resume()
        try:
            v.wait_event(vicemon.RESP_STOPPED, timeout=OFF)
            return True
        except (socket.timeout, TimeoutError):
            v.ping()
            self.blind += 1
            return False

    def frame(self):
        reached = self._stop()
        w, h, pix = self.v.screen_pixels(vdc=self.wide)
        if pix != self.last:
            self.last, self.size = pix, (w, h)
            packed = zlib.compress(pix, 1)
            self.index.append((self.data.tell(), len(packed)))
            self.data.write(packed)
        self.shown += [len(self.index) - 1] * (1 if reached else round(OFF * RATE))

    def wait(self, seconds):
        end = len(self.shown) + seconds * RATE
        while len(self.shown) < end:
            self.frame()

    def still(self, seconds=0.6, most=12):
        """Until the picture has not changed for SECONDS."""
        end = len(self.shown) + most * RATE
        same = 0
        while same < seconds * RATE and len(self.shown) < end:
            had, n = len(self.index), len(self.shown)
            self.frame()
            same = same + len(self.shown) - n if len(self.index) == had else 0

    def mark(self, name):
        self.marks.append((name, len(self.shown)))
        print("%6.1f s  %s" % (len(self.shown) / RATE, name), flush=True)

    def _put(self, x, y):
        self.v.mem_set(POINTER, bytes([x & 255, x >> 8, y]), VAR)

    def move(self, x, y):
        """The pointer there, slower at both ends."""
        x0, y0 = self.at
        n = max(8, int((((x - x0) / (2 if self.wide else 1)) ** 2 + (y - y0) ** 2) ** 0.5 / 5))
        for i in range(1, n + 1):
            k = i / n
            k = k * k * (3 - 2 * k)
            self._put(round(x0 + (x - x0) * k), round(y0 + (y - y0) * k))
            self.frame()
        self.at = (x, y)

    def button(self, down):
        self._put(*self.at)
        self.v.mem_set(0x8505, bytes([0 if down else 0x80]), APP)
        flag = self.v.mem_get(0x39, 0x39, VAR)[0]
        self.v.mem_set(0x39, bytes([flag | 0x20]), VAR)

    def click(self, x, y, after=0.5):
        self.move(x, y)
        self.button(True)
        self.wait(0.08)
        self.button(False)
        self.wait(after)

    def open(self, x, y):
        """A row of the desktop selected and opened: with RETURN, as a double
        click is sometimes too fast or too slow for the drawing in between."""
        self.click(x, y)
        self.still(0.3)
        self.key(13, 2)                 # (the hourglass stands still too)

    def drag(self, x, y, x1, y1, after=0.5):
        self.move(x, y)
        self.button(True)
        self.wait(0.1)
        self.move(x1, y1)
        self.button(False)
        self.wait(after)

    def key(self, code, after=0.3):
        """A key in the kernal's queue (as t1.Tasks.press)."""
        d, v = self.desk, self.v
        head = d.kbyte("qHead")
        v.mem_set(d.kernal["keyQueue"] + head, bytes([code]), APP)
        v.mem_set(d.kernal["qHead"], bytes([(head + 1) & 15]), APP)
        v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39, VAR)[0] | 0x80]), VAR)
        self.wait(after)

    def type(self, text, after=0.12):
        for c in text:
            self.key(ord(c), after)

    def png(self, name):
        import screen128
        screen128.save_png((*self.size, self.last), os.path.join(self.folder, name + ".png"), self.wide)

    def close(self):
        self.v.delete_checkpoint(self.stop)
        self.data.close()
        _, d = self.v.request(0x91, bytes([0 if self.wide else 1]))     # VICE's own colours
        n, at, colours = struct.unpack_from("<H", d)[0], 2, []
        for _ in range(n):
            colours.append(list(d[at + 1:at + 4]))
            at += d[at] + 1
        with open(os.path.join(self.folder, "take.json"), "w") as f:
            json.dump({"rate": RATE, "wide": self.wide, "size": self.size, "palette": colours,
                       "index": self.index, "shown": self.shown, "marks": self.marks}, f)
        print("%.1f s, %d pictures, %.1f s by the PC's clock" % (
            len(self.shown) / RATE, len(self.index), self.blind * OFF))
