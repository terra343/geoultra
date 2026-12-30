#!/usr/bin/env python3
"""A screenshot of an Ultimate 64 in the colours it really shows.

From firmware 3.16 the VIC video stream can carry the palette in use: a
start with palette=1 adds a packet of 16 RGB colours, at once, every second
and at each change (1541ultimate, software/io/network/data_streamer.cc: a
packet of 60 bytes, encoding 1, line 239, the colours from byte 12). Older
firmware: the fixed colours of GeoUTools' shot.py.
Usage: tools/dev/u64shot.py DEVICE OUT.png [--port 11000]
"""
import argparse
import os
import struct
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import localcfg                                                      # noqa: E402
sys.path.insert(0, os.path.dirname(localcfg.GEOUTOOLS_SHOT))
import png                                                           # noqa: E402
import shot                                                          # noqa: E402
from ultimate import Ultimate, VicStream                             # noqa: E402

ENCODING, COLOURS = 10, 12                                           # in the packet


class PaletteStream(VicStream):
    """VicStream that asks for the palette too (self.palette, None without).
    MUST: no palette is an error (a video: tools/dev/video)."""
    palette, must = None, False

    def __enter__(self):
        super().__enter__()
        try:
            self.u._json("PUT", "/v1/streams/video:start",
                         {"ip": "%s:%d" % (self.GROUP, self.port), "palette": "1"})
        except Exception as e:                                       # (older firmware)
            if self.must:
                self.__exit__(None, None, None)
                raise RuntimeError("no palette in the stream (firmware 3.16 or later has it): %s" % e) from e
            print("no palette in the stream: %s" % e, file=sys.stderr)
        return self

    def read_palette(self, wait=2.5):
        """The palette as 16 (r, g, b), or None when no packet comes."""
        end = time.monotonic() + wait
        while time.monotonic() < end:
            try:
                data, addr = self.sock.recvfrom(2048)
            except TimeoutError:
                break
            if addr[0] == self.source and len(data) >= COLOURS + 48 \
                    and struct.unpack_from("<H", data, ENCODING)[0] == 1:
                self.palette = [tuple(data[COLOURS + 3 * i:COLOURS + 3 * i + 3]) for i in range(16)]
                return self.palette
        return None


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("device")
    ap.add_argument("out")
    ap.add_argument("--port", type=int, default=11000)
    a = ap.parse_args()
    with PaletteStream(Ultimate(a.device), a.port) as s:
        palette = s.read_palette()
        frame = s.frames(1)[0]
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    png.write(a.out, frame, palette or shot.PALETTE)
    print("%s: %s" % (a.out, "the U64's palette: " + " ".join("%02X%02X%02X" % c for c in palette)
                      if palette else "fixed colours, no palette came"))


if __name__ == "__main__":
    main()
