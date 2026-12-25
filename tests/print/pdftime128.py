#!/usr/bin/env python3
"""How long GU PDF takes on GeoUltra128 with an emulated Ultimate (a measurement,
no pass or fail): one page through drive E's driver, in emulated time (the CIA's
clock), and the Ultimate commands it gives for it (VICE's log). The PC's disk
answers at once: what is left is the C128's own time; a real stick adds its own.
Usage: tests/print/pdftime128.py 40|80
"""
import collections
import glob
import importlib.util
import os
import random
import re
import shutil
import sys

import ep128
from ep128 import APP, DONE, ORG, ROOT, VARS, Tasks, ep1, shots128, start128
sys.path.insert(0, os.path.join(ROOT, "tests", "uci"))
import vicestick  # noqa: E402

RTS = ORG - 1


def main():
    columns = int(sys.argv[1])
    root = vicestick.stick("pdftime-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write("[geoultra]\r\nformat=1\r\n[drives]\r\n"
                                                                 "A=/usb0/GEOULTRA128/a.d81\r\n")
    shutil.copy(os.path.join(ROOT, "build", "samples", "geoultra-samples.d81"), os.path.join(home, "a.d81"))
    vicestick.use128()
    logfile = os.path.join(ROOT, "build", "harness", "c128", "start.log")
    os.makedirs(ep128.OUT, exist_ok=True)
    rnd = random.Random(94)
    data = bytes(rnd.getrandbits(8) for _ in range(ep1.BANDS * 640))
    opts = ["-VDC64KB", *vicestick.options(root, 4)]
    with start128.system128(options=opts, port=int(os.environ.get("C128_PORT", "7300")), columns=columns, rom=True, warp=False) as v:
        d = Tasks(v, columns)
        for _ in range(60):
            d.on(1)
            if int.from_bytes(bytes(v.mem_get(0x849B, 0x849C, APP)), "little") == d.lbl["ClockTick"]:
                break
        d.on(3)
        d.at_mainloop()
        v.mem_set(RTS, b"\x60" + ep128.program("pdftime-%d" % columns, False, 1), APP)
        v.mem_set(VARS - 1, bytes(4), APP)
        v.mem_set(0x4E00, b"GU PDF A4\0", APP)
        v.mem_set(0x5000, data, APP)
        v.mem_set(d.kernal["spOn"], b"\0", APP)

        def clock():                    # (CIA 1's clock; the hours read latch it, the tenths free it)
            h, m, s, n = (v.mem_get(a, a, "io")[0] for a in (0xDC0B, 0xDC0A, 0xDC09, 0xDC08))
            bcd = [10 * (x >> 4 & 7) + (x & 15) for x in (m, s)]
            return bcd[0] * 60 + bcd[1] + (n & 15) / 10
        sizes = []
        v.regs_set({"PC": ORG})
        t0 = clock()
        for _ in range(150):
            d.on(2)
            r = tuple(v.mem_get(VARS - 1, VARS + 2, APP))
            out = glob.glob(os.path.join(home, "print", "*.pdf"))
            sizes.append((round(clock() - t0, 1), os.path.getsize(out[0]) if out else 0))
            print(sizes[-1], r, flush=True)
            if r[1] == DONE or r[0]:
                break
        print(columns, "columns, result", r, "seconds", sizes[-1][0], "for", ep1.BANDS, "strips with dots, 94 in all")
    text = open(logfile, errors="replace").read()
    cmds = collections.Counter(re.findall(r"command target (\$\w+, command \$\w+)", text))
    print(cmds.most_common(20), "log lines", text.count("\n"))


if __name__ == "__main__":
    main()
