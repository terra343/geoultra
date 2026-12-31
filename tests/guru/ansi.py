#!/usr/bin/env python3
"""GUru's ANSI screen (src/guru/ansi.s with pet.s's tables) on a 6502 emulator, against the
same in Python, written from the rules in docs/design/GURU.md: small cases, and streams of
text and sequences by chance, whole and damaged. What the program says it changed must give
the same picture when only that is drawn.
Usage: tests/guru/ansi.py
"""
import os
import random
import re
import subprocess
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gulliver"))
from sim import ROOT, Sim  # noqa: E402

COLS, ROWS = 80, 25
PAPERS = 0, 2, 5, 9, 6, 4, 14, 15, 12, 10, 13, 7, 14, 10, 3, 1      # the VIC's, for ANSI's


def on320(left, right, glyphs):
    """Two letters, (character, ink << 4 | paper) each, in a cell of 8 x 8: its eight bytes and its colours.
    A blank shows only its paper, a full block only its ink."""
    def shows(c, k):
        return (k & 15,) * 2 if c in (0, 32, 255) else (k >> 4,) * 2 if c == 0xDB else (k >> 4, k & 15)
    a, b = shows(*left), shows(*right)
    one = [len(set(k)) == 1 for k in (a, b)]
    ink, paper = a if a == b or not one[0] else (b[0], a[0]) if one[1] else b
    half = []
    for (c, _k), k, single in zip((left, right), (a, b), one):
        if a == b:
            half.append(glyphs[c])
        elif single:
            half.append([15 if k[0] == ink else 0] * 8)
        else:
            turn = k != (ink, paper) and (k[0] == paper or k[1] == ink)
            half.append([g ^ 15 * turn for g in glyphs[c]])
    return [x << 4 | y for x, y in zip(*half)], PAPERS[ink] << 4 | PAPERS[paper]


