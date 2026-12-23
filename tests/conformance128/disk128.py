"""Disk and file routines of GEOS 128 2.0 that the C64's cases do not call,
and what the GEOS 128 flags of a file header ($60) do (HG2G: $00 40 columns
only under GEOS 128, $40 both, $80 not under GEOS 128, $C0 80 only; loading
gives INCOMPATIBLE, 14). Cases that write get a fresh copy of the disk."""
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
_names = [l.split("#")[0].split("=")[0].strip()
          for l in open(os.path.join(ROOT, "src", "kernal", "jumptab.txt"))]
_names = [n for n in _names if n]

CASES = []
CODE, HDR, DATA, NAME, BUF, RES = 0x4D00, 0x4000, 0x4400, 0x4F00, 0x4800, 0x4E80


def case(name, routine, **more):
    CASES.append(dict(name=name, routine=routine, **more))


def jsr(name):
    a = 0xC100 + 3 * _names.index(name)
    return [0x20, a & 0xFF, a >> 8]


def ld(zp, value):
    return [0xA9, value & 0xFF, 0x85, zp, 0xA9, value >> 8, 0x85, zp + 1]


def keep(slot):
    return [0x8E, (RES + slot) & 0xFF, (RES + slot) >> 8]


def text(s):
    return [ord(c) for c in s] + [0]


def header(gtype, start, end, flags=0x40, struct=0):
    h = [0] * 256
    h[0], h[1] = NAME & 0xFF, NAME >> 8
    h[2], h[3], h[4] = 3, 21, 0xBF
    h[0x44], h[0x45], h[0x46] = 0x83, gtype, struct
    h[0x47], h[0x48] = start & 0xFF, start >> 8
    h[0x49], h[0x4A] = end & 0xFF, end >> 8
    h[0x4B], h[0x4C] = start & 0xFF, start >> 8
    h[0x60] = flags
    return h


R0, R6, R9, R10L = 0x02, 0x0E, 0x14, 0x16
SAVE = ld(R9, HDR) + [0xA9, 0, 0x85, R10L] + jsr("SaveFile") + keep(0)


def code(steps, extra):
    mem = {CODE: steps + [0x60], NAME: text("GeoUltra case"), RES: [0xEE] * 8}
    mem.update(extra)
    return dict(a=CODE & 0xFF, x=CODE >> 8, front=mem, writes=True)


# --- save a file, load it again --------------------------------------------
PATTERN = [(i * 5 + 3) & 0xFF for i in range(600)]
# GetFile by name; the data is cleared first
GET = ([0xA2, 0x00, 0xA9, 0xEE, 0x9D, 0x00, 0x44, 0x9D, 0x00, 0x45, 0x9D, 0x00, 0x46, 0xE8, 0xD0, 0xF4]
       + ld(R6, NAME) + [0xA9, 0, 0x85, R0, 0x85, R10L] + jsr("GetFile") + keep(1))
case("SaveFile a data file, GetFile loads it at its address", "CallRoutine",
     compare=["front:$4e80-$4e81", "front:$4400-$4657"],
     hg2g={"front:$4e80-$4e81": "0000"},
     **code(SAVE + GET, {HDR: header(3, DATA, DATA + 600), DATA: PATTERN}))
# FindFile, LdFile (r9 = dirEntryBuf), r0L = 0
LDFILE = (ld(R6, NAME) + jsr("FindFile") + keep(1) + ld(R9, 0x8400) + [0xA9, 0, 0x85, R0]
          + jsr("LdFile") + keep(2))
case("SaveFile a data file, FindFile and LdFile", "CallRoutine",
     compare=["front:$4e80-$4e82", "front:$4400-$4657", "r7"],
     **code(SAVE + LDFILE, {HDR: header(3, DATA, DATA + 600), DATA: PATTERN}))
# FindFile, FreeFile: the BAM
FREE = ld(R6, NAME) + jsr("FindFile") + ld(R9, 0x8400) + jsr("FreeFile") + keep(1)
case("FreeFile of a saved file", "CallRoutine", compare=["front:$4e80-$4e81", "front:$8200-$82ff"],
     **code(SAVE + FREE, {HDR: header(3, DATA, DATA + 600), DATA: PATTERN}))
case("BldGDirEntry", "BldGDirEntry", r={"r2": 3, "r6": 0x8300, "r9": HDR},
     front={HDR: header(3, DATA, DATA + 600), NAME: text("GeoUltra case"),
            0x8300: [5, 6, 5, 7, 5, 8, 0, 0xFF]},
     compare=["front:$8400-$841d", "r6"])

# --- loading a program. The marker says which code ran -----------------------
MARK = 0x4E87


def mark(value, back):
    return [0xA9, value, 0x8D, MARK & 0xFF, MARK >> 8] + back


