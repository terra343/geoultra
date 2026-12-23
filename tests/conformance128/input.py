"""Processes, the keyboard queue, the pointer, the sprites (soft sprites in
80 columns), the text prompt and some routines the C64's cases do not call,
on GEOS 128 2.0 (tools/dev/harness/harness128.py). The cases are written
from HG2G (chapters "Process Library", "Sprite", "Mouse")."""

CASES = []
CODE, TABLE, FLAGS = 0x4D00, 0x4E00, 0x4E90
ZP_PRESS, MOUSE_ON = 0x39, 0x30


def case(name, routine, **more):
    CASES.append(dict(name=name, routine=routine, **more))


# --- processes: routine n stores 1 at FLAGS + n ---------------------------
def mark(n):
    return [0xA9, 0x01, 0x8D, (FLAGS + n) & 0xFF, (FLAGS + n) >> 8, 0x60]


def word(v):
    return [v & 0xFF, v >> 8]


PROCS = {CODE: mark(0), CODE + 0x10: mark(1), TABLE: word(CODE) + word(2) + word(CODE + 0x10) + word(3),
         FLAGS: [0, 0]}


def call(routine, x):
    return {"routine": routine, "x": x}


def proc(name, steps, hg2g, last=None):
    """InitProcesses, then steps (routine, process), then MainLoop runs."""
    calls = [{"routine": "InitProcesses", "a": 2, "r": {"r0": TABLE}}]
    calls += [call(*s) for s in steps]
    case("Processes: " + name, calls[-1]["routine"], pre=calls[:-1],
         events=[], settle=30, front=PROCS, compare=["front:$4e90-$4e91"],
         hg2g={"front:$4e90-$4e91": hg2g},
         **{k: v for k, v in calls[-1].items() if k != "routine"})


proc("installed only, frozen", [], "0000")
proc("RestartProcess 0", [("RestartProcess", 0)], "0100")
proc("RestartProcess both", [("RestartProcess", 0), ("RestartProcess", 1)], "0101")
proc("blocked", [("RestartProcess", 0), ("BlockProcess", 0)], "0000")
proc("blocked and unblocked", [("RestartProcess", 0), ("BlockProcess", 0), ("UnblockProcess", 0)], "0100")
proc("frozen", [("RestartProcess", 0), ("FreezeProcess", 0)], "0000")
proc("frozen and unfrozen", [("RestartProcess", 0), ("FreezeProcess", 0), ("UnfreezeProcess", 0)], "0100")
proc("EnableProcess on a frozen one", [("EnableProcess", 1)], "0001")
for routine in ("RestartProcess", "EnableProcess", "BlockProcess", "UnblockProcess", "FreezeProcess",
                "UnfreezeProcess"):
    case("Processes: registers after " + routine, routine, x=1, a=0x5A, y=0xA5,
         pre=[{"routine": "InitProcesses", "a": 2, "r": {"r0": TABLE}}], front=PROCS,
         compare=["A", "X", "Y"])

# --- keyboard queue, random numbers --------------------------------------
case("GetNextChar with no key", "GetNextChar", compare=["A", "X"], hg2g={"A": 0})
case("GetRandom from 1", "GetRandom", poke={0x850A: [1, 0]}, compare=["front:$850a-$850b"])
case("GetRandom from $1234", "GetRandom", poke={0x850A: [0x34, 0x12]}, compare=["front:$850a-$850b"])
for a in (0, 5, 31):
    case("SetPattern %d" % a, "SetPattern", a=a, compare=["zp:$22-$23"])

# --- the pointer ----------------------------------------------------------
STATE = ["zp:$30-$30", "zp:$3a-$3c", "io:$d015-$d015"]
AT = {0x3A: 100, 0x3B: 0, 0x3C: 100}
case("MouseOff", "MouseOff", zp0=AT, compare=STATE)
case("MouseUp after MouseOff", "MouseUp", pre=["MouseOff"], zp0=AT, compare=STATE)
case("ClearMouseMode", "ClearMouseMode", zp0=AT, compare=STATE)
case("StartMouseMode, carry set: the position", "StartMouseMode", flags="C",
     r={"r11": 200}, y=80, pre=["ClearMouseMode"], compare=STATE)
case("StartMouseMode, carry clear", "StartMouseMode", flags="", r={"r11": 200}, y=80,
     zp0=AT, pre=["ClearMouseMode"], compare=STATE)
WINDOW = {"r2L": 50, "r2H": 120, "r3": 60, "r4": 180}
for title, x, y, inside in (("inside", 100, 100, True), ("left edge", 60, 50, True),
                            ("right of it", 181, 100, False), ("below it", 100, 121, False)):
    case("IsMseInRegion " + title, "IsMseInRegion", r=WINDOW, zp={0x3A: x, 0x3B: 0, 0x3C: y},
         compare=["A"], hg2g={"A": 0xFF if inside else 0})
for x in (200, 100):
    case("IsMseInRegion DOUBLE_W window, mouse x %d" % x, "IsMseInRegion",
         r=dict(WINDOW, r3=0x8000 | 60, r4=0x8000 | 180), zp={0x3A: x, 0x3B: 0, 0x3C: 100},
         compare=["A"])

