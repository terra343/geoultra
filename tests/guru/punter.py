#!/usr/bin/env python3
"""GUru's Punter C1 (src/guru/punter.s) on a 6502 emulator, against a sender written here from
Steve Punter's text and Michael Steil's (the names are in punter.s): other block sizes, a slow line,
damaged blocks, lost words, telnet's doubled 255 or not, and what ends it. Usage: tests/guru/punter.py
"""
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gulliver"))
from sim import ROOT, Sim  # noqa: E402

TURN = 1 / 3


def block(body, following, number):
    rest = bytes([following]) + number.to_bytes(2, "little") + body
    cyclic = 0
    for b in rest:
        cyclic ^= b
        cyclic = (cyclic << 1 | cyclic >> 15) & 0xFFFF
    return (sum(rest) & 0xFFFF).to_bytes(2, "little") + cyclic.to_bytes(2, "little") + rest


class Sender:
    """The board. give(byte) and turn(seconds): what GUru sent, and the time that went by; `line`: what
    it has sent. SIZE: a block's, its header in it. OLD: as Punter's own program, deaf for a second
    after each S/B of the end. EMPTY: the kind's transmission starts with an empty block, as in his text.
    DAMAGE(number, tries, block); LOSE: a word is not sent when it says so."""
    def __init__(self, data, size=255, telnet=False, old=True, empty=False, damage=lambda n, t, b: b, lose=lambda w: False, after=b"\rMore? ", farewells=3):
        self.data, self.size, self.telnet, self.old, self.damage, self.lose = data, size, telnet, old, damage, lose
        self.after, self.farewells = after, farewells
        self.line, self.heard, self.clock, self.deaf, self.loops = bytearray(), b"", 0.0, 0.0, 0
        self.stopped = self.done = False
        self.log = []
        kind = block(b"\x01", 0, 0xFFFF)
        self.files = [[block(b"", 8, 0), kind] if empty else [kind]]
        parts = [data[i:i + size - 7] for i in range(0, len(data), size - 7)]
        sizes = [len(p) + 7 for p in parts] + [0]
        self.files.append([block(b"", sizes[0], 0)] + [block(p, sizes[n + 1], 0xFFFF if n == len(parts) - 1 else n + 1) for n, p in enumerate(parts)])
        self.at = self.tries = 0
        self.state = "verdict"
        self.say("GOO")

    def out(self, data):
        self.line += data.replace(b"\xff", b"\xff\xff") if self.telnet else data

    def say(self, word):
        self.word, self.wait = word, 0.55
        if not self.lose(word):
            self.out(word.encode())

    def give(self, b):
        if self.stopped or self.done or self.deaf > 0:
            return
        self.heard = (self.heard + bytes([b]))[-3:]
        word = self.heard.decode("latin1")
        if word not in ("GOO", "BAD", "S/B", "SYN"):
            return
        self.log.append(word)
        if self.state in ("verdict", "ready") and word in ("GOO", "BAD"):
            if self.state == "verdict" and word == "GOO" and self.sent:
                self.at, self.tries = self.at + 1, 0
            elif self.state == "verdict" and self.sent:
                self.tries += 1
            self.sent = False
            self.state, self.loops = "ready", 0
            self.say("ACK")
        elif self.state == "ready" and word == "S/B":
            self.loops = 0
            if self.at == len(self.files[0]):
                self.state = "syn"
                self.say("SYN")
            else:
                self.state, self.sent, self.wait = "verdict", True, 1e9
                self.out(self.damage(self.at, self.tries, self.files[0][self.at]) if len(self.files) == 1 else self.files[0][self.at])
        elif self.state == "syn" and word == "SYN":
            self.state, self.left = "end", self.farewells
            self.farewell()
        self.heard = b"" if self.state != "end" else self.heard

    sent = False

    def farewell(self):
        self.out(b"S/B")
        self.left -= 1
        self.deaf = 1.0 if self.old else 0.0
        if not self.old:
            self.left = 0
            self.next()

    def next(self):
        self.files.pop(0)
        self.at = self.tries = 0
        self.heard = b""
        if self.files:
            self.state, self.wait, self.sent = "verdict", 1e9, False
        else:
            self.done = True
            self.line += self.after

    def turn(self, seconds):
        if self.stopped or self.done:
            return
        if self.deaf > 0:
            self.deaf -= seconds
            if self.deaf <= 0:
                self.farewell() if self.left else self.next()
            return
        self.wait -= seconds
        if self.wait <= 0:
            self.loops += 1
            if self.loops > 12:
                self.stopped = True
                self.line += b"\rNo answer.\r"
            else:
                self.say(self.word)


