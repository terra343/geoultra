#!/usr/bin/env python3
"""Wheels mode (docs/design/WHEELS.md, wheels.s) with geoPublish 1.1 (Todd
Elliott, for Wheels 64) on GeoUltra in VICE. Checks: the program starts and
sees Wheels' version bytes; its REU partition (two banks, SvRamDevice); the
entries called straight from the program's level and with another module in
the slot (NormalizeX, ColorRectangle, SaveColor, RstrColor, ConvToCards,
GetHeadTS, OpenRoot); a document created (FindFile afterwards); and after
Quit the desktop with GEOS 2.0's version, the kernal's own bytes under the
entries again and MoveData by the REU.
The disk is the user's own (GEOS_GEOPUBLISH11, a D81; default
private/geopublish/gp11-todd/ToddsGP11.d81; skipped when missing); a copy
is used. Screens: build/harness/wheels/*.png.
Usage: tests/apps/wheels.py [create | quit]   (default both, one by one)
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402
OUT = os.path.join(ROOT, "build", "harness", "wheels")
DISK = localcfg.disk("GEOS_GEOPUBLISH11", os.path.join(ROOT, "private", "geopublish", "gp11-todd", "ToddsGP11.d81"))
DOC = "Wheels test"

COMMON = '''
import vicemon
ROOT = %r
L = {}
for line in open(ROOT + "/build/kernal64.lbl"):
    p = line.split()
    L[p[2].lstrip(".")] = int(p[1], 16)
kernal = open(ROOT + "/build/kernal64.bin", "rb").read()
m = lambda a, k=1: bytes(v.mem_get(a, a + k - 1))
def check(title, got, want):
    print("%%s %%s: %%s" %% ("pass" if got == want else "FAIL", title,
          got if got == want else "%%s, expected %%s" %% (got, want)), flush=True)
def call(code):
    """CODE run at MainLoop's place in the program, at the bottom of the stack
    page (the program's interrupt routine may need any other); it ends at the
    endless loop; memory and registers are then as before."""
    old, regs = m(0x0108, 0x88), v.regs_get()
    assert len(code) < 0x60 and regs["SP"] > 0xB0
    end = 0x0108 + len(code)
    v.mem_set(0x0108, bytes(code) + b"\\x4c" + bytes([end & 255, 1]))
    v.regs_set({"PC": 0x0108})
    cid = v.checkpoint(end, temporary=False)
    limit = time.time() + 15
    while v.regs_get()["PC"] != end:    # (an event of an earlier checkpoint may be left)
        if time.time() > limit:
            check("a call came back", ({k: hex(x) for k, x in v.regs_get().items()}, m(L["trapAddress"], 2).hex()), True)
            raise SystemExit(1)
        v.resume()
        try:
            v.wait_event(vicemon.RESP_CHECKPOINT, timeout=3)
        except Exception:
            v.ping()
    v.delete_checkpoint(cid)
    got = (v.regs_get(), m(0, 0x24))
    v.mem_set(0x0108, old)
    v.regs_set({k: regs[k] for k in ("PC", "A", "X", "Y", "SP")})
    return got
def zp(at, data):
    return sum(([0xA9, b, 0x85, at + i] for i, b in enumerate(data)), [])
'''

ON = '''
v.checkpoint(L["MainLoop"], temporary=True) if "MainLoop" in L else None
if "MainLoop" in L:                     # (at the top level, no module running)
    v.resume(); v.wait_event(vicemon.RESP_CHECKPOINT, timeout=15)
check("the version bytes ($C00F, $904F)", (m(0xC00F)[0], m(0x904F)[0]), (0x41, 0x52))
check("the gate module in the slot", (m(L["ovCur"])[0], m(0x9D80)[0], m(0x9D83)[0]), (189, 0x4C, 0x4C))
check("geoPublish's partition: number, first bank", (m(0x03DD)[0], m(0x03F6)[0]), (1, 1))
r0 = m(2, 32)
for slot in (None, 100):                # the gate in the slot, then another module
    title = "" if slot is None else " (module 100 in the slot)"
    pre = [] if slot is None else [0xA9, slot, 0x20, L["OvlLoad"] & 255, L["OvlLoad"] >> 8]
    post = [] if slot is None else [0xA9, 189, 0x20, L["OvlLoad"] & 255, L["OvlLoad"] >> 8]
    r, z = call(pre + zp(2, [0x34, 0xA1]) + [0xA2, 2, 0x20, 0xE0, 0xC2, 0x86, 0x22] + post)
    check("NormalizeX: $A134, X kept" + title, (z[2], z[3], z[0x22]), (0x34, 0x01, 2))
    cells = m(0x8C00, 1000)
    # SaveColor 4 x 2 cards at 10,3 to $0170; ColorRectangle; RstrColor
    rect = zp(4, [10, 3, 4, 2])         # r1L x, r1H y, r2L width, r2H height
    call(pre + zp(2, [0x70, 0x01]) + rect + [0x20, 0x19, 0xC3] + zp(0x0B, [0x5E]) + [0x20, 0x13, 0xC3] + post)
    want = bytearray(cells)
    for y in (3, 4):
        want[y * 40 + 10:y * 40 + 14] = b"\\x5e" * 4
    check("SaveColor, ColorRectangle: only 4 x 2 cards changed" + title, m(0x8C00, 1000) == bytes(want), True)
    call(pre + zp(2, [0x70, 0x01]) + rect + [0x20, 0x19, 0xC3] + zp(0x0B, [0x12]) + [0x20, 0x13, 0xC3]
         + [0x20, 0x1C, 0xC3] + post)
    check("RstrColor: the cards as saved" + title, m(0x8C00, 1000) == bytes(want), True)
    v.mem_set(0x8C00, cells)
    # ConvToCards: y 16-39, x 80-119
    r, z = call(pre + zp(6, [16, 39, 80, 0, 119, 0]) + [0x20, 0x1F, 0xC3] + post)
    check("ConvToCards: 10, 2, 5 x 3 cards" + title, tuple(z[4:8]), (10, 2, 5, 3))
    r, z = call(pre + [0x20, 0x63, 0x90, 0x86, 0x22] + post)
    check("GetHeadTS: X, the folder's header, no partition" + title,
          (z[0x22], z[4], z[5], z[6]), (0, m(L["folderT"] + m(0x8489)[0] - 8)[0], m(L["folderS"] + m(0x8489)[0] - 8)[0], 0))
r, z = call([0x20, 0x50, 0x90, 0x86, 0x22])
check("OpenRoot: X", z[0x22], 0)
v.mem_set(2, r0)
check("the gate module in the slot afterwards", (m(L["ovCur"])[0], m(L["trapAddress"], 2)), (189, bytes(2)))
'''

OFF = '''
check("GEOS 2.0's version, no driver version", (m(0xC00F)[0], m(0x904F)[0]), (0x20, 0))
check("the kernal's bytes under the entries", m(0xC2D7, 75) == kernal[0x2D7:0x322], True)
check("MoveData by the REU, no module for the slot", (m(0x88C4)[0], m(L["wheelsMod"])[0]), (0x80, 255))
check("the desktop runs (no program's name)", m(L["taskName"])[0], 0)
'''


def run(mode):
    port = {"create": "6671", "quit": "6672"}[mode]
    disk = os.path.join(OUT, mode + ".d81")
    shutil.copyfile(DISK, disk)
    hook = {}
    for name, text in (("on", ON), ("off", OFF)):
        hook[name] = os.path.join(OUT, "%s-%s.py" % (mode, name))
        open(hook[name], "w").write(COMMON % ROOT + text)
    shot = lambda n: "s:" + os.path.join(OUT, n + ".png")
    if mode == "create":                # Create, the name, the page
        events = ["103,63,p", "103,63,r", "w:3", shot("name"), "k:" + DOC, "k:#13", "w:6", shot("page")]
        extra = ["--find", DOC]
    else:                               # the entries, then Quit
        events = [shot("start"), "h:" + hook["on"], "103,111,p", "103,111,r", "w:8", "h:" + hook["off"]]
        extra = []
    r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"), "--wait", "8",
                        "--out", os.path.join(OUT, mode + ".png")] + extra + ["GEOPUBLISH"] + events,
                       env=dict(os.environ, GEOS_APPS_DISK=disk, APPRUN_PORT=port,
                                APPRUN_REU_IMAGE=os.path.join(OUT, "reu-%s.bin" % mode)),
                       capture_output=True, text=True, timeout=180)
    print(r.stdout.strip())
    if r.returncode:
        print(r.stderr[-800:])
    bad = r.returncode or "FAIL" in r.stdout
    if mode == "create":
        good = "on drive B: X = $00" in r.stdout
        print("%s create: %s on the disk" % ("pass" if good else "FAIL", DOC))
        bad = bad or not good
    elif r.stdout.count("pass ") != 19:
        print("FAIL quit: %d checks ran, expected 19" % r.stdout.count("pass "))
        bad = True
    return bool(bad)


def main():
    if not os.path.exists(DISK):
        print("skip: no %s (the user's own)" % DISK)
        return 0
    os.makedirs(OUT, exist_ok=True)
    modes = sys.argv[1:] or ["create", "quit"]
    bad = [m for m in modes if run(m)]
    print("wheels: %s" % ("all passed" if not bad else "FAILED: " + ", ".join(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