RUN = ld(R6, NAME) + [0xA9, 0, 0x85, R0, 0x85, R10L] + jsr("GetFile") + keep(1)
# GEOS 128's flags: an allowed application starts (GetFile does not come
# back: $4E81 stays $EE), else X = 14
for flags in (0x00, 0x40, 0x80, 0xC0):
    ok = {"40": flags in (0x00, 0x40), "80": flags in (0x40, 0xC0)}
    for gtype, what in ((6, "application"), (5, "desk accessory")):
        if gtype == 5:
            start, body = 0x5000, mark(0x77, jsr("RstrAppl"))
        else:
            start, body = DATA, mark(0x77, [0x60])
        got = {m: ("front:$4e80-$4e81", "00ee" if ok[m] and gtype == 6 else
                   "0000" if ok[m] else "000e") for m in ("40", "80")}
        case("GetFile %s with flags $%02X" % (what, flags), "CallRoutine", noreturn=True,
             compare=["front:$4e80-$4e81", "front:$4e87-$4e87"],
             hg2g={m: {got[m][0]: got[m][1], "front:$4e87-$4e87": "77" if ok[m] else "ee"}
                   for m in ("40", "80")},
             **code(SAVE + RUN, {HDR: header(gtype, start, start + len(body), flags),
                                 start: body, MARK: [0xEE]}))
# r0L = 1 (ST_LD_AT_ADDR, r7 = the address) on an application: GEOS 128
# 2.0 loads it there and goes to the deskTop; it starts neither copy and does
# not return. EnterDeskTop's entry is replaced by a stub that marks $DE.
STUB = 0x4C00
EDT = 0xC100 + 3 * _names.index("EnterDeskTop")
stub = [0x8E, (RES + 2) & 0xFF, RES >> 8] + mark(0xDE, [0xA2, 0xFF, 0x9A, 0x4C, 0xC3, 0xC1])
body = mark(1, [0x60])
change = [0xA9, 0x02, 0x8D, (DATA + 1) & 0xFF, DATA >> 8]
load = (ld(R6, NAME) + [0xA9, 1, 0x85, R0, 0xA9, 0, 0x85, R10L] + ld(0x10, BUF)
        + jsr("GetFile") + keep(1))
case("GetFile application with ST_LD_AT_ADDR", "CallRoutine", noreturn=True,
     compare=["front:$4e80-$4e82", "front:$4e87-$4e87", "front:$4800-$4807"],
     hg2g={"front:$4e87-$4e87": "ee"}, expect={"front:$4e87-$4e87": "de"},
     **code(SAVE + change + load, {HDR: header(6, DATA, DATA + len(body)), DATA: body,
                                   BUF: [0] * 8, MARK: [0xEE], STUB: stub,
                                   EDT: [0x4C, STUB & 0xFF, STUB >> 8]}))
# 24K + 1: larger than the swap area in backRAM
case("GetFile desk accessory larger than 24K", "CallRoutine", compare=["front:$4e80-$4e81"],
     hg2g={"front:$4e80-$4e81": "000b"},
     **code(SAVE + ld(R6, NAME) + [0xA9, 0, 0x85, R0, 0x85, R10L] + jsr("GetFile") + keep(1),
            {HDR: header(5, 0x0400, 0x6401)}))

# --- the drive --------------------------------------------------------------
for routine in ("NewDisk", "PurgeTurbo", "ExitTurbo", "EnterTurbo"):
    case(routine, routine, x=0x5A, compare=["X"], hg2g={"X": 0})     # (x set: is it written?)
case("GetBlock after PurgeTurbo", "GetBlock", pre=["EnterTurbo", "PurgeTurbo"],
     r={"r1L": 18, "r1H": 0, "r4": BUF}, compare=["X", "front:$4800-$48ff"])
case("ChangeDiskDevice 9", "ChangeDiskDevice", a=9, pre=["PurgeTurbo"],
     compare=["X", "front:$8489-$8489", "zp:$ba-$ba", "front:$848e-$8491"])
BLOCK = [(i * 7 + 3) & 0xFF for i in range(256)]
case("WriteBlock and VerWriteBlock", "WriteBlock", writes=True,
     pre=["EnterTurbo", "InitForIO"], r={"r1L": 35, "r1H": 15, "r4": BUF}, front={BUF: BLOCK},
     after=[0x8E, RES & 0xFF, RES >> 8]
     + [0x20, 0x23, 0xC2, 0x8E, (RES + 1) & 0xFF, RES >> 8, 0x20, 0x5F, 0xC2],
     compare=["front:$4e80-$4e81"], hg2g={"front:$4e80-$4e81": "0000"})
# PutDirHead: change a byte of the header, write, read again
case("PutDirHead and GetDirHead", "CallRoutine", a=CODE & 0xFF, x=CODE >> 8, writes=True,
     front={CODE: jsr("GetDirHead") + [0xA9, 0x5A, 0x8D, 0xFE, 0x82] + jsr("PutDirHead") + keep(0)
            + [0xA9, 0x00, 0x8D, 0xFE, 0x82] + jsr("GetDirHead") + keep(1) + [0x60],
            RES: [0xEE] * 2},
     compare=["front:$4e80-$4e81", "front:$82fe-$82fe"],
     hg2g={"front:$4e80-$4e81": "0000", "front:$82fe-$82fe": "5a"})
