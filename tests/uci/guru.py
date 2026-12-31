#!/usr/bin/env python3
"""GUru on GeoUltra 64 (64) or GeoUltra128 in 40 columns (40), in VICE with an emulated
Ultimate; the board is a small one here. The list of boards; a call; what the board
sends, on the screen as tests/guru/pet.py's model has it, dot by dot from the machine's
own characters; the keys; a long text; the menu; hanging up on both sides.
Screens: build/uci/guru-*.png.
Usage: tests/uci/guru.py 64|40   (make guru first)
"""
import contextlib
import importlib.util
import os
import random
import socket
import subprocess
import sys
import threading

import vicestick
import t1
from t1 import APP, DOWN, HOME, RETURN

ROOT = vicestick.ROOT
sys.path.insert(0, os.path.join(ROOT, "tests", "guru"))
import pet                                                  # noqa: E402

spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
h1 = importlib.util.module_from_spec(spec)                  # (tests/desktop80 has an h1 too)
spec.loader.exec_module(h1)

spec = importlib.util.spec_from_file_location("uci_gulliver", os.path.join(ROOT, "tests", "uci", "gulliver.py"))
gulliver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gulliver)
BOX = os.path.join(ROOT, "build", "placebox", "placebox")
box = open(BOX + ".bin", "rb").read(48)
CVT = os.path.join(ROOT, "build", "guru", "guru.cvt")
STOP, UP, LEFT, F1, DELETE = 22, 16, 8, 1, 29               # geos.inc


class Board:
    """The other side: what it got; send()."""
    def __init__(self):
        self.server = socket.create_server(("127.0.0.1", 0))
        self.port, self.con, self.got = self.server.getsockname()[1], None, bytearray()
        threading.Thread(target=self.serve, daemon=True).start()

    def serve(self):
        while True:
            con, _who = self.server.accept()
            self.con, self.got = con, bytearray()
            threading.Thread(target=self.read, args=(con,), daemon=True).start()

    def read(self, con):
        while True:
            try:
                data = con.recv(500)
            except OSError:
                data = b""
            if not data:
                if self.con is con:
                    self.con = None
                return
            self.got += data


def stick(t, letter, port):
    folder = "GEOULTRA" + "128" * (t != "64")
    root = vicestick.stick("guru-" + t)
    home = os.path.join(root, "Usb0", folder)
    os.makedirs(os.path.join(home, "data", "shared"))
    subprocess.run([vicestick.localcfg.C1541, "-format", "guru,gu", "d81", os.path.join(home, "x.d81"),
                    "-geoswrite", CVT], check=True, capture_output=True)
    for name, text in (("MOUNTS.INI", "[geoultra]\r\nformat=1\r\n[drives]\r\n%s=/usb0/%s/x.d81\r\n" % (letter, folder)),
                       ("SETTINGS.INI", "[geoultra]\r\nformat=1\r\n[system]\r\nversion=%s\r\n[desktop]\r\n" % vicestick.version()),
                       ("data/shared/ADDRESS.INI", "[addresses]\r\nlink=http://example.com/ Not a board\r\n"
                        "link=telnet://127.0.0.1:%d The Test Board | Mine | *\r\nLINK=telnet://localhost\r\nformat=1\r\n" % port)):
        open(os.path.join(home, *name.split("/")), "w", newline="").write(text)
    return root


@contextlib.contextmanager
def c64(port):
    sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
    import gushvice
    gushvice.harness.VICE = os.path.join(vicestick.BIN, "x64sc")
    g = gushvice.Gush("guru", int(os.environ.get("C128_PORT", "6893")), [], vicestick.options(stick("64", "B", port)))

    class C64:
        v, ok = g.v, True
        check = t1.Tasks.check

        def get(self, a, b):
            return bytes(g.v.mem_get(a, b))

        def on(self, s=1.0):
            g.v.resume()
            t1.time.sleep(s)
            g.v.ping()

        def press(self, *codes, s=0.3):
            for c in codes:
                g.queue([c], s)

        def click(self, x, y):
            g.click(x, y)

        def shot(self, name):
            os.replace(g.png(name), os.path.join(ROOT, "build", "uci", name + ".png"))
    try:
        g.start(8, "GUru")
        yield C64()
    finally:
        g.stop()


