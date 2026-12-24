#!/usr/bin/env python3
"""map128.py - measure where GEOS 128 2.0 has what (docs/design/C128.md,
"Where GEOS 128 has what"), in headless x128, on the oracle's snapshots
(harness128.py; run "make conformance128" first). GEOS is a black box:
memory and registers are looked at, nothing is disassembled.

Usage: map128.py boot|mmu|reu|used|fill|printer [--mode 40|80] [--part I/N]
       map128.py report

boot  registers and vectors at MainLoop, and in the application's hooks
mmu   the values written to the MMU (store watch) while things happen
reu   boot with an empty REU image and see what was written; no REU
used  run every oracle case and unite the bytes that differ from the
      snapshot after it (writes build/harness128/used-<mode>-<part>.bin)
fill  fill areas that look free with a pattern, run cases, see whether the
      pattern and the results stay
printer  who writes to RAM block 1 $D000-$DFFF, where the deskTop keeps the
      printer driver: booting (sysRAMFlg bit 4 left alone, and cleared after
      every store), another printer chosen, the deskTop started again,
      GetFile of the driver, and (80 columns, with GEOS_APPS128) geoWrite
      printing; 1 to 2 minutes
report  the ranges of the used-*.bin files

Everything goes to build/harness128/ (never committed)."""
import argparse
import glob
import json
import os
import shutil
import struct
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harness                                  # noqa: E402
import harness128 as h                          # noqa: E402
import localcfg                                 # noqa: E402
from vicemon import RESP_CHECKPOINT             # noqa: E402

CASEFILES = sorted(glob.glob(os.path.join(h.ROOT, "tests", "conformance128", "*.py")))
BLOCKS = ("front", "back", "vdc")
OP_STORE = 2
HOOKS = 0x4400          # RAM block 1: the hooks' code; results at 0x4F00
SEEN = 0x4F00


def ranges(flags, base=0, gap=1):
    out = []
    for i, f in enumerate(flags):
        if f:
            a = base + i
            if out and a - out[-1][1] <= gap:
                out[-1][1] = a
            else:
                out.append([a, a])
    return " ".join("%04X-%04X" % tuple(r) if r[0] != r[1] else "%04X" % r[0] for r in out)


def whole(system):
    """64K of each RAM block and of VDC RAM."""
    def ram(bank):      # in halves: the length of 64K in one answer reads as 0
        return system.vice.mem_get(0, 0x7FFF, bank) + system.vice.mem_get(0x8000, 0xFFFF, bank)

    return {"front": ram("ram01"), "back": ram("ram00"),
            "vdc": system.read("vdc", 0, 0xFFFF)}


def mmu(v):
    return v.mem_get(0xD500, 0xD50B, "io")


def state(system):
    v = system.vice
    r = v.regs_get()
    out = {"MMU D500-D50B": mmu(v).hex(" "), "FF00": v.mem_get(0xFF00, 0xFF00, "cpu").hex(),
           "port 00/01": v.mem_get(0, 1, "cpu").hex(" "), "SP": "%02x" % r["SP"],
           "D030": v.mem_get(0xD030, 0xD030, "io").hex(),
           "D011/D015/D018": "%02x %02x %02x" % (v.mem_get(0xD011, 0xD011, "io")[0],
                                                 v.mem_get(0xD015, 0xD015, "io")[0],
                                                 v.mem_get(0xD018, 0xD018, "io")[0]),
           "DD00": v.mem_get(0xDD00, 0xDD00, "io").hex()}
    for block in ("back", "front"):
        out[block + " 0314-0319"] = system.read(block, 0x314, 0x319).hex(" ")
        out[block + " FFF8-FFFF"] = system.read(block, 0xFFF8, 0xFFFF).hex(" ")
    return out


