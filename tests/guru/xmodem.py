#!/usr/bin/env python3
"""GUru's XMODEM (src/guru/xmodem.s) on a 6502 emulator, against a sender written here from the
protocol's description: 128 and 1024, CRC and sum, telnet's doubled 255 or not, damaged and
repeated blocks. Usage: tests/guru/xmodem.py
"""
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gulliver"))
from sim import ROOT, Sim  # noqa: E402

SOH, STX, EOT, ACK, NAK, CAN = 1, 2, 4, 6, 21, 24


def crc16(data):
    crc = 0
    for b in data:
        crc ^= b << 8
        for _ in range(8):
            crc = crc << 1 ^ (0x1021 if crc & 0x8000 else 0)
        crc &= 0xFFFF
    return crc


class Sender:
    """Gives out bytes, takes GUru's answers. DAMAGE: a function that may change a block; TELNET: 255 doubled."""
    def __init__(self, data, size=128, telnet=False, crc=True, damage=lambda n, t, b: b):
        self.data, self.size, self.telnet, self.crc_, self.damage = data, size, telnet, crc, damage
        self.at, self.n, self.tries, self.sum, self.done, self.stopped, self.ended = 0, 0, 0, None, False, False, False

    def block(self):
        if self.at >= len(self.data):
            self.ended = True
            return bytes([EOT])
        size = self.size if len(self.data) - self.at > 128 else 128
        body = self.data[self.at:self.at + size].ljust(size, b"\x1a")
        self.now = size
        n = (self.n + 1) & 255
        check = bytes([sum(body) & 255]) if self.sum else crc16(body).to_bytes(2, "big")
        out = self.damage(self.n + 1, self.tries, bytes([STX if size == 1024 else SOH, n, 255 - n]) + body + check)
        return out.replace(b"\xff", b"\xff\xff") if self.telnet else out

    def answer(self, b):
        """What it sends after GUru's byte B."""
        if b == CAN:
            was, self.stopped = self.stopped, True
            return b"" if was else b"Stopped.\r"
        elif self.stopped:
            pass
        elif self.sum is None:
            if b == NAK or b == ord("C") and self.crc_:
                self.sum = b == NAK
                return self.block()
        elif b == ACK:
            if self.ended:
                self.done = True
                return b""
            self.at, self.n, self.tries = self.at + self.now, self.n + 1, 0
            return self.block()
        elif b in (NAK, ord("C")):
            self.tries += 1
            return self.block()
        return b""


