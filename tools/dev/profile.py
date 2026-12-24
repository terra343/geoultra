#!/usr/bin/env python3
"""profile.py - where GeoUltra's time goes at 1 MHz (the speed sweep,
docs/design/SWEEPS.md). VICE at a real C64's speed (no
warp), drive B with a few files; each scenario repeats a user action and
samples the program counter through the binary monitor while the action
runs. A sample is resolved to the routine it is in: the kernal (its
overlay module by ovCur), the desktop (its overlay by curOvl), so code
that shares an address in different overlays is told apart. Prints per
scenario the time an action takes (in frames, from the interrupt's
dblClickCount where the action sets it) and the routines by share of
the samples.

    tools/dev/profile.py [scenario ...] [--reps N]

One scenario a run gives the cleanest numbers: a scenario after another
starts in the state the last one left (a menu open, another drive shown).

Scenarios: click (a click on a list row: from the release until the
double-click time starts, issue #7/#12); the others from the action
until the CPU is back in MainLoop's idle round for IDLE_RUN samples in a
row, counted with the kernal's frameCount: drive (drive A's list, the
GEOS 2.0 disk, from a click on its sidebar line), menu (the file menu
opened), enter and leave (a folder of FOLDER_FILES files on a DNP), down
(the cursor a row down), scroll (the scroll strip's arrow: a row),
follow (the cursor down past the last row), page (a page), panes and
unpanes (two panes on and off), other (C=SPACE), otherclick (a click on
a row of the other pane), sort (a click on the sort arrow), back (the
desktop drawn again after an accessory).

--callers adds the time by routine with what it calls (a sample counts
for every routine on the stack once): which part of an action is worth a
look. --time counts the frames exactly, in warp, without sampling (for
before and after). Drive B is a DNP with the folder "Many", its files made here.
"""
import argparse
import bisect
import collections
import os
import re
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, KEY_STUB, harness  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tools"))
import mkappsdnp  # noqa: E402

FOLDER_FILES = 48
KEY_DOWN, KEY_HOME, KEY_LEFT, CR, SHORTCUT = 17, 18, 8, 13, 0x80

DBL_CLICK = 0x8515
SAMPLE = 700                                # instructions between two samples
IDLE_RUN = 80                               # so many samples, nearly all idle: done
IDLE_ROUNDS = 60                            # rounds(): so many short rounds: done
MENU_BOTTOM = 14
IDLE = {"k:MainLoop", "k:PtrPic", "k:PtrCopy", "k:HandleInput", "k:TimeUpdate", "k:FromBCD", "k:RunProcesses",
        "k:WakeSleepers", "k:TaskCheck", "k:RtcCheck", "k:IconTick", "k:ProcessTimers",
        "k:MainLoopCall", "d:ClockTick", "d:SpoolTick", "k:IrqEntry", "k:InterruptMain",
        "k:KeyScan", "k:CheckMousePos", "k:UpdateMouse", "k:SleepTick", "k:WbCheck",
        "k:MenuTick", "k:PosSprite", "k:Classify", "k:Emit"}
OVL_LO, OVL_HI = 0x9D80, 0x9F70             # the kernal's overlay module area
DOVL_LO, DOVL_HI = 0x5000, 0x6000           # the desktop's overlays


def read_labels(path):
    """name -> address, from an ld65 -Ln file."""
    out = {}
    for line in open(path):
        p = line.split()
        if len(p) >= 3:
            out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def read_modules(path):
    """segment -> [object files] from an ld65 map's modules list."""
    seg = collections.defaultdict(list)
    obj = None
    for line in open(path):
        if line.startswith("Segment list"):
            break
        m = re.match(r"^(\S+\.o):", line)
        if m:
            obj = m.group(1)
            continue
        m = re.match(r"^\s+(\S+)\s+Offs=", line)
        if m and obj:
            seg[m.group(1)].append(obj)
    return seg


def source_labels(src):
    """The global labels a source defines (Name: or Name = *)."""
    names = set()
    try:
        for line in open(src, encoding="latin1"):
            m = re.match(r"^([A-Za-z_]\w*):", line) or re.match(r"^([A-Za-z_]\w*)\s*=\s*\*", line)
            if m:
                names.add(m.group(1))
    except OSError:
        pass
    return names