def hook_code(slot, chain):
    """Store FF00, D506, 01, D507, D509, D505, P, SP, D030 at SEEN+slot*16,
    then jmp (chain) or rts. A, X, Y are kept."""
    base = SEEN + slot * 16
    code = [0x08, 0x48, 0x8A, 0x48]                     # php pha txa pha
    for i, a in enumerate((0xFF00, 0xD506, 0x0001, 0xD507, 0xD509, 0xD505, 0xD030)):
        code += [0xAD, a & 0xFF, a >> 8, 0x8D, (base + i) & 0xFF, (base + i) >> 8]
    code += [0xBA, 0x8A, 0x18, 0x69, 0x04, 0x8D, (base + 7) & 0xFF, (base + 7) >> 8]    # SP
    code += [0xBD, 0x03, 0x01, 0x8D, (base + 8) & 0xFF, (base + 8) >> 8]                # P
    code += [0x68, 0xAA, 0x68, 0x28]
    if chain:
        code += [0x6C, chain & 0xFF, chain >> 8]
    else:
        code += [0x60]
    return code


def boot(mode):
    system = h.Oracle(mode, False, "-map")
    try:
        system.restore()
        out = {"at MainLoop": state(system)}
        out["vdc registers 0-36"] = system.regs.hex(" ")
        out["graphMode $3F"] = system.read("zp", 0x3F, 0x3F).hex()
        for name, a, n in (("ramExpSize 88C3, sysRAMFlg 88C4, firstBoot 88C5", 0x88C3, 3),
                           ("curType 88C6, ramBase 88C7", 0x88C6, 5),
                           ("C000-C014", 0xC000, 21), ("vectors 849B-84B2", 0x849B, 24),
                           ("driveType 848E, numDrives 848D", 0x848D, 5),
                           ("vdcClrMode..scr80 88BC-88BE", 0x88BC, 3)):
            out[name] = system.read("front", a, a + n - 1).hex(" ")
        # the hooks, from MainLoop: appMain, intTopVector, intBotVector,
        # keyVector, mouseVector-free: a process and a Sleep
        v = system.vice
        old = system.read("front", 0x849D, 0x849E)
        code = {0: hook_code(0, 0), 1: hook_code(1, HOOKS + 0x300), 2: hook_code(2, 0),
                3: hook_code(3, 0)}
        for slot, c in code.items():
            system.write("front", HOOKS + slot * 0x80, c)
        system.write("front", HOOKS + 0x300, old)
        system.write("front", SEEN, [0xEE] * 0x60)
        system.write("front", 0x849B, [HOOKS & 0xFF, HOOKS >> 8])                 # appMain
        system.write("front", 0x849D, [0x80, HOOKS >> 8])                         # intTopVector
        system.write("front", 0x849F, [0x00, (HOOKS >> 8) + 1])                   # intBotVector
        v.advance(h.TICK, 20)
        seen = system.read("front", SEEN, SEEN + 0x3F)
        for slot, who in enumerate(("appMain", "intTopVector", "intBotVector")):
            vals = seen[slot * 16:slot * 16 + 9]
            out["in " + who] = ("FF00=%02x D506=%02x 01=%02x P0=%02x P1=%02x D505=%02x D030=%02x "
                                "SP=%02x P=%02x" % tuple(vals))
        return out
    finally:
        system.close()


def watch(system, todo, limit=600):
    """The distinct (address, FF00 after, D506 after, PC page) of every store
    to the MMU while todo runs; todo sets the CPU up, a checkpoint at its
    end stops the watch."""
    v = system.vice
    cps = []
    for lo, hi in ((0xD500, 0xD50B), (0xFF00, 0xFF04)):
        _, data = v.request(0x12, struct.pack("<HHBBBB", lo, hi, 1, 1, OP_STORE, 0))
        cps.append(struct.unpack_from("<I", data)[0])
    end = todo()
    stop = v.checkpoint(end, temporary=False)
    seen, hits = {}, 0
    while hits < limit:
        v.events.clear()
        v.resume()
        v.wait_event(RESP_CHECKPOINT, timeout=20)
        v.ping()
        r = v.regs_get()
        if r["PC"] == end:
            break
        hits += 1
        key = (mmu(v)[0], mmu(v)[6], mmu(v)[5], r["PC"] & 0xFF00)
        seen[key] = seen.get(key, 0) + 1
    for c in cps + [stop]:
        v.delete_checkpoint(c)
    return ["CR=%02x RCR=%02x MCR=%02x PCpage=%04x n=%d" % (k + (n,)) for k, n in sorted(seen.items())]


