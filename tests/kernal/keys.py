#!/usr/bin/env python3
"""GeoUltra's keyboard against GEOS 2.0's, in VICE (src/kernal/keyboard.s).

1. The key tables (unshifted and shifted, by matrix position) and the
   nine C= replacements are compared with GEOS 2.0's, read from the
   conformance harness's GEOS 2.0 snapshot (build/harness/geos.vsf, made by
   `make conformance`): GEOS 2.0's "no key" ($1F) counts as GeoUltra's 0.
2. KeyPost (what CTRL and C= do to a table's code) is called on GeoUltra
   for CTRL + letters, C= + keys and both.
Usage: tests/kernal/keys.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush  # noqa: E402
import harness  # noqa: E402

SNAPSHOT = os.path.join(ROOT, "build", "harness", "geos.vsf")
MOD_SHIFT, MOD_CBM, MOD_CTRL = 1, 2, 4
SHORTCUT = 0x80
RESULT = 0x02F0
NO_KEY = 0x1F                   # GEOS 2.0's KEY_INVALID

# GEOS 2.0's C= replacement codes (the codes C= + key give), found in its
# RAM; its replacements and its two tables follow them (behaviour read
# from the reassembled kernal, mist64/geos kernal/keyboard).
SPECIAL = bytes([0xDB, 0xDD, 0xDE, 0xAD, 0xAF, 0xAA, 0xC0, 0xBA, 0xBB])


def geos_ram():
    d = open(SNAPSHOT, "rb").read()
    at = d.find(b"C64MEM") + 16 + 2 + 4 + 4
    return d[at:at + 0x10000]


def kernal_labels():
    out = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    if not os.path.exists(SNAPSHOT):
        sys.exit("%s missing: run make conformance first" % SNAPSHOT)
    ram = geos_ram()
    at = ram.find(SPECIAL)
    if at < 0:
        sys.exit("GEOS 2.0's C= table not found in the snapshot")
    g_to = ram[at + 9:at + 18]
    tab = at + 18 + 8                   # (after its 8 column select bytes)
    g_norm, g_shift = ram[tab:tab + 64], ram[tab + 64:tab + 128]

    k = kernal_labels()
    g = Gush("keys", 6672)
    v = g.v
    check = g.check
    v.resume()
    time.sleep(20)
    v.ping()

    def norm(b):
        return bytes(0 if c == NO_KEY else c for c in b)
    ours_n = bytes(v.mem_get(k["keyNormal"], k["keyNormal"] + 63))
    shifted = k["keyNormal"] + 64                     # (keytabs.inc: right after)
    ours_s = bytes(v.mem_get(shifted, shifted + 63))
    check("unshifted table as GEOS 2.0", ours_n.hex(), norm(g_norm).hex())
    check("shifted table as GEOS 2.0", ours_s.hex(), norm(g_shift).hex())
    check("C= codes as GEOS 2.0", bytes(v.mem_get(k["KeyFrom"], k["KeyFrom"] + 8)).hex(), SPECIAL.hex())
    key_to = k["KeyFrom"] + 9                         # (KEYS_N codes, then the characters)
    check("C= characters as GEOS 2.0", bytes(v.mem_get(key_to, key_to + 8)).hex(), g_to.hex())

    def post(mods, code):
        """KeyPost(code) with modifiers = mods, interrupts off."""
        t = harness.TRAMPOLINE
        m = k["modifiers"]
        p = k["KeyPost"]
        prog = [0x78, 0xA9, mods, 0x8D, m & 0xFF, m >> 8, 0xA9, code,
                0x20, p & 0xFF, p >> 8, 0x8D, RESULT & 0xFF, RESULT >> 8]
        end = t + len(prog)
        prog += [0x4C, end & 0xFF, end >> 8]
        v.mem_set(RESULT, bytes([0xEE]))
        v.mem_set(t, bytes(prog))
        regs = v.regs_get()
        v.regs_set({"PC": t})
        v.resume()
        time.sleep(0.3)
        v.ping()
        got = v.mem_get(RESULT, RESULT)[0]
        v.regs_set({"PC": regs["PC"]})
        return got

    cases = [
        ("plain x", 0, ord("x"), ord("x")),
        ("CTRL + a", MOD_CTRL, ord("a"), 0x01),
        ("CTRL + SHIFT + Z", MOD_CTRL | MOD_SHIFT, ord("Z"), 0x1A),
        ("CTRL + 1 unchanged", MOD_CTRL, ord("1"), ord("1")),
        ("C= + o", MOD_CBM, ord("o"), SHORTCUT | ord("o")),
        ("C= + :", MOD_CBM, ord(":"), ord("{")),
        ("C= + ;", MOD_CBM, ord(";"), ord("}")),
        ("C= + up arrow", MOD_CBM, ord("^"), ord("|")),
        ("C= + -", MOD_CBM, ord("-"), ord("_")),
        ("C= + /", MOD_CBM, ord("/"), ord("\\")),
        ("C= + *", MOD_CBM, ord("*"), ord("~")),
        ("C= + @", MOD_CBM, ord("@"), ord("`")),
        ("C= + SHIFT + : ([)", MOD_CBM | MOD_SHIFT, ord("["), ord("{")),
        ("C= + SHIFT + ; (])", MOD_CBM | MOD_SHIFT, ord("]"), ord("}")),
        ("CTRL + C= + a", MOD_CTRL | MOD_CBM, ord("a"), SHORTCUT | 0x01),
    ]
    for name, mods, code, want in cases:
        check(name, "$%02X" % post(mods, code), "$%02X" % want)
    g.stop()
    print("keys: all passed" if g.ok else "keys: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