class Resolver:
    """A program counter (with the loaded overlays) -> 'part:Routine'."""

    def __init__(self):
        self.k = read_labels(os.path.join(ROOT, "build", "kernal64.lbl"))
        self.d = read_labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
        kseg = read_modules(os.path.join(ROOT, "build", "kernal64.map"))
        dseg = read_modules(os.path.join(ROOT, "build", "desktop", "desktop.map"))
        self.kmod = {}                      # module number -> sorted [(addr, name)]
        for s, objs in kseg.items():
            m = re.match(r"^OVL(\d+)$", s)
            if m:
                self.kmod[int(m.group(1))] = self._table(self.k, objs, "src/kernal", OVL_LO, OVL_HI)
        self.dovl = {}
        for s, objs in dseg.items():
            m = re.match(r"^OV(\d+)$", s)
            if m:
                self.dovl[int(m.group(1))] = self._table(self.d, objs, "src/desktop", DOVL_LO, DOVL_HI)
        self.kres = sorted((a, n) for n, a in self.k.items()
                           if not n.startswith("@") and a >= 0x8000 and not OVL_LO <= a < OVL_HI)
        self.dres = sorted((a, n) for n, a in self.d.items()
                           if not n.startswith("@") and 0x0400 <= a < DOVL_LO)

    @staticmethod
    def _table(labels, objs, srcdir, lo, hi):
        names = set()
        for o in objs:
            names |= source_labels(os.path.join(ROOT, srcdir, o[:-2] + ".s"))
        return sorted((labels[n], n) for n in names if n in labels and lo <= labels[n] < hi)

    @staticmethod
    def _near(table, pc, tag):
        i = bisect.bisect_right([a for a, _ in table], pc) - 1
        return "%s:%s" % (tag, table[i][1]) if i >= 0 else "%s:$%04X" % (tag, pc)

    def name(self, pc, kmod, dovl):
        if OVL_LO <= pc < OVL_HI:
            return self._near(self.kmod.get(kmod, []), pc, "k%d" % kmod)
        if pc >= 0x8000:
            return self._near(self.kres, pc, "k")
        if DOVL_LO <= pc < DOVL_HI:
            return self._near(self.dovl.get(dovl, []), pc, "d%d" % dovl)
        return self._near(self.dres, pc, "d")


def folder_disk():
    """A DNP for drive B: the folder "Many" with FOLDER_FILES GEOS files
    (applications, documents and accessories in turn) and three files in
    the root."""
    d = mkappsdnp.DNP(4, "profile", "PR")
    d.mkdir("Many")
    names = [("", "zz%d" % i) for i in range(3)]
    names += [("Many", "%c%c example %d" % (65 + i * 7 % 26, 97 + i % 26, i)) for i in range(FOLDER_FILES)]
    for i, (folder, name) in enumerate(names):
        header = bytearray(256)
        header[0:5] = b"\x00\xff\x03\x15\xbf"
        header[0x44:0x47] = bytes([0x83, (6, 7, 5)[i % 3], 0])
        entry = bytearray(30)
        entry[0] = 0x83
        entry[3:19] = name.encode().ljust(16, b"\xa0")
        entry[0x15:0x1C] = bytes([0, (6, 7, 5)[i % 3], 126, 1 + i % 12, 1 + i % 28, 12, 0])
        d.add(folder, mkappsdnp.GeoFile(bytes(entry), bytes(header), b"test", None))
    path = os.path.join(tempfile.mkdtemp(), "profile.dnp")
    d.finish()
    open(path, "wb").write(d.data)
    return path