def mmu_states(mode):
    system = h.Oracle(mode, False, "-map")
    table = h.jumptab()
    out = {}
    try:
        def call(routine, regs):
            def todo():
                code = [0x58]
                for a, b in regs.items():
                    code += [0xA9, b, 0x85, a]
                t = table[routine]
                code += [0x20, t & 0xFF, t >> 8]
                end = h.TRAMPOLINE + len(code)
                system.write("front", h.TRAMPOLINE, code + [0x4C, end & 0xFF, end >> 8])
                system.vice.regs_set({"PC": h.TRAMPOLINE})
                return end
            return todo

        def idle():                 # MainLoop and interrupts, until the limit
            main = system.main_address()
            system.write("front", h.TRAMPOLINE, [0x58, 0x4C, main & 0xFF, main >> 8])
            system.vice.regs_set({"PC": h.TRAMPOLINE})
            return 0x5FFF

        for name, todo in (
                ("MainLoop with interrupts (400 writes)", idle),
                ("Rectangle", call("Rectangle", {6: 10, 7: 12, 8: 0, 9: 0, 10: 64, 11: 0})),
                ("MoveBData front to back", call("MoveBData", {2: 0, 3: 0x40, 4: 0, 5: 0x48,
                                                               6: 16, 7: 0, 8: 1, 9: 0})),
                ("GetBlock 18/0", call("GetBlock" if "GetBlock" in table else "OpenDisk",
                                       {4: 18, 5: 0, 10: 0, 11: 0x48}))):
            system.restore()
            out[name] = watch(system, todo)
        return out
    finally:
        system.close()


def fresh(mode, tag, disk, args):
    """x128 just started with a copy of `disk`, which it will boot; the REU
    and other options are in args. (No snapshot is used or replaced but
    its own.)"""
    system = h.Oracle.__new__(h.Oracle)
    system.mode, system.name = mode, "map-%s-%s" % (tag, mode)
    system.snapshot = os.path.join(h.OUT, system.name + ".vsf")
    system.log = open(os.path.join(h.OUT, system.name + ".log"), "w")
    system.copy = os.path.join(h.OUT, system.name + ".d64")
    system.disk_written = False
    shutil.copyfile(disk, system.copy)
    harness.VICE = localcfg.X128_HEADLESS
    harness.PORTS[system.name] = h.PORTS[mode] + 7
    harness.SYSTEMS[system.name] = (
        ["-%scol" % mode, "-VDC64KB", "-drive8truedrive", "-drive8type", "1542",
         "+autostart-delay-random", "-autostart-delay", "3"] + args
        + ["-autostart", system.copy])
    system.launch()
    return system


def reu(mode):
    """Boot afresh with an empty REU image of 512K (kept by VICE on quit),
    then without an REU."""
    out = {}
    for label, args in (("512K", ["-reu", "-reusize", "512"]), ("16M", ["-reu", "-reusize", "16384"]),
                        ("none", ["+reu"])):
        size = {"512K": 512, "16M": 16384, "none": 0}[label] * 1024
        image = os.path.join(h.OUT, "map-reu-%s-%s.reu" % (label, mode))
        open(image, "wb").write(bytes(size))
        system = fresh(mode, "reu-" + label, h.DISK,
                       args + (["-reuimage", image, "-reuimagerw"] if size else []))
        try:
            system.make_snapshot()
            got = {"ramExpSize, sysRAMFlg, firstBoot": system.read("front", 0x88C3, 0x88C5).hex(" ")}
        finally:
            system.close()
        if size:
            data = open(image, "rb").read()
            got["REU bytes not 0"] = sum(1 for b in data if b)
            pages = [any(data[p:p + 256]) for p in range(0, len(data), 256)]
            got["REU pages written"] = " ".join(
                "%06X-%06X" % (int(a, 16) << 8, (int(b, 16) << 8) + 255)
                for a, b in (r.split("-") if "-" in r else (r, r) for r in ranges(pages).split()))
        out[label] = got
    return out


# --- printer: RAM block 1 under the I/O area ---------------------------
IO_RAM, IO_RAM_END = 0xD000, 0xDFFF
CACHE = 0xD8C0                  # seen: the driver's header block, then ...
CACHE_DRIVER = 0xD9C0           # ... $0640 bytes of driver up to $DFFF
SYS_RAM_FLG, SYS_FLG_COPY = 0x88C4, 0xC012
PRINTER_BIT = 0x10
PRNT_FILE_NAME = 0x8465
PRNT_CODE = 0x7900
PLANT = 0xA5
APPS = localcfg.disk("GEOS_APPS128", "APPS128.D64")


