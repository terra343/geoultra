#!/usr/bin/env python3
"""GeoUltra's German keyboard against German GEOS 64 2.0's, in VICE
(src/kernal/locale.s, keytabs.inc; #32).

0. Module 140's cold-start entry: the German system font at SystemFont
   (as built from tools/fonts/system9de.py), its header and index table
   (every width) as German GEOS 2.0's; GetCharWidth gives the German
   widths.
1. FE_KEYS with nationality = 1 and r2L = 1 (the setting's): the resident
   key tables and the C= list are German GEOS's, byte for byte: read from
   a RAM image of German GEOS 64 2.0 (Markt & Technik) booted in VICE
   (GEOS_DE_RAM, default ~/geos-dev/german/oracle/de20.ram; the user's own,
   never committed): its tables at $FC2B, its C= list (three codes, three
   characters) before them. German GEOS's "no key" ($1F) counts as 0.
2. KeyPost with the German list: C= + SHIFT + , . - give < > ^, C= + : (ö)
   stays a shortcut.
3. gush (from drive B) switches to the English tables at its start and
   back to the German ones at exit.
4. FE_KEYS r2L = 0: the English tables again, as GEOS 2.0's (geos.vsf of
   make conformance).
Usage: tests/kernal/keysde.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
import harness  # noqa: E402

DE_RAM = os.environ.get("GEOS_DE_RAM", os.path.expanduser("~/geos-dev/german/oracle/de20.ram"))
SNAPSHOT = os.path.join(ROOT, "build", "harness", "geos.vsf")
DE_TABLES = 0xFC2B
NATIONALITY = 0xC010
FE_KEYS = 38
MOD_SHIFT, MOD_CBM = 1, 2
SHORTCUT = 0x80
RESULT = 0x02F0
NO_KEY = 0x1F
KEYS_N = 9
SPECIAL = bytes([0xDB, 0xDD, 0xDE, 0xAD, 0xAF, 0xAA, 0xC0, 0xBA, 0xBB])


DE_FONT = 0xD210                # German GEOS 2.0's system font (under I/O)
GERMAN = "@[\\]z{|}~"            # the characters German GEOS's font changes


def de_width(de, c):
    i = DE_FONT + 8 + 2 * (ord(c) - 32)
    return (de[i + 2] | de[i + 3] << 8) - (de[i] | de[i + 1] << 8)


def norm(b):
    return bytes(0 if c == NO_KEY else c for c in b)


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    for p in (DE_RAM, SNAPSHOT):
        if not os.path.exists(p):
            sys.exit("%s missing (GEOS_DE_RAM; geos.vsf: make conformance)" % p)
    de = open(DE_RAM, "rb").read()
    de_tab = norm(de[DE_TABLES:DE_TABLES + 128])
    de_from, de_to = de[DE_TABLES - 6:DE_TABLES - 3], de[DE_TABLES - 3:DE_TABLES]
    d = open(SNAPSHOT, "rb").read()
    at = d.find(b"C64MEM") + 16 + 2 + 4 + 4
    en = d[at:at + 0x10000]
    a = en.find(SPECIAL)
    en_tab = norm(en[a + 18 + 8:a + 18 + 8 + 128])

    k = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    fe = k["ExtTable"] + 30
    g = Gush("keysde", 6673)
    try:
        body(g, k, fe, de, de_tab, de_from, de_to, en, a, en_tab)
    finally:
        if g.proc.poll() is None:                       # (a crash: no VICE left behind on the port)
            g.proc.kill()
    print("keysde: all passed" if g.ok else "keysde: FAILED")
    sys.exit(0 if g.ok else 1)


def body(g, k, fe, de, de_tab, de_from, de_to, en, a, en_tab):
    v = g.v
    check = g.check
    v.resume()
    time.sleep(20)
    v.ping()

    mainloop = k["MainLoop"]                            # (the loop's top; $C1C3 goes to MainLoopCall)

    def run(prog):
        """prog at the trampoline, from the top of MainLoop (not at a random
        point: an overlay call there would be cut in half, #32), up to its
        end, then MainLoop again with every register as it was."""
        cid = v.checkpoint(mainloop, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        tr = harness.TRAMPOLINE
        prog = [0x08] + prog + [0x28]                    # (php ... plp: the I flag back)
        end = tr + len(prog)
        prog = prog + [0x4C, end & 0xFF, end >> 8]
        v.mem_set(tr, bytes(prog))
        regs = v.regs_get()
        cid = v.checkpoint(end, temporary=False)
        v.regs_set({"PC": tr})
        v.resume()
        v.wait_event(RESP_CHECKPOINT, timeout=10)
        v.delete_checkpoint(cid)
        v.regs_set(dict((r, regs[r]) for r in ("PC", "A", "X", "Y", "SP", "FL") if r in regs))

    def keys(r2l):
        v.mem_set(RESULT, b"\xEE")
        run([0x78, 0xA9, r2l, 0x85, 0x06, 0xA9, FE_KEYS, 0x20, fe & 0xFF, fe >> 8,
             0x8E, RESULT & 0xFF, RESULT >> 8])
        return v.mem_get(RESULT, RESULT)[0]

    def tables():
        n = k["keyNormal"]
        return bytes(v.mem_get(n, n + 127)), bytes(v.mem_get(k["KeyFrom"], k["KeyFrom"] + 2 * KEYS_N - 1))

    def post(mods, code):
        m, p = k["modifiers"], k["KeyPost"]
        run([0x78, 0xA9, mods, 0x8D, m & 0xFF, m >> 8, 0xA9, code,
             0x20, p & 0xFF, p >> 8, 0x8D, RESULT & 0xFF, RESULT >> 8])
        return v.mem_get(RESULT, RESULT)[0]

    # the cold start's German entry (module 140, entry 0): the German font
    font = k["SystemFont"]
    want = open(os.path.join(ROOT, "build", "gen", "sysfont_de.bin"), "rb").read()
    jt = harness.jumptab()
    stub = harness.TRAMPOLINE + 0x80
    v.mem_set(stub, bytes([0x20, k["OvlCall"] & 0xFF, k["OvlCall"] >> 8, 140, 0]))
    prog = [0x20, stub & 0xFF, stub >> 8, 0x20, jt["UseSystemFont"] & 0xFF, jt["UseSystemFont"] >> 8]
    for i, c in enumerate(GERMAN):
        w = jt["GetCharWidth"]
        prog += [0xA9, ord(c), 0x20, w & 0xFF, w >> 8, 0x8D, (RESULT + i) & 0xFF, (RESULT + i) >> 8]
    run(prog)
    got = bytes(v.mem_get(font, font + len(want) - 1))
    check("German font: SystemFont as built from system9de.py", got == want, True)
    check("German font: header as German GEOS 2.0 (set width 61)", got[:8].hex(), de[DE_FONT:DE_FONT + 8].hex())
    check("German font: index table (all widths) as German GEOS 2.0",
          got[8:8 + 2 * 98].hex(), de[DE_FONT + 8:DE_FONT + 8 + 2 * 98].hex())
    check("German font: GetCharWidth of " + GERMAN, list(v.mem_get(RESULT, RESULT + len(GERMAN) - 1)),
          [de_width(de, c) for c in GERMAN])
    check("German font: the CPU port as at MainLoop ($30)", "$%02X" % v.regs_get()["01"], "$30")
    v.mem_set(NATIONALITY, b"\x01")
    check("FE_KEYS r2L = 1 (German setting): X = 0", keys(1), 0)
    tab, cbm = tables()
    check("unshifted table as German GEOS 2.0", tab[:64].hex(), de_tab[:64].hex())
    check("shifted table as German GEOS 2.0", tab[64:].hex(), de_tab[64:].hex())
    check("C= codes as German GEOS 2.0 (then unused 0s)", cbm[:KEYS_N].hex(), (de_from + bytes(6)).hex())
    check("C= characters as German GEOS 2.0", cbm[KEYS_N:KEYS_N + 3].hex(), de_to.hex())
    for name, mods, code, want in [
            ("C= + SHIFT + , (;)", MOD_CBM | MOD_SHIFT, ord(";"), ord("<")),
            ("C= + SHIFT + . (:)", MOD_CBM | MOD_SHIFT, ord(":"), ord(">")),
            ("C= + SHIFT + - (`)", MOD_CBM | MOD_SHIFT, ord("`"), ord("^")),
            ("C= + : (o umlaut) stays a shortcut", MOD_CBM, ord("|"), SHORTCUT | ord("|")),
            ("C= + o: a shortcut", MOD_CBM, ord("o"), SHORTCUT | ord("o"))]:
        check(name, "$%02X" % post(mods, code), "$%02X" % want)
    g.start()                                           # gush from drive B
    check("gush started: the English tables", tables()[0].hex(), en_tab.hex())
    g.run("exit", settle=4.0)
    check("gush's exit: the German tables again", tables()[0].hex(), de_tab.hex())
    check("FE_KEYS r2L = 0 (gush): X = 0", keys(0), 0)
    tab, cbm = tables()
    check("English again: the tables as GEOS 2.0", tab.hex(), en_tab.hex())
    check("English again: the C= list as GEOS 2.0", cbm.hex(), (en[a:a + 18]).hex())
    v.mem_set(NATIONALITY, b"\x00")
    keys(1)
    check("nationality 0, r2L = 1: English", tables()[0].hex(), en_tab.hex())
    g.stop()


if __name__ == "__main__":
    main()
