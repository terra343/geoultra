#!/usr/bin/env python3
"""map128.py - measure where GEOS 128 2.0 has what (docs/design/C128.md,
"Where GEOS 128 has what"), in headless x128, on the oracle's snapshots
(harness128.py; run "make conformance128" first). GEOS is a black box:
memory and registers are looked at, nothing is disassembled.

Usage: map128.py boot|mmu|reu|used|fill [--mode 40|80] [--part I/N]
       map128.py report

boot  registers and vectors at MainLoop, and in the application's hooks
mmu   the values written to the MMU (store watch) while things happen
reu   boot with an empty REU image and see what was written; no REU
used  run every oracle case and unite the bytes that differ from the
      snapshot after it (writes build/harness128/used-<mode>-<part>.bin)
fill  fill areas that look free with a pattern, run cases, see whether the
      pattern and the results stay
report  the ranges of the used-*.bin files

Everything goes to build/harness128/ (never committed)."""
import argparse
import glob
import json
import os
import struct
import sys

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


def reu(mode):
    """Boot afresh with an empty REU image of 512K (kept by VICE on quit),
    then without an REU."""
    out = {}
    for label, args in (("512K", ["-reu", "-reusize", "512"]), ("16M", ["-reu", "-reusize", "16384"]),
                        ("none", ["+reu"])):
        system = h.Oracle.__new__(h.Oracle)
        system.mode, system.name = mode, "map-reu-%s-%s" % (label, mode)
        system.snapshot = os.path.join(h.OUT, system.name + ".vsf")
        system.log = open(os.path.join(h.OUT, system.name + ".log"), "w")
        copy = os.path.join(h.OUT, system.name + ".d64")
        with open(copy, "wb") as f:
            f.write(open(h.DISK, "rb").read())
        image = os.path.join(h.OUT, system.name + ".reu")
        size = {"512K": 512, "16M": 16384, "none": 0}[label] * 1024
        open(image, "wb").write(bytes(size))
        harness.VICE = localcfg.X128_HEADLESS
        harness.PORTS[system.name] = h.PORTS[mode] + 7
        harness.SYSTEMS[system.name] = (
            ["-%scol" % mode, "-VDC64KB", "-drive8truedrive", "-drive8type", "1542",
             "+autostart-delay-random", "-autostart-delay", "3"] + args
            + (["-reuimage", image, "-reuimagerw"] if size else []) + ["-autostart", copy])
        system.launch()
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
    ap.add_argument("what", choices=("boot", "mmu", "reu", "used", "fill", "report"))
    ap.add_argument("--mode", choices=h.MODES, default="40")
    ap.add_argument("--part", default="0/1")
    args = ap.parse_args()
    if args.what == "report":
        return report()
    part, parts = (int(n) for n in args.part.split("/"))
    if args.what in ("used", "fill"):
        out = {"used": used, "fill": fill}[args.what](args.mode, part, parts)
    else:
        out = {"boot": boot, "mmu": mmu_states, "reu": reu}[args.what](args.mode)
    text = json.dumps(out, indent=1)
    with open(os.path.join(h.OUT, "map-%s-%s-%d.json" % (args.what, args.mode, part)), "w") as f:
        f.write(text)
    print(text)


if __name__ == "__main__":
    main()