def io_ram(system):
    return system.read("front", IO_RAM, IO_RAM_END)


def io_ram_changed(system, old):
    return ranges([p != q for p, q in zip(old, io_ram(system))], IO_RAM, 16) or "none"


def plant(system):
    """A pattern over the driver's place; the RAM as it then is."""
    system.write("front", CACHE, [PLANT] * (IO_RAM_END + 1 - CACHE))
    return io_ram(system)


def set_flag(system, value):
    system.write("front", SYS_RAM_FLG, [value])
    system.write("front", SYS_FLG_COPY, [value])


def stores(system, addresses, seconds, clear=False, until=None, call=None):
    """Run for so many seconds (or until until() is true, asked when nothing
    was stored for a while) and note each different store to one of the
    addresses: the PC after it, the MMU, sysRAMFlg, r0-r2. clear: bit 4 of
    sysRAMFlg is taken away again after each store to it. call: also the
    calls of this kernal entry with a target (r1) in the I/O area's RAM."""
    v = system.vice
    cps = {}
    for a in addresses:
        _, data = v.request(0x12, struct.pack("<HHBBBB", a, a, 1, 1, OP_STORE, 0))
        cps[struct.unpack_from("<I", data)[0]] = a
    if call:
        cps[v.checkpoint(call, temporary=False)] = call
    seen, quiet, end = [], 0, time.time() + seconds
    while time.time() < end:
        v.events.clear()
        v.resume()
        time.sleep(0.02 if quiet < 5 else 0.5)
        v.ping()                        # (stops it, if no store did)
        hits = [d for t, d in v.events if t == RESP_CHECKPOINT]
        if not hits:
            quiet += 1
            if until and quiet > 8 and until():
                break
            continue
        quiet = 0
        a = cps[struct.unpack_from("<I", hits[0])[0]]
        flag = system.read("front", SYS_RAM_FLG, SYS_RAM_FLG)[0]
        r = [int.from_bytes(system.read("zp", 2 + 2 * i, 3 + 2 * i), "little") for i in range(3)]
        if a == call and not IO_RAM <= r[1] <= IO_RAM_END:
            continue
        line = "$%04X stored, PC $%04X, FF00 %02X, D506 %02X, sysRAMFlg %02X, r0-r2 %04X %04X %04X" % (
            (a, v.regs_get()["PC"], v.mem_get(0xFF00, 0xFF00, "cpu")[0], mmu(v)[6], flag, *r))
        if a == call:
            line = line.replace("stored", "called") + ", banks r3 %s" % (
                system.read("zp", 8, 9).hex(" "))
        if line not in seen:
            seen.append(line)
        if clear and a == SYS_RAM_FLG and flag & PRINTER_BIT:
            system.write("front", SYS_RAM_FLG, [flag & ~PRINTER_BIT])
    for c in cps:
        v.delete_checkpoint(c)
    return seen


WATCHED = (CACHE, IO_RAM_END - 0x1FF, SYS_RAM_FLG)      # ($DE00: nothing but RAM there)


def printer_boot(mode, clear):
    system = fresh(mode, "printer", h.DISK, ["-reu", "-reusize", "512"])
    v = system.vice
    try:
        got = {"stores": stores(system, WATCHED, 60, clear,
                                lambda: v.mem_get(0xC1C3, 0xC1C3, "cpu")[0] == 0x4C)}
        ram = io_ram(system)
        # The driver's own bytes in the file, wherever they are in the RAM
        got["driver at $7900 found at"] = "$%04X" % (
            IO_RAM + ram.find(system.read("front", PRNT_CODE, PRNT_CODE + 0xFF)))
        got["sysRAMFlg at the end"] = "%02X" % system.read("front", SYS_RAM_FLG, SYS_RAM_FLG)[0]
        return got
    finally:
        system.close()


def click(system, x, y, wait, times=1):
    for _ in range(times):
        for button in ("press", "release"):
            system.mouse_event({"x": x, "y": y, "button": button, "ticks": 3})
    system.vice.advance(h.TICK, wait)


