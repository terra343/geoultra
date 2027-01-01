#!/usr/bin/env python3
"""GUru on GeoUltra 64 (64) or GeoUltra128 in 40 columns (40), in VICE with an emulated
Ultimate; the board is a small one here. The list of boards; a call; what the board
sends, on the screen as tests/guru/pet.py's model has it, dot by dot from the machine's
own characters; the keys; a long text; the menu; hanging up on both sides.
Screens: build/uci/guru-*.png.
With "new": the list's own keys and pages, a board's entry, the right button's menus; with "look":
what has gone by, a text pasted, an address, a board in ANSI from the start; with "books": the first start
without an address book, folders, several books; each on its own, side by side.
Usage: tests/uci/guru.py 64|40|80 [new|look|books]   (make guru first)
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
ITEM = {n: 22 + 14 * i for i, n in enumerate(("keep", "call", "list", "copy", "paste", "look", "save", "xmodem", "punter", "stop", "ansi", "wide"))}

LOST = "[addresses]\r\nformat=1\r\nlink=telnet://%s.example\r\n"
PART = sys.argv[2] if len(sys.argv) > 2 else ""


def place(t):
    """The stick's folder in build/uci: each part of the test its own, so that they can run side by side."""
    return "guru-" + t + PART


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
    root = vicestick.stick(place(t))
    home = os.path.join(root, "Usb0", folder)
    os.makedirs(os.path.join(home, "data", "shared"))
    subprocess.run([vicestick.localcfg.C1541, "-format", "guru,gu", "d81", os.path.join(home, "x.d81"),
                    "-geoswrite", CVT], check=True, capture_output=True)
    for name, text in (("MOUNTS.INI", "[geoultra]\r\nformat=1\r\n[drives]\r\n%s=/usb0/%s/x.d81\r\n" % (letter, folder)),
                       ("SETTINGS.INI", "[geoultra]\r\nformat=1\r\n[system]\r\nversion=%s\r\n[desktop]\r\n" % vicestick.version()),
                       ("data/shared/ADDRESS.INI", "[addresses]\r\nlink=http://example.com/ Not a board\r\n"
                        "link=telnet://127.0.0.1:%d The Test Board | | *\r\nLINK=telnet://localhost\r\nformat=1\r\n" % port)):
        if PART not in ("books", "lost", "lost2") or "ADDRESS" not in name:
            open(os.path.join(home, *name.split("/")), "w", newline="").write(text)
    if PART.startswith("lost"):                     # a change of books cut short: no ADDRESS.INI
        os.makedirs(os.path.join(home, "data", "shared", "books"))
        for name, text in (("BOOK.TXT", "Mine\r\n"), ("books/Standard.INI", LOST % "standard"), ("books/Mine.INI", LOST % "mine")):
            if PART == "lost" or "Mine.INI" not in name:
                open(os.path.join(home, "data", "shared", *name.split("/")), "w", newline="").write(text)
    return root


@contextlib.contextmanager
def c64(port):
    sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
    import gushvice
    gushvice.harness.VICE = os.path.join(vicestick.BIN, "x64sc")
    g = gushvice.Gush(place("64"), int(os.environ.get("C128_PORT", "6893")), [], vicestick.options(stick("64", "B", port)))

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


def lost(t, check):
    """No ADDRESS.INI at the start: the book in use is taken back, or else the one named Standard."""
    folder = os.path.join(ROOT, "build", "uci", place(t), "Usb0", "GEOULTRA" + "128" * (t != "64"), "data", "shared")
    now = (open(os.path.join(folder, "ADDRESS.INI"), newline="").read(), sorted(os.listdir(os.path.join(folder, "books"))),
           open(os.path.join(folder, "BOOK.TXT")).read().rstrip())
    check("the lost book is back", now, (LOST % "mine", ["Standard.INI"], "Mine") if PART == "lost" else (LOST % "standard", [], "Standard"))


