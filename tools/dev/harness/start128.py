#!/usr/bin/env python3
"""start128.py - the C128 system in VICE's x128: build/system128.reu in the
REU and the loader put into RAM (make system128): x128's snapshots leave
the REU out while a function ROM is attached. Shows
where it is after a while and saves the 40-column screen.

Usage: start128.py [--80] [SECONDS] [OUT.png]
"""
import contextlib
import os
import re
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.dirname(os.path.abspath(__file__))]
import localcfg                                             # noqa: E402
import vicemon                                              # noqa: E402

LOADER_HEAD = bytes([0x78, 0xA9, 0x3E, 0x8D, 0x00, 0xFF])     # Program: sei, RAM0_IO to $FF00
PORT = int(os.environ.get("C128_PORT", "6877"))


def labels(path=os.path.join(ROOT, "build", "kernal128.lbl")):
    """(address, name), sorted; the overlay modules' left out."""
    out = []
    for line in open(path):
        _, addr, name = line.split()
        out.append((int(addr, 16), name[1:]))
    return sorted(x for x in out if not 0x9D80 <= x[0] < 0x9F70 and not x[1].startswith(("@", "__")))


def near(table, addr):
    last = [x for x in table if x[0] <= addr]
    return "%s+%d" % (last[-1][1], addr - last[-1][0]) if last else "?"


def start(v, columns=40):
    """The C128 at BASIC's READY: the loader (load128.s, at $2000 in block 0)
    put there and started."""
    for _ in range(100):
        v.resume()
        time.sleep(0.1)
        v.ping()
        if b"READY."[1:] in bytes(c + 64 if 0 < c < 27 else c
                                  for c in v.mem_get(0x400, 0x7E7, "ram00")):
            break
    else:
        raise SystemExit("x128: no READY.")
    rom = open(os.path.join(ROOT, "build", "load128.bin"), "rb").read()
    row = re.search(r"^PROGRAM +(\w+) +(\w+) +(\w+)",
                    open(os.path.join(ROOT, "build", "load128.map")).read().split("Segment list")[1], re.M)
    run, _, size = (int(x, 16) for x in row.groups())
    at = rom.index(LOADER_HEAD)
    v.mem_set(run, rom[at:at + size], "ram00")
    v.resource_set("C128ColumnKey", 1 if columns == 40 else 0)    # the 40/80 DISPLAY key
    vicemon.Vice.regs_set(v, {"PC": run, "SP": 0xFF})   # (not Vice128's: from block 0)


@contextlib.contextmanager
def system128(options=(), port=PORT, warp=True, columns=40, rom=False):
    """x128 starting the system; its monitor. rom: from build/load128.bin as a
    function ROM, which stays there (a reboot goes through it)."""
    out = os.path.join(ROOT, "build", "harness", "c128")
    os.makedirs(out, exist_ok=True)
    vice = vicemon.launch(
        [localcfg.X128_HEADLESS, "-default", "+sound", "-sounddev", "dummy"]
        + (["-warp"] if warp else []) +
        ["-binarymonitor", "-binarymonitoraddress", "127.0.0.1:%d" % port,
         "-80col" if rom and columns == 80 else "-40col",
         "-reu", "-reusize", "16384", "-reuimage", os.path.join(ROOT, "build", "system128.reu")]
        + (["-cartfrom", os.path.join(ROOT, "build", "load128.bin")] if rom else [])
        + list(options), port, stdout=open(os.path.join(out, "start.log"), "w"), stderr=subprocess.STDOUT)
    try:
        v = vicemon.Vice(port=port)
        if not rom:
            start(v, columns)
        yield v
    finally:
        vice.kill()
        vice.wait()


def main(argv):
    argv80, argv = argv, [a for a in argv if a != "--80"]
    seconds = float(argv[1]) if len(argv) > 1 else 5
    shot = argv[2] if len(argv) > 2 else os.path.join(ROOT, "build", "harness", "c128", "start.png")
    table = labels()
    with system128(columns=80 if "--80" in argv80 else 40) as v:
        v.resume()
        time.sleep(seconds)
        r = v.regs_get()
        print(" ".join("%s=%X" % (k, r[k]) for k in r if isinstance(r[k], int)))
        print("pc:", near(table, r["PC"]))
        names = v._banks()
        print("banks:", names)
        print("mmu:", v.mem_get(0xD500, 0xD50A, "io").hex())
        stack = v.mem_get(0x100, 0x1FF, "ram0" if "ram0" in names else "ram")
        sp = r["SP"]
        for i in range(sp + 1, 0xFF):
            a = stack[i] | stack[i + 1] << 8
            if a >= 0x9000 or 0x4E80 <= a < 0x6000:
                print("  %02X: %04X %s" % (i, a + 1, near(table, a + 1)))
        with contextlib.suppress(Exception):
            if "--80" in argv80:
                import screen128
                screen128.save_png(v.screen_pixels(vdc=True), shot, True)
            else:
                v.display(shot)
            print("screen:", shot)


if __name__ == "__main__":
    main(sys.argv)