def printer_choose(system, table, wide):
    """deskTop: geos menu, select printer, the second name, OK."""
    click(system, 5, 6, 10)
    click(system, 30, 62, 40)
    click(system, 110 * wide, 60, 10)
    click(system, 223 * wide, 114, 0)
    return stores(system, WATCHED, 6, call=table["MoveBData"])


def printer_desktop(system, table, wide):
    """EnterDeskTop: the deskTop loaded and started again (its memory is
    wiped first, so that it can only be the one from the disk)."""
    del wide
    system.write("front", 0x0400, [0] * 0x4000)
    a = table["EnterDeskTop"]
    system.write("front", h.TRAMPOLINE, [0x58, 0x4C, a & 0xFF, a >> 8])
    system.vice.regs_set({"PC": h.TRAMPOLINE})
    system.vice.advance(h.TICK, 200)


def printer_none(system, table, wide):
    """The same without a printer's name, as on a first start."""
    system.write("front", PRNT_FILE_NAME, [0] * 17)
    printer_desktop(system, table, wide)


def printer_getfile(system, table, wide):
    """GetFile of the printer driver as an application does it (HG2G): the
    name PrntFileName, r0L = 0."""
    del wide
    system.write("front", PRNT_CODE, [0] * 0x100)
    code = system.call_code({"routine": "GetFile", "zp": {
        2: 0, 14: PRNT_FILE_NAME & 0xFF, 15: PRNT_FILE_NAME >> 8}}, table)
    end = h.TRAMPOLINE + len(code)
    system.write("front", h.TRAMPOLINE, code + [0x4C, end & 0xFF, end >> 8])
    system.vice.regs_set({"PC": h.TRAMPOLINE})
    system.run_to(end)


def printer_print(mode):
    """The deskTop's "print" of a geoWrite document (APPS): the driver's
    code once taken from the planted pattern, once printed with."""
    out = {}
    disk = os.path.join(h.OUT, "map-geowrite.d64")
    shutil.copyfile(h.DISK, disk)
    for name in ("GEOWRITE 128", "ReadMe128"):          # (the last page of the pad)
        cvt = os.path.join(h.OUT, "map-geowrite.cvt")
        if os.path.exists(cvt):
            os.remove(cvt)
        for args in ([APPS, "-geosread", name, cvt], [disk, "-geoswrite", cvt]):
            subprocess.run([localcfg.C1541] + args, check=True, capture_output=True)
    paper = os.path.join(h.OUT, "map-geowrite.raw")
    if os.path.exists(paper):
        os.remove(paper)
    system = fresh(mode, "geowrite", disk,
                   ["-reu", "-reusize", "512", "-devicebackend4", "1", "-busdevice4", "-pr4drv", "raw",
                    "-pr4output", "text", "-pr4txtdev", "1", "-prtxtdev2", paper])
    try:
        system.make_snapshot()
        system.vdc = open(system.snapshot + ".vdc", "rb").read()
        system.regs = open(system.snapshot + ".regs", "rb").read()
        driver = system.read("front", CACHE_DRIVER, CACHE_DRIVER + 7)
        for label, planted, flag in (("bit 4 set, pattern", True, 0x50), ("bit 4 clear, pattern", True, 0x40),
                                     ("printed", False, 0x50)):
            system.restore()
            old = plant(system) if planted else io_ram(system)
            set_flag(system, flag)
            system.key_event({"key": ord("3")}, {"name": "page 3"})
            system.vice.advance(h.TICK, 30)
            click(system, 215, 58, 20)                  # ReadMe128
            click(system, 49, 6, 10)                    # file
            click(system, 55, 75, 360)                  # print: geoWrite's box
            code = system.read("front", PRNT_CODE, PRNT_CODE + 7)
            got = {"driver code at $7900 from": "the RAM under I/O" if code == bytes([PLANT] * 8)
                   else "disk or cache (the real driver)" if code == driver else code.hex(),
                   "changed": io_ram_changed(system, old)}
            if not planted:
                click(system, 222, 120, 0)              # OK
                got["stores while printing and after it"] = stores(system, WATCHED, 12)
                got["changed"] = io_ram_changed(system, old)
                got["bytes printed"] = os.path.getsize(paper) if os.path.exists(paper) else 0
            out[label] = got
    finally:
        system.close()
    return out