def new(d, t, board, check, byte, rows, words, dots, until, shot, pick):
    """The list and its entries, the right button, what has gone by, a text pasted."""
    lbl, app, bank = d.lbl, [APP] if t != "64" else [], [t1.VAR] if t != "64" else []
    kept = os.path.join(ROOT, "build", "uci", place(t), "Usb0", "GEOULTRA" + "128" * (t != "64"), "data", "shared", "ADDRESS.INI")
    UP_, DOWN_, RIGHT, LEFT_, HOME_, CLEAR, WHEEL_UP, WHEEL_DOWN = 16, 17, 30, 8, 18, 19, 0xFE, 0xFF

    def links():
        return [x.split("=", 1)[1] for x in open(kept).read().splitlines() if x.lower().startswith("link=")]

    def dot(col, row):
        """The dot in the middle of a cell of 40 a row."""
        return (col * 16 + 8 if t == "80" else col * 8 + 4), row * 8 + 4

    def button(x, y):
        d.v.mem_set(0x3A, bytes((x & 255, x >> 8, y)), *bank)
        d.v.mem_set(0x8505, b"\0", *app)
        d.v.mem_set(0x39, bytes([d.v.mem_get(0x39, 0x39, *bank)[0] | 0x20]), *bank)
        d.on(1)

    def right(col, row, count, item, name=None):
        """The right button there: ITEM of the menu's COUNT clicked; None: beside it."""
        x, y = dot(col, row)
        d.v.mem_set(0x3A, bytes((x & 255, x >> 8, y)), *bank)
        d.v.mem_set(0xC0E6, bytes([d.get(0xC0E6, 0xC0E6)[0] | 0x40]), *app)
        d.on(1)
        if name:
            shot(name)
        got = byte("items"), byte("hover") < 128
        left, top = int.from_bytes(d.get(lbl["x0"], lbl["x0"] + 1), "little"), byte("ctxTop") * 8
        if item is None:
            button(left - 10 if left > 20 else left + 200, top + 4)
        else:
            button(left + 24, top + 1 + 14 * item + 7)
        d.on(3)
        return got[0] == count

    def typed(text):
        d.press(*text.encode(), s=0.1)
    if PART == "books":
        folder = os.path.dirname(kept)

        def files():
            other = os.path.join(folder, "books")
            return sorted(os.listdir(other)) if os.path.isdir(other) else [], open(os.path.join(folder, "BOOK.TXT")).read()
        check("no address book: the standard one", (len(links()), files(), links()[0], links()[-1]),
              (30, ([], "Standard"), "telnet://bbs.retrocampus.com:6510 Retrocampus | PETSCII boards",
               "telnet://absinthebbs.net:1940/ansi aBSiNTHE | ANSI boards"))
        check("a folder for each group", (words()[3], words()[5:9]),
              (" Which one?", [" 1  iDreamtIn8Bits BBS", " 2  PETSCII boards (9)", " 3  C128 PETSCII 80 (11)", " 4  ANSI boards (10)"]))
        shot("folders")
        d.press(DOWN_, DOWN_, DOWN_, s=0.5)
        d.press(RETURN, s=2)
        check("opened: its boards", (words()[3], byte("sel"), words()[5:14]),
              (" ANSI boards", 1, [" 1  ..  back to all", " 2  ACiD Underworld", " 3  The Bottomless Abyss", " 4  Fluph", " 5  Xibalba", " 6  Distortion",
                                   " 7  The Pharcyde", " 8  Black ICE", " 9  Agency"]))
        check("more than nine in it: the page", words()[14], " Page 1 of 2  cursor left/right, click")
        shot("folder")
        d.press(DELETE, s=2)
        check("DEL: back, the folder marked", (words()[3], byte("sel")), (" Which one?", 3))
        d.press(ord("e"), s=0.5)
        check("a folder is not changed", (byte("state"), byte("sel")), (0, 3))
        until(lambda: not byte("noted"))
        check("nor has it a board's menu", right(6, 7, 3, None, "foldermenu"), True)
        d.press(ord("2"), s=2)
        check("a digit opens one", (words()[3], words()[6]), (" PETSCII boards", " 2  Retrocampus"))
        d.press(ord("-"), s=2)
        check("moved within it", (byte("sel"), words()[6:8], [x.split()[1] for x in links()[:3]]),
              (2, [" 2  Word BBS", " 3  Retrocampus"], ["Word", "Retrocampus", "The"]))
        d.press(ord("+"), s=2)
        d.press(ord("+"), s=1)
        check("and back, not above the way back", (byte("sel"), words()[5:7]), (1, [" 1  ..  back to all", " 2  Retrocampus"]))
        d.press(ord("n"), s=1)
        typed("b.org")
        d.press(RETURN, s=2)
        check("a new one belongs to the open folder", (byte("state"), links()[-1]), (4, "telnet://b.org:23 b.org | PETSCII boards"))
        d.press(ord("g"), s=1)
        d.press(*[DELETE] * 16, s=0.1)
        typed("mine")
        d.press(RETURN, s=2)
        d.press(ord(" "), s=1)
        check("another group: that folder", (words()[3], words()[5:8], byte("sel")), (" mine", [" 1  ..  back to all", " 2  b.org", ""], 1))
        d.press(ord("d"), s=1)
        d.press(ord("y"), s=2)
        check("its last one removed: the folder is gone", (words()[3], words()[5:9]),
              (" Which one?", [" 1  iDreamtIn8Bits BBS", " 2  PETSCII boards (9)", " 3  C128 PETSCII 80 (11)", " 4  ANSI boards (10)"]))
        # the books
        d.press(ord("b"), s=2)
        check("the books", (byte("state"), words()[3:8]), (byte("state"), [" Address books", "", " In use:  Standard", "", ""]))
        shot("books")
        d.press(ord("n"), s=1)
        typed("Bruce/s web")
        d.press(RETURN, s=3)
        check("a new, empty one", (files(), links(), words()[5:7]), ((["Standard.INI"], "Bruce-s web"), [], [" 1  iDreamtIn8Bits BBS", ""]))
        d.press(ord("n"), s=1)
        typed("c.org")
        d.press(RETURN, s=2)
        d.press(ord(" "), s=1)
        check("kept in it", (links(), words()[6]), (["telnet://c.org:23 c.org"], " 2  c.org"))
        d.press(ord("b"), s=2)
        check("the other one", words()[5:8], [" In use:  Bruce-s web", "", " 1  Standard"])
        shot("books2")
        button(*dot(6, 7))
        d.on(2)
        check("changed over with a click", (files(), len(links()), words()[6]), ((["Bruce-s web.INI"], "Standard"), 30, " 2  PETSCII boards (9)"))
        d.press(ord("b"), s=2)
        d.press(ord("n"), s=1)
        typed("bruce-s WEB")
        d.press(RETURN, s=3)
        check("a name twice: not done", (files(), len(links()), words()[5]), ((["Bruce-s web.INI"], "Standard"), 30, " In use:  Standard"))
        d.press(ord("s"), s=1)
        typed("Boards 2")
        d.press(RETURN, s=3)
        check("a new one with our boards", (files(), len(links())), ((["Bruce-s web.INI", "Standard.INI"], "Boards 2"), 30))
        d.press(ord("b"), s=2)
        d.press(ord("n"), s=1)
        d.press(RETURN, s=2)
        check("no name: nothing new", (words()[5], len(files()[0])), (" In use:  Boards 2", 2))
        d.press(ord(" "), s=2)
        d.press(ord("b"), s=2)
        listed = [words()[7][4:], words()[8][4:]]
        d.press(ord("d"), s=2)
        check("remove which one?", (byte("drop"), len(files()[0])), (0x80, 2))
        d.press(ord("2"), s=2)
        check("surely that one?", (words()[3], words()[5]), (" Remove this address book?", " " + listed[1]))
        shot("bookdrop")
        d.press(ord("n"), s=2)
        check("no: still there", (words()[5], byte("drop"), len(files()[0])), (" In use:  Boards 2", 0, 2))
        d.press(ord("d"), s=2)
        button(*dot(6, 8))
        d.on(2)
        d.press(ord("y"), s=3)
        check("a click, yes: gone", (files(), words()[7], words()[8]), (([listed[0] + ".INI"], "Boards 2"), " 1  " + listed[0], ""))
        d.press(ord("d"), s=2)
        d.press(ord("x"), s=2)
        check("another key: none", (byte("drop"), len(files()[0])), (0, 1))
        d.press(ord(" "), s=2)
        d.press(ord("c"), s=1)
        d.press(RETURN, s=2)
        return
    if PART == "new":
        # the marked board, by key and by wheel
        check("the first one marked", (byte("sel"), rows()[5][3][0] > 127, rows()[6][3][0] > 127), (0, True, False))
        d.press(DOWN_)
        check("the next one", (byte("sel"), rows()[5][3][0] > 127, rows()[6][3][0] > 127, dots()), (1, False, True, []))
        d.press(DOWN_, DOWN_, DOWN_)
        check("no further than the last", byte("sel"), 2)
        d.press(WHEEL_UP)
        check("the wheel", byte("sel"), 1)
        was = links()
        # its entry
        d.press(ord("e"), s=1)
        shot("entry")
        check("its entry", (byte("state"), words()[5:9]), (4, [" N  name:    The Test Board", " A  address: 127.0.0.1:%d" % board.port,
                                                              " G  group:", " T  type:    PETSCII or ANSI by itself"]))
        d.press(ord("n"), s=1)
        typed("s!")
        pick("copy")                                # (it uses the memory of the file's text)
        d.on(3)
        d.press(RETURN, s=2)
        check("another name; the star and the others stay", links(), [was[0], "telnet://127.0.0.1:%d The Test Boards! |  | *" % board.port, was[2]])
        d.press(ord("g"), s=1)
        typed("Old|ones")
        d.press(RETURN, s=2)
        shot("group")
        check("a group with a bar in it", links()[1], "telnet://127.0.0.1:%d The Test Boards! | Old-ones | *" % board.port)
        d.press(ord("t"), s=2)
        check("the type: ANSI", (links()[1], words()[8]), ("telnet://127.0.0.1:%d/ansi The Test Boards! | Old-ones | *" % board.port, " T  type:    ANSI from the start"))
        d.press(ord("t"), s=2)
        shot("wideentry")
        check("80 columns", links()[1], "telnet://127.0.0.1:%d/80 The Test Boards! | Old-ones | *" % board.port)
        d.press(ord("a"), s=1)
        check("the address without its type", words()[5], " 127.0.0.1:%d" % board.port)
        d.press(*[DELETE] * len(str(board.port)), s=0.1)
        typed("99")
        d.press(RETURN, s=2)
        check("another address keeps it", links()[1], "telnet://127.0.0.1:99/80 The Test Boards! | Old-ones | *")
        d.press(ord("n"), s=1)
        d.press(RETURN, s=2)
        check("so does another name", links()[1], "telnet://127.0.0.1:99/80 The Test Boards! | Old-ones | *")
        d.press(ord("a"), s=1)
        d.press(*[DELETE] * 2, s=0.1)
        typed("%d" % board.port)
        d.press(RETURN, s=2)
        d.press(ord(" "), s=1)
        check("the list again, in its folder", (byte("state"), byte("sel"), words()[3], words()[5:8]),
              (0, 1, " Old-ones", [" 1  ..  back to all", " 2  The Test Boards!", ""]))
        d.press(ord("e"), s=1)
        d.press(ord("G"), s=1)
        d.press(*[DELETE] * 8, s=0.1)
        d.press(RETURN, s=2)
        check("no group: the star stays in its place", links()[1], "telnet://127.0.0.1:%d/80 The Test Boards! |  | *" % board.port)
        d.press(ord(" "), s=1)
        check("among all again", (byte("state"), byte("sel"), words()[3], words()[5:8]),
              (0, 1, " Which one?", [" 1  iDreamtIn8Bits BBS", " 2  The Test Boards!", " 3  localhost"]))
        # 80 columns: as the entry says
        d.press(RETURN, s=2)
        check("called with RETURN", (until(lambda: board.con), byte("state"), byte("cols")), (True, 2, 80 if t == "80" else 40))
        check("the right button in a board", right(5, 12, 7, None, "boardmenu"), True)
        check("beside it: nothing, all as before", (byte("state"), dots()), (2, []))
        check("hang up with it", (right(5, 12, 7, 6), until(lambda: board.con is None), byte("state")), (True, True, 0))
        check("at the bottom edge the menu lies higher", (right(38, 24, 3, None, "low"), dots()), (True, []))
        # the right button on the list: moved, a new one, removed
        check("move it down", (right(6, 6, 5, 3, "listmenu"), byte("sel"), [x.split()[0] for x in links()[1:]]),
              (True, 2, [was[2], "telnet://127.0.0.1:%d/80" % board.port]))
        d.press(ord("+"), s=2)
        check("and up", (byte("sel"), links()[2]), (1, was[2]))
        d.press(ord("+"), s=1)
        check("GUru's own stays the first", (byte("sel"), words()[5]), (1, " 1  iDreamtIn8Bits BBS"))
        check("a new one", (right(20, 16, 3, 1), byte("state")), (True, 1))
        typed("telnet://b.org:6400/ansi")
        d.press(RETURN, s=2)
        check("its entry, for a name", (byte("state"), byte("sel"), links()[-1], words()[5:7]),
              (4, 3, "telnet://b.org:6400/ansi b.org", [" N  name:    b.org", " A  address: b.org:6400"]))
        d.press(ord("d"), s=1)
        check("remove it?", (byte("state"), words()[5]), (5, " b.org"))
        d.press(ord("n"), s=1)
        check("no", (byte("state"), len(links())), (0, 4))
        d.press(ord("d"), s=1)
        d.press(ord("y"), s=2)
        check("yes", (byte("state"), links()[-1], byte("sel")), (0, was[2], 2))
        d.press(UP_, UP_, s=0.5)
        d.press(ord("e"), s=0.5)
        check("GUru's own entry: no page (a note, soon gone in the fast emulation)", (byte("sel"), byte("state")), (0, 0))
        until(lambda: not byte("noted"))
        # more than one page
        text = open(kept, newline="").read()
        open(kept, "w", newline="").write(text.replace("format=1", "".join("link=telnet://h%d.org Board %d\r\n" % (n, n) for n in range(18)) + "format=1"))
        d.press(ord("c"), s=1)
        d.press(RETURN, s=2)
        check("21 boards, nine at a time", (byte("boardN"), words()[5], words()[13], words()[14]),
              (21, " 1  iDreamtIn8Bits BBS", " 9  Board 5", " Page 1 of 3  cursor left/right, click"))
        shot("pages")
        d.press(RIGHT, s=1)
        check("page 2", (byte("sel"), words()[5], words()[14]), (9, " 1  Board 6", " Page 2 of 3  cursor left/right, click"))
        d.press(RIGHT, s=1)
        check("page 3, a short one", (byte("sel"), [w for w in words()[5:14] if w]), (18, [" 1  Board 15", " 2  Board 16", " 3  Board 17"]))
        turned = []
        for _n in range(3):                             # (a click on that row: the next page, after the last the first)
            button(*dot(6, 14))
            d.on(1.5)
            turned.append((byte("sel"), words()[5], byte("state")))
        check("by clicks: round to page 1, 2, 3", turned, [(0, " 1  iDreamtIn8Bits BBS", 0), (9, " 1  Board 6", 0), (18, " 1  Board 15", 0)])
        d.press(LEFT_, UP_, s=1)
        check("back, and over the edge", (byte("sel"), words()[13]), (8, " 9  Board 5"))
        open(kept, "w", newline="").write(text)
        d.press(ord("c"), s=1)
        d.press(RETURN, s=2)
        return
    button(*dot(6, 6))                                  # (before any menu was opened)
    d.on(1)
    check("the board, by a click", (until(lambda: board.con), byte("state")), (True, 2))
    # what has gone by
    board.con.sendall(b"\x05\x0e" + b"".join(b"lINE %d\r" % n for n in range(200)) + b"sEE HTTP://EXAMPLE.ORG/PAGE.\rwww.a-b.org/x")
    until(lambda: "ww.a-b.org/X".lower() in words()[24].lower())
    before, cursor = rows(), (byte("curX"), byte("curY"))
    d.press(WHEEL_UP, s=2)
    shot("look")
    lines = ["Line %d" % n for n in range(200)] + ["See http://example.org/page.", "WWW.A-B.ORG/X"]
    check("the wheel: what has gone by", (byte("state"), words()[2:], dots(2)), (7, lines[-23:], []))
    d.press(UP_, s=1)
    check("four lines up", words()[2:], lines[-27:-4])
    d.press(LEFT_, s=1)
    check("a page", words()[2:], lines[-49:-26])
    d.press(DOWN_, s=1)
    check("down again", words()[2:], lines[-45:-22])
    d.press(HOME_, s=3)
    check("the oldest", words()[2:], lines[:23])
    board.con.sendall(b"\rmORE")
    d.press(RIGHT, s=1)
    check("a page down", words()[2:], lines[22:45])
    d.press(CLEAR, s=1)
    d.press(DOWN_, s=1)
    check("the newest, and no further", words()[2:], lines[-23:])
    d.press(STOP, s=2)
    check("the board again, with what came meanwhile", (byte("state"), until(lambda: words()[24] == "More"), rows()[:24] == before[1:], dots()), (2, True, True, []))
    # a web address
    check("on an address: its menu, copied", (right(8, 22, 5, 1, "webmenu"), until(lambda: not byte("noted"))), (True, True))
    copied = lambda: (gulliver.scrap(d, "Text  Scrap") or b"")[6:]
    check("the address", copied(), b"http://example.org/page")
    check("www.", (right(3, 23, 5, 1), until(lambda: not byte("noted")), copied()), (True, True, b"http://WWW.A-B.ORG/X"))
    check("beside it the board's menu", right(30, 22, 7, None), True)
    board.con.sendall(b"\x93" + b"\r".join((b"IDREAMTIN8BITS.COM/FILES/", b"see a-b.nl.", b"READ.TXT v1.5 x@a.org a.org:6510 ok..nl", b"bbs.Site.Info")))
    check("the addresses' lines (none longer than 39)", until(lambda: words()[3].lower().endswith("info")), True)
    for x, y, want in ((8, 0, b"idreamtin8bits.com/files/"), (6, 1, b"a-b.nl"), (5, 3, b"bbs.site.info")):
        check("without http://: " + want.decode(), (right(x, y, 5, 1), until(lambda: not byte("noted")), copied().lower()), (True, True, b"http://" + want))
    for x, what in ((3, "a file"), (11, "a number"), (16, "mail"), (24, "a board"), (35, "dots")):
        check("no web address: " + what, right(x, 2, 7, None), True)
    board.con.sendall(b"\x93\r" + b"\r" * 21 + b"\r")
    right(0, 0, 7, None)
    # pasted
    board.got.clear()
    right(30, 10, 7, 1)
    want = b"HTTP://\xC2\xC2\xD3.S\xC9\xD4\xC5.I\xCE\xC6\xCF"                   # (the last one copied: http://BBS.sITE.iNFO)
    check("pasted: as if typed", (until(lambda: len(board.got) >= len(want)), bytes(board.got), until(lambda: not byte("pasting"))), (True, want, True))
    board.con.sendall(b"\x93" + b"\r".join(b"rOW %d" % n for n in range(24)))
    until(lambda: words()[23] == "Row 23")
    check("a screen copied with the right button", (right(30, 10, 7, 0), until(lambda: not byte("noted"))), (True, True))
    board.got.clear()
    right(30, 10, 7, 1)
    d.on(0.2)
    d.press(STOP, s=1)
    n = len(board.got)
    d.on(2)
    check("a long one stopped", (0 < n < 150, len(board.got) == n, byte("pasting"), byte("barOn")), (True, True, 0, 0))
    right(30, 10, 7, 1)
    check("the right button stops one, too", (right(30, 10, 7, None), byte("pasting")), (True, 0))
    # ANSI from the start; hung up: the menu there; the way to GUlliver
    check("hung up", (right(30, 10, 7, 6), byte("state")), (True, 0))
    check("the called one stays marked", byte("sel"), 1)
    d.press(ord("e"), s=1)
    d.press(ord("t"), s=2)
    check("ANSI", "/ansi " in links()[1], True)
    d.press(ord(" "), s=1)
    d.press(RETURN, s=2)
    check("in ANSI from the start", (until(lambda: board.con), byte("ansi"), byte("cols"), byte("kind")), (True, 1, 80, 1))
    board.con.sendall(b"\x1b[1;33mHello\r\nhttps://a.b/c d\r\n" + b"".join(b"No. %d\r\n" % n for n in range(40)))
    until(lambda: any("40" in w or "39" in w for w in words()))
    d.press(WHEEL_UP, s=2)
    d.press(HOME_, s=3)
    shot("ansilook")
    text = ["".join(chr(c) for c, _k in r).rstrip() for r in rows()[2:]]
    check("ANSI: the oldest", text, ["Hello", "https://a.b/c d"] + ["No. %d" % n for n in range(21)])
    d.click(150, 150) if t == "64" else d.mouse(150, 150)
    check("a click: the board", until(lambda: byte("state") == 2), True)
    board.con.shutdown(socket.SHUT_RDWR)
    until(lambda: byte("state") == 3)
    check("after the end, back to the list", (right(10, 10, 4, 3, "endmenu"), byte("state"), byte("cols"), dots()), (True, 0, 40, []))


