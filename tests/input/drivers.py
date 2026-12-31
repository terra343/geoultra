#!/usr/bin/env python3
"""The input drivers (src/input, docs/design/DRIVERS.md) on a 6502 emulator (py65), with a model of the
port's device: the 1351 (its two counters), the NEOS mouse (half bytes, stepped by the fire line and
back at the first after 0.2 ms, as VICE 3.10's mouse_neos.c has it), joysticks in both ports. The
raster runs with the time, at 1 MHz and with turbo.
Usage: tests/input/drivers.py
"""
import os
import subprocess
import sys

from py65.devices.mpu6502 import MPU

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "input")
BASE = {64: 0xFE80, 128: 0xFD00}
X, Y, FLAG, GRAPH = 0x3A, 0x3C, 0x39, 0x3F
DATA, DIR, RIGHT = 0x8505, 0x8506, 0xC0E6
PRA, PRB, DDRA, DDRB = 0xDC00, 0xDC01, 0xDC02, 0xDC03
passed = failed = 0


def check(title, got, want):
    global passed, failed
    ok = got == want
    passed, failed = passed + ok, failed + (not ok)
    if not ok:
        print("FAIL %s: %r, expected %r" % (title, got, want))


def build(name, machine):
    os.makedirs(OUT, exist_ok=True)
    o, b = (os.path.join(OUT, "%s%d.%s" % (name, machine, e)) for e in ("o", "bin"))
    r = subprocess.run(["ca65", "-g", "-I", os.path.join(ROOT, "src", "inc"), "-D", "MACHINE=%d" % machine, "-o", o,
                        os.path.join(ROOT, "src", "input", name + ".s")], capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stderr)
    subprocess.run(["ld65", "-C", os.path.join(ROOT, "src", "input", "driver%s.cfg" % ("128" if machine == 128 else "")), "-o", b, o], check=True)
    return open(b, "rb").read()


class Port:
    """Nothing in either port."""
    def __init__(self):
        self.one = self.two = 0x1F              # the lines, low: pressed
        self.pots = (0xFF, 0xFF)

    def lines(self, now):
        return self.one

    def strobe(self, high, now):
        pass


class Neos(Port):
    def __init__(self):
        super().__init__()
        self.x = self.y = 0                     # moved: right, up
        self.sent, self.state, self.last, self.high = (0, 0), 3, -10 ** 6, True
        self.pots = (0, 0xFF)
        self.left = False

    def new(self):
        self.sent, self.x, self.y = (-self.x & 0xFF, self.y & 0xFF), 0, 0
        self.state = 0

    def strobe(self, high, now):
        if high == self.high:
            return
        self.late(now)
        self.high, self.last = high, now
        if self.state == 0:
            self.state = 1 if high else 0
        elif self.state in (1, 2):
            self.state += 1
        else:
            self.new()

    def late(self, now):
        if self.state and now - self.last > 200:
            self.new()

    def lines(self, now):
        self.late(now)
        if self.left:
            return 0
        x, y = self.sent
        return 0x10 | (x >> 4, x & 15, y >> 4, y & 15)[self.state]


class Machine:
    def __init__(self, code, machine, device, turbo=1):
        self.c, self.device, self.turbo, self.base = MPU(), device, turbo, BASE[machine]
        self.c.memory = self
        self.ram = bytearray([0xAA]) * 65536
        self.ram[self.base:self.base + len(code)] = code
        self.reg = {PRA: 0x7F, PRB: 0xFF, DDRA: 0xFF, DDRB: 0}
        self.ram[0x8501:0x8504] = bytes((127, 30, 127))     # maxMouseSpeed, minMouseSpeed, mouseAccel
        self.ram[RIGHT], self.ram[GRAPH], self.idle = 0x80, 0, 0
        self.bad = []

    def now(self):
        return self.idle + self.c.processorCycles / self.turbo

    def __getitem__(self, a):
        if isinstance(a, slice):
            return [self[i] for i in range(*a.indices(65536))]
        r = self.reg
        if a == 0xD012:
            return int(self.now() / 63) % 312 & 0xFF
        if a in (0xD419, 0xD41A):
            return self.device.pots[a - 0xD419]
        if a == PRA:
            return (r[PRA] | ~r[DDRA] & 0xFF) & (self.device.two | 0xE0 | r[DDRA])
        if a == PRB:
            driven = (r[PRB] | ~r[DDRB]) & 0xFF
            return driven & (self.device.lines(self.now()) | 0xE0 | r[DDRB])
        return r[a] if a in r else self.ram[a]

    def __setitem__(self, a, v):
        if a in self.reg:
            self.reg[a] = v
            self.device.strobe(bool((self.reg[PRB] | ~self.reg[DDRB]) & 0x10), self.now())
            return
        if not (0x100 <= a < 0x200 or 2 <= a < 8 or self.base <= a < self.base + 384 or a in (X, X + 1, Y, FLAG, DATA, DIR, RIGHT)):
            self.bad = sorted({*self.bad, hex(a)})
        self.ram[a] = v

    def __len__(self):
        return 65536

    def call(self, entry):
        """The entry's X and how long it took (microseconds)."""
        c = self.c
        c.sp, c.pc, start = 0xFD, self.base + 3 * entry, self.now()
        self.ram[0x1FE:0x200] = b"\xfe\xff"
        for _ in range(200000):
            if c.pc == 0xFFFF:
                break
            c.step()
        else:
            sys.exit("the driver does not come back")
        return c.x, self.now() - start

    def frame(self, n=1):
        for _ in range(n):
            took = self.call(2)[1]
            self.idle += 20000
        return took

    def at(self):
        return self.ram[X] | self.ram[X + 1] << 8, self.ram[Y]

    def put(self, x, y):
        self.ram[X], self.ram[X + 1], self.ram[Y], self.ram[FLAG] = x & 255, x >> 8, y, 0