class Session:
    """GeoUltra's desktop in VICE at real speed, on drive B."""

    def __init__(self, port=6650, name="profile", callers=False, exact=False, warp=True):
        self.exact = exact
        self.callers = callers              # collect the stack too
        self.incl = collections.Counter()
        harness.use_disk_set("d81")         # drive A: the D81 (45 files)
        os.environ.setdefault("APPRUN_DRIVE_A", harness.ORACLE_DISK)
        self.g = Gush(name, port, disk=folder_disk(), extra=[] if exact or warp else ["+warp"])
        self.v = self.g.v
        self.r = Resolver()
        self.dl = self.r.d
        self.kl = self.r.k
        self.jsr = {}                       # return address -> behind a jsr

    def byte(self, a):
        return self.v.mem_get(a, a)[0]

    def button(self, x, y, down):
        v = self.v
        if down:
            v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00" if down else b"\x80")
        v.mem_set(0x39, bytes([self.byte(0x39) | 0x20]))

    def click(self, x, y, settle=2.0):
        self.button(x, y, True)
        self.v.resume()
        time.sleep(0.4)
        self.v.ping()
        self.button(x, y, False)
        self.v.resume()
        time.sleep(settle)
        self.v.ping()

    def sample(self, done, limit=5.0, step=0.004):
        """Resume and sample the PC until done() (checked at each sample)
        or LIMIT seconds; returns the routine names in order."""
        v, r = self.v, self.r
        ko, do = self.kl["ovCur"], self.dl["curOvl"]
        out = []
        t0 = time.time()
        while time.time() - t0 < limit:
            v.resume()
            time.sleep(step)
            v.ping()
            pc = v.regs_get()["PC"]
            out.append(r.name(pc, self.byte(ko), self.byte(do)))
            if done():
                break
        return out

    def desk(self):
        """GeoUltra's desktop started (once), drive B shown; its list's
        geometry."""
        if getattr(self, "started", False):
            return
        v = self.v
        self.g.runsys("GeoUltra Desktop", wait=6)
        tick = self.dl["ClockTick"]
        for _ in range(120):                # (a loaded PC: the start is slower)
            m = v.mem_get(0x849B, 0x849C)
            if m[0] | m[1] << 8 == tick:
                break
            v.resume()
            time.sleep(0.5)
            v.ping()
        self.do(lambda: None)
        self.lt, self.rh = self.byte(self.dl["listTop"]), self.byte(self.dl["rowH"])
        n = self.byte(self.dl["sideCount"])
        self.codes = bytes(v.mem_get(self.dl["sideLetters"], self.dl["sideLetters"] + n - 1))
        self.do(lambda: self.press(30, self.side("b") + 4))
        self.started = True

    def side(self, letter):
        """A drive's sidebar line (its top)."""
        return self.byte(self.dl["sideTops"] + self.codes.index(letter.encode()))

    def measure(self, act):
        """act() (with the CPU stopped), then until the machine is idle:
        (the routines of the busy samples, frames). With --time no samples
        but the exact frames (rounds())."""
        if self.exact:
            return [], self.rounds(act)
        v, r = self.v, self.r
        fc, ko, do = self.kl["frameCount"], self.kl["ovCur"], self.dl["curOvl"]
        act()
        last, frames, names, runs = self.byte(fc), 0, [], collections.deque(maxlen=IDLE_RUN)
        while len(names) < 20000:
            v.advance(SAMPLE)
            now = self.byte(fc)
            frames += (now - last) & 0xFF
            last = now
            regs = v.regs_get()
            kmod, dovl = self.byte(ko), self.byte(do)
            name = r.name(regs["PC"], kmod, dovl)
            runs.append(name in IDLE)
            if len(runs) == IDLE_RUN and sum(runs) > IDLE_RUN * 0.8:
                break                       # (an idle round has a few others)
            if name not in IDLE:
                names.append(name)
                if self.callers:
                    self.incl.update(self.stack(regs["SP"], kmod, dovl) | {name})
        return names, max(0, frames - IDLE_RUN * SAMPLE * 3 // 19656)

    def hit(self):
        """Run to the next checkpoint (hits left over from an advance
        forgotten)."""
        v = self.v
        v.events = [e for e in v.events if e[0] != RESP_CHECKPOINT]
        v.resume()
        v.wait_event(RESP_CHECKPOINT)

    def rounds(self, act):
        """act(), then MainLoop's rounds counted with frameCount until
        IDLE_ROUNDS short ones in a row: the frames up to the end of the
        last long one (3 frames or more; an idle round takes less than
        one, once a second up to two)."""
        v, fc = self.v, self.kl["frameCount"]
        cid = v.checkpoint(self.kl["MainLoop"], temporary=False)
        self.hit()                          # (from a round's start)
        act()
        last, total, at_end, short = self.byte(fc), 0, 0, 0
        while short < IDLE_ROUNDS:
            self.hit()
            now = self.byte(fc)
            took = (now - last) & 0xFF
            last = now
            total += took
            short = 0 if took > 2 else short + 1
            if took > 2:
                at_end = total
        v.delete_checkpoint(cid)
        return at_end

    def stack(self, sp, kmod, dovl):
        """The routines with a return address on the stack (two bytes that
        point behind a jsr in memory; the overlays as loaded now)."""
        s = bytes(self.v.mem_get(0x0100, 0x01FF))
        out = set()
        for i in range((sp & 0xFF) + 1, 0xFF):
            ret = s[i] | s[i + 1] << 8
            if ret < 0x0402 or 0x6000 <= ret < 0x9000:
                continue
            if ret not in self.jsr or DOVL_LO <= ret < DOVL_HI or OVL_LO <= ret < OVL_HI:
                self.jsr[ret] = self.byte(ret - 2) == 0x20
            if self.jsr[ret]:
                out.add(self.r.name(ret, kmod, dovl))
        return out

    def call(self, *addrs, key=None):
        """MainLoop's next round calls ADDRS in turn, or keyVector with KEY
        (as gushvice.py keys, without running on)."""
        v = self.v
        old = v.mem_get(0x849B, 0x849C)
        code = [0xA9, old[0], 0x8D, 0x9B, 0x84, 0xA9, old[1], 0x8D, 0x9C, 0x84]
        if key is not None:
            code += [0xA9, key, 0x8D, 0x04, 0x85, 0x6C, 0xA3, 0x84]
        else:
            for a in addrs:
                code += [0x20, a & 0xFF, a >> 8]
            code += [0x60]
        v.mem_set(KEY_STUB, bytes(code))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))

    def do(self, act):
        """act() run to its end, not measured."""
        callers, self.callers = self.callers, False
        self.measure(act)
        self.callers = callers

    def key(self, k):
        self.do(lambda: self.call(key=k))

    def word(self, name):
        a = self.dl[name]
        lo, hi = self.v.mem_get(a, a + 1)
        return lo | hi << 8

    def many(self):
        """The folder /b/Many shown, the cursor on its first entry."""
        self.desk()
        if self.v.mem_get(self.dl["path"], self.dl["path"] + 3) != b"/b/M":
            self.do(lambda: self.press(30, self.side("b") + 4))
            self.key(KEY_HOME)
            self.key(KEY_DOWN)
            self.key(CR)
        self.key(KEY_HOME)

    def press(self, x, y):
        """A click as a person makes it: pressed, released once the
        desktop's Press runs (its first call, SpoolPress), so that a drag
        does not wait for it; a menu's (kernal) after a frame."""
        v = self.v
        self.button(x, y, True)
        if y <= MENU_BOTTOM:
            v.advance(20000)
        else:
            cid = v.checkpoint(self.dl["SpoolPress"], temporary=False)
            for n in range(1, 400):         # (rounds()'s own checkpoint may hit first)
                self.hit()
                if v.regs_get()["PC"] == self.dl["SpoolPress"]:
                    break
                if n % 40 == 0:             # (lost: pressed again)
                    self.button(x, y, True)
            else:
                sys.exit("profile.py: the press at %d,%d was not taken" % (x, y))
            v.delete_checkpoint(cid)
        self.button(x, y, False)

    def stop(self):
        self.g.stop()


