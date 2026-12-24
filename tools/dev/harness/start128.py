#!/usr/bin/env python3
"""start128.py - the C128 system in VICE's x128: build/load128.bin as the
function ROM and build/system128.reu in the REU (make system128). Shows
where it is after a while and saves the 40-column screen.

Usage: start128.py [SECONDS] [OUT.png]
"""
import contextlib
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.dirname(os.path.abspath(__file__))]
import localcfg                                             # noqa: E402
import vicemon                                              # noqa: E402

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


@contextlib.contextmanager
def system128(options=(), port=PORT, warp=True):
    """x128 starting the system; its monitor."""
    out = os.path.join(ROOT, "build", "harness", "c128")
    os.makedirs(out, exist_ok=True)
    vice = subprocess.Popen(
        [localcfg.X128_HEADLESS, "-default", "+sound", "-sounddev", "dummy"]
        + (["-warp"] if warp else []) +
        ["-binarymonitor", "-binarymonitoraddress", "127.0.0.1:%d" % port, "-40col",
         "-cartfrom", os.path.join(ROOT, "build", "load128.bin"),
         "-reu", "-reusize", "16384", "-reuimage", os.path.join(ROOT, "build", "system128.reu")]
        + list(options), stdout=open(os.path.join(out, "start.log"), "w"), stderr=subprocess.STDOUT)
    try:
        yield vicemon.Vice(port=port)
    finally:
        vice.kill()
        vice.wait()


def main(argv):
    seconds = float(argv[1]) if len(argv) > 1 else 5
    shot = argv[2] if len(argv) > 2 else os.path.join(ROOT, "build", "harness", "c128", "start.png")
    table = labels()
    with system128() as v:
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
            v.display(shot)
            print("screen:", shot)


if __name__ == "__main__":
    main(sys.argv)