def main():
    ok = bad = 0

    def check(title, got, want):
        nonlocal ok, bad
        ok, bad = ok + (got == want), bad + (got != want)
        if got != want:
            print("FAIL", title, repr(got)[:300], "expected", repr(want)[:300])
    out = os.path.join(ROOT, "build", "gulliver", "punter")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "room.s"), "w") as f:
        f.write("        .exportzp pl, nm\npl = $DC\nnm = $DE\n")
    names = "AskPlace FileEngine TcpPut Note NoteText BoardsLoad CursorOff TelOut TelReply".split()
    sim = Sim("punter", ["punter", "xmodem", "telnet", os.path.join(out, "room")], dict.fromkeys(names),
              ["PStart", "XByte", "XTurn", "XStop", "XGone", "xfer", "xraw", "spoken", "TelInit", "TelByte"], os.path.join(ROOT, "src", "guru"))
    lbl, m = sim.lbl, None
    slowest = 0

    def run(sender, spoken=0, late=0, stop=None, late_stop=False, gone=None, full=None, before=b"", hold=False):
        """LATE: turns between a side's word and the other's hearing it. HOLD: hung up at the end's SYN."""
        nonlocal m, slowest
        sim.fresh()
        m = sim.m
        m[0xC184], m[0xC148] = 0x60, 0x60
        files, notes, sent, shown, pending = {}, [], bytearray(), bytearray(), []

        def spoil(c):
            c.a = c.x = c.y = 0xEE

        def ask(c):
            spoil(c)
            c.p &= ~1

        def engine(c):
            f, args = c.a, (m[4] + 256 * m[5], m[6] + 256 * m[7])
            spoil(c)
            c.x = 0
            if f == 13:
                files[1] = bytearray()
                c.a = 1
            elif f == 15:
                if full and len(files[1]) + args[1] > full:
                    c.x = 3
                files[1] += bytes(m[args[0]:args[0] + args[1]])
            elif f == 4:
                files["closed"] = files.get("closed", 0) + 1
            elif f == 7:
                files["deleted"] = True
            m[4:12] = [0xEE] * 8

        def put(c):
            sent.append(c.a)
            spoil(c)

        def note(c):
            a = c.a + 256 * c.y
            notes.append(bytes(m[a:m.index(0, a)]).decode())
            spoil(c)

        def letter(c):
            (pending if m[lbl["xfer"]] else shown).append(c.a)
            spoil(c)
        sim.hooks = dict(zip(sim.hooks, (ask, engine, put, note, spoil, spoil, spoil, letter, spoil)))
        sim.call("TelInit")
        m[lbl["spoken"]], m[lbl["xfer"]] = spoken, 0
        sim.call("PStart")
        there, here = [], [(0, before)]                 # (on their way: when they come, what)
        turns = 0

        def bytes_in(data):
            nonlocal slowest
            for b in data:
                if not m[lbl["xfer"]]:
                    shown.append(b)
                    continue
                at = sim.c.processorCycles
                if m[lbl["xraw"]]:
                    sim.call("XByte", b)
                else:
                    sim.call("TelByte", b)
                    while pending:
                        c = pending.pop(0)
                        if m[lbl["xfer"]]:
                            sim.call("XByte", c)
                        else:
                            shown.append(c)
                slowest = max(slowest, sim.c.processorCycles - at)
        while turns < 9000 and (m[lbl["xfer"]] or turns < 3 or not (sender.done or sender.stopped) and turns < 400):
            moved = True
            while moved:
                moved = False
                if sent:
                    there.append((turns + late, bytes(sent)))
                    sent.clear()
                while there and there[0][0] <= turns:
                    for b in there.pop(0)[1]:
                        sender.give(b)
                    moved = True
                if sender.line:
                    here.append((turns + late, bytes(sender.line)))
                    sender.line.clear()
                while here and here[0][0] <= turns:
                    bytes_in(here.pop(0)[1])
                    moved = True
                if stop and len(files.get(1, b"")) >= stop:
                    sim.call("XStop")
                    stop = None
                if late_stop and notes and m[lbl["xfer"]]:
                    sim.call("XStop")
                    late_stop = False
                if gone and len(files.get(1, b"")) >= gone or hold and sender.state == "syn" and len(sender.files) == 1:
                    sim.call("XGone")
                    return files, notes, bytes(shown), turns
            if m[lbl["xfer"]]:
                sim.call("XTurn")
            sender.turn(TURN)
            turns += 1
        for _t, data in here:
            shown += data
        shown += sender.line
        return files, notes, bytes(shown), turns
    rnd = random.Random(11)
    here = ["The file has come."]

    def right(title, s, **how):
        files, notes, shown, turns = run(s, **how)
        check(title, (bytes(files.get(1, b"")) == s.data, notes, files.get("closed"), "deleted" in files, shown, s.done), (True, here, 1, False, s.after, True))
        return turns
    for size in (40, 128, 255):
        for length in (1, 33, 248, 249, 5000, 30000 if size == 255 else 3000):
            data = bytes(rnd.choice((255, 255, 65, 67, 75, rnd.randrange(256))) for _ in range(length))
            for telnet, spoken in ((False, 0), (True, 1), (True, 0), (False, 1)):
                right("%d bytes, %d a block, telnet %s, spoken %d" % (length, size, telnet, spoken), Sender(data, size, telnet), spoken=spoken)
    data = bytes(rnd.randrange(255) for _ in range(6000))
    for late in (1, 2, 4):
        for old in (True, False):
            right("a line %d turns slow, old %s" % (late, old), Sender(data, 200, old=old), late=late)
    right("an empty block before the kind", Sender(data, empty=True))
    right("only one S/B at the end, the text starts with S", Sender(data, old=False, after=b"Select: "))
    right("S/", Sender(data, old=False, after=b"S/1 "))
    right("text before it, with an ACK in it", Sender(data), before=b"GO BACK? Start your receiver\r")
    right("text that ends with ACK", Sender(data), before=b"BACK")

    def worse(n, tries, b):
        i = n * 7 % len(b)
        if tries < 2 and n % 5 == 1:
            return b[:i] + bytes([b[i] ^ 16]) + b[i + 1:]
        if tries == 0 and n % 7 == 2:
            return b""
        return b[:60] if tries == 0 and n % 11 == 3 else b
    right("damaged blocks", Sender(data, damage=worse))
    right("damaged, slow", Sender(data, damage=worse), late=2)
    lose = random.Random(5)
    right("words lost", Sender(data, lose=lambda w: lose.random() < 0.3))
    for late in (0, 1, 2):
        s = Sender(data)
        files, notes, shown, _t = run(s, stop=3000, late=late)
        check("stopped here", (notes, files.get("deleted"), files["closed"], s.stopped, shown), (["Stopped: no file."], True, 1, True, b"\rNo answer.\r"))
    files, notes, shown, _t = run(Sender(data), late_stop=True)
    check("RUN/STOP when all is there: it stays", (notes, bytes(files[1]) == data, files.get("deleted"), files["closed"]), (here, True, None, 1))
    files, notes, shown, _t = run(Sender(data), gone=3000)
    check("hung up", (notes, files.get("deleted")), (["The file did not come whole: deleted."], True))
    files, notes, shown, _t = run(Sender(data), hold=True)
    check("hung up when all was there", (notes, bytes(files[1]) == data, files.get("deleted")), (here, True, None))
    s = Sender(data)
    s.give = lambda b: None
    s.lose = lambda w: True
    files, notes, shown, turns = run(s)
    check("nothing comes", (notes, files.get("deleted"), turns < 120), (["The board sends no file."], True, True))
    files, notes, shown, _t = run(Sender(data, damage=lambda n, t, b: b if n < 9 else b[:9] + b"x" + b[9:]))
    check("never right", (notes, files.get("deleted")), (["The file did not come whole: deleted."], True))
    files, notes, shown, _t = run(Sender(data), full=4000)
    check("no room", (notes, files.get("deleted"), files["closed"]), (["The file could not be written."], True, 1))
    print("%d passed, %d failed; the slowest byte %d cycles" % (ok, bad, slowest))
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
