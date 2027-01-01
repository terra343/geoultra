#!/usr/bin/env python3
"""vdc.py - GeoUltra128's 80-column drawing (src/vdc/) in headless x128: every
case of cases.py called in the test ROM (vdctest.s), and VDC RAM, background
screen and registers compared with the Python model (model.py) and with what
GEOS 128 2.0 did (record.py; without your own GEOS 128 disk only the
model). Then what GEOS has no record of: the set-up with 16 and 64 KB, PAL
and NTSC, runs of bits (text), the pointer and the soft sprites, all again
with interrupts that draw the pointer in the middle of it, and the time
some calls take.

Usage: tests/vdc/vdc.py [--part NAME] [--only TEXT]    (make test-vdc)
       VDC_PORT: the first of the 4 monitor ports (default 7100)
"""
import argparse
import contextlib
import json
import os
import random
import re
import subprocess
import sys
import time
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path[:0] = [HERE, os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import localcfg                                             # noqa: E402
import vicemon                                              # noqa: E402
import cases                                                # noqa: E402
import model                                                # noqa: E402

PORT = int(os.environ.get("VDC_PORT", "7100"))
BUILD = os.path.join(ROOT, "build", "vdc")
ROM = os.path.join(BUILD, "vdctest.bin")
ORACLE = os.path.join(BUILD, "oracle")
PARAMS, PATTERN, SPRITES = 0x5F00, 0x5FE0, 0x8A00
GRAPH_MODE, DISP, MOUSE = 0x3F, 0x2F, 0x3A
CLR_MODE = 0x88BE
MONO_CARD = 0x0E
BOTH, FORE, BACK = cases.BOTH, cases.FORE, cases.BACK
JOBS = 4

counts = {"pass": 0, "FAIL": 0}
notes = []


def check(title, problems):
    """One check: a pass, or a FAIL with its problems."""
    problems = [p for p in problems if p]
    counts["FAIL" if problems else "pass"] += 1
    if problems:
        print("FAIL %s: %s" % (title, "; ".join(problems)), flush=True)


def differ(what, got, want, width=80):
    """The first places where two screens differ, or None."""
    at = [i for i, (p, q) in enumerate(zip(got, want)) if p != q]
    if at:
        return "%s: %d bytes differ, %s" % (what, len(at), ", ".join(
            "x %d y %d %02X not %02X" % (i % width * 8, i // width, got[i], want[i]) for i in at[:3]))


def labels():
    out = {}
    for line in open(os.path.join(BUILD, "vdctest.lbl")):
        _, value, name = line.split()
        out.setdefault(name[1:], int(value, 16))
    return out


class Machine:
    """The test ROM in one x128."""

    def __init__(self, port, name, options=("-VDC64KB",)):
        self.log = open(os.path.join(BUILD, name + ".log"), "w")
        self.vice = vicemon.launch(
            [localcfg.X128_HEADLESS, "-default", "+sound", "-sounddev", "dummy", "-warp", "-80col",
             "-binarymonitor", "-binarymonitoraddress", "127.0.0.1:%d" % port, "-cartfrom", ROM]
            + list(options), port, stdout=self.log, stderr=subprocess.STDOUT)
        self.lbl = labels()
        self.irq = False                        # interrupts on during a call
        try:
            self.mon = vicemon.Vice(port=port)
            self.stop = self.mon.checkpoint(self.lbl["DriverStop"], temporary=False)
            deadline = time.time() + 60
            self.mon.resume()
            self.mon.wait_event(vicemon.RESP_CHECKPOINT)
            assert self.get("front", PARAMS + 14, 1) == b"\x01" or time.time() > deadline
        except BaseException:
            self.close()
            raise

    def close(self):
        with contextlib.suppress(Exception):
            self.mon.quit()
            self.vice.wait(timeout=20)
        if self.vice.poll() is None:
            self.vice.kill()
            self.vice.wait()

    BANKS = {"front": "ram01", "back": "ram00", "vdc": "vdc", "io": "io"}

    def get(self, block, at, size):
        return b"".join(self.mon.mem_get(a, min(a + 0x4000, at + size) - 1, self.BANKS[block])
                        for a in range(at, at + size, 0x4000))

    def put(self, block, at, data):
        for i in range(0, len(data), 0x4000):
            self.mon.mem_set(at + i, bytes(data[i:i + 0x4000]), self.BANKS[block])

    def call(self, name, a=0, x=0, y=0, flags="", r=None):
        """One call of a routine of src/vdc/; the registers after it."""
        for reg, value in (r or {}).items():
            n = int(re.match(r"r(\d+)", reg)[1])
            at = 2 + 2 * n + (reg[-1] == "H")
            self.put("back", at, [value] if reg[-1] in "LH" else [value & 0xFF, value >> 8])
        target = self.lbl[name] if isinstance(name, str) else name
        self.put("back", self.lbl["farTarget"], [target & 0xFF, target >> 8])
        p = (0 if self.irq else 4) | 0x20 | (0x80 if "N" in flags else 0) | ("C" in flags)
        self.put("front", PARAMS, [a, x, y, p])
        self.mon.regs_set({"PC": self.lbl["Driver"]})
        self.mon.resume()
        self.mon.wait_event(vicemon.RESP_CHECKPOINT, timeout=60)
        out = self.get("front", PARAMS, 14)
        self.time = 0xFFFFFFFF - int.from_bytes(out[8:12], "little")
        self.irqs = int.from_bytes(out[12:14], "little")
        return {"A": out[4], "X": out[5], "Y": out[6], "FL": out[7]}

    def init(self, pal=1, mode=0x80):
        self.put("back", GRAPH_MODE, [mode])
        self.put("front", SPRITES, bytes(512))
        self.put("io", 0xD015, [0])
        self.call("VdcInit", a=pal)
        self.put("front", 0x88BC, [0x40, 0xE0])     # scr80polar, scr80colors: init.s
        self.call("VdcShow")

    def screens(self, fore, back):
        self.put("vdc", 0, fore)
        self.put("front", cases.BACK_1, back[:8000])
        self.put("front", cases.BACK_2, back[8000:])

    def fore(self):
        return self.get("vdc", 0, cases.SCREEN)

    def back(self):
        return self.get("front", cases.BACK_1, 8000) + self.get("front", cases.BACK_2, 8000)

    def zero_page(self):
        return self.get("back", 0, 0x80)

    def registers(self):
        return [self.call("VdcGetReg", x=n)["A"] for n in range(37)]


def oracle(name):
    """record.py's record of a case: (meta, memory), or (None, None)."""
    import record
    path = os.path.join(ORACLE, record.key(name))
    if not os.path.exists(path):
        return None, None
    meta, raw = open(path, "rb").read().split(b"\n", 1)
    return json.loads(meta), zlib.decompress(raw)


def oracle_screens(memory):
    back = memory[0x8000:]
    return memory[:cases.SCREEN], back[:8000] + back[0x4040:0x4040 + 8000]


# What a routine leaves in the registers, beside the screen: compared with GEOS.
KEPT = {"HorizontalLine": ("r3", "r4", "r11L"), "InvertLine": ("r3", "r4", "r11L"),
        "RecoverLine": ("r3", "r4", "r11L"), "VerticalLine": ("r3", "r4"),
        "DrawPoint": ("r3", "r11L"), "TestPoint": ("r3", "r11L"),
        "BitmapUp": ("r0", "r1", "r2"), "BitmapClip": ("r0", "r1", "r2", "r11", "r12"),
        "BitOtherClip": ("r1", "r2", "r11", "r12")}
for _name in ("Rectangle", "FrameRectangle", "InvertRectangle", "RecoverRectangle",
              "ImprintRectangle"):
    KEPT[_name] = ("r2", "r3", "r4")
# Registers a routine may not change (HG2G's "Destroys"), as zero page: all but these
DESTROYS = {"HorizontalLine": "r5 r6 r7 r8 r11H", "InvertLine": "r5 r6 r7 r8",
            "RecoverLine": "r5 r6 r7 r8", "VerticalLine": "r5 r6 r7 r8L",
            "DrawPoint": "r5 r6", "TestPoint": "r5 r6", "FrameRectangle": "r5 r6 r7 r8 r9 r11",
            "Rectangle": "r5 r6 r7 r8 r11", "InvertRectangle": "r5 r6 r7 r8 r11",
            "RecoverRectangle": "r5 r6 r7 r8 r11", "ImprintRectangle": "r5 r6 r7 r8 r11L",
            "DrawLine": "r3 r4 r5 r6 r7 r8 r9 r10 r11 r12 r13",
            "BitmapUp": "r0 r1 r2 r3 r4 r5 r6 r7 r8 r9L",
            "BitmapClip": "r0 r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11 r12",
            "BitOtherClip": "r0 r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11 r12",
            "ColorCard": "r5", "ColorRectangle": "r5 r11L"}


def places(name):
    n = 2 + 2 * int(re.match(r"r(\d+)", name)[1])
    return [n + (name[-1] == "H")] if name[-1] in "LH" else [n, n + 1]


def run_case(m, case):
    """A drawing case: (foreground, background, registers, zero page before
    and after, VDC RAM behind the screen as before?)."""
    m.put("vdc", 0, case["vdc"][0])
    for at, data in case["front"].items():
        m.put("front", at, data)
    m.put("front", PATTERN, case.get("pattern", [0xFF] * 8))
    zp = bytes(0xA5 ^ i for i in range(2, 0x22))
    m.put("back", 2, zp)
    m.put("back", DISP, [case.get("disp", BOTH)])
    for at, data in case.get("poke", {}).items():
        m.put("back", at, data)
    regs = dict(case["r"])
    before = bytearray(m.zero_page())
    for reg, value in regs.items():
        for i, at in enumerate(places(reg)):
            before[at] = value >> 8 * i & 0xFF
    guard = m.get("front", 0x7F40, 0xC0) + m.get("front", 0xBF80, 0x40)
    cpu = m.call("Vdc" + case["routine"], a=case.get("a", 0), flags=case.get("flags", ""), r=regs)
    after = m.zero_page()
    kept = (m.get("vdc", cases.SCREEN, 0x180) == case["vdc"][0][cases.SCREEN:]
            and guard == m.get("front", 0x7F40, 0xC0) + m.get("front", 0xBF80, 0x40))
    return m.fore(), m.back(), cpu, before, after, kept


def draw_case(m, case):
    routine = case["routine"]
    fore, back, cpu, before, after, kept = run_case(m, case)
    want = model.run(case)
    problems = [differ("foreground", fore, want[0]), differ("background", back, want[1]),
                None if kept else "written outside the screens"]
    if want[2] is not None and (cpu["FL"] & 1) != want[2]:
        problems.append("carry %d" % (cpu["FL"] & 1))
    may = {at for name in DESTROYS[routine].split() for at in places(name)}
    may |= {at for name in KEPT.get(routine, ()) for at in places(name)}
    may |= {at + i for at in case.get("poke", {}) for i in (0, 1)}      # (the program's own)
    wrong = [at for at in range(2, 0x80) if before[at] != after[at] and at not in may]
    if wrong:
        problems.append("zero page changed: " + " ".join("$%02X" % at for at in wrong))
    meta, memory = oracle(case["name"])
    if meta and not case.get("wild"):
        gfore, gback = oracle_screens(memory)
        problems += [differ("foreground, GEOS 128", fore, gfore),
                     differ("background, GEOS 128", back, gback)]
        if routine == "TestPoint" and (cpu["FL"] ^ meta["cpu"]["FL"]) & 1:
            problems.append("carry not GEOS 128's")
        geos = bytes.fromhex(meta["zp"])
        for name in KEPT.get(routine, ()):
            if any(after[at] != geos[at] for at in places(name)):
                problems.append("%s %s, GEOS 128 %s" % (name, *(
                    "$" + "".join("%02X" % z[at] for at in reversed(places(name)))
                    for z in (after, geos))))
    elif meta:
        gfore, gback = oracle_screens(memory)
        same = fore == gfore and back == gback and memory[cases.SCREEN:0x4000] == case["vdc"][0][cases.SCREEN:]
        notes.append("%s: %s" % (case["name"], "as GEOS 128" if same else "GEOS 128 draws otherwise"))
    check(case["name"], problems)
    return bool(meta)


def part_draw(port, name, only, share):
    """The drawing cases, share = (which, of how many)."""
    m = Machine(port, name)
    try:
        m.init()
        todo = [c for c in cases.CASES if "vdc" in c and "Color" not in c["routine"]
                and only in c["name"]][share[0]::share[1]]
        known = sum(draw_case(m, c) for c in todo)
        print("%d drawing cases, %d with GEOS 128's record" % (len(todo), known))
    finally:
        m.close()


def part_rest(port, name, only):
    m = Machine(port, name)
    try:
        m.init()
        for title, routine, code, size in cases.SWEEPS:
            if only in title:
                sweep(m, title, routine, size)
        colour_cases(m, only)
        if only in "bits":
            bit_cases(m)
        if only in "times":
            m.init()
            times(m)
    finally:
        m.close()


def sweep(m, title, routine, size):
    """The sweeps' values in one go: a loop in block 1 calls the routine
    through FarCall."""
    mode40 = title.endswith("40 columns")
    m.put("back", GRAPH_MODE, [0 if mode40 else 0x80])
    m.put("back", m.lbl["farTarget"], [m.lbl["Vdc" + routine] & 0xFF, m.lbl["Vdc" + routine] >> 8])
    code = dict((n, c) for n, _, c, _ in cases.SWEEPS)[title](m.lbl["FarCall"])
    code[-1:] = [0x4C, m.lbl["DriverStop"] & 0xFF, m.lbl["DriverStop"] >> 8]     # (its rts)
    m.put("front", cases.SWEEP, code)
    m.mon.regs_set({"PC": cases.SWEEP})
    m.mon.resume()
    m.mon.wait_event(vicemon.RESP_CHECKPOINT)
    got = m.get("front", cases.SWEEP_OUT, size)
    m.put("back", GRAPH_MODE, [0x80])
    if routine == "NormalizeX":
        first = int(re.search(r"\$(\w+)", title)[1], 16)
        want = b"".join(model.normalize(v, not mode40).to_bytes(2, "little")
                        for v in range(first, first + 0x1000))
    else:
        want = bytearray(size)
        disp = {cases.DISP[d]: d for d in cases.DISP}[title.split("lines")[1]]
        for y in range(256):
            line = min(y, 199)
            fore = line * 80
            back = (cases.BACK_1 if line < 100 else cases.BACK_2 - 8000) + fore
            r5 = back if disp == BACK else fore
            r6 = back if disp & BACK else fore
            for i, v in enumerate((r5 & 0xFF, r5 >> 8, r6 & 0xFF, r6 >> 8)):
                want[256 * i + y] = v
        want = bytes(want)
    problems = ["%d values wrong" % sum(p != q for p, q in zip(got, want))] if got != want else []
    meta, geos = oracle(title)
    if meta:
        if routine == "NormalizeX":
            pairs = range(size)
        else:                                   # lines 200-255: ours is the last line
            pairs = [i for i in range(size) if i & 0xFF < 200]
        bad = sum(got[i] != geos[i] for i in pairs)
        if bad:
            problems.append("%d bytes differ from GEOS 128" % bad)
    check(title + (" (with GEOS 128's record)" if meta else ""), problems)


def colour_cases(m, only):
    for case in cases.CASES:
        if "Color" not in case["routine"] or only not in case["name"]:
            continue
        m.init()
        for pre in case.get("pre", []):
            m.call("Vdc" + pre["routine"], a=pre["a"], flags=pre.get("flags", ""), r=pre.get("r"))
        cpu = m.call("Vdc" + case["routine"], a=case.get("a", 0), flags=case.get("flags", ""),
                     r=case.get("r"))
        got = m.get("vdc", 0, 0x8000)
        meta, geos = oracle(case["name"])
        problems = []
        if case["routine"] == "SetColorMode":
            mode = case["a"]
            if m.get("front", CLR_MODE, 1)[0] != mode:
                problems.append("vdcClrMode is not %d" % mode)
            if any(got[:cases.SCREEN]) and mode != 1 and not case.get("pre"):
                problems.append("the screen is not empty")
            if mode:
                base, height, lines = model.MODES[mode]
                if set(got[base:base + lines // height * 80]) != {MONO_CARD}:
                    problems.append("cards not all $%02X" % MONO_CARD)
            if meta:
                # 28: 64 KB addressing from the start (GEOS: from mode 2 on);
                # 4, 7: ours are PAL's, checked in part_setup
                regs = m.registers()
                theirs = bytes.fromhex(meta["vdcregs"])
                order = [n for n in range(37) if n not in (16, 17, 30, 31)]
                for n, v in zip(order, theirs):
                    if n in (1, 2, 3, 6, 9, 12, 13, 20, 21, 22, 25, 26, 27, 34, 35, 36) and regs[n] != v:
                        problems.append("register %d: $%02X, GEOS 128 $%02X" % (n, regs[n], v))
        else:
            where = model.cards(case)
            setting = case["routine"] == "ColorRectangle" or "C" in case["flags"]
            value = case.get("a", 0x35)
            mode = case["pre"][0]["a"]
            # GEOS 128 also writes in monochrome and below or right of the
            # screen; ours does not
            if [a for a in range(0x8000) if got[a] == value] != where:
                problems.append("other cards than the model's")
            if not setting and cpu["A"] != (value if where else 0):
                problems.append("A = $%02X" % cpu["A"])
            if meta and where:
                if any(geos[a] != value for a in where):
                    problems.append("other cards than GEOS 128's")
                if mode == 1 and [a for a in range(0x4000) if geos[a] == value] != where:
                    problems.append("GEOS 128 writes more cards")
                if not setting and meta["cpu"]["A"] != cpu["A"]:
                    problems.append("GEOS 128 gives $%02X" % meta["cpu"]["A"])
        check(case["name"], problems)


def bit_cases(m):
    """VdcBitRows: every shift, widths from one pixel to a line, clipped at
    the bottom."""
    rnd = random.Random(80)
    for n in range(220):
        disp = (BOTH, FORE, BACK)[n % 3]
        bit = n & 7
        x1 = rnd.randrange(640) if n % 5 else rnd.randrange(600, 640)
        width = rnd.choice((1, 2, 5, 8, 9, 13, 24, 100, 640))
        x2 = min(639, x1 + width - 1)
        y, rows, stride = rnd.choice((0, 40, 95, 150, 194)), rnd.choice((1, 9, 14)), rnd.randrange(1, 200)
        if n >= 210:
            x1, x2 = 0, 639
        at = 0x4000
        source = bytes(rnd.randrange(256) for _ in range(rows * stride + 100))
        m.put("front", at, source)
        m.screens(cases.NOISE_FORE, cases.NOISE_BACK)
        m.put("back", DISP, [disp])
        m.call("VdcBitRows", a=bit, x=y, y=rows, r={"r2": at, "r3": x1, "r4": x2, "r9": stride})
        want = model.Screens(cases.NOISE_FORE, cases.NOISE_BACK)
        model.bit_rows(want, disp, source, bit, x1, x2, y, rows, stride)
        check("VdcBitRows x %d-%d, y %d, %d rows, bit %d%s" % (x1, x2, y, rows, bit, cases.DISP[disp]),
              [differ("foreground", m.fore(), want.fore), differ("background", m.back(), want.back)])


# --- the set-up ------------------------------------------------------------------------
def part_setup(port, name, only):
    # The sync where the C128's KERNAL has it: line 232 at 60 Hz (#159), 256 at 50 Hz
    for options, k64, pal in ((["-VDC64KB", "-VDCRevision", "2"], 0x80, 1),
                              (["-VDC16KB", "-VDCRevision", "0"], 0, 1),
                              (["-VDC16KB", "-VDCRevision", "1", "-ntsc"], 0, 0),
                              (["-VDC64KB", "-VDCRevision", "2", "-ntsc"], 0x80, 0)):
        title = "%s KB, %s, VDC version %s" % ("64" if k64 else "16", "PAL" if pal else "NTSC", options[2])
        m = Machine(port, name, options)
        try:
            m.init(pal)
            check("VdcInit: %s: vdc64K" % title,
                  [None if m.get("back", m.lbl["vdc64K"], 1)[0] == k64 else "wrong"])
            check("VdcInit: %s: an empty screen, vdcBusy 0" % title,
                  ["not empty" if any(m.get("vdc", 0, 0x3E80)) else None,
                   "busy" if m.get("back", m.lbl["vdcBusy"], 1)[0] else None])
            regs = m.registers()
            check("VdcInit: %s: the scroll register" % title,
                  [None if regs[25] == (0x80 if options[2] == "0" else 0x87) else "$%02X" % regs[25]])
            check("VdcInit: %s: the addressing" % title,
                  [None if regs[28] & 0x10 == (0x10 if k64 else 0) else "$%02X" % regs[28]])
            for mode in range(6):
                m.call("VdcSetColorMode", a=mode)
                regs = m.registers()
                is_mode = mode if mode < 5 and (k64 or mode < 2) else 0
                height = {3: 4, 4: 2}.get(is_mode, 8)
                lines = (regs[4] + 1) * height
                sync = regs[7] * height
                want = (312, 256) if pal else ({3: 260, 4: 258}.get(is_mode, 264), 232)
                check("colour mode %d: %s: lines, sync, cells, cards on" % (mode, title),
                      [None if (lines, sync) == want else "%d lines, sync at %d" % (lines, sync),
                       None if regs[9] & 0x1F == height - 1 else "cells of %d" % ((regs[9] & 0x1F) + 1),
                       None if bool(regs[25] & 0x40) == bool(is_mode) else "$%02X" % regs[25],
                       None if m.get("front", CLR_MODE, 1)[0] == is_mode else "vdcClrMode"])
            # what a program left in the timing (MahJong VDC: register 2)
            timing = (0, 1, 2, 3, 12, 13, 22, 23, 27, 34, 35)
            m.call("VdcSetColorMode", a=0)
            before = m.registers()
            for n in timing:
                m.call("VdcPutReg", x=n, a=before[n] ^ 0x21)
            m.call("VdcSetColorMode", a=0)
            after = m.registers()
            check("SetColorMode after a program changed the timing: %s" % title,
                  ["register %d: $%02X, not $%02X" % (n, after[n], before[n])
                   for n in timing if after[n] != before[n]])
            # a whole screen of noise through the drawing: with 16 KB too
            m.screens(bytes(cases.SCREEN), cases.NOISE_BACK)
            m.call("VdcRecoverRectangle", r={"r2L": 0, "r2H": 199, "r3": 0, "r4": 639})
            check("RecoverRectangle, whole screen: %s" % title,
                  [differ("foreground", m.fore(), cases.NOISE_BACK)])
            check("the picture: %s" % title, [picture(m, cases.NOISE_BACK)])
        finally:
            m.close()


def picture(m, bits):
    """Is what VICE shows on the VDC's output the bitmap (1 = black)?"""
    loop = 0x4000
    m.put("front", loop, [0x4C, loop & 0xFF, loop >> 8])
    m.mon.regs_set({"PC": loop})
    for _ in range(3):                          # (some frames)
        m.mon.advance(60000)
    w, h, pix = m.mon.screen_pixels(vdc=True)
    row = [0 if bits[i >> 3] & 0x80 >> (i & 7) else 14 for i in range(640)]
    want = bytes(row)
    at = pix.find(want)
    if at < 0:
        return "the first line is not in the picture"
    for y in range(200):
        line = bytes(0 if bits[y * 80 + (i >> 3)] & 0x80 >> (i & 7) else 14 for i in range(640))
        if pix[at + y * w:at + y * w + 640] != line:
            return "line %d differs" % y


# --- pointer and sprites ---------------------------------------------------------------------
BLOCK = bytes(16) + b"\xff" * 16
SHAPE = bytes([0xF0, 0x0F, 0x80, 0x01, 0xFF, 0xFF, 0x0F, 0xF0, 0xE7, 0xE7, 0x00, 0x00, 0xFF, 0x00,
               0xC3, 0x3C]) + bytes(cases.DATA[:16])


def pointer(x, y, picture):
    return model.Object(x, y, model.rows_of(picture[16:], 2), model.rows_of(picture[:16], 2))


class Desk:
    """The model's side of the pointer and the sprites."""

    def __init__(self, m):
        self.m = m
        self.ground = bytes(cases.NOISE_FORE[:cases.SCREEN])
        m.screens(cases.NOISE_FORE, cases.NOISE_BACK)
        self.sprites, self.at, self.shape = {}, None, None
        m.put("io", 0xD015, [0])
        m.put("io", 0xD017, [0])
        m.put("io", 0xD01D, [0])

    def pointer(self, x, y):
        self.at = (x, y)
        self.m.put("back", MOUSE, [x & 0xFF, x >> 8, y])

    def picture(self, data):
        self.shape, self.hot = data, (0, 0)
        self.m.put("front", 0x4000, data)
        self.m.call("VdcSetMsePic", r={"r0": 0x4000})

    def design(self, data, hot):
        """The user's pointer (r0 = 1), with a hot spot."""
        self.shape, self.hot = data, hot
        self.m.put("front", 0x4000, bytes(data) + bytes(hot))
        self.m.call("VdcSetMsePic", r={"r0": 1, "r1": 0x4000})

    def sprite(self, n, x, y, data, wide=False, tall=False):
        self.sprites[n] = (x, y, data, wide, tall)
        self.m.put("front", 0x4000, data)
        self.m.call("VdcDrawSprite", r={"r3L": n, "r4": 0x4000})
        self.m.call("VdcPosSprite", r={"r3L": n, "r4": x, "r5L": y})
        self.m.put("io", 0xD017, [sum(1 << i for i, s in self.sprites.items() if s[4])])
        self.m.put("io", 0xD01D, [sum(1 << i for i, s in self.sprites.items() if s[3])])

    def want(self, sprites=True, pointer_on=True):
        fore = bytearray(self.ground)
        if sprites:
            for n in sorted(self.sprites):
                model.soft_sprite(*self.sprites[n]).draw(fore)
        if pointer_on and self.at:
            pointer(self.at[0] - self.hot[0], self.at[1] - self.hot[1], self.shape).draw(fore)
        return bytes(fore)

    def enable(self):
        self.m.put("io", 0xD015, [sum(1 << n for n in self.sprites) | (1 if self.at else 0)])

    def update(self, title):
        self.enable()
        self.m.call("VdcSprites")
        check(title, [differ("foreground", self.m.fore(), self.want())])

    def hidden(self, title):
        self.m.call("VdcTempHideMouse")
        check(title + ", then hidden", [differ("foreground", self.m.fore(), self.ground)])


SPRITE = bytes([0xFF, 0xFF, 0xFF] + [0x80, 0x3C, 0x01] * 19 + [0xFF, 0xFF, 0xFF] + [21])
NOISY = bytes(cases.DATA[100:163]) + bytes([21])
NARROW = bytes([0xFF, 0x80, 0] * 21) + bytes([0x80 | 21])
PROMPT = bytes([0x80, 0, 0] * 21) + bytes([0x80 | 9])


def part_sprites(port, name, only):
    m = Machine(port, name)
    rnd = random.Random(7)
    try:
        m.init()
        d = Desk(m)
        d.picture(SHAPE)
        for x, y in ((0, 0), (1, 1), (100, 100), (103, 97), (327, 60), (639, 199), (631, 195),
                     (624, 0), (17, 192), (300, 199)):
            d.pointer(x, y)
            d.update("pointer at %d,%d" % (x, y))
        m.call("VdcSprites")
        check("pointer: nothing changed", [differ("foreground", m.fore(), d.want())])
        d.hidden("pointer")
        d.pointer(640, 10)
        d.enable()
        m.call("VdcSprites")
        check("pointer right of the screen", [differ("foreground", m.fore(), d.ground)])
        d.pointer(200, 50)
        d.picture(BLOCK)
        d.update("pointer with another picture")
        for hot in ((7, 3), (15, 7), (8, 0), (0, 0)):
            d.design(SHAPE, hot)
            for x, y in ((0, 0), (1, 1), (6, 2), (7, 3), (8, 4), (15, 7), (14, 100), (300, 6), (639, 199), (640 - 9, 0)):
                d.pointer(x, y)
                d.update("the user's pointer, hot spot %d,%d, at %d,%d" % (*hot, x, y))
            d.hidden("the user's pointer")
        d.picture(BLOCK)
        d.pointer(3, 3)
        d.update("a program's picture after it: hot spot 0,0")
        d.shape = SHAPE
        m.call("VdcSetMsePic", r={"r0": 0})
        d.update("ARROW: the user's pointer again")
        d.picture(SHAPE)
        d.pointer(200, 50)
        d.picture(BLOCK)
        d.update("pointer with another picture, once more")
        # sprites
        for i, (x, y, wide, tall) in enumerate((
                (100, 60, False, False), (103, 60, True, True), (400, 90, False, True),
                (0, 0, True, False), (630, 190, True, True), (610, 100, False, False),
                (595, 170, True, False), (639, 199, False, False), (201, 40, False, False))):
            for data, what in ((SPRITE, ""), (NOISY, ", noise"), (NARROW, ", narrow")):
                d.sprites = {}
                n = 1 + i % 7
                d.sprite(n, x, y, data, wide, tall)
                d.update("sprite %d at %d,%d%s%s%s" % (n, x, y, " wide" * wide, " tall" * tall, what))
        d.hidden("sprite and pointer")
        d.sprites = {}
        for n in range(1, 8):
            d.sprite(n, 180 + 9 * n, 30 + 5 * n, NOISY if n & 1 else SPRITE, n in (2, 5), n in (3, 5))
        d.update("seven sprites and the pointer on each other")
        d.pointer(210, 55)
        d.update("the pointer moved over them")
        d.sprite(4, 100, 100, SPRITE)
        d.update("one of them moved")
        m.call("VdcHideOnlyMouse")
        check("VdcHideOnlyMouse: only the pointer goes",
              [differ("foreground", m.fore(), d.want(pointer_on=False))])
        d.update("and comes back")
        del d.sprites[5]
        d.update("one of them switched off")
        d.sprites = {1: d.sprites[1]}
        d.sprite(1, 300, 100, PROMPT)
        d.update("the text prompt")
        # drawing takes them away, the next VdcSprites brings them back
        m.put("back", DISP, [BOTH])
        area = {"r2L": 90, "r2H": 120, "r3": 190, "r4": 330}
        m.call("VdcInvertRectangle", r=area)
        s = model.Screens(d.ground, cases.NOISE_BACK)
        for y in range(90, 121):
            s.line("invert", BOTH, 190, 330, y)
        d.ground = bytes(s.fore)
        check("InvertRectangle takes them away", [differ("foreground", m.fore(), d.ground)])
        d.update("and they come back")
        d.hidden("prompt and pointer")
        m.put("back", GRAPH_MODE, [0])
        m.call("VdcSprites")
        check("40 columns: nothing drawn", [differ("foreground", m.fore(), d.ground)])
        m.put("back", GRAPH_MODE, [0x80])
        for x, reg, msb in ((100, 74, 0), (400, 224, 0), (cases.DW | 100, 124, 0), (600, 68, 4)):
            m.call("VdcPosSprite", r={"r3L": 2, "r4": x, "r5L": 60})
            io = m.get("io", 0xD000, 0x11)
            check("PosSprite x %s: the VIC-II's registers" % cases.x_text(x),
                  [None if (io[4], io[5], io[0x10]) == (reg, 110, msb) else str(tuple(io))])
        d.ground = bytes(cases.NOISE_FORE[:cases.SCREEN])
        m.call("VdcTempHideMouse")
        m.screens(cases.NOISE_FORE, cases.NOISE_BACK)
        oracle_sprites(m, d)
        interrupts(m, d, rnd)
    finally:
        m.close()


def oracle_sprites(m, d):
    """The sprites GEOS 128 has drawn on the same noise; what its pointer
    covers (296-319, 190-197) is left out."""
    d.at = None
    for (_, data, x, y, wide, tall), case in zip(cases.SPRITES, cases.SPRITE_CASES):
        meta, memory = oracle(case["name"])
        d.sprites = {}
        d.sprite(2, x, y, data, wide, tall)
        d.update(case["name"])
        if meta:
            got, geos = bytearray(m.fore()), bytearray(memory[:cases.SCREEN])
            for line in range(190, 198):
                for s in (got, geos):
                    s[line * 80 + 37:line * 80 + 40] = bytes(3)
            check(case["name"] + ", as GEOS 128", [differ("foreground", got, geos)])


def interrupts(m, d, rnd):
    """Drawing while interrupts draw the pointer whenever the VDC is free."""
    d.sprites = {}
    d.shape = BLOCK
    m.irq = True
    for block in ("front", "back"):
        m.put(block, m.lbl["irqSprites"], [1])
    came = 0
    ground, back = cases.NOISE_FORE, cases.NOISE_BACK
    todo = [c for c in cases.CASES if "vdc" in c and "Color" not in c["routine"]
            and not c.get("wild")]
    for case in todo[::3]:
        d.pointer(rnd.randrange(640), rnd.randrange(200))
        d.enable()
        m.put("back", m.lbl["sprShown"], [0])
        run = run_case(m, case)
        came += m.irqs
        m.call("VdcTempHideMouse")
        want = model.run(case)
        check("with interrupts: " + case["name"],
              [differ("foreground", m.fore(), want[0]), differ("background", m.back(), want[1]),
               None if run[5] else "written outside the screens"])
    m.irq = False
    for block in ("front", "back"):
        m.put(block, m.lbl["irqSprites"], [0])
    check("interrupts came during the calls (%d)" % came, [None if came > 200 else "too few"])


# --- time ------------------------------------------------------------------------------------
def times(m):
    m.screens(cases.NOISE_FORE, cases.NOISE_BACK)
    m.call("VdcLeaveTime" if "VdcLeaveTime" in m.lbl else m.lbl["VdcLeave"] + 3)
    empty = m.time
    print("times: microseconds (cycles at 2 MHz), without the call itself")
    whole = {"r2L": 0, "r2H": 199, "r3": 0, "r4": 639}
    line = {"r3": 0, "r4": 639, "r11L": 100}
    glyph = {"r2": 0x4000, "r3": 101, "r4": 106, "r9": 60}
    for title, routine, kw in (
            ("Rectangle, whole screen", "Rectangle", dict(r=whole)),
            ("InvertRectangle, whole screen", "InvertRectangle", dict(r=whole)),
            ("RecoverRectangle, whole screen", "RecoverRectangle", dict(r=whole)),
            ("ImprintRectangle, whole screen", "ImprintRectangle", dict(r=whole)),
            ("HorizontalLine, 640 pixels", "HorizontalLine", dict(a=0xFF, r=line)),
            ("InvertLine, 640 pixels", "InvertLine", dict(r=line)),
            ("VerticalLine, 200 pixels", "VerticalLine", dict(a=0xFF, r={"r3L": 0, "r3H": 199, "r4": 99})),
            ("DrawLine 0,0-639,199", "DrawLine", dict(flags="C", r={"r3": 0, "r11L": 0, "r4": 639, "r11H": 199})),
            ("DrawPoint", "DrawPoint", dict(flags="C", r={"r3": 333, "r11L": 100})),
            ("BitRows, a glyph of 6 x 9", "BitRows", dict(a=3, x=50, y=9, r=glyph)),
            ("BitmapUp, 80 x 50", "BitmapUp", dict(r={"r0": 0x4000, "r1L": 0, "r1H": 0, "r2L": 80, "r2H": 50}))):
        out = []
        for disp in (BOTH, FORE):
            m.put("front", 0x4000, sum(([128 + 80] + list(cases.DATA[:80]) for _ in range(50)), []))
            m.put("front", PATTERN, cases.CHECKER)
            m.put("back", DISP, [disp])
            m.call("Vdc" + routine, **kw)
            us = m.time - empty
            out.append("%6d (%6d)" % (us, 2 * us))
        print("  %-32s both %s   fore only %s" % (title, *out), flush=True)
    m.put("io", 0xD015, [1])
    m.put("back", MOUSE, [100, 0, 100])
    m.call("VdcSprites")
    out = [m.time - empty]
    m.put("back", MOUSE, [110, 0, 103])
    m.call("VdcSprites")
    out.append(m.time - empty)
    m.call("VdcSprites")
    out.append(m.time - empty)
    print("  the pointer drawn %d (%d), moved %d (%d), unchanged %d (%d)"
          % tuple(v * k for v in out for k in (1, 2)))
    m.put("io", 0xD015, [0])


PARTS = {"draw0": lambda p, n, o: part_draw(p, n, o, (0, 2)),
         "draw1": lambda p, n, o: part_draw(p, n, o, (1, 2)),
         "rest": part_rest, "sprites": part_sprites, "setup": part_setup}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--part", choices=sorted(PARTS))
    ap.add_argument("--only", default="", help="only cases whose name contains this")
    args = ap.parse_args()
    if args.part:
        PARTS[args.part](PORT, "test-" + args.part, args.only)
        for note in notes:
            print("note " + note)
        print("%(pass)d passed, %(FAIL)d failed" % counts)
        sys.exit(1 if counts["FAIL"] else 0)
    if not os.path.isdir(ORACLE):
        import harness128
        if os.path.exists(harness128.DISK):
            subprocess.run([sys.executable, os.path.join(HERE, "record.py"), "--jobs", str(JOBS)],
                           check=True)
        else:
            print("no GEOS 128 2.0 disk: compared with the model only")
    todo, running, done = list(PARTS), {}, []
    ports = [PORT + i for i in range(JOBS)]
    while todo or running:
        while todo and ports:
            part, port = todo.pop(0), ports.pop(0)
            out = open(os.path.join(BUILD, "out-%s.txt" % part), "w")
            running[part] = (subprocess.Popen(
                [sys.executable, os.path.abspath(__file__), "--part", part, "--only", args.only],
                stdout=out, stderr=subprocess.STDOUT, env=dict(os.environ, VDC_PORT=str(port))), port)
        for part, (proc, port) in list(running.items()):
            if proc.poll() is not None:
                ports.append(port)
                done.append((part, proc.returncode))
                del running[part]
        time.sleep(0.2)
    passed = failed = broken = 0
    for part, code in sorted(done):
        text = open(os.path.join(BUILD, "out-%s.txt" % part)).read()
        last = re.search(r"(\d+) passed, (\d+) failed\s*$", text)
        print("--- %s" % part)
        print("\n".join(l for l in text.splitlines() if not l.startswith("note ")))
        if last:
            passed, failed = passed + int(last[1]), failed + int(last[2])
        else:
            broken += 1
            print("FAIL %s ended early" % part)
    print("test-vdc: %d passed, %d failed%s" % (passed, failed, ", %d parts broken" % broken if broken else ""))
    sys.exit(1 if failed or broken else 0)


if __name__ == "__main__":
    main()