def printer(mode):
    out = {"boot": printer_boot(mode, False),
           "boot, bit 4 cleared after every store": printer_boot(mode, True)}
    system = h.Oracle(mode, False, "-map")
    table = h.jumptab()
    try:
        for label, action in (("another printer chosen", printer_choose),
                              ("EnterDeskTop", printer_desktop),
                              ("EnterDeskTop without a printer's name", printer_none),
                              ("GetFile", printer_getfile)):
            for flag in (0x50, 0x40):
                if action is printer_choose:        # (the deskTop also writes the
                    system.fresh_disk()             # disk: the chosen one comes first)
                system.restore()
                name = system.read("front", PRNT_FILE_NAME, PRNT_FILE_NAME + 15)
                old = plant(system)
                set_flag(system, flag)
                seen = action(system, table, 2 if mode == "80" else 1)
                now = system.read("front", PRNT_FILE_NAME, PRNT_FILE_NAME + 15)
                got = {"changed": io_ram_changed(system, old),
                       "sysRAMFlg after": "%02X" % system.read("front", SYS_RAM_FLG, SYS_RAM_FLG)[0]}
                if action in (printer_desktop, printer_none):
                    got["deskTop loaded"] = any(system.read("front", 0x0400, 0x43FF))
                if action in (printer_choose, printer_none):
                    got["PrntFileName before, after"] = [
                        n.split(b"\0")[0].rstrip(b"\xa0").decode("ascii", "replace")
                        for n in (name, now)]
                if seen:
                    got["stores and MoveBData calls"] = seen
                if action is printer_getfile:
                    got["X"] = system.vice.regs_get()["X"]
                    got["$7900"] = system.read("front", PRNT_CODE, PRNT_CODE + 7).hex(" ")
                out["%s, sysRAMFlg %02X before" % (label, flag)] = got
    finally:
        system.close()
    if mode == "80" and os.path.exists(APPS):
        out["geoWrite 128 prints"] = printer_print(mode)
    else:
        out["geoWrite 128 prints"] = "not run (80 columns and GEOS_APPS128 needed)"
    return out


class Watching(h.Oracle):
    """Unites, over the cases, the bytes that differ from the snapshot."""

    def restore(self):
        super().restore()
        if self.base is None:
            self.base = whole(self)

    def memory(self):
        self.calls += 1
        if self.calls == 2:                             # after the call
            now = whole(self)
            for b in BLOCKS:
                skip = self.inputs.get(b, ())
                for i, (p, q) in enumerate(zip(self.base[b], now[b])):
                    if p != q and not any(lo <= i <= hi for lo, hi in skip):
                        self.used[b][i] = 1
        return super().memory()

    def run(self, case, table):
        self.calls = 0
        self.inputs = {b: [(a, a + len(d) - 1) for a, d in case.get(b, {}).items()]
                       for b in BLOCKS}
        return super().run(case, table)


def used(mode, part, parts):
    cases = harness.load_cases(CASEFILES)
    cases = [c for c in cases if mode in c.get("modes", h.MODES)][part::parts]
    h.PORTS[mode] += 10 * part
    Watching.base = None
    system = Watching(mode, False, "-used%d" % part)
    system.used = {b: bytearray(0x10000) for b in BLOCKS}
    table = h.jumptab()
    hung = []
    try:
        for case in cases:
            try:
                system.run(case, table)
            except harness.CaseHang:
                hung.append(case["name"])
                system.restart()
    finally:
        system.close()
        with open(os.path.join(h.OUT, "used-%s-%d.bin" % (mode, part)), "wb") as f:
            for b in BLOCKS:
                f.write(system.used[b])
    return {"cases": len(cases), "hung": hung}


def report():
    for mode in h.MODES:
        total = {b: bytearray(0x10000) for b in BLOCKS}
        files = sorted(glob.glob(os.path.join(h.OUT, "used-%s-*.bin" % mode)))
        for name in files:
            data = open(name, "rb").read()
            for k, b in enumerate(BLOCKS):
                for i in range(0x10000):
                    total[b][i] |= data[(k << 16) + i]
        for b in BLOCKS:
            print("%s columns, %s changed (gaps under 16 joined): %s"
                  % (mode, b, ranges(total[b], gap=16)))
        print("%s columns, zero page (block 0): %s" % (mode, ranges(total["back"][:0x100])))
        print("%s columns, page 1 (block 0): %s" % (mode, ranges(total["back"][0x100:0x200], 0x100)))


