#!/usr/bin/env python3
"""Wheels mode (docs/design/WHEELS.md, wheels.s) with geoPublish 1.1 (Todd
Elliott, for Wheels 64) on GeoUltra in VICE. Checks: the program starts and
sees Wheels' version bytes; its REU partition (two banks, SvRamDevice); the
entries called straight from the program's level and with another module in
the slot (NormalizeX, ColorRectangle, SaveColor, RstrColor, ConvToCards,
GetHeadTS, OpenRoot, OpenDirectory with good and bad
folders), MoveData beside REU bank 0, the pointer's hot spot; a document created (FindFile afterwards); and after
Quit the desktop with GEOS 2.0's version, the kernal's own bytes under the
entries again and MoveData by the REU.
tasks: the same geoPublish (22 checks), a new task: its desktop has GEOS 2.0's
bytes; back in geoPublish all 22 again; the other task, and then back and Quit.
bsw: Berkeley's own geoPublish 1.0, the same permanent name, runs without the mode.
print: PostPrint II (B4.0) prints geoPublish 1.1's licence, a document on
Todd Elliott's disk, to a PostScript file. It must be the one that PostPrint
writes on Wheels 64 4.4 itself, byte for byte (WHEELS_PS: made on 2027-01-01
with tools/dev/harness/wheelsrun.py, the same clicks, both files of the
document and GeoUltra's ten fonts on one disk); then PostPrint's Exit.
folder: the same document from a folder of a native drive. picture: geoPublish's list of JPEG files.
The disks are the user's own (GEOS_GEOPUBLISH11, a D81; default
private/geopublish/gp11-todd/ToddsGP11.d81; GEOS_POSTPRINT2, default
private/incoming/bruce/PostPrint-B4.0.d81; GEOS_GEOPUBLISH10, default
private/geopublish/GEOPublish.d81; skipped when missing); copies
are used. Screens: build/harness/wheels/*.png.
Usage: tests/apps/wheels.py [create | quit | tasks | bsw | print | folder | picture]   (default all, one by one)
"""
import hashlib
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402
from companion import diskimage  # noqa: E402
OUT = os.path.join(ROOT, "build", "harness", "wheels")
DISK = localcfg.disk("GEOS_GEOPUBLISH11", os.path.join(ROOT, "private", "geopublish", "gp11-todd", "ToddsGP11.d81"))
POSTPRINT = localcfg.disk("GEOS_POSTPRINT2", os.path.join(ROOT, "private", "incoming", "bruce", "PostPrint-B4.0.d81"))
BSW = localcfg.disk("GEOS_GEOPUBLISH10", os.path.join(ROOT, "private", "geopublish", "GEOPublish.d81"))
DOC = "Wheels test"
WHEELS_PS = (18358, "a993703c2386692f39721e303507f068")     # length, MD5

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
check("GetHeadTS: the header in the driver too ($905C)", m(0x905C, 2), bytes(z[4:6]))
r, z = call([0x20, 0x50, 0x90, 0x86, 0x22])
check("OpenRoot: X", z[0x22], 0)
# OpenDirectory: X, then the drive's folder and the name in curDirHead
drive = m(0x8489)[0] - 8
at = lambda: (m(L["folderT"] + drive)[0], m(L["folderS"] + drive)[0], m(0x8290, 16))
there = at()
for title, ts, x in (("a track past the disk's end", (90, 0), None), ("a block that is no header", (1, 0), 10),
                     ("0/0: the root", (0, 0), 0), ("40/0: the root", (40, 0), 0)):
    r, z = call(zp(4, ts) + [0x20, 0x53, 0x90, 0x86, 0x22])
    check("OpenDirectory, " + title, ((z[0x22] != 0) if x is None else z[0x22] == x, at() == there), (True, True))