def scenario_click(s, reps):
    """A click on a row (alternating two rows): release -> dblClickCount set."""
    v = s.v
    s.desk()
    s.click(30, s.side("b") + 4, 4)
    lt, rh = s.lt, s.rh
    names, frames = [], []
    for i in range(reps):
        y = lt + rh * (2 + i % 2) + 4
        while s.byte(DBL_CLICK):
            v.resume()
            time.sleep(0.1)
            v.ping()
        s.button(150, y, True)
        v.resume()
        time.sleep(0.3)
        v.ping()
        s.button(150, y, False)
        v.mem_set(DBL_CLICK, b"\xff")       # (counts frames until the click sets it)
        last = [0xFF]

        def done():
            b = s.byte(DBL_CLICK)
            if b > 30:                      # (still counting down from $FF)
                last[0] = b
                return False
            return True
        got = s.sample(done)
        frames.append(0xFF - last[0])
        names += got
        time.sleep(0.2)
    return names, frames


def repeat(s, reps, before, act):
    """reps x: before() (unmeasured), then act measured."""
    names, frames = [], []
    for _ in range(reps):
        before()
        n, f = s.measure(act)
        names += n
        frames.append(f)
    return names, frames


def scenario_drive(s, reps):
    """Drive A's list (the GEOS 2.0 disk) from its sidebar line (B first)."""
    s.desk()
    return repeat(s, reps, lambda: s.do(lambda: s.press(30, s.side("b") + 4)),
                  lambda: s.press(30, s.side("a") + 4))


def scenario_menu(s, reps):
    """The file menu opened (and closed again, unmeasured, by a click aside)."""
    s.desk()
    return repeat(s, reps, lambda: s.click(200, 100, 2), lambda: s.press(44, 5))


def scenario_enter(s, reps):
    """RETURN on the folder Many (in drive B's root)."""
    s.many()
    return repeat(s, reps, lambda: (s.key(KEY_LEFT), s.key(KEY_HOME), s.key(KEY_DOWN)),
                  lambda: s.call(key=CR))