def drawn(check):
    """draw48.s: rows by chance, whole and in part."""
    sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
    import mkcp437
    out = os.path.join(ROOT, "build", "gulliver", "ansi48")
    os.makedirs(out, exist_ok=True)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "mkcp437.py"), os.path.join(out, "cp437.s")], check=True)
    with open(os.path.join(out, "room.s"), "w") as f:
        f.write("        .export font\n        .exportzp bp, vp\nfont = $7000\nbp = $E2\nvp = $E4\n")
    sim = Sim("ansi48", ["pet", "draw48", os.path.join(out, "cp437"), os.path.join(out, "room")], dict.fromkeys((
        "CellOut", "ScrollOut", "ClearOut", "CaseOut", "BellOut", "RowGone", "PageGone", "AnswerOut"), lambda c: None),
        ["PetCols", "PetRow", "PetInit", "Font48", "Row48", "chars", "colours"], os.path.join(ROOT, "src", "guru"))
    lbl, m, glyphs, rnd = sim.lbl, sim.m, mkcp437.narrow(), random.Random(48)
    sim.call("PetCols", COLS)
    sim.call("PetInit")
    sim.call("Font48")
    most = 0
    for n in range(300):
        few = [rnd.randrange(256) for _ in range(rnd.choice((1, 2, 3, 80)))]
        row = [(rnd.choice((32, 0xDB, rnd.randrange(256))), rnd.choice(few)) for _ in range(COLS)]
        m[lbl["chars"]:lbl["chars"] + COLS] = [c for c, _k in row]
        m[lbl["colours"]:lbl["colours"] + COLS] = [k for _c, k in row]
        first, last = (0, 79) if n % 2 else sorted((rnd.randrange(80), rnd.randrange(80)))
        m[0xA000:0xA140], m[0x8C00:0x8C28] = [0xEE] * 320, [0xEE] * 40
        sim.call("PetRow", x=0)
        m[0xE2:0xE6] = [0, 0xA0, 0, 0x8C]
        at = sim.c.processorCycles
        sim.call("Row48", first, y=last)
        most = max(most, sim.c.processorCycles - at)
        want = [on320(row[2 * x], row[2 * x + 1], glyphs) if first // 2 <= x <= last // 2 else ([0xEE] * 8, 0xEE) for x in range(40)]
        check("a row of 4 x 8 by chance %d" % n, [(list(m[0xA000 + 8 * x:0xA008 + 8 * x]), m[0x8C00 + x]) for x in range(40)], want)
    print("a row of 80 letters on 320 dots: at most %d cycles" % most)


class Ansi:
    """A screen of 80 x 25 with ANSI's codes; colours as (ink, paper), 0-15."""
    def __init__(self):
        self.sgr0()
        self.saved, self.bells, self.answers, self.pending = (0, 0), 0, b"", b""
        self.gone = []                          # the rows that went up off the screen
        self.clear()

    def sgr0(self):
        self.ink, self.paper, self.bold, self.turned = 7, 0, False, False

    @property
    def colour(self):
        ink = self.ink | 8 * self.bold
        return (self.paper | ink & 8, ink & 7) if self.turned else (ink, self.paper)

    def blank(self, n=COLS):
        return [(0x20,) + self.colour for _ in range(n)]

    def clear(self):
        self.rows, self.x, self.y = [self.blank() for _ in range(ROWS)], 0, 0

    def up(self):
        self.gone.append(self.rows.pop(0))
        self.rows.append(self.blank())

    def down(self):
        if self.y == ROWS - 1:
            self.up()
        else:
            self.y += 1

    def feed(self, data):
        for b in data:
            self.byte(b)

    def byte(self, b):
        if not self.pending:
            if b == 27:
                self.pending = b"\x1b"
            elif b == 13:
                self.x = 0
            elif b == 10:
                self.down()
            elif b == 8:
                self.x = max(0, self.x - 1)
            elif b == 9:
                self.x = min(COLS - 1, (self.x // 8 + 1) * 8)
            elif b == 12:
                self.clear()
            elif b == 7:
                self.bells += 1
            elif b:
                self.rows[self.y][self.x] = (b,) + self.colour
                self.x += 1
                if self.x == COLS:
                    self.x = 0
                    self.down()
        elif self.pending == b"\x1b":
            self.pending = b"\x1b[" if b == ord("[") else b""
        elif b == 27:
            self.pending = b"\x1b"
        elif 0x20 <= b < 0x40:
            self.pending += bytes([b])
        elif b >= 0x40:
            inside, self.pending = self.pending[2:], b""
            if re.fullmatch(rb"[0-9;]*", inside):
                numbers = []
                for p in inside.split(b";")[:16]:
                    v = 0
                    for c in p:                 # (255 at most, and it stays there)
                        v = min(255, 10 * v + c - 48) if v < 26 else 255
                    numbers.append(v)
                self.do(chr(b), numbers)

    def erase(self, y, a, b):
        self.rows[y][a:b] = self.blank(b - a)

    def do(self, what, p):
        n, first = max(1, p[0]), p[0]
        row = self.rows[self.y]
        if what in "AF":
            self.y = max(0, self.y - n)
            self.x = 0 if what == "F" else self.x
        elif what in "BE":
            self.y = min(ROWS - 1, self.y + n)
            self.x = 0 if what == "E" else self.x
        elif what == "C":
            self.x = min(COLS - 1, self.x + n)
        elif what == "D":
            self.x = max(0, self.x - n)
        elif what == "G":
            self.x = min(COLS, n) - 1
        elif what == "d":
            self.y = min(ROWS, n) - 1
        elif what in "Hf":
            self.y, self.x = min(ROWS, n) - 1, min(COLS, max(1, (p + [1])[1])) - 1
        elif what == "J" and first < 3:
            if first == 2:
                self.clear()
            elif first:
                self.erase(self.y, 0, self.x + 1)
                for y in range(self.y):
                    self.erase(y, 0, COLS)
            else:
                self.erase(self.y, self.x, COLS)
                for y in range(self.y + 1, ROWS):
                    self.erase(y, 0, COLS)
        elif what == "K" and first < 3:
            self.erase(self.y, *((self.x, COLS), (0, self.x + 1), (0, COLS))[first])
        elif what == "X":
            self.erase(self.y, self.x, min(COLS, self.x + n))
        elif what == "P":
            self.rows[self.y] = (row[:self.x] + row[self.x + n:] + self.blank())[:COLS] if self.x + n < COLS else row[:self.x] + self.blank(COLS - self.x)
        elif what == "@":
            self.rows[self.y] = (row[:self.x] + self.blank(min(n, COLS)) + row[self.x:])[:COLS]
        elif what == "S":
            for _ in range(min(n, ROWS)):
                self.up()
        elif what == "M":
            self.x = 0
            for _ in range(min(n, ROWS)):
                del self.rows[self.y]
                self.rows.append(self.blank())
        elif what == "L":
            self.x = 0
            for _ in range(min(n, ROWS)):
                self.rows.insert(self.y, self.blank())
                self.rows.pop()
        elif what == "s":
            self.saved = self.x, self.y
        elif what == "u":
            self.x, self.y = self.saved
        elif what == "n" and first == 5:
            self.answers += b"\x1b[0n"
        elif what == "n" and first == 6:
            self.answers += b"\x1b[%d;%dR" % (self.y + 1, self.x + 1)
        elif what == "m":
            self.colours(p)

    def colours(self, p):
        i = 0
        while i < len(p):
            c = p[i]
            if c == 0:
                self.sgr0()
            elif c in (1, 2, 22):
                self.bold = c == 1
            elif c in (7, 27):
                self.turned = c == 7
            elif 30 <= c < 38:
                self.ink = c - 30
            elif c == 39:
                self.ink = 7
            elif 40 <= c < 48:
                self.paper = c - 40
            elif c == 49:
                self.paper = 0
            elif 90 <= c < 98:
                self.ink = c - 82
            elif 100 <= c < 108:
                self.paper = c - 92
            elif c in (38, 48):
                rest = (p + [0] * 16)[i + 1:16]
                if rest[:1] == [5] and len(rest) > 1:
                    to = self.of256(rest[1])
                    i += 2
                elif rest[:1] == [2] and len(rest) > 3:
                    r, g, b = rest[1:4]
                    to = (r >= 96) + 2 * (g >= 96) + 4 * (b >= 96) + 8 * (max(r | g | b, 0) >= 192)
                    i += 4
                else:
                    return
                if c == 38:
                    self.ink = to
                else:
                    self.paper = to
            i += 1

    @staticmethod
    def of256(n):
        if n < 16:
            return n
        if n >= 232:
            return 0 if n < 238 else 8 if n < 244 else 7 if n < 252 else 15
        r, g, b = (n - 16) // 36, (n - 16) // 6 % 6, (n - 16) % 6
        return (r >= 2) + 2 * (g >= 2) + 4 * (b >= 2) + 8 * (max(r, g, b) >= 4)

    def state(self):
        return ([[(c, i << 4 | p) for c, i, p in r] for r in self.rows], self.x, self.y, self.colour[0] << 4 | self.colour[1],
                self.bells, self.answers)


class Guru:
    def __init__(self):
        self.sim = Sim("ansi", ["pet", "ansi"], dict.fromkeys(("CellOut", "ScrollOut", "ClearOut", "CaseOut", "BellOut", "RowGone", "PageGone", "AnswerOut")), [
            "PetCols", "AnsiInit", "AnsiByte", "chars", "colours", "curX", "curY", "colour", "rowAt", "cp"], os.path.join(ROOT, "src", "guru"))

    def run(self, data):
        sim, lbl = self.sim, self.sim.lbl
        sim.fresh()
        m = sim.m
        left, right = [255] * ROWS, [0] * ROWS          # as draw.s: from the first to the last cell of a row
        shown, bells, answers, gone, screen = [None], [0], bytearray(), [], lambda: [
            [(m[lbl["chars"] + r * 80 + x], m[lbl["colours"] + r * 80 + x]) for x in range(COLS)] for r in m[lbl["rowAt"]:lbl["rowAt"] + ROWS]]

        def spoil(c):
            c.a = c.x = c.y = 0xEE

        def cell(c):
            y = m[lbl["curY"]]
            left[y], right[y] = min(left[y], c.y), max(right[y], c.y)
            spoil(c)

        def scroll(c):
            left[:], right[:] = left[1:] + [0], right[1:] + [COLS - 1]
            shown[0] = shown[0][1:] + [[(0, 0)] * COLS]
            spoil(c)

        def clear(c):
            left[:], right[:] = [0] * ROWS, [COLS - 1] * ROWS
            shown[0] = [[(0, 0)] * COLS for _ in range(ROWS)]
            spoil(c)

        def bell(c):
            bells[0] += 1
            spoil(c)

        def off(c):
            if shown[0]:
                r = m[lbl["rowAt"]]
                gone.append([m[lbl["chars"] + r * 80 + x] for x in range(COLS)])
            spoil(c)
            m[lbl["cp"]:lbl["cp"] + 4] = [0xEE, 0x03] * 2

        def page(c):
            spoil(c)
            m[lbl["cp"]:lbl["cp"] + 4] = [0xEE, 0x03] * 2

        def answer(c):
            answers.append(c.a)
            spoil(c)
        sim.hooks = dict(zip(sim.hooks, (cell, scroll, clear, spoil, bell, off, page, answer)))
        sim.call("PetCols", COLS)
        sim.call("AnsiInit")
        most = 0
        for b in data:
            at = sim.c.processorCycles
            sim.call("AnsiByte", b)
            most = max(most, sim.c.processorCycles - at)
        now = screen()
        for y in range(ROWS):
            for x in range(left[y], right[y] + 1):
                shown[0][y][x] = now[y][x]
        return (now, m[lbl["curX"]], m[lbl["curY"]], m[lbl["colour"]], bells[0], bytes(answers)), shown[0], gone, most


def some(rnd, n):
    """A stream: text, sequences whole and damaged, control codes."""
    out = b""
    while len(out) < n:
        kind = rnd.random()
        if kind < 0.35:
            out += bytes(rnd.randrange(32, 256) for _ in range(rnd.randrange(1, 60)))
        elif kind < 0.45:
            out += bytes([rnd.choice((13, 10, 8, 9, 7, 0, 1, 27, 14, 31, rnd.randrange(32), 12 if rnd.random() < 0.1 else 10))])
        elif kind < 0.55:
            out += b"\r\n" * rnd.randrange(1, 4)
        elif kind < 0.75:
            out += b"\x1b[" + b";".join(rnd.choice((b"", b"0", b"1", b"7", b"22", b"%d" % rnd.randrange(30, 50), b"%d" % rnd.randrange(90, 110),
                                                  b"38;5;%d" % rnd.randrange(256), b"48;2;%d;%d;%d" % tuple(rnd.randrange(256) for _ in range(3)),
                                                  b"%d" % rnd.randrange(300))) for _ in range(rnd.randrange(1, 9))) + b"m"
        elif kind < 0.97:
            what = rnd.choice(b"ABCDEFGHfdKXP@LMSsun" + b"Hf" * 4 + (b"J" if rnd.random() < 0.3 else b"C"))
            out += b"\x1b[" + rnd.choice((b"", b"0", b"1", b"2", b"5", b"6", b"%d" % rnd.randrange(30), b"%d;%d" % (rnd.randrange(30), rnd.randrange(90)),
                                          b"%d" % rnd.randrange(1000))) + bytes([what])
        else:
            out += b"\x1b[" + bytes(rnd.choice(b"0123456789;;?=> !xz\x1b") for _ in range(rnd.randrange(30)))
    return out


def main():
    ok = bad = 0

    def check(title, got, want):
        nonlocal ok, bad
        ok, bad = ok + (got == want), bad + (got != want)
        if got != want and bad < 12:
            print("FAIL %s: %r, expected %r" % (title, got, want))
    guru = Guru()

    def text(rows):
        out = [bytes(c for c, _k in r).decode("cp437").rstrip() for r in rows]
        while out and not out[-1]:
            out.pop()
        return out
    cases = [
        (b"Hello\r\nyou", ["Hello", "you"], (3, 1), 0x70), (b"A" * 81, ["A" * 80, "A"], (1, 1), 0x70), (b"\x1b[3;5HX", ["", "", "    X"], (5, 2), 0x70),
        (b"\x1b[1;33;44mX\x1b[0m", ["X"], (1, 0), 0x70), (b"\x1b[1;33;44m", [], (0, 0), 0xB4), (b"\x1b[7m", [], (0, 0), 0x07),
        (b"abc\x1b[2D\x1b[KX", ["aX"], (2, 0), 0x70), (b"abcdef\x1b[1;2H\x1b[2P", ["adef"], (1, 0), 0x70), (b"abc\x1b[1;2H\x1b[2@", ["a  bc"], (1, 0), 0x70),
        (b"a\r\nb\r\nc\x1b[2;1H\x1b[M", ["a", "c"], (0, 1), 0x70), (b"a\r\nb\x1b[1;1H\x1b[L", ["", "a", "b"], (0, 0), 0x70),
        (b"a\tb\x08c", ["a       c"], (9, 0), 0x70), (b"x\x1b[2Jy", ["y"], (1, 0), 0x70), (b"\x1b[?7hz\x1b(Bq", ["zBq"], (3, 0), 0x70),
        (b"\x1b[91m\x1b[38;5;196m\x1b[48;2;0;0;170m", [], (0, 0), 0x94),
        (b"".join(b"%d\r\n" % n for n in range(26)), [str(n) for n in range(2, 26)], (0, 24), 0x70),
    ]
    for data, want, cursor, colour in cases:
        (rows, x, y, k, *_), _shown, _gone, _most = guru.run(data)
        check("%r" % data[:30], (text(rows), (x, y), k), (want, cursor, colour))
    check("its answers", guru.run(b"\x1b[12;34H\x1b[6n\x1b[5n")[0][-1], b"\x1b[12;34R\x1b[0n")
    drawn(check)
    slowest = 0
    for n in range(int(sys.argv[1]) if sys.argv[1:] else 300):
        rnd = random.Random(n)
        data = some(rnd, rnd.randrange(2500))
        model = Ansi()
        model.feed(data)
        state, shown, gone, most = guru.run(data)
        slowest = max(slowest, most)
        want = model.state()
        same = [a == b for a, b in zip(state, want)]
        if not all(same) and bad < 3:           # where they part
            for size in range(1, len(data) + 1):
                m2 = Ansi()
                m2.feed(data[:size])
                if guru.run(data[:size])[0] != m2.state():
                    print("  after %r" % data[max(0, size - 24):size], guru.run(data[:size])[0][1:], m2.state()[1:])
                    break
        check("by chance %d" % n, same, [True] * 6)
        check("by chance %d, only the changes drawn" % n, shown == state[0], True)
        check("by chance %d, the rows that went up" % n, gone == [[c for c, _i, _p in r] for r in model.gone], True)
    print("%d passed, %d failed; the slowest byte %d cycles, without drawing" % (ok, bad, slowest))
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
