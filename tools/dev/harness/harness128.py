#!/usr/bin/env python3
"""harness128.py - the oracle for GeoUltra128: run kernal routines on GEOS
128 2.0 in headless x128, record what they do (registers, both RAM blocks,
VDC RAM, the screens) and check it against the case files' expectations
(docs/design/C128.md, "The oracle"). The kernal is a black box: only its
inputs and outputs are looked at. --geoultra runs the same cases with
GeoUltra128's kernal (make system128) and compares with these records.

Usage: harness128.py [--geoultra] [--rebuild] [--record] [--mode 40|80] [--only TEXT]
                     [--jobs N] CASEFILE.py ...

--jobs N runs the cases in N VICEs at once (half of them for each display
mode), each with its own port and disk copy; --part I/N is one such
worker.

The boot disk is the user's own (GEOS_ORACLE128, default GEOS128.D64 in
GEOS_DEV; never committed); VICE gets a fresh copy under build/. For each
display mode GEOS 128 boots once to its deskTop and a snapshot is saved
(build/harness128/geos128-40.vsf, -80.vsf, reused unless --rebuild). VICE
3.10's x128 snapshot holds nothing of the VDC, so its RAM and registers
are saved beside it (.vdc, .regs) and put back for every case. Each case
restores all of it, takes the 80-column pointer away (TempHideMouse),
clears the screen and the background screen (GEOS reads the latter when it
draws), writes its inputs and calls the routine from a
trampoline in RAM block 1 with interrupts off.

Case files define CASES, a list of dicts:
  name     text
  routine  jump table name (src/kernal/jumptab.txt or jumptab128.txt)
  modes    ("40", "80") (default both): the snapshot the case starts from
  a, x, y, r, flags  as in harness.py ("C", "N")
  zp       {address: byte} zero page, written by the trampoline (graphMode
           is $3F)
  disp     dispBufferOn (default $C0)
  pattern  8 bytes curPattern points to (default solid)
  front    {address: bytes} written to RAM block 1 (the application's)
  back     {address: bytes} written to RAM block 0
  vdc      {address: bytes} written to VDC RAM
  pre      calls before it: names, or dicts with routine, a, x, y, r, flags
  mainloop seconds: after the call, interrupts on and MainLoop runs
  events   as in harness.py: after the call MainLoop runs and mouse presses
           and keys are put in; the deskTop's vectors and processes are
           taken away first. Waits are emulated time, not host time.
  noreturn as in harness.py: the routine need not return (MainLoop is
           waited for)
  after, inline, poke, zp0  as in harness.py (zp0: zero page written before
           the clean-up, the pre calls and poke)
  writes   True: the case writes to the disk; it gets a VICE with a fresh
           copy of the boot disk when an earlier case wrote
  fill, fillfore, fillback  the byte the screen (fore) and background
           screen are filled with (default 0)
  clear    False: leave the screen as the deskTop drew it
  hide     False: leave the 80-column pointer where it is
  sprites  True: the soft sprites stay on the screen when it is read
  area     (x0, y0, x1, y1): `box` only within it
  compare  items recorded and compared with the last record:
             screen (the box of changed pixels and a hash of the current
             mode's screen), bg (the number of changed bytes and a hash of
             the background screen),
             A X Y, C Z N (flags), r0..r15[L|H], zp:$a-$b,
             front:$a-$b, back:$a-$b, vdc:$a-$b, io:$a-$b,
             box (the current mode's screen: [x0, y0, x1, y1, pixels] of
             the pixels that changed, None for none),
             changed:front|back|vdc (the number of changed bytes, then
             their address ranges), vdcregs (registers 0-36 after the
             call, without 16, 17, 30, 31)
  expect   {item: value} or {"40": {...}, "80": {...}}: what GEOS 128 2.0
           does (observed; FAIL when it does something else)
  hg2g     the same from HG2G: a difference is printed, it is a finding
  png      True: both screens' bitmaps (no colour, no sprites of the VIC)
           to build/harness128/screens/

Records: build/harness128/record-<mode>.json. A compared item that differs
from the record of an earlier run is a FAIL (--record replaces it). Never
commit anything from build/: the screens and memory are GEOS's.
"""
import argparse
import fcntl
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harness                                  # noqa: E402 (sets tools/ too)
from vicemon import RESP_CHECKPOINT             # noqa: E402
import vicemon                                  # noqa: E402,F401
import localcfg                                 # noqa: E402
import screen128                                # noqa: E402

ROOT = harness.ROOT
OUT = os.path.join(ROOT, "build", "harness128")
SCREENS = os.path.join(OUT, "screens")
DISK = localcfg.disk("GEOS_ORACLE128", "GEOS128.D64")
MODES = ("40", "80")
PORTS = {"40": int(os.environ.get("HARNESS128_PORT40", "6881")),
         "80": int(os.environ.get("HARNESS128_PORT80", "6882"))}