def common(tag, m, move, button):
    """What every driver does with the left button. BUTTON(held)."""
    button(True)
    m.put(100, 100)
    m.frame()
    check(tag + "the left button", (m.ram[DATA], m.ram[FLAG] & 0x20), (0, 0x20))
    button(False)
    m.frame()
    check(tag + "let go while MainLoop is busy: waits", m.ram[DATA], 0)
    m.ram[FLAG] = 0
    m.frame()
    check(tag + "then let go", (m.ram[DATA], m.ram[FLAG] & 0x20), (0x80, 0x20))
    check(tag + "the ports as before, nothing else written", (m.reg[DDRA], m.reg[DDRB], m.reg[PRA], m.bad), (0xFF, 0, 0x7F, []))


def neos(machine, turbo):
    tag, d = "NEOS %d x%d: " % (machine, turbo), Neos()
    m = Machine(build("neos", machine), machine, d, turbo)
    check(tag + "found", (m.call(0)[0], m.at(), m.ram[DIR]), (0, (8, 8), 0xFF))
    m.idle += 20000
    longest = 0
    for dx, dy, way in ((5, 0, 0), (-5, 0, 4), (0, 7, 2), (0, -7, 6), (100, 100, 1), (-100, -90, 5), (1, -1, 7), (-1, 1, 3), (127, 0, 0), (0, 0, 0xFF)):
        m.put(160, 101)
        d.x, d.y = dx, dy
        longest = max(longest, m.frame())
        check(tag + "moved %d, %d" % (dx, dy), (m.at(), m.ram[DIR]), ((160 + dx, 101 - dy), way))
    m.put(300, 190)
    d.x, d.y = 20, -90
    m.frame()
    check(tag + "past the bottom", m.at(), (320, 200))
    m.put(300, 10)
    d.y = 90
    m.frame()
    check(tag + "past the top", m.at(), (300, 0xFF))
    d.pots = (0xFF, 0xFF)
    m.frame()
    check(tag + "the right button", m.ram[RIGHT] & 0xC0, 0x40)
    d.pots = (0, 0xFF)
    m.frame()
    check(tag + "let go", m.ram[RIGHT] & 0x80, 0x80)

    def left(held):
        d.left = held
    d.x = 9                                     # (while it is held the mouse cannot say so)
    common(tag, m, None, left)
    m = Machine(build("neos", machine), machine, Port(), turbo)
    check(tag + "no mouse there", m.call(0)[0], 13)
    return longest


def joystick(machine, port):
    tag, d = "joystick %d port %d: " % (machine, port), Port()
    m = Machine(build("joystick", machine), machine, d)

    def lines(low):
        setattr(d, "one" if port == 1 else "two", 0x1F & ~low)
    check(tag + "there", m.call(0)[0], 0)
    longest = 0
    for low, sx, sy, way in ((8, 1, 0, 0), (4, -1, 0, 4), (1, 0, -1, 2), (2, 0, 1, 6), (9, 1, -1, 1), (6, -1, 1, 5), (10, 1, 1, 7), (5, -1, -1, 3)):
        m.call(1)
        lines(low)
        m.put(160, 100)
        longest = max(longest, m.frame())
        x, y = m.at()
        step = abs(x - 160) or abs(y - 100)
        check(tag + "lines %d" % low, (x - 160, y - 100, m.ram[DIR], 1 <= step <= 2), (sx * step, sy * step, way, True))
        lines(0)
        m.frame()
        check(tag + "let go", (m.at(), m.ram[DIR]), ((x, y), 0xFF))
    lines(8)
    m.put(0, 100)
    m.frame(50)
    x = m.at()[0]
    check(tag + "faster: a second", 120 <= x <= 200, True)
    m.frame(10)
    check(tag + "at most 4 dots", 38 <= m.at()[0] - x <= 40, True)
    if machine == 128:
        x = m.at()[0]
        m.ram[GRAPH] = 0x80
        m.frame(10)
        check(tag + "80 columns: twice as far", 76 <= m.at()[0] - x <= 80, True)
        m.ram[GRAPH] = 0
    m.ram[0x8501:0x8504] = bytes(3)
    x = m.at()[0]
    m.frame(5)
    check(tag + "a program's speeds of 0: a dot each time", m.at()[0] - x, 5)
    lines(0)
    m.frame()
    common(tag, m, None, lambda held: lines(0x10 if held else 0))
    return longest


def mouse1351(machine):
    tag, d = "1351 %d: " % machine, Port()
    d.pots = (0x40, 0x40)
    m = Machine(build("mouse1351", machine), machine, d)
    m.call(0)
    m.put(100, 100)
    d.pots = (0x40 + 10, 0x40 + 20)
    took = m.frame()
    check(tag + "moved", (m.at(), m.ram[DIR]), ((105, 90), 1))
    d.one = 0x1E
    m.frame()
    check(tag + "the right button", m.ram[RIGHT] & 0xC0, 0x40)
    d.one = 0x1F
    m.frame()
    common(tag, m, None, lambda held: setattr(d, "one", 0x0F if held else 0x1F))
    return took


for machine in (64, 128):
    print("%d: at most, in microseconds at 1 MHz: 1351 %d, NEOS %d, joystick %d" % (
        machine, mouse1351(machine), neos(machine, 1), max(joystick(machine, 1), joystick(machine, 2))))
    neos(machine, 2 if machine == 128 else 48)
print("%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
