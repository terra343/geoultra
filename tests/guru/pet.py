#!/usr/bin/env python3
"""GUru's PETSCII screen and telnet (src/guru/pet.s, telnet.s) on a 6502 emulator,
against the same in Python, written from the rules in docs/design/GURU.md: small
cases with what they must show, and streams of random bytes. What the program says it
changed must also give the same picture when only that is drawn.
Usage: tests/guru/pet.py
"""
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gulliver"))
from sim import ROOT, Sim  # noqa: E402

COLS, ROWS, STRIDE = 40, 25, 80
COLOURS = bytes.fromhex("90051c9f9c1e1f9e819596979899 9a9b".replace(" ", ""))


def screen_code(b):
    if b == 0xFF:
        return 0x5E
    return {1: b, 2: b - 0x40, 3: b - 0x20, 5: b - 0x40, 6: b - 0x80, 7: b - 0x80}[b >> 5]


class Pet:
    def __init__(self):
        self.colour, self.reverse, self.lower, self.bells = 14, False, False, 0
        self.clear()

    def blank(self):
        return [(0x20, self.colour) for _ in range(COLS)]

    def clear(self):
        self.rows, self.x, self.y = [self.blank() for _ in range(ROWS)], 0, 0

    def down(self):
        if self.y == ROWS - 1:
            self.rows = self.rows[1:] + [self.blank()]
        else:
            self.y += 1

    def left(self):
        if self.x:
            self.x -= 1
        elif self.y:
            self.x, self.y = COLS - 1, self.y - 1

    def right(self):
        self.x += 1
        if self.x == COLS:
            self.x = 0
            self.down()

    def byte(self, b):
        if 0x20 <= b < 0x80 or b >= 0xA0:
            self.rows[self.y][self.x] = (screen_code(b) | 0x80 * self.reverse, self.colour)
            self.right()
        elif b in COLOURS:
            self.colour = COLOURS.index(b)
        elif b in (0x0D, 0x8D):
            self.x, self.reverse = 0, False
            self.down()
        elif b == 0x11:
            self.down()
        elif b == 0x91:
            self.y = max(0, self.y - 1)
        elif b == 0x1D:
            self.right()
        elif b == 0x9D:
            self.left()
        elif b == 0x13:
            self.x = self.y = 0
        elif b == 0x93:
            self.clear()
        elif b in (0x12, 0x92):
            self.reverse = b == 0x12
        elif b in (0x0E, 0x8E):
            self.lower = b == 0x0E
        elif b == 0x07:
            self.bells += 1
        elif b == 0x14:
            row = self.rows[self.y]
            if self.x:
                self.x -= 1
                del row[self.x]
                row.append((0x20, self.colour))
            elif self.y:
                self.left()
                self.rows[self.y][self.x] = (0x20, self.colour)
        elif b == 0x94:
            row = self.rows[self.y]
            if row[-1][0] == 0x20:
                row.pop()
                row.insert(self.x, (0x20, self.colour))

    def state(self):
        return self.rows, self.x, self.y, self.colour, self.reverse, self.lower, self.bells


def telnet(data):
    """What a board's bytes are without telnet's: (the letters, the answers)."""
    out, answers, n = bytearray(), bytearray(), 0
    while n < len(data):
        b, after = data[n], data[n + 1:n + 3]
        if b != 255 or not after:
            if b != 255:
                out.append(b)
            n += 1
        elif after[0] == 255:
            out.append(255)
            n += 2
        elif after[0] == 250:
            end = n + 2
            while end < len(data) and not (data[end] == 255 and data[end + 1:end + 2] == b"\xF0"):
                end += 2 if data[end] == 255 else 1
            n = end + 2
        elif after[0] >= 251:
            if len(after) == 2 and after[0] in (251, 253):
                answers += bytes([255, (505 if after[1] else 504) - after[0], after[1]])
            n += 3
        elif after[0] > 240:
            n += 2
        else:
            out += data[n:n + 2]
            n += 2
    return bytes(out), bytes(answers)


class Guru:
    def __init__(self):
        self.sim = Sim("pet", ["pet"], dict.fromkeys(("CellOut", "ScrollOut", "ClearOut", "CaseOut", "BellOut", "RowGone", "PageGone")), [
            "PetInit", "PetCols", "PetByte", "chars", "colours", "curX", "curY", "colour", "reverse", "lower", "rowAt", "cp"],
            os.path.join(ROOT, "src", "guru"))

    def run(self, data):
        sim, m, lbl = self.sim, self.sim.m, self.sim.lbl
        shown, bells = [None], [0]

        def spoil(c):
            c.a = c.x = c.y = 0xEE

        def cell(c):
            y, x = m[lbl["curY"]], c.y
            n = m[lbl["rowAt"] + y] * STRIDE + x
            shown[0][y][x] = (m[lbl["chars"] + n], m[lbl["colours"] + n])
            spoil(c)

        def scroll(c):
            shown[0] = shown[0][1:] + [[(0x20, m[lbl["colour"]])] * COLS]
            spoil(c)

        def clear(c):
            shown[0] = [[(0x20, m[lbl["colour"]])] * COLS for _ in range(ROWS)]
            spoil(c)

        def bell(c):
            bells[0] += 1
            spoil(c)
        sim.fresh()
        m = sim.m

        def gone(c):                            # (log.s reads the tables with PetRow)
            spoil(c)
            m[lbl["cp"]:lbl["cp"] + 4] = [0xEE, 0x03] * 2
        sim.hooks = dict(zip(sim.hooks, (cell, scroll, clear, spoil, bell, gone, gone)))
        sim.call("PetCols", COLS)
        sim.call("PetInit")
        most = 0
        for b in data:
            at = sim.c.processorCycles
            sim.call("PetByte", b)
            most = max(most, sim.c.processorCycles - at)
        n = [lbl["chars"], lbl["colours"]]
        rows = [[(m[n[0] + y * STRIDE + x], m[n[1] + y * STRIDE + x]) for x in range(COLS)] for y in m[lbl["rowAt"]:lbl["rowAt"] + ROWS]]
        return (rows, m[lbl["curX"]], m[lbl["curY"]], m[lbl["colour"]], m[lbl["reverse"]] == 0x80,
                m[lbl["lower"]] == 0x80, bells[0]), [list(r) for r in shown[0]], most


