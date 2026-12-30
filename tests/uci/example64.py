#!/usr/bin/env python3
"""The developer guide's examples on the C64 (tests/uci/example.py: on the C128):
each started with FE_SELECT and GetFile from a disk of theirs, does its job and
goes back to the desktop. x64sc with an emulated Ultimate.
Usage: tests/uci/example64.py A|B [folder for pictures]
"""
import os
import shutil
import sys
import time

import example
import vicestick

sys.path.insert(0, os.path.join(vicestick.ROOT, "tests", "engine"))
import feharness as fh  # noqa: E402

PORT = {"A": 6794, "B": 6795}
PARTS = {"A": ("counter", "frame"), "B": ("readtext", "columns", "guinfo")}
WANT = {"counter": ("count", b"\1\0"), "readtext": ("buffer", b"[geoultra]")}
FE_SELECT, GET_FILE = 21, 0xC208
SHORT = 0x7F40                                  # FE_SELECT's 17-byte buffer


def labels(path):
    with open(path) as f:
        return {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in f)}


def main():
    part = sys.argv.pop(1)
    root = vicestick.stick("example64" + part)
    home = os.path.join(root, "Usb0", "GEOULTRA")
    os.makedirs(home)
    example.build(home)

    def mounts(d81):
        shutil.copy(d81, os.path.join(home, "b.d81"))
        open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
            "[geoultra]\r\nformat=1\r\n[drives]\r\nB=/usb0/GEOULTRA/b.d81\r\nC=/usb0/GEOULTRA/examples.d64\r\n")
        open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
            "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n")

    fh.part81.basic_on = lambda *args: None     # (its folders on drive B: a minute, not used here)
    e = fh.Engine("example64" + part, PORT[part], os.path.join(vicestick.BIN, "x64sc"), vicestick.options(root), mounts)
    v = e.v

    def on(seconds):
        v.resume()
        time.sleep(seconds)
        v.ping()

    def word(at):
        return int.from_bytes(bytes(v.mem_get(at, at + 1)), "little")

    def button(down):
        v.mem_set(0x8505, b"\0" if down else b"\x80")
        v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
        on(0.5)

    try:
        e.start()
        v = e.v
        tick = labels(os.path.join(vicestick.ROOT, "build", "desktop", "desktop.lbl"))["ClockTick"]
        for name in PARTS[part]:
            label, want = WANT.get(name, (None, None))
            of = labels(os.path.join(home, name + ".lbl"))
            e.text(fh.PATH, "/c/" + name)
            code = [0x78, 0xA9, 0x30, 0x85, 0x01] + e.ldw(fh.PATH, 0x02) + e.ldw(SHORT, 0x04) + [0xA9, FE_SELECT] + e.xcall(fh.FILE_ENGINE)
            code += [0xA9, 0, 0x85, 0x02] + e.ldw(SHORT, 0x0E) + [0x4C, GET_FILE & 0xFF, GET_FILE >> 8]
            start = 0x7E00
            cid = v.checkpoint(tick, temporary=False)       # from MainLoop (the desktop's clock), not from
            v.resume()
            v.wait_event(fh.RESP_CHECKPOINT)
            v.delete_checkpoint(cid)                        # the middle of a routine
            v.mem_set(start, bytes(code))
            v.regs_set({"PC": start})
            on(3)
            first = open(os.path.join(home, name + ".bin"), "rb").read(16)
            e.check(name + " runs", bytes(v.mem_get(of["Start"], of["Start"] + 15)) == first, True)
            if label:
                e.check(name + ": " + label, bytes(v.mem_get(of[label], of[label] + len(want) - 1)), want)
            if len(sys.argv) > 1:
                v.display(os.path.join(sys.argv[1], "example-64-%s.png" % name))
            if name != "frame":                 # (it has a menu, no click)
                v.mem_set(0x3A, bytes([160, 0, 100]))
                button(True)
                button(False)
                for _ in range(20):
                    if word(0x849B) == tick:
                        break
                    on(1)
                e.check(name + " gives the desktop back", word(0x849B) == tick, True)
    finally:
        e.stop()
    sys.exit(0 if e.ok else 1)


if __name__ == "__main__":
    main()
