#!/usr/bin/env python3
"""GU System on the C64 (issue #162) in VICE, without an Ultimate: GeoUltra
info's "system" button starts it (src/tools/gusystem.s), its lines say so, a key
goes back to the desktop. (GeoUltra128 and the network's lines:
tests/uci/system128.py.) Screens: build/harness/gush/d70-*.png.
Usage: tests/desktop/d70.py [en|de]
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "lang"))
from langvice import Lang  # noqa: E402

SYSTEM = (160, 112)                                         # the button


def main():
    lang = sys.argv[1] if len(sys.argv) > 1 else "en"
    u = Lang(lang, "d70-" + lang, 6790 if lang == "en" else 6791)
    k, v, g, check = u.k, u.v, u.g, u.g.check
    with open(os.path.join(ROOT, "build", "tools", "gusystem.lbl")) as f:
        system = {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in f)}

    def vector(at):
        return int.from_bytes(bytes(v.mem_get(at, at + 1)), "little")

    def until(at, want, seconds=30):
        for _ in range(seconds):
            if vector(at) == want:
                return True
            v.resume()
            time.sleep(1)
            v.ping()
        return False

    try:
        u.start()
        u.call(k["About"], settle=4)
        g.png("d70-%s-info" % lang)
        v.mem_set(0x3A, bytes([SYSTEM[0], 0, SYSTEM[1]]))
        v.mem_set(0x8505, b"\0")
        v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
        check("the button: GU System", until(0x84A9, system["Click"]), True)
        g.png("d70-%s-system" % lang)
        for name in ("SH_F_BUILD", "SH_F_MACHINE", "SH_F_SPEED", "SH_F_MEMORY", "SH_F_TASKS", "SH_F_PRINTING",
                     "SH_F_THEME", "SH_F_DATE"):
            check("the line %s" % name, u.shown(u.says(name).strip(), 0, 70, 0, 199), True)
        for name in ("SH_F_NOULT", "SH_F_NONET", "SH_F_NOTHING", "SYS_BACK"):
            check("the text %s" % name, u.shown(u.says(name), 0, 319, 0, 199), True)
        g.keys(" ")
        check("a key: the desktop", until(0x849B, k["ClockTick"]), True)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