def text(rows):
    """The screen as letters, its empty rows and ends left out."""
    out = ["".join(chr(c | 0x40) if c & 0x7F < 0x20 else chr(c & 0x7F) for c, _k in r).rstrip() for r in rows]
    while out and not out[-1]:
        out.pop()
    return out


def main():
    global COLS
    ok = bad = 0

    def check(title, got, want):
        nonlocal ok, bad
        ok, bad = ok + (got == want), bad + (got != want)
        if got != want:
            print("FAIL %s: %r, expected %r" % (title, got, want))
    guru = Guru()
    cases = [
        (b"HELLO\rYOU", ["HELLO", "YOU"], (3, 1)), (b"A" * 41, ["A" * 40, "A"], (1, 1)),
        (b"ABC\x14D", ["ABD"], (3, 0)), (b"ABC\x9D\x9D\x14", ["BC"], (0, 0)), (b"ABC\x9D\x9D\x94X", ["AXBC"], (2, 0)),
        (b"A\r\x14B", ["A" + " " * 38 + "B"], (0, 1)), (b"AB\x13C", ["CB"], (1, 0)), (b"AB\x93C", ["C"], (1, 0)),
        (b"\x11\x11\x1DX\x91Y", ["", "  Y", " X"], (3, 1)), (b"\x91\x9DX", ["X"], (1, 0)),
        (b"".join(b"%d\r" % n for n in range(26)), [str(n) for n in range(2, 26)], (0, 24)),
    ]
    slowest = 0
    for data, want, cursor in cases:
        (rows, x, y, *_), _shown, _most = guru.run(data)
        check("%r" % data[:30], (text(rows), (x, y)), (want, cursor))
    for n in range(450):
        COLS = 40 if n < 300 else 80
        rnd = random.Random(n)
        some = bytes(rnd.randrange(256) for _ in range(12))
        data = bytes(rnd.choice(some) if rnd.random() < 0.4 else rnd.randrange(256) for _ in range(rnd.randrange(3000)))
        model = Pet()
        for b in data:
            model.byte(b)
        state, shown, most = guru.run(data)
        slowest = max(slowest, most)
        check("random %d" % n, list(state) == list(model.state()), True)
        check("random %d, only the changes drawn" % n, shown == state[0], True)
    tel = Sim("telnet", ["telnet"], dict.fromkeys(("TelOut", "TelReply")), ["TelInit", "TelByte", "mute"], os.path.join(ROOT, "src", "guru"))
    for n in range(-6, 300):
        rnd = random.Random(n)
        data = [b"a\xFFb", b"\xFF\xFB\x01x", b"\xFF\xFD\x18\xFF\xFC\x05y", b"\xFF\xFA\x18\x01\xFF\xFF\xFF\xF0z", b"\xFF\xFFq", b"\xFF\xFB\x00\xFF\xFD\x00r"][n + 6] if n < 0 else bytes(
            rnd.choice((255, 255, 250, 251, 253, 254, 240, 241, 13, 65, rnd.randrange(256))) for _ in range(rnd.randrange(200)))
        out, answers = bytearray(), bytearray()

        def letter(c):
            out.append(c.a)
            c.a = c.x = c.y = 0xEE

        def answer(c):
            answers.extend((255, c.a, c.x))
            c.a = c.x = c.y = 0xEE
        tel.fresh()
        tel.hooks = dict(zip(tel.hooks, (letter, answer)))
        want = telnet(data)
        for mute in (0, 0x80):              # (what is refused is said, or is not)
            out.clear(), answers.clear()
            tel.m[tel.lbl["mute"]] = mute
            tel.call("TelInit")
            for b in data:
                tel.call("TelByte", b)
            said = b"".join(want[1][i:i + 3] for i in range(0, len(want[1]), 3) if not mute or want[1][i + 1] in (251, 253))
            check("telnet %r, mute %d" % (data[:20], mute), (bytes(out), bytes(answers)), (want[0], said))
    print("%d passed, %d failed; the slowest byte %d cycles, without drawing" % (ok, bad, slowest))
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