def run(d, t, board):
    lbl = d.lbl

    def shot(name):
        d.shot(place(t) + "-" + name)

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
            out.append("".join(chr((c & 127) + 96) if 1 <= c & 127 <= 26 else chr(c & 127) if c & 127 < 91 else "?" for c, _k in r).rstrip())
        return out

    def dots(top=0):
        """What is wrong on the screen: cells that are not the character and the colour of the tables."""
        d.on(1)
        font = d.get(lbl["font"], lbl["font"] + 2047)
        if t == "80":
            x, xh, y = d.v.mem_get(0x3A, 0x3C, t1.VAR)       # (the pointer is drawn into the picture: not its cells)
            wide, x = 640 // byte("cols"), x + 256 * xh
            return [b for b in dots80(font) if not (x // wide <= b[0] <= (x + 16) // wide and y // 8 <= b[1] <= (y + 15) // 8) and b[1] >= top][:9]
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
        return [b for b in bad if b != cursor and b[1] >= top][:9]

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
    def pick(name):
        if not byte("barOn"):
            d.press(STOP, s=2)
        menu(45, 7)
        d.on(1)
        menu(60, ITEM[name])
    d.on(2)
    shot("list")
    lines = words()
    if PART.startswith("lost"):
        lost(t, check)
        return
    if PART != "books":
        check("the boards", lines[5:8], [" 1  iDreamtIn8Bits BBS", " 2  The Test Board", " 3  localhost"])
    check("in the machine's own characters", dots(), [])
    if PART:
        new(d, t, board, check, byte, rows, words, dots, until, shot, pick)
        return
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
    d.click(300, 180)
    d.on(1)
    d.press(STOP, s=2) if byte("barOn") else None
    check("gone, all as before", (byte("barOn"), dots()), (0, []))
    # the session as text, and the screen on the clipboard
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
    pick("copy")
    check("the screen copied", note("copied"), ("The screen is on the clipboard.", []))
    clip = gulliver.scrap(d, "Text  Scrap")
    check("its text", clip and clip[2:], b"\x17\x09\x00\x00" + "".join(x + "\r" for x in lines[-25:]).encode())
    pick("save")
    up = lambda: d.get(0x6000, 0x602F) == box
    check("the place box", until(up), True)
    d.on(3)
    shot("placebox")
    d.press(RETURN, s=3)
    check("closed", until(lambda: not up()), True)
    check("saved: a note", note("saved"), ("The session is saved.", []))
    saved = os.path.join(ROOT, "build", "uci", place(t), "Usb0", "session.txt")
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
    kept = os.path.join(ROOT, "build", "uci", place(t), "Usb0", "GEOULTRA" + "128" * (t != "64"), "data", "shared", "ADDRESS.INI")
    was = open(kept, "rb").read()
    large = was + b"link=http://example.com/%s\r\n" % (b"x" * 90) * 45       # (more than GUru reads: it leaves it alone)
    open(kept, "wb").write(large)
    d.press(STOP, s=2)
    menu(45, 7)
    d.on(1)
    menu(60, ITEM["keep"])
    d.on(3)
    check("an address book it cannot read is not written", (open(kept, "rb").read() == large, byte("known"), byte("state")), (True, 0, 2))
    open(kept, "wb").write(was)
    if not byte("barOn"):
        d.press(STOP, s=2)
    menu(45, 7)
    d.on(1)
    menu(60, ITEM["keep"])
    d.on(2)
    line = "link=telnet://127.0.0.1:%d 127.0.0.1" % board.port
    check("this board kept", (until(lambda: line in open(kept).read().splitlines()), byte("known"), byte("state")), (True, 1, 2))
    check("the others stay", [x for x in open(kept).read().splitlines() if "link=" in x.lower()][:3],
          ["link=http://example.com/ Not a board", "link=telnet://127.0.0.1:%d The Test Board | | *" % board.port,
           "LINK=telnet://localhost"])
    if not byte("barOn"):
        d.press(STOP, s=2)
    menu(45, 7)
    d.on(1)
    shot("hangup")
    menu(60, ITEM["list"])
    d.on(2)
    check("hung up with the menu", (until(lambda: board.con is None), byte("state"), byte("barOn"), dots()), (True, 0, 0, []))
    d.press(ord("c"), s=1)
    d.press(*b"127.0.0.1:1", s=0.2)
    d.press(RETURN, s=1)
    until(lambda: byte("state") == 3)                   # (4 s were not enough on a busy PC)
    d.on(0.5)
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
        pick("wide")
        check("80 columns: what was there stays", (until(lambda: byte("cols") == 80), [r[:40] for r in rows()] == before, dots()), (True, True, []))
        pet.COLS = 80
        model.__init__()
        send(b"\x93\x05\x0E" + b"".join(bytes([rnd.choice(pet.COLOURS)]) + (b"LINE %d OF 80 COLUMNS " % n * 5)[:79] + b"\r" for n in range(60)))
        check("60 lines of 80", same(), right())
        shot("wide")
        send(bytes(rnd.choice((rnd.randrange(32, 127), rnd.randrange(256))) for _ in range(3000)).replace(b"\xFF", b"x"))
        check("3000 bytes of all kinds", same(), right())
        pick("wide")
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
    before, there = rows(), os.path.join(ROOT, "build", "uci", place(t), "Usb0", "download")

    def receive(data, size, stop=None):
        """The board's side of it, until GUru's is over: what the note says."""
        sender = xmodem.Sender(data, size)
        board.got.clear()
        pick("xmodem")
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
        pick("punter")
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
    pick("copy")
    check("ANSI: the screen copied", note("copied")[0], "The screen is on the clipboard.")
    check("ANSI: its text", gulliver.scrap(d, "Text  Scrap")[-42:], b"ine 38 of it\rLine 39 of it\r+=+ : Cafe [x]\r"[-42:])
    pick("ansi")
    check("PETSCII again, empty", (until(lambda: not byte("ansi")), words() == [""] * 25, dots()), (True, True, []))
    sender = punter.Sender(data, old=False)     # in the middle of a file
    board.got.clear()
    pick("punter")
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