TRAMPOLINE = 0x5E00                     # RAM block 1
REG_TABLE = 0x5F00                      # (register, value) pairs, then $FF
REG_COPY = 0x5F80
# VDC registers not put back: the light pen (16, 17, read only), 30 and 31
# (writing them copies or writes VDC RAM).
VDC_SKIP = (16, 17, 30, 31)
VDC_REGS = [n for n in range(37) if n not in VDC_SKIP]
PATTERN_BUF = 0x5FF0
ENTRIES128 = 0xC2D7
RAM_FROM = 0x0200                       # changes below it: zero page, stack
VDC_SIZE = 0x10000                      # the harness boots with 64 KB
SCREEN_80 = 80 * 200
SCREEN_40 = 0xA000                      # in RAM block 1
# The background screens, in RAM block 1 (GetScanLine, observed): in 80
# columns lines 0-99 and 100-199 lie apart.
BACKGROUND = {"40": ((0x6000, 8000),), "80": ((0x6000, 8000), (0xA040, 8000))}
BOOT_LIMIT = 180                        # seconds
# Emulated time, in CPU instructions (about 3 cycles each: 50000 are some
# 0.15 s at 1 MHz).
TICK = 50000


# GEOS 128's system fonts' bitstreams (cardDataPntr after UseSystemFont), in
# RAM block 0
FONT_DATA = {"40": 0xC1CC, "80": 0xC4B4}


def our_glyphs(mode):
    """The bitstream of GeoUltra's system font for a mode, without the C=
    sign behind character 127 (GEOS 128's own stays: row by row)."""
    import mkfont
    font = mkfont.load(os.path.join(ROOT, "tools", "fonts",
                                    "system9.py" if mode == "40" else "system9w.py"))
    blob = mkfont.build(font)
    return blob[blob[6] | blob[7] << 8:]


class Events:
    """Addresses of the event cases' stubs (RAM block 1), as harness.py."""
    CLEAN = harness.CLEAN_AT
    STUB = harness.KEY_STUB
    DONE = harness.KEY_DONE
    HIDE = 0x5FC0


def jumptab():
    table = harness.jumptab()
    names = [l.split("#")[0].strip()
             for l in open(os.path.join(ROOT, "src", "kernal", "jumptab128.txt"))]
    for i, name in enumerate(n for n in names if n):
        table[name] = ENTRIES128 + 3 * i
    return table


def screen_bits(mode, data):
    """The bitmap as one bytes of 320 or 640 pixels a row, 80 or 40 bytes."""
    if mode == "80":
        return data
    out = bytearray(40 * 200)
    for y in range(200):
        for col in range(40):
            out[y * 40 + col] = data[(y >> 3) * 320 + col * 8 + (y & 7)]
    return bytes(out)


def box(mode, before, after, area=None):
    """[x0, y0, x1, y1, count] of the pixels that differ, or None."""
    width = 80 if mode == "80" else 40
    a, b = screen_bits(mode, before), screen_bits(mode, after)
    xs, ys, count = [], [], 0
    for i, (p, q) in enumerate(zip(a, b)):
        d = p ^ q
        if d:
            y, col = divmod(i, width)
            for bit in range(8):
                x = col * 8 + bit
                if d & (0x80 >> bit) and (not area or area[0] <= x <= area[2]
                                          and area[1] <= y <= area[3]):
                    xs.append(x)
                    ys.append(y)
                    count += 1
    return [min(xs), min(ys), max(xs), max(ys), count] if count else None


def changed(before, after, base, skip=()):
    """The changed addresses as [first, last] ranges (gaps under 16 bytes
    joined), at most 12, then the number of changed bytes."""
    ranges, count = [], 0
    for i, (p, q) in enumerate(zip(before, after)):
        a = base + i
        if p != q and not any(lo <= a <= hi for lo, hi in skip):
            count += 1
            if ranges and a - ranges[-1][1] < 16:
                ranges[-1][1] = a
            else:
                ranges.append([a, a])
    shown = ["$%04X-$%04X" % tuple(r) for r in ranges[:12]]
    if len(ranges) > 12:
        shown.append("%d more ranges" % (len(ranges) - 12))
    return [count] + shown


