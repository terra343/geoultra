# Conformance cases for arithmetic, memory, strings, calls and the REU
# routines (tools/dev/harness/harness.py).

A = 0x4000          # data area
B = 0x4100
RES = 0x4380
FLAGS = [0x08, 0x68, 0x8D, RES & 0xFF, RES >> 8]       # php; pla; sta RES


CASES = [
    dict(name="DShiftLeft 3", routine="DShiftLeft", x=0x02, y=3, r={"r0": 0x2345},
         after=FLAGS, compare=["r0", "A", "mem:$4380-$4380"]),
    dict(name="DShiftLeft 0", routine="DShiftLeft", x=0x02, y=0, r={"r0": 0x8001},
         compare=["r0"]),
    dict(name="DShiftRight 5", routine="DShiftRight", x=0x04, y=5, r={"r1": 0xF0F1},
         after=FLAGS, compare=["r1", "mem:$4380-$4380"]),
    dict(name="BBMult 200 * 157", routine="BBMult", x=0x02, y=0x04, r={"r0": 200, "r1": 157},
         compare=["r0", "r1", "X", "Y"]),
    dict(name="BMult 1234 * 51", routine="BMult", x=0x02, y=0x04, r={"r0": 1234, "r1": 0x7733},
         compare=["r0", "r1", "X", "Y"]),
    dict(name="DMult 300 * 211", routine="DMult", x=0x02, y=0x04, r={"r0": 300, "r1": 211},
         compare=["r0", "r1"]),
    dict(name="DMult overflow", routine="DMult", x=0x02, y=0x04, r={"r0": 0x1234, "r1": 0x5678},
         compare=["r0", "r1"]),
    dict(name="Ddiv 50000 / 77", routine="Ddiv", x=0x02, y=0x04, r={"r0": 50000, "r1": 77},
         compare=["r0", "r1", "r8"]),
    dict(name="DSdiv -1000 / 7", routine="DSdiv", x=0x02, y=0x04, r={"r0": 0x10000 - 1000, "r1": 7},
         compare=["r0", "r1", "r8"]),
    dict(name="DSdiv 1000 / -7", routine="DSdiv", x=0x02, y=0x04, r={"r0": 1000, "r1": 0x10000 - 7},
         compare=["r0", "r1", "r8"]),
    dict(name="Dabs -5", routine="Dabs", x=0x02, r={"r0": 0xFFFB}, compare=["r0"]),
    dict(name="Dnegate 300", routine="Dnegate", x=0x02, r={"r0": 300}, compare=["r0"]),
    dict(name="Ddec 1", routine="Ddec", x=0x02, flags="", r={"r0": 1}, after=FLAGS,
         compare=["r0", "mem:$4380-$4380"]),
    dict(name="Ddec $0100", routine="Ddec", x=0x02, r={"r0": 0x100}, compare=["r0"]),
    # GetSerialNumber: r0 differs by design (GeoUltra's number or the one
    # [serials] lists); HG2G: it destroys A only (the sixteenth sweep found
    # r1-r3 changed; the [serials] lookup is tests/engine/serials.py's)
    dict(name="GetSerialNumber keeps r1-r3, X, Y", routine="GetSerialNumber", x=0x5A, y=0xA5,
         r={"r1": 0x1122, "r2": 0x3344, "r3": 0x5566}, compare=["r1", "r2", "r3", "X", "Y"]),
    # memory
    # the C64 KERNAL's vectors, which programs use (GeoDOS 64's OPEN): BRK,
    # OPEN ... SAVE (IRQ and NMI are the disk driver's own)
    dict(name="KERNAL vectors", routine="Ddec", r={"r0": 5}, x=2, not128="its own vectors",
         compare=["mem:$0316-$0317", "mem:$031A-$0333"]),
    # X stays the caller's (LogiTron counts its loop with it, 2026-12-25)
    dict(name="FillRam keeps X", routine="FillRam", x=0x12, r={"r0": 300, "r1": A + 5, "r2L": 0x5A},
         compare=["X", "r2L"]),
    dict(name="FillRam whole pages keeps X", routine="FillRam", x=0x12, r={"r0": 512, "r1": A, "r2L": 0x5A},
         mem={A: [0x11] * 520}, compare=["X", "mem:$4000-$4207"]),
    dict(name="ClearRam keeps X", routine="ClearRam", x=0x12, r={"r0": 70, "r1": A + 1}, compare=["X"]),
    dict(name="FillRam", routine="FillRam", r={"r0": 300, "r1": A + 5, "r2L": 0x5A},
         mem={A: [0x11] * 320}, compare=["mem:$4000-$413F", "r2L"]),
    dict(name="ClearRam", routine="ClearRam", r={"r0": 70, "r1": A + 1},
         mem={A: [0x77] * 80}, compare=["mem:$4000-$404F"]),
    dict(name="i_FillRam", routine="i_FillRam", inline=[20, 0, (A + 3) & 0xFF, (A + 3) >> 8, 0x33],
         after=[0xA9, 0x44, 0x8D, RES & 0xFF, RES >> 8], mem={A: [0] * 32},
         compare=["mem:$4000-$401F", "mem:$4380-$4380"]),
    dict(name="MoveData up, overlapping", routine="MoveData",
         r={"r0": A, "r1": A + 10, "r2": 100}, mem={A: list(range(120))},
         compare=["mem:$4000-$4077", "r0", "r1", "r2"]),
    dict(name="MoveData down, overlapping", routine="MoveData",
         r={"r0": A + 10, "r1": A, "r2": 100}, mem={A: list(range(120))},
         compare=["mem:$4000-$4077", "r0", "r1", "r2"]),
    dict(name="MoveData without DMA", routine="MoveData", mem={A: list(range(120)), 0x88C4: [0]},
         r={"r0": A, "r1": A + 7, "r2": 90}, compare=["mem:$4000-$4077"]),
    dict(name="i_MoveData", routine="i_MoveData",
         inline=[A & 0xFF, A >> 8, B & 0xFF, B >> 8, 40, 0],
         after=[0xA9, 0x44, 0x8D, RES & 0xFF, RES >> 8], mem={A: list(range(64)), B: [0] * 64},
         compare=["mem:$4100-$413F", "mem:$4380-$4380"]),
    dict(name="InitRam", routine="InitRam", r={"r0": B},
         mem={A: [0] * 32, B: [A & 0xFF, A >> 8, 3, 1, 2, 3, (A + 10) & 0xFF, A >> 8, 2, 9, 8, 0, 0]},
         compare=["mem:$4000-$401F"]),
    # strings
    dict(name="CopyString", routine="CopyString", x=0x02, y=0x04, r={"r0": A, "r1": B},
         mem={A: [ord(c) for c in "geoWrite"] + [0, 0x55], B: [0xEE] * 16},
         compare=["mem:$4100-$410F", "A", "X", "Y"]),
    dict(name="CopyFString 5", routine="CopyFString", x=0x02, y=0x04, a=5, r={"r0": A, "r1": B},
         mem={A: [65, 0, 66, 67, 68, 69], B: [0xEE] * 8}, compare=["mem:$4100-$4107", "A", "X", "Y"]),
    # Y after the copy: DeskPack Plus's Calendar appends to the copied
    # string at (r1),y (issue #8)
    dict(name="CopyFString 3", routine="CopyFString", x=0x02, y=0x04, a=3, r={"r0": A, "r1": B},
         mem={A: [70, 71, 72, 73], B: [0xEE] * 6}, compare=["mem:$4100-$4105", "A", "X", "Y"]),
    dict(name="CopyString empty", routine="CopyString", x=0x02, y=0x04, r={"r0": A, "r1": B},
         mem={A: [0, 0x55], B: [0xEE] * 4}, compare=["mem:$4100-$4103", "A", "X", "Y"]),
    dict(name="CopyString r6 to r8", routine="CopyString", x=0x0E, y=0x12, r={"r6": A, "r8": B},
         mem={A: [ord(c) for c in "November"] + [0], B: [0xEE] * 12},
         compare=["mem:$4100-$410B", "A", "X", "Y"]),
    dict(name="CmpString equal", routine="CmpString", x=0x02, y=0x04, r={"r0": A, "r1": B},
         mem={A: [65, 66, 0], B: [65, 66, 0]}, after=FLAGS, compare=["mem:$4380-$4380"]),
    dict(name="CmpString less", routine="CmpString", x=0x02, y=0x04, r={"r0": A, "r1": B},
         mem={A: [65, 66, 0], B: [65, 67, 0]}, after=FLAGS, compare=["mem:$4380-$4380"]),
    dict(name="CmpString longer", routine="CmpString", x=0x02, y=0x04, r={"r0": A, "r1": B},
         mem={A: [65, 66, 67, 0], B: [65, 66, 0]}, after=FLAGS, compare=["mem:$4380-$4380"]),
    dict(name="CmpFString with NULLs", routine="CmpFString", x=0x02, y=0x04, a=4,
         r={"r0": A, "r1": B}, mem={A: [1, 0, 3, 4], B: [1, 0, 3, 5]}, after=FLAGS,
         compare=["mem:$4380-$4380"]),
    dict(name="CallRoutine", routine="CallRoutine", a=0x00, x=0x43,
         mem={0x4300: [0xA9, 0x99, 0x8D, RES & 0xFF, RES >> 8, 0x60]}, compare=["mem:$4380-$4380"]),
    # a routine that drops the return address of its CallRoutine and so goes
    # back a level higher (programs made with geoBASIC, #158)
    dict(name="CallRoutine, its return address dropped", routine="CallRoutine", a=0x00, x=0x43,
         mem={0x4300: [0x20, 0x09, 0x43, 0xA9, 1, 0x8D, RES & 0xFF, RES >> 8, 0x60,
                       0xA9, 0x16, 0xA2, 0x43, 0x20, 0xD8, 0xC1,
                       0xA9, 2, 0x8D, (RES + 1) & 0xFF, RES >> 8, 0x60,
                       0x68, 0x68, 0xA9, 3, 0x8D, (RES + 2) & 0xFF, RES >> 8, 0x60],
              RES: [0, 0, 0]}, compare=["mem:$4380-$4382"]),
    dict(name="CallRoutine NULL", routine="CallRoutine", a=0, x=0,
         mem={RES: [0x11]}, compare=["mem:$4380-$4380"]),
    # REU
    dict(name="StashRAM and FetchRAM", routine="StashRAM",
         r={"r0": A, "r1": 0x1234, "r2": 200, "r3L": 3},
         after=[0xA9, B & 0xFF, 0x85, 0x02, 0xA9, B >> 8, 0x85, 0x03, 0x20, 0xCB, 0xC2,
                0x8E, RES & 0xFF, RES >> 8, 0x8D, (RES + 1) & 0xFF, (RES + 1) >> 8],
         mem={A: list(range(200)), B: [0] * 200},
         compare=["mem:$4100-$41C7", "mem:$4380-$4381", "r1", "r2", "r3L"]),
    dict(name="VerifyRAM mismatch", routine="StashRAM", r={"r0": A, "r1": 0, "r2": 16, "r3L": 1},
         after=[0xEE, A & 0xFF, A >> 8, 0x20, 0xD1, 0xC2,
                0x8E, RES & 0xFF, RES >> 8, 0x8D, (RES + 1) & 0xFF, (RES + 1) >> 8],
         mem={A: list(range(16))}, compare=["mem:$4380-$4381"]),
    dict(name="DoRAMOp bank too high", routine="DoRAMOp", y=0x90,
         r={"r0": A, "r1": 0, "r2": 16, "r3L": 9},
         after=[0x8E, RES & 0xFF, RES >> 8], compare=["mem:$4380-$4380"]),
]

# GEOS 128's first entries, called on a C64 by programs that do not ask for
# the machine (geoDex 2.1, Calendar 1.2): they must return (a CaseHang else).
CASES += [dict(name="$%04X (GEOS 128's %s) returns on the C64" % (a, n), routine="CallRoutine",
               a=a & 0xFF, x=a >> 8, compare=[], not128="a routine there")
          for a, n in ((0xC2D7, "TempHideMouse"), (0xC2DA, "SetMsePic"), (0xC2DD, "SetNewMode"),
                       (0xC2E0, "NormalizeX"), (0xC2E3, "MoveBData"))]
