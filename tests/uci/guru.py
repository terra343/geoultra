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
def c128(port):
    vicestick.use128()
    with h1.start(stick("40", "A", port), 40) as v:
        d = t1.Tasks(v, 40)
        d.get = lambda a, b: bytes(v.mem_get(a, b, APP))

        def shot(name):
            import screen128
            screen128.save_png(v.screen_pixels(vdc=False), os.path.join(ROOT, "build", "uci", name + ".png"), False)
        d.shot = shot
        d.check("the desktop", h1.desktop(d), True)
        for key, s in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.5), (RETURN, 5)):
            d.key(key, s)
        yield d


def main():
    t = sys.argv[1]
    board = Board()
    with c64(board.port) if t == "64" else c128(board.port) as d:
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
        c, k, n = (d.get(lbl[x], lbl[x] + size - 1) for x, size in (("chars", 1000), ("colours", 1000), ("rowAt", 25)))
        return [[(c[40 * r + x], k[40 * r + x]) for x in range(40)] for r in n]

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

    def until(what, seconds=20):
        for _ in range(seconds):
            if what():
                return True
            d.on(1)
        return False

    def menu(x, y):
        """A press alone on the C128: letting go would put the pointer back on the bar, which closes the submenu."""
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
    d.click(200, 150)
    d.on(1)
    d.press(STOP, s=2) if byte("barOn") else None
    check("gone, all as before", (byte("barOn"), dots()), (0, []))
    board.con.shutdown(socket.SHUT_RDWR)
    check("the board hangs up", (until(lambda: byte("state") == 3), any("hung up" in w for w in words())), (True, True))
    d.press(ord(" "), s=1)
    check("back to the list", (byte("state"), words()[6]), (0, " 2  The Test Board"))
    d.press(ord("c"), s=1)
    d.press(*b"127.0.0.1x", DELETE, *(b":%d" % board.port), s=0.2)
    shot("ask")
    d.press(RETURN, s=2)
    check("an address typed", (until(lambda: board.con), byte("state")), (True, 2))
    d.press(STOP, s=2)
    menu(45, 7)
    d.on(1)
    menu(60, 22)
    d.on(2)
    kept = os.path.join(ROOT, "build", "uci", "guru-" + t, "Usb0", "GEOULTRA" + "128" * (t != "64"), "data", "shared", "ADDRESS.INI")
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


if __name__ == "__main__":
    main()