class Oracle(harness.System):
    """GEOS 128 2.0 in x128; launch() and close() are harness.System's."""

    c128 = False                        # (harness.System.launch: GeoUltra's)

    def __init__(self, mode, rebuild, tag=""):
        self.mode = mode
        self.name = "geos128-" + mode
        self.snapshot = os.path.join(OUT, self.name + ".vsf")
        self.log = open(os.path.join(OUT, self.name + tag + ".log"), "w")
        self.copy = copy = os.path.join(OUT, self.name + tag + ".d64")
        self.disk_written = False
        shutil.copyfile(DISK, copy)
        harness.VICE = localcfg.X128_HEADLESS
        harness.PORTS[self.name] = PORTS[mode]
        harness.SYSTEMS[self.name] = [
            "-%scol" % mode, "-VDC64KB", "-drive8truedrive", "-drive8type", "1542",
            "+autostart-delay-random", "-autostart-delay", "3",
            "-reu", "-reusize", "512", "-autostart", copy]
        stale = (not os.path.exists(self.snapshot)
                 or max(os.path.getmtime(DISK), os.path.getmtime(__file__))
                 > os.path.getmtime(self.snapshot))
        try:
            self.launch()
            if rebuild or stale or not os.path.exists(self.snapshot + ".vdc"):
                self.make_snapshot()
            self.vdc = open(self.snapshot + ".vdc", "rb").read()
            self.regs = open(self.snapshot + ".regs", "rb").read()
            self.glyphs = our_glyphs(mode)
        except BaseException:
            if hasattr(self, "proc"):
                self.proc.kill()
            raise

    # --- memory ---------------------------------------------------------
    def read(self, block, start, end):
        v = self.vice
        if block == "vdc":
            return b"".join(v.mem_get(a, min(a + 0x7FFF, end), "vdc")
                            for a in range(start, end + 1, 0x8000))
        return v.mem_get(start, end, {"front": "ram01", "back": "ram00",
                                      "zp": "ram00", "io": "io"}[block])

    def write(self, block, at, data):
        self.vice.mem_set(at, bytes(data),
                          {"front": "ram01", "back": "ram00", "zp": "ram00", "vdc": "vdc"}[block])

    def screen(self):
        if self.mode == "80":
            return self.read("vdc", 0, SCREEN_80 - 1)
        return self.read("front", SCREEN_40, SCREEN_40 + 7999)

    # --- boot -----------------------------------------------------------
    def make_snapshot(self):
        """Boot to the deskTop: its screen stands still (but the clock) and
        MainLoop is reached; stop there."""
        v = self.vice
        start, last = time.time(), None
        while True:
            v.resume()
            time.sleep(3)
            v.ping()
            jt = v.mem_get(0xC1C3, 0xC1C5, "cpu")
            now = screen_bits(self.mode, self.screen())
            now = now[len(now) * 16 // 200:]            # below the menu bar
            ones = sum(bin(b).count("1") for b in now) / (8 * len(now))
            if (jt[0] == 0x4C and time.time() - start > 18 and now == last
                    and 0.05 < ones < 0.95):
                break
            last = now
            if time.time() - start > BOOT_LIMIT:
                self.pictures("boot-failed")
                raise SystemExit("%s: no deskTop after %d s (%s)"
                                 % (self.name, BOOT_LIMIT, SCREENS))
        main = jt[1] | jt[2] << 8
        cid = v.checkpoint(main, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        pc = v.regs_get()["PC"]
        if pc != main:
            raise SystemExit("%s: stopped at $%04X, not MainLoop" % (self.name, pc))
        v.dump(self.snapshot)
        v.delete_checkpoint(cid)
        with open(self.snapshot + ".vdc", "wb") as f:
            f.write(self.read("vdc", 0, VDC_SIZE - 1))
        self.pictures("deskTop-%s" % self.mode)
        print("%s: deskTop booted in %d s, snapshot at MainLoop $%04X, MMU $%02X, "
              "graphMode $%02X" % (self.name, time.time() - start, main,
                                   v.mem_get(0xFF00, 0xFF00, "cpu")[0],
                                   self.read("zp", 0x3F, 0x3F)[0]))
        self.save_registers()

    def save_registers(self):
        with open(self.snapshot + ".regs", "wb") as f:
            f.write(self.read_registers())

    def read_registers(self):
        """The VDC's registers, read by the 8502 itself."""
        v = self.vice
        self.write("front", REG_TABLE, VDC_REGS + [0xFF])
        code = [0x78, 0xA0, 0x00,                               # ldy #0
                0xB9, REG_TABLE & 0xFF, REG_TABLE >> 8,         # lda table,y
                0x30, 0x11,                                     # bmi done
                0x8D, 0x00, 0xD6, 0x2C, 0x00, 0xD6, 0x10, 0xFB, # select, wait
                0xAD, 0x01, 0xD6,                               # lda $D601
                0x99, REG_COPY & 0xFF, REG_COPY >> 8,           # sta copy,y
                0xC8, 0xD0, 0xEA]                               # bne loop
        end = TRAMPOLINE + len(code)
        code += [0x4C, end & 0xFF, end >> 8]
        self.write("front", TRAMPOLINE, code)
        v.regs_set({"PC": TRAMPOLINE})
        self.run_to(end)
        return self.read("front", REG_COPY, REG_COPY + len(VDC_REGS) - 1)

    def restore(self):
        """The snapshot, the VDC's RAM and registers (by the 8502)."""
        v = self.vice
        v.undump(self.snapshot)
        v.events.clear()
        self.write("vdc", 0, self.vdc[:0x8000])
        self.write("vdc", 0x8000, self.vdc[0x8000:])
        table = []
        for n, value in zip(VDC_REGS, self.regs):
            table += [n, value]
        self.write("front", REG_TABLE, table + [0xFF])
        self.our_font()

    def our_font(self):
        """GeoUltra's glyphs over those of GEOS 128's system font, whose
        widths, height and set width are the same: so its text can be
        compared with GeoUltra's (as harness.py does for GEOS 2.0)."""
        self.write("back", FONT_DATA[self.mode], self.glyphs)

    def pictures(self, name):
        for vdc, tag in ((False, "vic"), (True, "vdc")):
            screen128.save_png(self.vice.screen_pixels(vdc=vdc),
                               os.path.join(SCREENS, "%s-%s.png" % (name, tag)), vdc)

    def bitmaps(self, name):
        """Both screens' bitmaps as PNGs, from RAM: after a restore VICE's
        own picture is stale (it showed the screen of before)."""
        from PIL import Image
        for mode, width, data in (
                ("40", 320, self.read("front", SCREEN_40, SCREEN_40 + 7999)),
                ("80", 640, self.read("vdc", 0, SCREEN_80 - 1))):
            bits = bytes(b ^ 0xFF for b in screen_bits(mode, data))
            img = Image.frombytes("1", (width, 200), bits)
            img = img.resize((640, 400))
            img.save(os.path.join(SCREENS, "%s-%s.png" % (name, "vic" if mode == "40" else "vdc")))

    def restart(self):
        """A new VICE with a new copy of the disk."""
        try:
            self.close()
        except (OSError, TimeoutError, vicemon.ViceError):
            self.proc.kill()
        shutil.copyfile(DISK, self.copy)
        self.disk_written = False
        self.launch()

    def fresh_disk(self):
        """VICE keeps disk writes: a write case after another one gets a new
        VICE with a new copy of the boot disk."""
        if self.disk_written:
            self.close()
            shutil.copyfile(DISK, self.copy)
            self.launch()
        self.disk_written = True

    # --- events ----------------------------------------------------------
    def main_address(self):
        jt = self.vice.mem_get(0xC1C3, 0xC1C5, "cpu")
        return jt[1] | jt[2] << 8

    def mouse_event(self, ev):
        v = self.vice
        x, y = ev["x"], ev["y"]
        self.write("zp", 0x3A, [x & 0xFF, x >> 8, y])
        flag = self.read("zp", 0x39, 0x39)[0] | 0x40
        if ev.get("button"):
            self.write("front", 0x8505, [0x00 if ev["button"] == "press" else 0x80])
            flag |= 0x20
        self.write("zp", 0x39, [flag])
        for a, data in ev.get("mem", {}).items():
            self.write("front", a, data)
        v.advance(TICK, ev.get("ticks", 6))

    def key_event(self, ev, case):
        """One key through keyVector, from a one-shot appMain (as
        harness.py's key_event)."""
        v = self.vice
        stub, jmpi, done = Events.STUB, Events.STUB + 0x20, Events.DONE
        code = [0xA9, 0x00, 0x8D, 0x9B, 0x84, 0x8D, 0x9C, 0x84,
                0xAD, 0xA3, 0x84, 0x0D, 0xA4, 0x84, 0xF0, 0x08,
                0xA9, ev["key"], 0x8D, 0x04, 0x85,
                0x20, jmpi & 0xFF, jmpi >> 8,
                0xA9, 0xA5, 0x8D, done & 0xFF, done >> 8, 0x60]
        self.write("front", stub, code)
        self.write("front", jmpi, [0x6C, 0xA3, 0x84])
        self.write("front", done, [0])
        self.write("front", 0x849B, [stub & 0xFF, stub >> 8])
        for i in range(40):
            v.advance(TICK, 1)
            if self.read("front", done, done) == b"\xa5":
                break
            if case.get("noreturn") and ev["key"] == 13 and i > 12:     # (ends a dialog)
                break
        else:
            print("     %s: key $%02X not handled" % (case["name"], ev["key"]), flush=True)
        v.advance(TICK, 2)

    def hide_after(self, table):
        """Take the 80-column soft sprites off before the screen is read:
        from appMain, so between two passes of MainLoop, which then does not
        go on."""
        v = self.vice
        a = table["TempHideMouse"]
        at = Events.HIDE
        code = [0x20, a & 0xFF, a >> 8, 0x78]
        end = at + len(code)
        self.write("front", at, code + [0x4C, end & 0xFF, end >> 8])
        self.write("front", 0x849B, [at & 0xFF, at >> 8])
        self.run_to(end)

    # --- one case -------------------------------------------------------
    def call_code(self, call, table):
        code = []
        for a, byte in call.get("zp", {}).items():
            code += [0xA9, byte, 0x85, a]
        for name, value in call.get("r", {}).items():
            a, size = harness.rreg(name)
            for i in range(size):
                code += [0xA9, value >> (8 * i) & 0xFF, 0x85, a + i]
        regs = []
        for reg, op in (("a", 0xA9), ("x", 0xA2), ("y", 0xA0)):
            if reg in call:
                regs += [op, call[reg]]
        flags = call.get("flags")
        if flags is not None:                   # "C", "N": P pulled last
            p = 0x24 | (0x80 if "N" in flags else 0) | (0x01 if "C" in flags else 0)
            regs = [0xA9, p, 0x48] + regs + [0x28]      # pha ... plp
        a = table[call["routine"]]
        return code + regs + [0x20, a & 0xFF, a >> 8]

    def run(self, case, table):
        if os.environ.get("HARNESS_TRACE"):
            print("%s: %s" % (self.name, case["name"]), flush=True)
        if case.get("writes"):
            self.fresh_disk()
        v = self.vice
        self.restore()
        # sei, cld; the VDC's registers; the 80-column pointer away
        code = [0x78, 0xD8, 0xA0, 0x00,                         # ldy #0
                0xBE, REG_TABLE & 0xFF, REG_TABLE >> 8,         # ldx table,y
                0x30, 0x12,                                     # bmi done
                0x8E, 0x00, 0xD6, 0x2C, 0x00, 0xD6, 0x10, 0xFB,
                0xB9, (REG_TABLE + 1) & 0xFF, REG_TABLE >> 8,   # lda table+1,y
                0x8D, 0x01, 0xD6, 0xC8, 0xC8, 0xD0, 0xE9]       # bne loop
        if case.get("hide", True):
            a = table["TempHideMouse"]
            code += [0x20, a & 0xFF, a >> 8]
        ready = TRAMPOLINE + len(code)
        self.write("front", TRAMPOLINE, code + [0x4C, ready & 0xFF, ready >> 8])
        v.regs_set({"PC": TRAMPOLINE})
        self.run_to(ready)
        if case.get("clear", True):
            fill = case.get("fill", 0)
            fore = case.get("fillfore", fill)
            if self.mode == "80":
                self.write("vdc", 0, bytes([fore]) * SCREEN_80)
            else:
                self.write("front", SCREEN_40, bytes([fore]) * 8000)
            for at, size in BACKGROUND[self.mode]:
                self.write("front", at, bytes([case.get("fillback", fill)]) * size)
        self.write("front", PATTERN_BUF, case.get("pattern", [0xFF] * 8))
        for block in ("front", "back", "vdc"):
            for a, data in case.get(block, {}).items():
                self.write(block, a, data)
        start = ready
        code = []
        code += [0xA9, case.get("disp", 0xC0), 0x85, 0x2F]
        code += [0xA9, PATTERN_BUF & 0xFF, 0x85, 0x22, 0xA9, PATTERN_BUF >> 8, 0x85, 0x23]
        for a, byte in case.get("zp0", {}).items():
            code += [0xA9, byte, 0x85, a]
        events = case.get("events")
        if events is not None:
            self.write("front", Events.CLEAN, harness.CLEAN_CODE)
            self.write("front", 0x4F7F, [0x60])
            self.write("front", 0x4F80, harness.CLEAN_TABLE)
            code += [0x20, Events.CLEAN & 0xFF, Events.CLEAN >> 8]
        for a, data in case.get("poke", {}).items():
            for i, byte in enumerate(data):
                code += [0xA9, byte, 0x8D, (a + i) & 0xFF, (a + i) >> 8]
        for pre in case.get("pre", []):
            code += self.call_code(pre if isinstance(pre, dict) else {"routine": pre}, table)
        # the point where the pre calls are done: "before" is read there
        mark = start + len(code)
        code += self.call_code(case, table)
        code += list(case.get("inline", [])) + list(case.get("after", []))
        loops = events is not None or case.get("noreturn")
        if case.get("mainloop") or loops:
            jt = v.mem_get(0xC1C3, 0xC1C5, "cpu")
            end = None
            code += [0x58, 0x4C, jt[1], jt[2]]                  # cli; jmp MainLoop
        else:
            end = start + len(code)
            code += [0x4C, end & 0xFF, end >> 8]
        assert start + len(code) < REG_TABLE, case["name"]
        self.write("front", start, code)
        v.regs_set({"PC": start})
        self.run_to(mark)
        before = self.memory()
        if loops:
            main = self.main_address()
            # the call returns and jumps to MainLoop, or enters it itself
            # (dialogs, StartAppl): wait until it is reached, then let it run
            self.run_to(main)
            v.advance(TICK, case.get("settle", 8))
            for ev in events or []:
                if "key" in ev:
                    self.key_event(ev, case)
                else:
                    self.mouse_event(ev)
            cpu = v.regs_get()
            after = self.memory()
            if self.mode == "80" and case.get("hide", True) and not case.get("sprites"):
                self.hide_after(table)
                after["screen"] = self.screen()
                after["vdc"] = self.read("vdc", 0, VDC_SIZE - 1)
        elif end is None:
            v.resume()
            time.sleep(case["mainloop"])
            v.ping()
        else:
            self.run_to(end)
        if not loops:
            cpu = v.regs_get()
            after = self.memory()
        out = {}
        for item in case["compare"]:
            if item != "vdcregs":
                out[item] = self.item(item, cpu, before, after, case.get("area"))
        if case.get("png"):
            name = "".join(c if c.isalnum() else "-" for c in case["name"])
            self.bitmaps("%s-%s" % (self.mode, name))
        if "vdcregs" in case["compare"]:        # (last: it runs code)
            out["vdcregs"] = self.read_registers().hex()
        return out

    def run_to(self, at):
        v = self.vice
        cid = v.checkpoint(at, temporary=False)
        for _ in range(8):
            v.resume()
            try:
                v.wait_event(RESP_CHECKPOINT, timeout=5)
                break
            except (TimeoutError, OSError):
                v.ping()                # stopped: there already? (the first
                r = v.regs_get()        # case's hit got lost on a busy PC)
                if r["PC"] == at:
                    break
        else:
            v.delete_checkpoint(cid)
            raise harness.CaseHang("did not return (PC $%04X, SP $%02X)" % (r["PC"], r["SP"]))
        v.delete_checkpoint(cid)

    def memory(self):
        return {"front": self.read("front", RAM_FROM, 0xFFFF),
                "back": self.read("back", RAM_FROM, 0xFFFF),
                "vdc": self.read("vdc", 0, VDC_SIZE - 1),
                "screen": self.screen()}

    def item(self, item, cpu, before, after, area):
        if item in ("A", "X", "Y"):
            return cpu[item]
        if item in ("C", "Z", "N"):
            return int(bool(cpu["FL"] & {"C": 1, "Z": 2, "N": 0x80}[item]))
        if item == "screen":
            return "box %s sha1 %s" % (box(self.mode, before["screen"], after["screen"], area),
                                       hashlib.sha1(after["screen"]).hexdigest()[:16])
        if item == "bg":
            parts = [[m["front"][a - RAM_FROM:a - RAM_FROM + n] for a, n in BACKGROUND[self.mode]]
                     for m in (before, after)]
            old, new = (b"".join(p) for p in parts)
            return "%d changed, sha1 %s" % (sum(p != q for p, q in zip(old, new)),
                                             hashlib.sha1(new).hexdigest()[:16])
        if item == "box":
            return box(self.mode, before["screen"], after["screen"], area)
        if item.startswith("changed:"):
            block = item.split(":")[1]
            skip = [(TRAMPOLINE, 0x5FFF)] if block == "front" else []
            return changed(before[block], after[block], 0 if block == "vdc" else RAM_FROM, skip)
        if ":" in item:
            block, rng = item.split(":")
            lo, hi = (int(n, 16) for n in rng.replace("$", "").split("-"))
            data = self.read(block, lo, hi)
            if item == "io:$d011-$d011":        # not the raster line's top bit
                data = bytes([data[0] & 0x7F])
            return data.hex() if len(data) <= 64 else "sha1 " + hashlib.sha1(data).hexdigest()
        a, size = harness.rreg(item)
        return int.from_bytes(self.read("zp", a, a + size - 1), "little")


class GeoUltra(Oracle):
    """GeoUltra128's kernal in x128 (make system128), with the oracle's boot
    disk as drive A in the REU. The same cases; compared with what GEOS 128
    did (its records, and `expect`)."""

    def __init__(self, mode, rebuild, tag=""):
        self.mode = mode
        self.name = "geoultra128-" + mode
        self.snapshot = os.path.join(OUT, self.name + ".vsf")
        os.makedirs(SCREENS, exist_ok=True)     # (a fresh checkout)
        self.log = open(os.path.join(OUT, self.name + tag + ".log"), "w")
        self.disk_written = False
        self.copy = os.path.join(OUT, self.name + tag + ".reu")
        self.make_reu()
        harness.VICE = localcfg.X128_HEADLESS
        harness.PORTS[self.name] = PORTS[mode]
        harness.SYSTEMS[self.name] = ["-40col", "-VDC64KB", "-reu", "-reusize", "16384",
                                      "-reuimage", self.copy]
        stale = (not os.path.exists(self.snapshot)
                 or max(os.path.getmtime(p) for p in (harness.SYSTEM128, __file__))
                 > os.path.getmtime(self.snapshot))
        try:
            self.launch()
            if rebuild or stale or not os.path.exists(self.snapshot + ".regs"):
                self.make_snapshot()
            self.vdc = open(self.snapshot + ".vdc", "rb").read()
            self.regs = open(self.snapshot + ".regs", "rb").read()
        except BaseException:
            if hasattr(self, "proc"):
                self.proc.kill()
            raise

    def make_reu(self):
        reu = bytearray(open(harness.SYSTEM128, "rb").read())
        image, bank = open(DISK, "rb").read()[:683 * 256], harness.DRIVE_BANK
        reu[0x010100:0x010105] = b"GUMT\x01"
        reu[0x010120:0x010124] = bytes([1, bank, 0, 0])
        reu[bank << 16:(bank << 16) + len(image)] = image
        with open(self.copy, "wb") as f:
            f.write(reu)

    def make_snapshot(self):
        import start128
        v = self.vice
        start128.start(v, int(self.mode))
        last = None                             # (a busy PC: 6 s was too short)
        for _ in range(40):
            v.resume()
            time.sleep(3)
            v.ping()
            now = self.screen()
            if (v.mem_get(0xC1C3, 0xC1C3, "cpu")[0] == 0x4C and any(self.read("front", 0x849B, 0x849C))
                    and now == last):
                break
            last = now
        main = self.main_address()
        self.run_to(main)
        v.dump(self.snapshot)
        with open(self.snapshot + ".vdc", "wb") as f:
            f.write(self.read("vdc", 0, VDC_SIZE - 1))
        print("%s: snapshot at MainLoop $%04X" % (self.name, main))
        self.pictures(self.name)
        v.mem_set(0xD500, b"\x7E", "io")
        self.save_registers()

    def restore(self):
        super().restore()
        self.vice.mem_set(0xD500, b"\x7E", "io")    # as a program calls: I/O visible

    def restart(self):
        try:
            self.close()
        except (OSError, TimeoutError, vicemon.ViceError):
            self.proc.kill()
        self.make_reu()
        self.disk_written = False
        self.launch()

    def fresh_disk(self):
        """(The REU is in the snapshot.)"""

    def our_font(self):
        """(It is there.)"""


# What the cases do not reach, printed with every result.
NOT_RUN = ("16 KB VDC RAM and NTSC; "
           "1571/1581 and RAM disks; ToBASIC; printing; a real input driver (events "
           "are put into the variables); colour in the pictures; GEOS 64 programs "
           "under GEOS 128")


def show(value):
    if isinstance(value, int) and value > 9:
        return "$%X" % value
    return str(value)


def known(name):
    """--geoultra: the items of a case that may differ (None: any), and why
    (tests/conformance128/known.py); ([], "") for a case not listed there."""
    sys.path.insert(0, os.path.join(ROOT, "tests", "conformance128"))
    from known import KNOWN
    for pattern, items, why in KNOWN:
        if re.match(pattern, name):
            return items, why
    return [], ""


def of_mode(spec, mode):
    return spec.get(mode, {}) if set(spec) <= set(MODES) else spec


def spread(args):
    """The workers of --jobs: snapshots first, then one process for each
    part of each mode; their output, and the sums."""
    modes = (args.mode,) if args.mode else MODES
    for mode in modes:
        (GeoUltra if args.geoultra else Oracle)(mode, args.rebuild).close()
    parts = max(1, args.jobs // len(modes))
    base = [sys.executable, os.path.abspath(__file__)]
    base += ["--record"] if args.record else []
    base += ["--geoultra"] if args.geoultra else []
    base += ["--only", args.only] if args.only else []
    workers = []
    for mode in modes:
        for i in range(parts):
            name = os.path.join(OUT, "worker-%s-%d.txt" % (mode, i))
            workers.append((subprocess.Popen(
                base + ["--mode", mode, "--part", "%d/%d" % (i, parts)] + args.casefiles,
                stdout=open(name, "w"), stderr=subprocess.STDOUT), name))
    passed = total = differ = broken = 0
    for proc, name in workers:
        proc.wait()
        done = False
        for line in open(name):
            m = re.match(r"(\d+) of (\d+) cases pass, (\d+) differences", line)
            if m:
                passed, total, differ = (passed + int(m[1]), total + int(m[2]),
                                         differ + int(m[3]))
                done = True
            elif not line.startswith(("not run:", "(only part")):
                print(line, end="")
        if not done:
            broken += 1
            print("FAIL a worker ended early: %s" % name)
    print("%d of %d cases pass, %d differences from HG2G" % (passed, total, differ))
    print("not run: %s" % NOT_RUN)
    if args.only:
        print("(only part of the cases ran)")
    return 1 if broken or passed != total else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--rebuild", action="store_true", help="boot again for new snapshots")
    ap.add_argument("--record", action="store_true", help="replace the records")
    ap.add_argument("--geoultra", action="store_true",
                    help="run GeoUltra128's kernal, compare with GEOS 128's records")
    ap.add_argument("--mode", choices=MODES, help="only this display mode")
    ap.add_argument("--only", help="only cases whose name contains this")
    ap.add_argument("--jobs", type=int, default=1, help="VICEs at once (2 or 4)")
    ap.add_argument("--part", help="I/N: worker I of N for one mode (used by --jobs)")
    ap.add_argument("casefiles", nargs="+")
    args = ap.parse_args()
    if not os.path.exists(DISK):
        sys.exit("FAIL no GEOS 128 2.0 boot disk (GEOS_ORACLE128 in .env): nothing ran")
    os.makedirs(SCREENS, exist_ok=True)
    cases = harness.load_cases(args.casefiles)
    if args.only:
        cases = [c for c in cases if args.only in c["name"]]
    if args.jobs > 1:
        sys.exit(spread(args))
    table = jumptab()
    passed = failed = differ = 0
    for mode in (args.mode,) if args.mode else MODES:
        mine = [c for c in cases if mode in c.get("modes", MODES)]
        path = os.path.join(OUT, "record-%s.json" % mode)
        record = json.load(open(path)) if os.path.exists(path) else {}
        tag = ""
        if args.part:
            part, parts = (int(n) for n in args.part.split("/"))
            mine, tag = mine[part::parts], "-%d" % part
            PORTS[mode] += 10 * part
        system = (GeoUltra if args.geoultra else Oracle)(mode, args.rebuild, tag)
        fresh = {}
        try:
            for case in mine:
                title = "%s col: %s" % (mode, case["name"])
                try:
                    got = system.run(case, table)
                except harness.CaseHang as hang:
                    # once more in a new VICE: a crashed routine can leave the
                    # CPU jammed, which a snapshot does not undo
                    system.restart()
                    try:
                        got = system.run(case, table)
                    except harness.CaseHang:
                        allowed, why = known(case["name"]) if args.geoultra else ([], "")
                        if allowed is not None and "hang" in allowed:
                            passed += 1
                            print("known %s: %s (did not return)" % (title, why), flush=True)
                            system.restart()
                            continue
                        failed += 1
                        print("FAIL %s: %s" % (title, hang), flush=True)
                        system.restart()
                        continue
                got = json.loads(json.dumps(got))
                allowed, why = known(case["name"]) if args.geoultra else ([], "")
                bad = ["%s %s, expected %s" % (k, show(got.get(k)), show(want))
                       for k, want in of_mode(case.get("expect", {}), mode).items()
                       if got.get(k) != want and allowed is not None and k not in allowed]
                old = record.get(case["name"])
                if old and not args.record:
                    other = [k for k in got if k in old and old[k] != got[k]]
                    if other and all(allowed is None or k in allowed for k in other):
                        passed += 1
                        print("known %s: %s (%s)" % (title, why, ", ".join(other)), flush=True)
                        continue
                    bad += ["%s %s, recorded %s" % (k, show(got[k]), show(old[k])) for k in other]
                if bad:
                    failed += 1
                    print("FAIL %s: %s" % (title, "; ".join(bad)), flush=True)
                else:
                    passed += 1
                    print("pass %s: %s" % (title, "  ".join(
                        "%s=%s" % (k, show(v)) for k, v in got.items())), flush=True)
                for k, book in of_mode(case.get("hg2g", {}), mode).items():
                    if got.get(k) != book:
                        differ += 1
                        print("     differs from HG2G: %s is %s, HG2G %s"
                              % (k, show(got.get(k)), show(book)), flush=True)
                if (not old or args.record) and not args.geoultra:
                    fresh[case["name"]] = got
        finally:
            system.close()
            # other workers write the same file: read it again, under a lock
            with open(path + ".lock", "w") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                record = json.load(open(path)) if os.path.exists(path) else {}
                record.update(fresh)
                json.dump(record, open(path, "w"), indent=1, sort_keys=True)
    print("%d of %d cases pass, %d differences from HG2G" % (passed, passed + failed, differ))
    print("not run: %s" % NOT_RUN)
    if args.mode or args.only:
        print("(only part of the cases ran)")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