@contextlib.contextmanager
def c128(port, columns=40):
    vicestick.use128()
    with h1.start(stick(str(columns), "A", port), columns) as v:
        d = t1.Tasks(v, columns)
        d.get = lambda a, b: bytes(v.mem_get(a, b, APP))

        def shot(name):
            import screen128
            screen128.save_png(v.screen_pixels(vdc=columns == 80), os.path.join(ROOT, "build", "uci", name + ".png"), columns == 80)
        d.shot = shot
        d.check("the desktop", h1.desktop(d), True)
        for key, s in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.5), (RETURN, 5)):
            d.key(key, s)
        yield d


def main():
    t = sys.argv[1]
    board = Board()
    with c64(board.port) if t == "64" else c128(board.port, int(t)) as d:
        d.lbl = t1.table("guru", "guru.lbl")
        run(d, t, board)
        sys.exit(0 if d.ok else 1)


def run(d, t, board):
    lbl = d.lbl

    def shot(name):
        d.shot("guru-%s-%s" % (t, name))

    def check(title, got, want):
        d.check("%s: %s" % (t, title), got, want)
        if not d.ok:
            shot("failed")
            sys.exit(1)

    def byte(name):
        return d.get(lbl[name], lbl[name])[0]

    def rows():
        """pet.s's tables, row by row: (character, colour)."""
        c, k, n = (d.get(lbl[x], lbl[x] + size - 1) for x, size in (("chars", 2000), ("colours", 2000), ("rowAt", 25)))
        return [[(c[80 * r + x], k[80 * r + x]) for x in range(byte("cols"))] for r in n]

    def words():
        """The screen's text, small letters and capitals as they show."""
        out = []
        for r in rows():
            out.append("".join(chr(c + 96) if 1 <= c & 127 <= 26 else chr(c & 127) if c & 127 < 91 else "?" for c, _k in r).rstrip())
        return out

    def dots():
        """What is wrong on the screen: cells that are not the character and the colour of the tables."""
        d.on(1)
        font = d.get(lbl["font"], lbl["font"] + 2047)
        if t == "80":
            x, xh, y = d.v.mem_get(0x3A, 0x3C, t1.VAR)       # (the pointer is drawn into the picture: not its cells)
            wide, x = 640 // byte("cols"), x + 256 * xh
            return [b for b in dots80(font) if not (x // wide <= b[0] <= (x + 16) // wide and y // 8 <= b[1] <= (y + 15) // 8)][:9]
        bits, cards = d.get(0xA000, 0xA000 + 7999), d.get(0x8C00, 0x8C00 + 999)
        bad, half = [], 1024 * (byte("lower") >> 7)
        for y, row in enumerate(rows()):
            for x, (c, k) in enumerate(row):
                want = font[half + 8 * (c & 127):half + 8 * (c & 127) + 8]
                if c > 127:
                    want = bytes(b ^ 255 for b in want)
                at = 320 * y + 8 * x
                if bits[at:at + 8] != want or cards[40 * y + x] != k << 4:
                    bad.append((x, y))
        cursor = (byte("shownX"), byte("shownY")) if byte("shown") else None
        return [b for b in bad if b != cursor][:9]

    def dots80(font):
        """The same on the VDC's screen: twice as wide, or 80 of them."""
        vdc = bytes(d.v.mem_get(0, 0x47CF, "vdc"))
        bad, half, cols = [], 128 * (byte("lower") >> 7), byte("cols")
        inks = d.get(lbl["Inks"], lbl["Inks"] + 15)
        for y, row in enumerate(rows()):
            for x, (c, k) in enumerate(row):
                want = [font[256 * n + half + (c & 127)] ^ 255 * (c >> 7) for n in range(8)]
                at, card = 640 * y + 80 * x // cols, 0x4000 + 80 * y + 80 * x // cols
                if cols == 40:
                    want = [int("".join(b + b for b in "{:08b}".format(w)), 2) for w in want]
                    got, colours = [vdc[at + 80 * n] << 8 | vdc[at + 80 * n + 1] for n in range(8)], set(vdc[card:card + 2])
                else:
                    got, colours = [vdc[at + 80 * n] for n in range(8)], {vdc[card]}
                if got != want or colours != {inks[k]}:
                    bad.append((x, y))
        cursor = (byte("shownX"), byte("shownY")) if byte("shown") else None
        return [b for b in bad if b != cursor]

    def until(what, seconds=20):
        for _ in range(seconds):
            if what():
                return True
            d.on(1)
        return False

    def menu(x, y):
        """A press alone on the C128: letting go would put the pointer back on the bar, which closes the submenu."""
        x = x * 3 // 2 if t == "80" else x                  # (the letters there are wider)
        d.click(x, y) if t == "64" else d.mouse(x, y, s=2)
    d.on(2)
    shot("list")
    lines = words()
    check("the boards", lines[5:8], [" 1  iDreamtIn8Bits BBS", " 2  The Test Board", " 3  localhost"])
    check("in the machine's own characters", dots(), [])
    d.press(ord("2"), s=2)
    check("called", (until(lambda: board.con), byte("state")), (True, 2))
    model = pet.Pet()

    def send(data):
        board.con.sendall(data)
        for b in data:
            model.byte(b)

    def same():
        until(lambda: rows() == model.rows, 25)
        now = rows()
        for y, (a, b) in enumerate(zip(now, model.rows)):
            if a != b:
                print("  row", y, [(x, p, q) for x, (p, q) in enumerate(zip(a, b)) if p != q][:6])
        return (sum(a != b for a, b in zip(now, model.rows)), byte("curX"), byte("curY"), dots())

    def right():
        return 0, model.x, model.y, []
    send(b"\x0E\x05Welcome!\r\x9E" + bytes(range(0xA0, 0xC0)) + b"\r\x12\x1CREVERSED\x92 \x9F" + bytes(range(0x41, 0x5B)))
    check("its first page", same(), right())
    shot("first")
    board.con.sendall(b"\xFF\xFB\x01\xFF\xFD\x18")
    check("telnet's offers refused", until(lambda: board.got == b"\xFF\xFE\x01\xFF\xFC\x18"), True)
    board.got.clear()
    d.press(ord("a"), ord("B"), RETURN, UP, LEFT, F1, DELETE, 0x80 | ord("a"), 0x80 | ord("1"), ord("?"))
    check("the keys", (until(lambda: len(board.got) >= 10), bytes(board.got)), (True, b"A\xC2\r\x91\x9D\x85\x14\xB0\x81?"))
    rnd = random.Random(1)
    send(b"\x93" + b"".join(bytes([rnd.choice(pet.COLOURS)]) + (b"LINE %d " % n * 4)[:39] + b"\r" for n in range(120)))
    check("120 lines", same(), right())
    shot("lines")
    send(bytes(rnd.choice((rnd.randrange(32, 127), rnd.randrange(256))) for _ in range(3000)).replace(b"\xFF", b"x"))
    check("3000 bytes of all kinds", same(), right())
    shot("kinds")
    d.press(STOP, s=2)
    shot("menu")
    check("the menu", byte("barOn"), 1)
    menu(45, 7)
    d.on(1)
    shot("board")
    check("its submenu", d.get(0x84B7, 0x84B7)[0], 1)
    d.click(200, 180)
    d.on(1)
    d.press(STOP, s=2) if byte("barOn") else None
    check("gone, all as before", (byte("barOn"), dots()), (0, []))
    # the session as text, and the screen on the clipboard
    def pick(y):
        if not byte("barOn"):
            d.press(STOP, s=2)
        menu(45, 7)
        d.on(1)
        menu(60, y)

    def note(name):
        """What the note says (it is gone after some seconds, soon in the fast emulation; Print's tp keeps its text)."""
        for _ in range(200):
            if byte("noted"):
                shot(name)
                break
            d.on(0.02)
        at = int.from_bytes(d.v.mem_get(lbl["tp"], lbl["tp"] + 1, *([t1.VAR] if t != "64" else [])), "little")
        until(lambda: not byte("noted"))
        return d.get(at, at + 60).split(b"\0")[0].decode(), None if byte("ansi") else dots()
    send(b"\x05\x93\x0ETitle here\r\x92\r" + b"".join(b"line %d of it\r" % n for n in range(60)) + b"\xD4HE END [x]")
    check("lines for the log", same(), right())
    lines = ["tITLE HERE", ""] + ["LINE %d OF IT" % n for n in range(60)] + ["The end [X]"]
    pick(63)
    check("the screen copied", note("copied"), ("The screen is on the clipboard.", []))
    clip = gulliver.scrap(d, "Text  Scrap")
    check("its text", clip and clip[2:], b"\x17\x09\x00\x00" + "".join(x + "\r" for x in lines[-25:]).encode())
    pick(77)
    up = lambda: d.get(0x6000, 0x602F) == box
    check("the place box", until(up), True)
    d.on(3)
    shot("placebox")
    d.press(RETURN, s=3)
    check("closed", until(lambda: not up()), True)
    check("saved: a note", note("saved"), ("The session is saved.", []))
    saved = os.path.join(ROOT, "build", "uci", "guru-" + t, "Usb0", "session.txt")
    check("the file", until(lambda: os.path.exists(saved)), True)
    text = open(saved, "rb").read().decode("latin1").split("\r\n")
    check("its end", text[-len(lines) - 1:], lines + [""])
    check("and what was before", [x for x in text if x.startswith("line 90 ") or "ELCOME" in x], ["wELCOME!", ("line 90 " * 4)[:-1]])
    board.con.shutdown(socket.SHUT_RDWR)
    check("the board hangs up", (until(lambda: byte("state") == 3), any("hung up" in w for w in words())), (True, True))
    d.press(ord(" "), s=1)
    check("back to the list", (byte("state"), words()[6]), (0, " 2  The Test Board"))
    d.press(ord("c"), s=1)
    d.press(*b"127.0.0.1x", DELETE, *(b":%d" % board.port), s=0.2)
    shot("ask")
    d.press(RETURN, s=2)
    check("an address typed", (until(lambda: board.con), byte("state")), (True, 2))
    kept = os.path.join(ROOT, "build", "uci", "guru-" + t, "Usb0", "GEOULTRA" + "128" * (t != "64"), "data", "shared", "ADDRESS.INI")
    was = open(kept, "rb").read()
    large = was + b"link=http://example.com/%s\r\n" % (b"x" * 90) * 45       # (more than GUru reads: it leaves it alone)
    open(kept, "wb").write(large)
    d.press(STOP, s=2)
    menu(45, 7)
    d.on(1)
    menu(60, 22)
    d.on(3)
    check("an address book it cannot read is not written", (open(kept, "rb").read() == large, byte("known"), byte("state")), (True, 0, 2))
    open(kept, "wb").write(was)
    if not byte("barOn"):
        d.press(STOP, s=2)
    menu(45, 7)
    d.on(1)
    menu(60, 22)
    d.on(2)
    line = "link=telnet://127.0.0.1:%d 127.0.0.1" % board.port
    check("this board kept", (until(lambda: line in open(kept).read().splitlines()), byte("known"), byte("state")), (True, 1, 2))
    check("the others stay", [x for x in open(kept).read().splitlines() if "link=" in x.lower()][:3],
          ["link=http://example.com/ Not a board", "link=telnet://127.0.0.1:%d The Test Board | Mine | *" % board.port,
           "LINK=telnet://localhost"])
    if not byte("barOn"):
        d.press(STOP, s=2)
    menu(45, 7)
    d.on(1)
    shot("hangup")
    menu(60, 50)
    d.on(2)
    check("hung up with the menu", (until(lambda: board.con is None), byte("state"), byte("barOn"), dots()), (True, 0, 0, []))
    d.press(ord("c"), s=1)
    d.press(*b"127.0.0.1:1", s=0.2)
    d.press(RETURN, s=4)
    check("nobody there", (byte("state"), any("does not answer" in w for w in words())), (3, True))
    d.click(150, 150)
    d.on(1)
    check("a click: the list", byte("state"), 0)
    d.click(60, 8 * 6 + 4)
    check("a click on a board", (until(lambda: board.con), byte("state")), (True, 2))
    d.press(STOP, s=1)
    d.press(STOP, s=1)
    if t == "80":
        # boards that send 80 columns: the switch in the menu
        d.press(STOP, s=1) if byte("barOn") else None
        d.on(1)
        until(lambda: rows()[24][0][0] is not None, 1)
        before = rows()
        pick(148)
        check("80 columns: what was there stays", (until(lambda: byte("cols") == 80), [r[:40] for r in rows()] == before, dots()), (True, True, []))
        pet.COLS = 80
        model.__init__()
        send(b"\x93\x05\x0E" + b"".join(bytes([rnd.choice(pet.COLOURS)]) + (b"LINE %d OF 80 COLUMNS " % n * 5)[:79] + b"\r" for n in range(60)))
        check("60 lines of 80", same(), right())
        shot("wide")
        send(bytes(rnd.choice((rnd.randrange(32, 127), rnd.randrange(256))) for _ in range(3000)).replace(b"\xFF", b"x"))
        check("3000 bytes of all kinds", same(), right())
        pick(148)
        check("and 40 again", (until(lambda: byte("cols") == 40), dots()), (True, []))
        shot("narrow")
    # a file with XMODEM
    spec = importlib.util.spec_from_file_location("xmodem", os.path.join(ROOT, "tests", "guru", "xmodem.py"))
    xmodem = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(xmodem)
    pet.COLS = 40
    model.__init__()
    send(b"\x05\x0E\x92\x93Files here.\r")
    check("a screen for files", same(), right())
    before, there = rows(), os.path.join(ROOT, "build", "uci", "guru-" + t, "Usb0", "download")

    def receive(data, size, stop=None):
        """The board's side of it, until GUru's is over: what the note says."""
        sender = xmodem.Sender(data, size)
        board.got.clear()
        pick(91)
        until(up)
        d.on(2)
        d.press(RETURN, s=2)
        for _ in range(400):
            while board.got:
                board.con.sendall(sender.answer(board.got.pop(0)))
            if stop and sender.at >= stop:
                d.press(STOP, s=0.3)
                stop = None
            d.on(0.3)
            if byte("noted") or sender.at and not byte("xfer"):
                break
            if size == 1024 and 8000 < sender.at < 9500:
                shot("receiving")
        d.on(1)
        for b in bytes(board.got):
            board.con.sendall(sender.answer(b))
        board.got.clear()
        return sender
    data = bytes(rnd.choice((255, 24, rnd.randrange(256))) for _ in range(20000))
    s = receive(data, 1024)
    check("a file with XMODEM", (s.done, until(lambda: os.path.exists(there)), open(there, "rb").read()[:20000] == data), (True, True, True))
    check("the screen after it", (rows() == before, until(lambda: not byte("noted")), dots()), (True, True, []))
    os.remove(there)                            # (else the box asks first: replace it?)
    s = receive(data, 128, 9000)
    check("one stopped", (s.stopped, s.done, os.path.exists(there)), (True, False, False))
    for b in b"Stopped.\r":                      # (what the board says then, and nothing of the last block)
        model.byte(b)
    check("the screen after that", (until(lambda: rows() == model.rows), until(lambda: not byte("noted")), dots()), (True, True, []))
    # and with Punter
    spec = importlib.util.spec_from_file_location("punter", os.path.join(ROOT, "tests", "guru", "punter.py"))
    punter = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(punter)
    send(b"\r")
    check("a line further", until(lambda: byte("curY") == model.y), True)     # (read before the menu opens: the board waits under it)

    def receive_punter(data, stop=None):
        sender = punter.Sender(data, old=False)     # (no pauses: the emulated machine's seconds are shorter)
        board.got.clear()
        pick(105)
        until(up)
        d.on(2)
        d.press(RETURN, s=2)
        for _ in range(900):
            while board.got:
                sender.give(board.got.pop(0))
            if sender.line:
                board.con.sendall(bytes(sender.line))
                sender.line.clear()
            if stop and len(sender.files) == 1 and sender.at >= stop:
                d.press(STOP, s=0.3)
                stop = None
            d.on(0.2)
            sender.turn(0.2)
            if (sender.done or sender.stopped) and not sender.line:
                break
        d.on(1)
        return sender
    s = receive_punter(data)
    check("a file with Punter", (s.done, until(lambda: os.path.exists(there)), open(there, "rb").read() == data), (True, True, True))
    for b in s.after:
        model.byte(b)
    if not until(lambda: rows() == model.rows):
        print("  its screen:", words()[-6:], "\n  the state:", [(n, byte(n)) for n in ("xfer", "xdrop", "pstate", "pgot", "xwait", "curX", "curY")], (model.x, model.y))
    check("the screen after it", (until(lambda: rows() == model.rows), until(lambda: not byte("noted")), dots()), (True, True, []))
    os.remove(there)
    s = receive_punter(data, 30)
    check("one stopped", (s.stopped, s.done, os.path.exists(there)), (True, False, False))
    check("the board's bytes are the screen's again", (until(lambda: not byte("xfer")), send(b"\x93So.\r"), same()), (True, None, right()))
    # a board in ANSI: seen by its first ESC [
    spec = importlib.util.spec_from_file_location("ansi", os.path.join(ROOT, "tests", "guru", "ansi.py"))
    ansi = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(ansi)
    pc = ansi.Ansi()
    signs = d.get(lbl["PcInks"], lbl["PcInks"] + 15)
    sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
    glyphs = importlib.import_module("mkcp437").narrow()

    def bad320(screen):
        """The cells of the 320 dots that are wrong, but for the cursor's."""
        bits, cards = d.get(0xA000, 0xA000 + 7999), d.get(0x8C00, 0x8C00 + 999)
        at = (byte("shownX") // 2, byte("shownY")) if byte("shown") else None
        return [(x, y) for y in range(25) for x in range(40) if (x, y) != at and
                (list(bits[320 * y + 8 * x:320 * y + 8 * x + 8]), cards[40 * y + x]) != ansi.on320(*screen[y][2 * x:2 * x + 2], glyphs)][:9]

    def send_pc(data):
        board.con.sendall(data)
        pc.feed(data)

    def same_pc():
        want = pc.state()
        until(lambda: rows() == want[0], 25)
        d.on(1)
        if t != "80":
            return rows() == want[0], (byte("curX"), byte("curY")) == want[1:3], bad320(want[0])
        font, vdc = d.get(lbl["font"], lbl["font"] + 2047), bytes(d.v.mem_get(0, 0x47CF, "vdc"))
        x, xh, y = d.v.mem_get(0x3A, 0x3C, t1.VAR)
        px, cursor = (x + 256 * xh) // 8, (byte("shownX"), byte("shownY")) if byte("shown") else None
        bad = [(c, r) for r, row in enumerate(want[0]) for c, (ch, k) in enumerate(row) if (c, r) != cursor
               and not (px <= c <= px + 2 and y // 8 <= r <= (y + 15) // 8)
               and ([vdc[640 * r + c + 80 * n] for n in range(8)] != [font[256 * n + ch] for n in range(8)]
                    or vdc[0x4000 + 80 * r + c] != signs[k >> 4] | signs[k & 15] >> 4)]
        return rows() == want[0], (byte("curX"), byte("curY")) == want[1:3], bad[:9]
    board.got.clear()
    page = b"\x1b[0m\x1b[2J\x1b[1;1H" + "\u2554\u2550\u2550\u2566\u2550\u2550\u2557 \u250c\u2500\u252c\u2500\u2510 ".encode("cp437") + b"".join(
        b"\x1b[%d;%dm\xdb\xb2\xb1\xb0 Ab" % (30 + n, 40 + (n + 3) % 8) + b"\x1b[1m Cd\x1b[0m" for n in range(8)) + b"\r\n"
    page += b"".join(bytes([b]) for b in range(32, 256)) + b"\r\nCaf\x82, 5 \xf1 1 \x03\x1b[6n"
    send_pc(page)
    check("ANSI: seen, and drawn", (until(lambda: byte("ansi")), same_pc()), (True, (True, True, [])))
    shot("ansi")
    check("ANSI: it asks where the cursor is", until(lambda: bytes(board.got) == pc.answers), True)
    board.got.clear()
    d.press(ord("a"), ord("B"), RETURN, UP, DELETE, F1, 0x80 | ord("c"))
    check("ANSI: the keys", (until(lambda: len(board.got) >= 11), bytes(board.got)), (True, b"aB\r\x1b[A\x08\x1bOP\x03"))
    send_pc(ansi.some(rnd, 3000).replace(b"\xff", b"x") + b"\x1b[m")
    check("ANSI: 3000 bytes of all kinds", same_pc(), (True, True, []))
    shot("ansikinds")
    send_pc(b"\x1b[2J" + b"".join(b"\x1b[3%dmLine %d of it\r\n" % (n % 8, n) for n in range(40)) + "\u2554\u2550\u2557 \u2592 Caf\u00e9 [x]".encode("cp437"))
    check("ANSI: lines that go up", same_pc(), (True, True, []))
    pick(64)
    check("ANSI: the screen copied", note("copied")[0], "The screen is on the clipboard.")
    check("ANSI: its text", gulliver.scrap(d, "Text  Scrap")[-42:], b"ine 38 of it\rLine 39 of it\r+=+ : Cafe [x]\r"[-42:])
    pick(134)
    check("PETSCII again, empty", (until(lambda: not byte("ansi")), words() == [""] * 25, dots()), (True, True, []))
    sender = punter.Sender(data, old=False)     # in the middle of a file
    board.got.clear()
    pick(105)
    until(up)
    d.on(2)
    d.press(RETURN, s=2)
    for _ in range(300):
        while board.got:
            sender.give(board.got.pop(0))
        if len(sender.files) == 1 and sender.at > 10:
            break
        board.con.sendall(bytes(sender.line))
        sender.line.clear()
        d.on(0.2)
        sender.turn(0.2)
    board.con.shutdown(socket.SHUT_RDWR)
    for _ in range(400):
        if byte("state") == 3:
            break
        d.on(0.05)
    noted = byte("noted")                       # (what XGone said, over the board's screen)
    shot("cutoff")
    check("the board hangs up in a file: it says so, no half file", (byte("state"), noted > 0, byte("xfer"), os.path.exists(there)), (3, True, 0, False))
    line = [c & 127 for c, _k in rows()[next(n for n, w in enumerate(rows()) if any(c & 127 == 40 for c, _k in w))]]
    check("... in letters, in capitals and graphics too", [c for c in line if c >= 64], [])
    check("... and drawn when the note has gone", (until(lambda: not byte("noted")), dots()), (True, []))
    d.press(ord(" "), s=2)
    check("the list, as it was", (byte("state"), byte("cols"), words()[6], dots()), (0, 40, " 2  The Test Board", []))
    # one that hangs up while in ANSI, in the middle of a sequence
    board.con = None
    d.press(ord("2"), s=2)
    until(lambda: board.con is not None and byte("state") == 2)
    pc.__init__()
    send_pc(b"\x1b[1;44mBye\r\n")
    until(lambda: byte("ansi"))
    board.con.sendall(b"\x1b[12;")
    d.on(1)
    board.con.shutdown(socket.SHUT_RDWR)
    pc.feed(b"\x1b[0;1;33m\r\n(The board has hung up. Any key: back)")
    check("ANSI: the board hangs up", (until(lambda: byte("state") == 3), same_pc()), (True, (True, True, [])))
    shot("ansigone")
    d.press(ord(" "), s=2)
    check("the list after it", (byte("ansi"), byte("cols"), words()[6], dots()), (0, 40, " 2  The Test Board", []))


if __name__ == "__main__":
    main()