# --- sprites -----------------------------------------------------------------
DATA = 0x4000
# byte 63: the soft sprites' size byte (HG2G): the number of lines
SPRITE = [0xFF, 0xFF, 0xFF] + [0x80, 0x00, 0x01] * 19 + [0xFF, 0xFF, 0xFF] + [21]
FAR = {0x3A: 0x2C, 0x3B: 0x01, 0x3C: 190}           # the pointer out of the way
AREA = (0, 0, 560, 170)
REGS = ["io:$d000-$d01d"]


def sprite(name, x=100, y=60, extra=(), more=(), zp=None, **kw):
    """DrawSprite 2, PosSprite, EnablSprite, then MainLoop draws it."""
    calls = [{"routine": "DrawSprite", "r": {"r3L": 2, "r4": DATA}}]
    calls += list(extra)
    calls += [{"routine": "PosSprite", "r": {"r3L": 2, "r4": x, "r5L": y}},
              {"routine": "EnablSprite", "r": {"r3L": 2}}] + list(more)
    last = dict(calls[-1])
    case("Sprite: " + name, last.pop("routine"), pre=calls[:-1], front={DATA: SPRITE},
         zp0=dict(FAR, **{}) if zp is None else zp, events=[], settle=12, sprites=True, area=AREA,
         compare=["box", "io:$d004-$d005", "io:$d010-$d010", "io:$d015-$d015"], png=True,
         **dict(last, **kw))


sprite("at 100,60")
sprite("x above 255 (400)", x=400)
sprite("x DOUBLE_W 100", x=0x8000 | 100)
sprite("x DOUBLE_W ADD1_W 100", x=0xA000 | 100)
sprite("then DisablSprite", more=[{"routine": "DisablSprite", "r": {"r3L": 2}}])
sprite("double width and height (mobx2, moby2)",
       extra=[{"routine": "DrawSprite", "r": {"r3L": 2, "r4": DATA}}],
       zp=FAR, poke={0xD01D: [4], 0xD017: [4]})
sprite("moved by a second PosSprite",
       more=[{"routine": "PosSprite", "r": {"r3L": 2, "r4": 200, "r5L": 90}}])

# --- the text prompt ------------------------------------------------------
STRING = ["zp:$30-$30", "io:$d002-$d003", "io:$d015-$d015", "front:$84be-$84c0"]
for name, steps in (("InitTextPrompt 9, PromptOn", ["InitTextPrompt", "PromptOn"]),
                    ("PromptOn then PromptOff", ["InitTextPrompt", "PromptOn", "PromptOff"])):
    case(name, steps[-1], pre=[{"routine": s, "a": 9} for s in steps[:-1]], a=9, zp0=FAR,
         poke={0x84BE: [100, 0, 60]}, events=[], settle=2, sprites=True, area=AREA,
         compare=STRING + ["box"], png=True)

# --- others ---------------------------------------------------------------
# DoInlineReturn: a routine with 3 bytes behind the jsr
SUB = CODE + 0x40
INLINE = {CODE: [0x20, SUB & 0xFF, SUB >> 8, 0x11, 0x22, 0x33,           # jsr SUB; data
                 0xA9, 0x77, 0x8D, FLAGS & 0xFF, FLAGS >> 8, 0x60],
          SUB: [0x68, 0x85, 0x3D, 0x68, 0x85, 0x3E,                      # pla: returnAddress
                0x08, 0xA9, 0x04, 0x4C, 0xA4, 0xC2],                     # php; lda #4; jmp
          FLAGS: [0]}
case("DoInlineReturn past 3 bytes", "CallRoutine", a=CODE & 0xFF, x=CODE >> 8, front=INLINE,
     compare=["front:$4e90-$4e90"], hg2g={"front:$4e90-$4e90": "77"})
case("FirstInit", "FirstInit", compare=["zp:$22-$3f", "front:$849b-$84c0", "io:$d015-$d015"])

# --- BRK through BRKVector: what is on the stack --------------------------
# the handler: keep x and a, then SP, ten bytes above it, the MMU; a new
# stack and MainLoop
SEEN = 0x4EA0
HANDLER = [0x8E, 0xAB, 0x4E, 0x8D, 0xAC, 0x4E, 0xBA, 0x8E, 0xA0, 0x4E,
           0xA0, 0x00, 0xBD, 0x01, 0x01, 0x99, 0xA1, 0x4E, 0xE8, 0xC8, 0xC0, 0x0A, 0xD0, 0xF4,
           0xAD, 0x00, 0xFF, 0x8D, 0xAD, 0x4E, 0xA2, 0xFF, 0x9A, 0x58, 0x4C, 0xC3, 0xC1]
case("BRK through BRKVector: the stack", "CallRoutine", a=0x00, x=0x4D, noreturn=True,
     poke={0x84AF: [0x80, 0x4D]},
     front={0x4D00: [0xA2, 0x5A, 0xA9, 0xA5, 0xA0, 0x3C, 0x00, 0xEA], 0x4D80: HANDLER,
            SEEN: [0xEE] * 14},
     compare=["front:$4ea0-$4ead"])
