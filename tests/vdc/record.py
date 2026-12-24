#!/usr/bin/env python3
"""record.py - what GEOS 128 2.0 does for the drawing cases (cases.py), in 80
columns, through the oracle of tools/dev/harness/harness128.py: the VDC's
RAM, the background screen, r0-r15 and the registers after each call, to
build/vdc/oracle/. The disk is the user's own; nothing of it is committed.
vdc.py compares GeoUltra128's drawing with it.

Usage: tests/vdc/record.py [--jobs N] [--only TEXT]
       (ports from VDC_PORT, default 7100: one a job)
"""
import argparse
import glob
import hashlib
import json
import os
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
PORT = int(os.environ.get("VDC_PORT", "7100"))
os.environ["HARNESS128_PORT80"] = str(PORT)
sys.path[:0] = [HERE, os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import harness                                              # noqa: E402
import harness128                                           # noqa: E402
import cases                                                # noqa: E402

OUT = os.path.join(ROOT, "build", "vdc", "oracle")
CALL_AT = cases.SWEEP


def key(name):
    return hashlib.sha1(name.encode()).hexdigest()[:16]


class Recorder(harness128.Oracle):
    def memory(self):
        self.last = super().memory()
        return self.last


def record(system, case, table):
    case = dict(case, compare=list(case["compare"]) + (["vdcregs"] if case.get("vdcregs") else []))
    # (zero page to be set goes through the trampoline: "zp" before each call)
    cpu = {}
    regs_get = system.vice.regs_get

    def keep():
        cpu.update(regs_get())
        return dict(cpu)
    system.vice.regs_get = keep
    got = system.run(case, table)
    system.vice.regs_get = regs_get
    front = system.last["front"]
    base = harness128.RAM_FROM
    zp = system.read("zp", 0, 0x7F)
    meta = {"name": case["name"], "cpu": {k: cpu[k] for k in ("A", "X", "Y", "FL")},
            "zp": zp.hex(), "vdcregs": got.get("vdcregs")}
    raw = system.last["vdc"][:0x8000] + front[0x6000 - base:0xC000 - base]
    if "sweep" in case:
        raw = system.read("front", cases.SWEEP_OUT, cases.SWEEP_OUT + case["sweep"] - 1)
    with open(os.path.join(OUT, key(case["name"])), "wb") as f:
        f.write(json.dumps(meta).encode() + b"\n" + zlib.compress(raw))


def all_cases(table):
    out = list(cases.CASES) + cases.SPRITE_CASES
    for name, routine, code, size in cases.SWEEPS:
        out.append(dict(name=name, routine="CallRoutine", a=CALL_AT & 0xFF, x=CALL_AT >> 8,
                        modes=("80",), compare=[], clear=False, sweep=size,
                        front={CALL_AT: bytes(code(table[routine]))}))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--only", default="")
    ap.add_argument("--part")
    args = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(harness128.SCREENS, exist_ok=True)
    if not args.part:
        harness128.Oracle("80", False).close()              # the snapshot, once
        workers = [subprocess.Popen([sys.executable, os.path.abspath(__file__), "--only", args.only,
                                     "--part", "%d/%d" % (i, args.jobs)],
                                    env=dict(os.environ, VDC_PORT=str(PORT + 1 + i)))
                   for i in range(args.jobs)]
        bad = sum(w.wait() != 0 for w in workers)
        print("%d records in %s%s" % (len(glob.glob(OUT + "/*")), OUT,
                                      ", %d workers FAILED" % bad if bad else ""))
        sys.exit(1 if bad else 0)
    part, parts = (int(n) for n in args.part.split("/"))
    table = harness128.jumptab()
    todo = [c for c in all_cases(table) if args.only in c["name"]][part::parts]
    system = Recorder("80", False, "-vdc%d" % part)
    bad = 0
    try:
        for case in todo:
            try:
                record(system, case, table)
            except harness.CaseHang as hang:
                bad += not case.get("wild")
                print("%s %s: %s" % ("note" if case.get("wild") else "FAIL", case["name"], hang),
                      flush=True)
                system.restart()
    finally:
        system.close()
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