# MoveData leaves the program's REU bank 0 alone (PostPrint's modules are there)
old, size = m(0x8000, 0x200), 0x80
word = lambda a: [a & 255, a >> 8]
ram = lambda entry: call(zp(2, word(0x8000) + word(0) + word(size) + [0]) + [0x20] + word(entry))
ram(0xC2CB)                             # FetchRAM: what is there
bank0, mine = m(0x8000, size), bytes((i * 7 + 3) & 255 for i in range(size))
v.mem_set(0x8000, mine)
ram(0xC2C8)                             # StashRAM
v.mem_set(0x8000, bytes(size))
call(zp(2, word(0x8000) + word(0x8100) + word(size)) + [0x20] + word(0xC17E))
ram(0xC2CB)
check("MoveData leaves REU bank 0 alone, and moves", (m(0x8000, size) == mine, m(0x8100, size) == bytes(size)), (True, True))
v.mem_set(0x8000, bank0)
ram(0xC2C8)
v.mem_set(0x8000, old)
# the pointer's hot spot: the design's for its picture, the top left for the program's own
off, ptr = m(L["ptrOffX"], 2), m(0x31, 2)
v.mem_set(L["ptrOffX"] + 1, b"\\x11")
seen = []
for at_ptr in (b"\\xc1\\x84", b"\\x00\\xe0"):
    v.mem_set(0x31, at_ptr)
    with_io = [0x78, 0xA5, 0x01, 0x48, 0xA9, 0x30, 0x85, 0x01, 0x20, L["PtrCopy"] & 255, L["PtrCopy"] >> 8, 0x68, 0x85, 0x01, 0x58]
    call(with_io)
    seen.append(m(L["PtrDX"])[0])