def scenario_leave(s, reps):
    """Cursor left in the folder Many."""
    s.many()
    return repeat(s, reps, s.many, lambda: s.call(key=KEY_LEFT))


def scenario_down(s, reps):
    """The cursor a row down, the list not scrolled."""
    s.many()
    return repeat(s, min(reps, 12), lambda: None, lambda: s.call(key=KEY_DOWN))


def scenario_follow(s, reps):
    """The cursor down below the last row shown: the list a row on."""
    s.many()
    for _ in range(s.byte(s.dl["rows"]) - 1):
        s.key(KEY_DOWN)
    return repeat(s, reps, lambda: None, lambda: s.call(key=KEY_DOWN))


def strip_x(s):
    return s.word("stripL") + 3


def scenario_scroll(s, reps):
    """A click on the scroll strip's lower arrow: a row."""
    s.many()
    return repeat(s, reps, lambda: None, lambda: s.press(strip_x(s), s.byte(s.dl["stY1"]) - 3))


def scenario_page(s, reps):
    """A click below the scroll strip's thumb: a page (then home)."""
    s.many()
    return repeat(s, reps, lambda: s.key(KEY_HOME), lambda: s.press(strip_x(s), s.byte(s.dl["stY1"]) - 14))


def panes_set(s, on):
    if s.byte(s.dl["panes"]) != on:
        s.key(SHORTCUT | ord("p"))


def scenario_panes(s, reps):
    """Two panes on (C=P)."""
    s.many()
    return repeat(s, reps, lambda: panes_set(s, 0), lambda: s.call(key=SHORTCUT | ord("p")))


def scenario_unpanes(s, reps):
    """Two panes off (C=P)."""
    s.many()
    return repeat(s, reps, lambda: panes_set(s, 1), lambda: s.call(key=SHORTCUT | ord("p")))


def both(s):
    """Two panes: /b/Many and /a."""
    s.many()
    panes_set(s, 1)
    s.key(SHORTCUT | ord(" "))
    s.key(KEY_HOME)
    s.key(CR)


def scenario_other(s, reps):
    """C=SPACE: the other pane active."""
    both(s)
    return repeat(s, reps, lambda: None, lambda: s.call(key=SHORTCUT | ord(" ")))


def scenario_otherclick(s, reps):
    """A click on a row of the other pane (its fourth, then its sixth)."""
    both(s)
    n = [0]

    def act():
        n[0] += 1
        s.press(60 if s.byte(s.dl["active"]) else 220, s.lt + s.rh * (3 + 2 * (n[0] & 1)) + 4)
    return repeat(s, reps, lambda: None, act)


def scenario_sort(s, reps):
    """A click on the sort arrow: name, reversed, the disk's order."""
    s.many()
    return repeat(s, reps, lambda: None,
                  lambda: s.press(s.word("listR") - 5, s.byte(s.dl["pathY"]) - 3))


def scenario_back(s, reps):
    """The desktop drawn again after an accessory (open.s Back)."""
    s.many()
    return repeat(s, reps, lambda: None, lambda: s.call(s.dl["Back"]))


SCENARIOS = {n[9:]: f for n, f in list(globals().items()) if n.startswith("scenario_")}


def report(title, names, frames, incl=None):
    c = collections.Counter(names)
    total = sum(c.values())
    print("== %s: %d samples" % (title, total))
    if frames:
        print("   frames per action: %s, median %d" % (frames, sorted(frames)[len(frames) // 2]))
    for name, n in c.most_common(TOP):
        print("   %5.1f%%  %s" % (100.0 * n / total, name))
    if incl:
        print("   with what they call:")
        for name, n in incl.most_common(2 * TOP):
            print("   %5.1f%%  %s" % (100.0 * n / total, name))


TOP = 25


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("scenarios", nargs="*", default=["click"])
    ap.add_argument("--reps", type=int, default=8)
    ap.add_argument("--callers", action="store_true")
    ap.add_argument("--port", type=int, default=6650)
    ap.add_argument("--name", default="profile", help="the work files' name (two at once: two names)")
    ap.add_argument("--time", action="store_true", help="only the frames, exact (warp; not click)")
    a = ap.parse_args()
    s = Session(a.port, a.name, a.callers, a.time, "click" not in a.scenarios)
    try:
        for name in a.scenarios:
            s.incl.clear()
            names, frames = SCENARIOS[name](s, a.reps)
            report(name, names, frames, s.incl)
    finally:
        s.stop()


if __name__ == "__main__":
    main()