def main():
    ok = bad = 0

    def check(title, got, want):
        nonlocal ok, bad
        ok, bad = ok + (got == want), bad + (got != want)
        if got != want:
            print("FAIL", title, repr(got)[:300], "expected", repr(want)[:300])
    names = "AskPlace FileEngine TcpPut Note NoteText BoardsLoad CursorOff TelOut TelReply".split()
    sim = Sim("xmodem", ["xmodem", "punter", "telnet", os.path.join(ROOT, "build", "gulliver", "xmodem", "room")], dict.fromkeys(names), ["XStart", "XByte", "XTurn", "XStop", "XGone", "xfer", "xraw", "spoken",
              "TelInit", "TelByte"], os.path.join(ROOT, "src", "guru")) if room() else None
    lbl = sim.lbl

    def run(sender, spoken, stop=None, gone=None, before=b"", full=None, again=False):
        sim.fresh()
        m = sim.m
        m[0xC184], m[0xC148] = 0x60, 0x60               # (PutDecimal, PutString: nothing)
        files, notes, out = {}, [], bytearray()

        def spoil(c):
            c.a = c.x = c.y = 0xEE

        def ask(c):
            spoil(c)
            c.p &= ~1

        def engine(c):
            f, at = c.a, m[2] + 256 * m[3]
            args = m[4] + 256 * m[5], m[6] + 256 * m[7], c.y
            spoil(c)
            c.x = 0
            if f == 13:
                files[1] = bytearray()
                c.a = 1
            elif f == 15:
                check("the file's number", args[2], 1)
                if full and len(files[1]) + args[1] > full:
                    c.x = 3
                files[1] += bytes(m[args[0]:args[0] + args[1]])
            elif f == 4:
                check("the file's number", args[2], 1)
                files["closed"] = True
            elif f == 7:
                files["deleted"] = True
            m[4:12] = [0xEE] * 8

        def put(c):
            out.append(c.a)
            spoil(c)

        def note(c):
            a = c.a + 256 * c.y
            notes.append(bytes(m[a:m.index(0, a)]).decode())
            spoil(c)

        def letter(c):                                  # (as guru.s's TelOut)
            if m[lbl["xfer"]]:
                a = c.a
                state = c.pc, c.sp
                pending.append(a)
                c.pc, c.sp = state
            else:
                shown.append(c.a)
            spoil(c)
        pending, shown = [], bytearray()
        sim.hooks = dict(zip(sim.hooks, (ask, engine, put, note, spoil, spoil, spoil, letter, spoil)))
        sim.call("TelInit")
        m[lbl["spoken"]], m[lbl["xfer"]] = spoken, 0
        sim.call("XStart")
        line, turns, slowest = bytearray(before), 0, 0

        def give(b):
            nonlocal slowest
            at = sim.c.processorCycles
            if m[lbl["xraw"]]:
                sim.call("XByte", b)
            else:
                sim.call("TelByte", b)
                while pending:
                    sim.call("XByte", pending.pop(0))
            slowest = max(slowest, sim.c.processorCycles - at)
        while m[lbl["xfer"]] and turns < 3000:
            while out:
                line += sender.answer(out.pop(0))
            if line:
                for b in bytes(line):
                    if m[lbl["xfer"]]:
                        give(b)
                    else:
                        shown.append(b)
                line.clear()
                if stop and len(files[1]) >= stop:
                    sim.call("XStop")
                    if again:                           # (a board that goes on and on)
                        for b in range(300):
                            sim.call("XByte", 65)
                            sim.call("XTurn")
                        endless.append(m[lbl["xfer"]])
                        sim.call("XStop")
                        endless.append(m[lbl["xfer"]])
                    stop = None
                if gone and len(files[1]) >= gone:
                    sim.call("XGone")
            else:
                sim.call("XTurn")
                turns += 1
        for b in out:
            sender.answer(b)
        sender.shown = bytes(shown)
        return files, notes, turns, slowest
    rnd = random.Random(7)
    slowest = 0
    for n, (size, length) in enumerate((s, k) for s in (128, 1024) for k in (1, 128, 1000, 5000, 40000)):
        data = bytes(rnd.choice((255, 255, 26, 24, 4, rnd.randrange(256))) for _ in range(length))
        for telnet, spoken in ((False, 0), (True, 1), (True, 0), (False, 1)):
            for crc in (True, False):
                s = Sender(data, size, telnet, crc)
                files, notes, turns, slow = run(s, spoken)
                slowest = max(slowest, slow)
                got = bytes(files.get(1, b""))
                check("%d bytes, %d a block, telnet %s, spoken %d, crc %s" % (length, size, telnet, spoken, crc),
                      (got[:length] == data, len(got) - length < size, set(got[length:]) <= {26}, notes, s.done, "deleted" in files, files.get("closed")),
                      (True, True, True, ["The file has come."], True, False, True))

    def worse(n, tries, block):
        """A bit wrong in some, one lost, one cut."""
        if tries < 2 and n % 5 == 0:
            i = 3 + n % 100
            return block[:i] + bytes([block[i] ^ 16]) + block[i + 1:]
        if tries == 0 and n % 7 == 0:
            return b""
        return block[:60] if tries == 0 and n % 11 == 0 else block
    data = bytes(rnd.randrange(255) for _ in range(6000))
    files, notes, _t, _s = run(Sender(data, damage=worse), 1)
    check("damaged blocks", (bytes(files[1][:6000]) == data, notes), (True, ["The file has come."]))
    s = Sender(data)                                    # an ACK lost: the block twice
    answer = s.answer

    def forget(b):
        if b == ACK and s.n == 5 and not s.tries:
            s.tries = 1
            return s.block()
        return answer(b)
    s.answer = forget
    files, notes, _t, _s = run(s, 1)
    check("a block twice", (bytes(files[1][:6000]) == data, len(files[1]), notes), (True, 6016, ["The file has come."]))
    files, notes, _t, _s = run(Sender(data), 1, before=b"Start your receiver\r\n\x01 now \x18 ...\x04\r")
    check("the board's text before it", (bytes(files[1][:6000]) == data, notes), (True, ["The file has come."]))
    s = Sender(data)
    files, notes, _t, _s = run(s, 1, stop=3000)
    check("stopped here", (notes, s.stopped, files.get("deleted"), s.shown), (["Stopped: no file."], True, True, b"Stopped.\r"))
    endless = []
    files, notes, _t, _s = run(Sender(data), 0, stop=3000, again=True)
    check("stopped twice", (notes, endless[1]), (["Stopped: no file."], 0))
    files, notes, _t, _s = run(Sender(data), 1, gone=3000)
    check("hung up", (notes, files.get("deleted")), (["The file did not come whole: deleted."], True))
    s = Sender(data, damage=lambda n, t, b: b if n < 9 else b"\x18\x18\x18")
    files, notes, _t, _s = run(s, 1)
    check("stopped there", (notes, files.get("deleted")), (["The board has stopped it: no file."], True))
    s = Sender(data, damage=lambda n, t, b: b"")
    files, notes, turns, _s = run(s, 1)
    check("nothing comes", (notes, files.get("deleted"), s.stopped, turns < 150), (["The board sends no file."], True, True, True))
    s = Sender(data, damage=lambda n, t, b: b if n < 9 else b[:9] + b"x" + b[9:])
    files, notes, turns, _s = run(s, 1)
    check("never right", (notes, files.get("deleted"), s.stopped), (["The file did not come whole: deleted."], True, True))
    s = Sender(data)
    files, notes, turns, _s = run(s, 1, full=4000)
    check("no room", (notes, files.get("deleted"), s.stopped), (["The file could not be written."], True, True))
    print("%d passed, %d failed; the slowest byte %d cycles" % (ok, bad, slowest))
    sys.exit(bad > 0)


def room():
    """The zero page places and the like that other modules have."""
    out = os.path.join(ROOT, "build", "gulliver", "xmodem")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "room.s"), "w") as f:
        f.write("        .exportzp pl, nm\npl = $DC\nnm = $DE\n")
    return True


if __name__ == "__main__":
    main()