v.mem_set(L["ptrOffX"], off)
v.mem_set(0x31, ptr)
check("the pointer's hot spot: the design's, a picture's own", seen, [0x11, off[0]])
v.mem_set(2, r0)
check("the gate module in the slot afterwards", (m(L["ovCur"])[0], m(L["trapAddress"], 2)), (189, bytes(2)))
'''

OFF = '''
check("GEOS 2.0's version, no driver version", (m(0xC00F)[0], m(0x904F)[0]), (0x20, 0))
check("the kernal's bytes under the entries", m(0xC2D7, 75) == kernal[0x2D7:0x322], True)
check("MoveData by the REU, no module for the slot", (m(0x88C4)[0], m(L["wheelsMod"])[0]), (0x80, 255))
check("the pointer compared with the design", m(L["PtrCmp"] + 1, 2), bytes([L["pointerPic"] & 255, L["pointerPic"] >> 8]))
check("the desktop runs (no program's name)", m(L["taskName"])[0], 0)
'''


NO_MODE = OFF.replace('check("the desktop runs (no program\'s name)", m(L["taskName"])[0], 0)',
                      'check("geoPublish runs", m(L["taskName"], 10), b"geoPublish")')

# The task switcher's popup (src/kernal/task.s): asked for, or a key for it.
POPUP = '''
v.mem_set(L["taskReq"], b"\\x80")
'''
KEY = '''
head = m(L["qHead"])[0]
v.mem_set(L["keyQueue"] + head, bytes([%d]))
v.mem_set(L["qHead"], bytes([(head + 1) & 15]))
v.mem_set(0x39, bytes([m(0x39)[0] | 0x80]))
'''
KEY_UP, KEY_DOWN, CR = 16, 17, 13
TASK = '''
check("the task that runs", m(L["taskCur"])[0], %d)
'''


# The box lists what geoPublish's own search finds (DBGETFILES, bit 7 of r7L: r5 = the search, at $4A00), and
# the name chosen goes to the buffer that the search names at its end, not over its code (2027-01-02).
PICTURE = '''
check("the JPEG file in the list", m(0x8300, 18), b"GPSLASH.JPG" + bytes(7))
check("its name in the program's buffer ($6E23)", m(0x6E23, 12), b"GPSLASH.JPG" + bytes(1))
check("the search routine unchanged", m(0x4A00, 8).hex(), "a90085ff2030908a")
'''
PLACED = '''
cells = m(0xA000 + 12 * 320 + 176, 24)       # (line 96, x = 176 to 199: the frame's left edge)
check("the picture's frame on the page", any(b not in (0, 255) for b in cells), True)
'''


def file_in_reu(reu, drive, name):
    """The sequential file NAME on DRIVE (0: A), a D81 in the REU image: its bytes, or None."""
    r = open(reu, "rb").read()
    bank = r[0x010121 + 32 * drive]             # (the drive table, docs/reference/ARCHITECTURE.md)
    def sector(t, s):
        at = (bank << 16) + ((t - 1) * 40 + s) * 256
        return r[at:at + 256]
    t, s = 40, 3
    while t:
        block = sector(t, s)
        for e in range(0, 256, 32):
            if block[e + 2] & 0x80 and block[e + 5:e + 21].rstrip(b"\xa0") == name.encode():
                out, (t, s) = b"", block[e + 3:e + 5]
                while t:
                    b = sector(t, s)
                    out += b[2:] if b[0] else b[2:b[1] + 1]
                    t, s = b[0], b[1]
                return out
        t, s = block[0], block[1]
    return None


def folder_disk(path):
    """A native image with the licence's two files in a folder, nothing in its root."""
    for p in (path, path + ".bak"):
        if os.path.exists(p):
            os.remove(p)
    source, image = diskimage.DiskImage(DISK), diskimage.create(path, "Folders", 4)
    image.make_folder("Licence")
    folder = next(e for e in image.entries() if e.name == "Licence")
    image.add(source.items([e for e in source.entries() if e.name in ("gpEULA", "geoPub EULA")]), image.inside(folder))


def print_ps(folder=False):
    """PostPrint II to a PostScript file, and back to the desktop. FOLDER: the document from a folder of a
    native drive (no pages until 2027-01-01: PostPrint takes the folder's header from the driver, $905C)."""
    name = "folder" if folder else "print"
    disk, reu = os.path.join(OUT, name + ".d81"), os.path.join(OUT, "reu-%s.bin" % name)
    source = os.path.join(OUT, "folder-c.dnp") if folder else DISK
    if folder:
        folder_disk(source)
    shutil.copyfile(POSTPRINT, disk)
    if os.path.exists(reu):
        os.remove(reu)                          # (kept between runs: APPRUN_KEEP_REU)
    off = os.path.join(OUT, name + "-off.py")
    open(off, "w").write(COMMON % ROOT + OFF)
    shot = lambda n: "s:" + os.path.join(OUT, n + ".png")
    def click(x, y, wait):
        return ["%d,%d,p" % (x, y), "%d,%d,r" % (x, y), "w:%d" % wait]
    events = (click(265, 45, 3) + click(103, 63, 3)         # PRINT, "Select" print job
              + click(103, 63, 2) + click(95, 128, 4)       # a geoPublish document, OK
              + click(212, 102, 4) + (click(222, 64, 4) + click(100, 57, 2) if folder else [])  # the next
              + [shot(name + "-chosen")] + click(222, 64, 6)    # drive (C), into the folder, Open
              + click(91, 112, 2) + click(91, 112, 2)       # output: its menu, "disk file"
              + click(63, 131, 4) + click(84, 70, 1)        # OK; plain ASCII
              + click(95, 128, 3) + click(103, 111, 3)      # OK; drive B, OK
              + ["k:eula.ps", "w:1", shot(name + "-name"), "k:#13", "w:14", shot(name + "-done")]
              + click(192, 131, 5) + click(224, 128, 6)    # Cancel twice
              + [shot(name + "-back")] + click(235, 165, 8)      # EXIT
              + ["h:" + off])
    r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"), "--wait", "6",
                        "--out", os.path.join(OUT, name + ".png"), "PP2"] + events,
                       env=dict(os.environ, GEOS_APPS_DISK=disk, APPRUN_DRIVE_C=source, APPRUN_PORT="6676" if folder else "6673",
                                APPRUN_KEEP_REU="1", APPRUN_REU_IMAGE=reu),
                       capture_output=True, text=True, timeout=180)
    print(r.stdout.strip())
    if r.returncode:
        print(r.stderr[-800:])
    ps = file_in_reu(reu, 1, "eula.ps") or b""
    open(os.path.join(OUT, "eula-%s.ps" % name), "wb").write(ps)
    got = (len(ps), hashlib.md5(ps).hexdigest())
    print("%s %s: the PostScript file of Wheels 4.4: %s" % ("pass" if got == WHEELS_PS else "FAIL", name, got))
    ran = r.stdout.count("pass ")
    if ran != 5:
        print("FAIL %s: %d checks after Exit passed, expected 5" % (name, ran))
    return bool(r.returncode or got != WHEELS_PS or ran != 5)


def run(mode):
    if mode in ("print", "folder"):
        if os.path.exists(POSTPRINT):
            return print_ps(mode == "folder")
        print("skip %s: no %s (the user's own)" % (mode, POSTPRINT))
        return False
    port = {"create": "6671", "quit": "6672", "tasks": "6674", "bsw": "6675", "picture": "6677"}[mode]
    if mode == "bsw" and not os.path.exists(BSW):
        print("skip bsw: no %s (the user's own)" % BSW)
        return False
    disk = os.path.join(OUT, mode + ".d81")
    shutil.copyfile(BSW if mode == "bsw" else DISK, disk)
    hook = {}
    for name, text in (("on", ON), ("off", OFF), ("bsw", NO_MODE), ("popup", POPUP), ("up", KEY % KEY_UP), ("down", KEY % KEY_DOWN),
                       ("cr", KEY % CR), ("task0", TASK % 0), ("task1", TASK % 1),
                       ("list", PICTURE), ("placed", PLACED)):
        hook[name] = os.path.join(OUT, "%s-%s.py" % (mode, name))
        open(hook[name], "w").write(COMMON % ROOT + text)
    shot = lambda n: "s:" + os.path.join(OUT, n + ".png")
    if mode == "create":                # Create, the name, the page
        events = ["103,63,p", "103,63,r", "w:3", shot("name"), "k:" + DOC, "k:#13", "w:6", shot("page")]
        extra = ["--find", DOC]
    elif mode == "tasks":               # the entries; a new task, back, there, back; Quit
        def switch(k, wait):
            return ["h:" + hook["popup"], "w:3", "h:" + hook[k], "w:1", "h:" + hook["cr"], "w:%d" % wait]
        events = (["h:" + hook["on"]] + switch("down", 9) + ["h:" + hook["task1"], "h:" + hook["off"], shot("task1")]
                  + switch("up", 5) + ["h:" + hook["task0"], "h:" + hook["on"], shot("task0")]
                  + switch("down", 5) + ["h:" + hook["task1"], "h:" + hook["off"]]
                  + switch("up", 5) + ["h:" + hook["task0"], "103,111,p", "103,111,r", "w:8", "h:" + hook["off"]])
        extra = []
    elif mode == "picture":             # the picture tool, a place, EPS, JPEG: the list; Open
        def tap(x, y, wait):
            return ["%d,%d,p" % (x, y), "%d,%d,r" % (x, y), "w:%d" % wait]
        events = (tap(103, 63, 3) + ["k:" + DOC, "k:#13", "w:6"] + tap(72, 45, 1) + tap(180, 40, 1) + tap(240, 100, 3)
                  + tap(242, 100, 3) + [shot("picture-list"), "h:" + hook["list"]] + tap(222, 64, 5)
                  + ["h:" + hook["placed"]])
        extra = []
    elif mode == "bsw":
        events, extra = ["h:" + hook["bsw"]], []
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
    else:
        want = {"quit": 22 + 5, "tasks": 2 * 22 + 3 * 5 + 4, "bsw": 5, "picture": 4}[mode]
        if r.stdout.count("pass ") != want:
            print("FAIL %s: %d checks passed, expected %d" % (mode, r.stdout.count("pass "), want))
            bad = True
    return bool(bad)


def main():
    if not os.path.exists(DISK):
        print("skip: no %s (the user's own)" % DISK)
        return 0
    os.makedirs(OUT, exist_ok=True)
    modes = sys.argv[1:] or ["create", "quit", "tasks", "bsw", "print", "folder", "picture"]
    bad = [m for m in modes if run(m)]
    print("wheels: %s" % ("all passed" if not bad else "FAILED: " + ", ".join(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