# (area, block, first, last): what nothing was seen to write
CANDIDATES = [("front zero page+stack", "front", 0x0002, 0x01FF),
              ("front 0200-03FF", "front", 0x0200, 0x03FF),
              ("back 0400-12FF", "back", 0x0400, 0x12FF),
              ("back 8000-9FFF", "back", 0x8000, 0x9FFF),
              ("back 2000-7FFF", "back", 0x2000, 0x7FFF),
              ("back 0100-017F", "back", 0x0100, 0x017F),
              ("back A000-ABFF", "back", 0xA000, 0xABFF),
              ("front 7F40-7FFF", "front", 0x7F40, 0x7FFF),
              ("vdc 3E80-3FFF", "vdc", 0x3E80, 0x3FFF)]


class Filled(h.Oracle):
    fills = ()

    def restore(self):
        super().restore()
        for block, lo, hi in self.fills:
            if block == "vdc":
                for a in range(lo, hi + 1, 0x4000):
                    self.write("vdc", a, bytes([0xA5]) * min(0x4000, hi + 1 - a))
            else:
                self.vice.mem_set(lo, bytes([0xA5]) * (hi - lo + 1),
                                  {"front": "ram01", "back": "ram00"}[block])


def fill(mode, part, parts):
    """Each candidate alone, with cases of many kinds: did the pattern stay,
    and did the cases give what they gave before?"""
    cases = harness.load_cases(CASEFILES)
    record = json.load(open(os.path.join(h.OUT, "record-%s.json" % mode)))
    want = ("DoDlgBox", "DoMenu", "DoIcons", "GetString", "PutString", "GetFile", "SaveFile",
            "DeleteFile", "ReadRecord", "WriteRecord", "Rectangle", "PosSprite", "EnablSprite",
            "CallRoutine", "AccessCache", "MoveBData")
    chosen, count = [], {}
    for c in cases:
        if mode in c.get("modes", h.MODES) and c["routine"] in want and c["name"] in record:
            count[c["routine"]] = count.get(c["routine"], 0) + 1
            if count[c["routine"]] <= 3:
                chosen.append(c)
    h.PORTS[mode] += 10 * part
    system = Filled(mode, False, "-fill%d" % part)
    table = h.jumptab()
    out = {}
    try:
        for label, block, lo, hi in CANDIDATES[part::parts]:
            system.fills = ((block, lo, hi),)
            touched, differ, hung, ran = bytearray(hi - lo + 1), [], [], 0
            for case in chosen:
                if any(lo <= a + len(d) - 1 and a <= hi for a, d in case.get(block, {}).items()):
                    continue
                try:
                    got = json.loads(json.dumps(system.run(case, table)))
                except harness.CaseHang:
                    hung.append(case["name"])
                    system.restart()
                    if len(hung) > 3:
                        break
                    continue
                ran += 1
                old = record[case["name"]]
                if any(old.get(k) != got[k] for k in got if "changed" not in k):
                    differ.append(case["name"])
                now = system.read(block, lo, hi)
                for i, q in enumerate(now):
                    if q != 0xA5:
                        touched[i] = 1
            out[label] = {"cases": ran, "bytes no longer A5": ranges(touched, lo, 16),
                          "other results": differ[:8], "n other": len(differ), "hung": hung}
    finally:
        system.close()
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("what", choices=("boot", "mmu", "reu", "used", "fill", "printer", "report"))
    ap.add_argument("--mode", choices=h.MODES, default="40")
    ap.add_argument("--part", default="0/1")
    args = ap.parse_args()
    if args.what == "report":
        return report()
    part, parts = (int(n) for n in args.part.split("/"))
    if args.what in ("used", "fill"):
        out = {"used": used, "fill": fill}[args.what](args.mode, part, parts)
    else:
        out = {"boot": boot, "mmu": mmu_states, "reu": reu, "printer": printer}[args.what](args.mode)
    text = json.dumps(out, indent=1)
    with open(os.path.join(h.OUT, "map-%s-%s-%d.json" % (args.what, args.mode, part)), "w") as f:
        f.write(text)
    print(text)


if __name__ == "__main__":
    main()
