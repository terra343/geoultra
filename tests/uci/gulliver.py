#!/usr/bin/env python3
"""GUlliver on GeoUltra 64 (64), or GeoUltra128 in 40 or 80 columns, in VICE with
an emulated Ultimate, its web server a small one here (no page from the Internet): the start page; an
address typed; a page that is sent on to another; its lines as weblay.py makes them
with the program's own letter widths; the end of it; a link clicked; back, where it
was; pictures in a page; a page that does not come. Screens: build/uci/gulliver-*.png.
Usage: tests/uci/gulliver.py 64|40|80 [THEME|pictures|copy|save|start|down|drive|favs|right|board|books|links|noboard|en|nl]
With the name of a theme: only the start page, in its colours; "pictures",
"copy" and so on: only those, each in a folder of its own, so that they can run side by side.
"""
import contextlib
import glob
import hashlib
import http.server
import re
import io
import shutil
import socketserver
import importlib.util
import json
import os
import subprocess
import sys
import threading
import time
import urllib.parse

from PIL import Image, ImageDraw

import vicestick
import t1
from t1 import APP, HOME, RETURN  # noqa: E402

ROOT = vicestick.ROOT
sys.path.insert(0, os.path.join(ROOT, "tests", "gulliver"))
sys.path.insert(1, os.path.join(ROOT, "tools"))
from PIL import Image, ImageChops  # noqa: E402
import weblay  # noqa: E402
import webread  # noqa: E402
from companion import webgate  # noqa: E402

spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
h1 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(h1)

THEME = sys.argv[2] if len(sys.argv) > 2 else ""
GURU = os.path.join(vicestick.ROOT, "build", "guru", "guru.cvt")
ONLY = THEME if THEME in ("pictures", "copy", "save", "start", "down", "drive", "favs", "right", "board", "books", "links", "noboard", "en", "nl") else ""
THEME = "" if ONLY else THEME
DEBUG = os.environ.get("GULLIVER_DEBUG")
APPS = os.environ.get("GULLIVER_APPS", "")      # 1: from GEOULTRA/apps/NETWORK.DNP, on no drive; full: with four drives in use
ROWS, SHORTCUT, BACK, SPACE, DOWN, UP, LEFT = 15, 0x80, 20, 32, 17, 16, 8     # web.inc, geos.inc
WHEEL_UP, WHEEL_DOWN = 0xFE, 0xFF
KEY_STOP = 22
PAGE = "<title>T</title><h1>A long page</h1>" + "".join(
    "<p>Paragraph %d has <b>bold</b> and <i>italic</i> words and <a href=/two>link %d</a>, enough of them for "
    "more than one line in both widths.<ul><li>one<li>two</ul>" % (n, n) for n in range(40)) + "<pre>a  b\n  c</pre><hr>The end"
PAGES = {"/edge": "".join("<h3><a href=/two>%s</a></h3>" % ("ab " * 3 + "i" * n + " " + "word " * 40) for n in range(8)),
         "/long": PAGE, "/two": "<h2>Page two</h2><p>Here is <a href=long>the long one</a>."}
# a text file: every letter as wide as the next, so its columns stand (LS_PRE)
TABLE = "Name          Blocks  Kind\n" + "".join(
    "%-14s%6d  %s\n" % x for x in (("GEOWRITE", 141, "application"), ("GEOPAINT", 152, "application"),
                                   ("illi WWW", 7, "document"), ("mmm...|||", 1234, "font"))) + (
    "\n10 FOR I=1 TO 10: PRINT I, I*I: NEXT\n20 IF A$<>\"\" THEN GOTO 10\n\n"
    "ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789\nabcdefghijklmnopqrstuvwxyz\n!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~\n"
    + "1234567890" * 7 + "\n")
PAGES["/table.txt"] = TABLE
AWAY = {"/moved": "/long", "/mail": "mailto:x@y.z", "/far": "/" + "f" * 300}      # (redirects)
PAGES["/copy"] = ("<title>C</title><h1>Title</h1><p>Some <b>bold</b> and <a href=/two>a link</a>.<ul><li>one<li><i>two</i><li><a href=/x>three</a><li>four</ul>"
                  "<p>The end." + "<p>More of it." * 20)
SAVED = os.path.join(ROOT, "tests", "gulliver", "pages")
FEED = open(os.path.join(SAVED, "u64-feed.json")).read()        # (idreamtin8bits.com's, saved)
PAGES["/u64-feed.json"] = FEED
PAGES["/read?a=http://example.com/b"] = "<title>B</title><p>Plain, through the Companion."
PAGES["/read?a=https://example.com/a"] = "<title>T</title><p>Through the gateway."
for _p in json.loads(FEED)["blogs"]:                    # (one post is saved: it stands for all)
    PAGES["/u64-feed/%s.txt" % _p["slug"]] = open(os.path.join(SAVED, "u64-bbcbasic-release.txt")).read()



def drawing(kind, size):
    """A picture file as a site has it: a ball before a sky, in colour."""
    f, im = io.BytesIO(), Image.linear_gradient("L").resize(size).convert("RGB")
    draw = ImageDraw.Draw(im)
    r = min(size) // 3
    x, y = size[0] // 2, size[1] // 2
    draw.ellipse((x - r, y - r, x + r, y + r), "red", "black", 6)
    draw.rectangle((0, 0, size[0] - 1, size[1] - 1), None, "black", 5)
    im.save(f, kind)
    return f.getvalue()


PICTURES = {"one": drawing("JPEG", (800, 400)), "two": drawing("PNG", (120, 60)), "none": b"<p>Not here"}
PAGES["/read?a=https://example.com/p"] = "<title>Pictures</title><p>Before it." + "".join(
    '<p><a href="/pic?a=%s">[%s]</a> and after it.' % (n, n) for n in PICTURES) + "<p>Text below them." * 20


def noise(n):
    """N bytes, every value and block different."""
    return b"".join(hashlib.sha256(b"%d" % i).digest() for i in range(n // 32 + 1))[:n]


def image():
    """An empty 1541 disk image."""
    name = os.path.join(ROOT, "build", "uci", "empty%d.d64" % os.getpid())
    subprocess.run([vicestick.localcfg.C1541, "-format", "from the net,gu", "d64", name], check=True, capture_output=True)
    data = open(name, "rb").read()
    os.remove(name)
    return data


# files: the bytes, the length the server says (None: none), and what it does after them
FILES = {"/files/program.prg": (b"\x01\x08" + noise(9998), True, ""), "/files/no%20length.bin?x=1": (noise(4096), False, ""),
         "/files/short.bin": (noise(3000), 5000, ""), "/files/huge.bin": (noise(2000), 900000, "wait"),
         "/files/slow.bin": (noise(2000), 5000, "wait"), "/files/one.bin": (b"1", True, ""),
         "/files/more-than-thirty-two-letters-long.txt": (noise(513), True, "")}
FILES["/get?a=one"] = PICTURES["one"], True, None
HALF = 0                                    # (80 columns: the first of each two dots goes into a document)
ASKED, LAN = [], ["?"]                      # the server's requests


class Gopher(socketserver.StreamRequestHandler):
    def handle(self):
        asked = self.rfile.readline().decode().rstrip("\r\n")
        ASKED.append(asked)
        at = "127.0.0.1\t%d\r\n" % self.server.server_address[1]
        self.wfile.write({"": "iWelcome to a hole of our own\t\tx\t1\r\ni%s\t\tx\t1\r\n1Another menu\tmenu\t" % ("*" * 70) + at +
                          "0A text\ta text\t" + at + "7Search here\tfind\t" + at + "9A program\tp\t" + at + ".\r\n",
                          "a text": "A text <over> Gopher\r\n  with two lines\r\n"}.get(asked, "1Found\tmenu\t" + at).encode())


class Web(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        ASKED.append(self.path)
        body = PAGES.get(self.path)
        if self.path in FILES:
            data, length, then = FILES[self.path]
            self.send_response(200)
            if not self.path.endswith(".cvt"):      # (many a site has no type for .cvt, or calls it text)
                self.send_header("Content-Type", "text/plain" if self.path.endswith(".prg") else "application/octet-stream")
            if length:
                self.send_header("Content-Length", str(len(data) if length is True else length))
            self.end_headers()
            self.wfile.write(data)
            self.wfile.flush()
            if then:
                time.sleep(60)
            return
        if self.path.startswith("/pic?"):       # (as the Companion's gateway answers)
            asked = urllib.parse.parse_qs(self.path[5:])
            try:
                body = webgate.picture(PICTURES[asked["a"][0]], int(asked["w"][0]))
            except webgate.GateError:
                self.send_error(502)
                return
            self.send_response(200)
            self.send_header("Content-Type", "application/x-gu-picture")
            self.end_headers()
            self.wfile.write(body)
            return
        if self.path.startswith("/signs"):
            signs = "@ [one] {two} a|b ~me c\\d 2^3 `x` #$_"
            body = "<title>%s</title><h1>%s</h1><p>%s<p><b>%s</b> <i>%s</i><pre>%s</pre><p><a href=/>%s</a>" % ((signs[:16],) + (signs,) * 6)
        if self.path == "/board":
            body = "<title>Boards</title><p><a href=telnet://127.0.0.1:%d>A board</a>, to call." % Web.board
        home = "/read?a=http://%s" % LAN[0]        # (at home: the gateway sends on)
        self.send_response(302 if self.path in AWAY or self.path.startswith(home) else 200 if body else 404)
        if self.path.startswith(home):
            self.send_header("Location", self.path[8:])
        if self.path in AWAY:
            self.send_header("Location", AWAY[self.path])
        self.send_header("Content-Type", "application/json" if self.path.endswith("json") else
                         "text/plain" if self.path.endswith("txt") else "text/html")
        self.end_headers()
        self.wfile.write((body or "<p>Not here").encode())

    def log_message(self, *args):
        pass


CVT = os.path.join(ROOT, "build", "gulliver", "gulliver.cvt")


def stick(name, folder, letter):
    """A stick with GUlliver's disk on drive LETTER."""
    root = vicestick.stick(name)
    home = os.path.join(root, "Usb0", folder)
    os.makedirs(home)
    subprocess.run([vicestick.localcfg.C1541, "-format", "gulliver,gu", "d81", os.path.join(home, "x.d81"),
                    ] + ["-geoswrite", GURU] * (ONLY != "noboard") + ["-geoswrite", CVT], check=True, capture_output=True)      # (GUru first: after a
    # VLIR file c1541 writes only a sequential one's first block)
    drives = "%s=/usb0/%s/x.d81\r\n" % (letter, folder)
    if APPS:                                    # (in the programs' image; "full": and no drive is free)
        os.remove(os.path.join(home, "x.d81"))
        os.makedirs(os.path.join(home, "apps"))
        shutil.copy(os.path.join(ROOT, "build", "NETWORK.DNP"), os.path.join(home, "apps"))
        drives = ""
        for x in "ABCD" if APPS == "full" else "AC":
            subprocess.run([vicestick.localcfg.C1541, "-format", "drive %s,gu" % x.lower(), "d64", os.path.join(home, x + ".d64")],
                           check=True, capture_output=True)
            drives += "%s=/usb0/%s/%s.d64\r\n" % (x, folder, x)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write("[geoultra]\r\nformat=1\r\n[drives]\r\n" + drives)
    if ONLY != "books":                         # (the address book is there: not the first start)
        os.makedirs(os.path.join(home, "data", "shared"))
        open(os.path.join(home, "data", "shared", "ADDRESS.INI"), "w").close()
    if ONLY == "nl":                            # (a language pack: signs of the system font are letters)
        os.makedirs(os.path.join(home, "lang"))
        shutil.copy(os.path.join(ROOT, "build", "packs" + "128" * folder.endswith("128"), "nl.gul"),
                    os.path.join(home, "lang"))
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + ("\r\nlanguage=nl\r\ncharset=de" if ONLY == "nl" else "") + "\r\n[desktop]\r\n" +
        ("theme=%s\r\n" % THEME if THEME else ""))
    return root


class C64:
    """GeoUltra 64 with GUlliver, as t1.Tasks has the C128."""

    def __init__(self):
        sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
        import gushvice
        gushvice.harness.VICE = os.path.join(vicestick.BIN, "x64sc")
        self.g = gushvice.Gush("gulliver" + THEME + ONLY + APPS, int(os.environ.get("C128_PORT", "6893")), [],
                               vicestick.options(stick("gulliver-64" + THEME + ONLY + APPS, "GEOULTRA", "B")))
        self.v, self.ok = self.g.v, True
        if APPS:
            self.g.runsys("/usb0/GEOULTRA/apps/NETWORK.DNP/GUlliver", 10)
        else:
            self.g.start(8, "GUlliver")

    def get(self, a, b):
        return bytes(self.v.mem_get(a, b))

    def byte(self, name):
        return self.get(self.lbl[name], self.lbl[name])[0]

    def on(self, s=1.0):
        self.v.resume()
        time.sleep(s)
        self.v.ping()

    def press(self, *codes, s=1.0):
        for c in codes:
            self.g.queue([c], s)

    def click(self, x, y):
        self.g.click(x, y)

    check = t1.Tasks.check

    def shot(self, name):
        os.replace(self.g.png(name), os.path.join(ROOT, "build", "uci", name + ".png"))


@contextlib.contextmanager
def c64():
    d = C64()
    try:
        yield d
    finally:
        d.g.stop()


@contextlib.contextmanager
def c128(columns):
    root = stick("gulliver-%d" % columns + THEME + ONLY, "GEOULTRA128", "A")
    vicestick.use128()
    with h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)
        d.get = lambda a, b: bytes(v.mem_get(a, b, APP))

        def shot(name):
            import screen128
            screen128.save_png(v.screen_pixels(vdc=columns == 80), os.path.join(ROOT, "build", "uci", name + ".png"),
                               columns == 80)
        d.shot = shot
        d.check("%d: the desktop" % columns, h1.desktop(d), True)
        for key, s in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.5), (RETURN, 5)):
            d.key(key, s)
        yield d


START = 14                              # the start page's links without addresses


def addresses(d, t, check, go, ready, text, word, shot, site, hole):
    """Addresses kept and removed, the gateway, a search (marks.s)."""
    home = os.path.join(vicestick.ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "GEOULTRA" + "128" * (t != "64"))
    kept, own = (os.path.join(home, "data", *n) for n in (("shared", "ADDRESS.INI"), ("gulliver", "SETTINGS.INI")))

    def read(name):
        return open(name).read().split("\n") if os.path.exists(name) else None

    def answer(key, words, s=1):
        """A box's question answered."""
        d.press(SHORTCUT | ord(key), s=2)
        for c in words:
            d.press(ord(c), s=0.1)
        d.press(RETURN, s=s)

    def said():
        """The message in the status line."""
        at = word("note")
        return d.get(at, at + 63).split(b"\0")[0].decode("latin1") if at > 255 else ""

    def find(words):
        """A link of the page with these words in its address clicked."""
        n = word("links")
        rows = d.byte("spots")
        for i in range(rows):
            at = [d.get(d.lbl[k] + i, d.lbl[k] + i)[0] for k in ("spotL", "spotLH", "spotRow", "spotN")]
            if words(at[3], n):
                d.click(at[0] + 256 * at[1] + 2, 33 + 10 * at[2] + 5)
                d.on(2)
                return ready()
        return False
    check("a Gopher menu", (go(hole), word("links"), text("title"), ASKED[-1]), (True, 3, "127.0.0.1", ""))
    shot("gopher")
    check("a text from it", (find(lambda i, n: i == 1), text("base"), ASKED[-1]), (True, hole + "0a%20text", "a text"))
    shot("gophertext")
    d.press(SHORTCUT | ord("b"), s=2)
    ready()
    find(lambda i, n: i == 2)
    shot("gopherask")
    for c in "two words":
        d.press(ord(c), s=0.1)
    d.press(RETURN, s=2)
    check("a search there", (ready(), ASKED[-1], text("base")), (True, "find\ttwo words", hole + "7find%09two%20words"))
    d.press(SHORTCUT | ord("r"), s=2)
    check("again: the same, not asked for", (ready(), ASKED[-1]), (True, "find\ttwo words"))
    check("a page to keep", go(site + "/two"), True)
    d.press(SHORTCUT | ord("d"), s=3)
    ready()
    shot("kept")
    check("said so", said(), "It is a favourite now.")
    check("its address kept, with its title", read(kept), ["[addresses]", "link=http://%s/two |  | *" % site, "format=1", ""])
    check("another", (go(site + "/long"), d.press(SHORTCUT | ord("d"), s=3), ready())[::2], (True, True))
    check("the same once more", (d.press(SHORTCUT | ord("d"), s=3), ready(), said())[1:], (True, "It is a favourite already."))
    two, long = "link=http://%s/two" % site, "link=http://%s/long T" % site
    want = ["[addresses]", two + " |  | *", "format=1", long + " |  | *", ""]
    check("both, once", read(kept), want)
    d.press(SHORTCUT | ord("h"), s=2)
    check("on the start page, and a link to all", (ready(), word("links"), d.byte("picCount")), (True, START + 3, 1))
    shot("addresses")
    check("clicked there", (find(lambda i, n: i == 2), text("base")), (True, "http://%s/long" % site))
    with open(kept, "a") as f:                  # (as someone may write them)
        f.write("link=http://%s/0 Zero|games\nlink=http://%s/1 One | Archives |*\nlink=http://%s/2 Two | Games\n" % ((site,) * 3))
    d.press(SHORTCUT | ord("h"), s=2)
    check("five: the three with a star, all", (ready(), word("links"), d.byte("favStars")), (True, START + 4, 3))
    shot("places")
    names = d.lbl["favNames"]
    check("the menu's names", [d.get(names + 20 * i, names + 20 * i + 19).split(b"\0")[0] for i in range(3)],
          [("http://%s/two" % site)[:19].encode(), b"T", b"One"])
    check("all of them", (find(lambda i, n: i == 4), text("base"), word("links")), (True, "gulliver:list", 7))
    shot("list")
    d.press(SHORTCUT | ord("a"), s=2)
    d.press(SHORTCUT | ord("c"), s=2)
    ready()
    got = (scrap(d, "Text  Scrap") or b"").decode("latin1")
    order = [got.find(x) for x in ("/two", "Archives", "ames", "Address books")]
    check("those without a group, then the groups by name", (order == sorted(order) and order[0] > 0, "Zero" in got, got if order != sorted(order) else ""), (True, False, ""))
    d.press(HOME, s=1)
    check("a group's page", (find(lambda i, n: i == 5), text("base"), word("links")), (True, "gulliver:list/02", 5))
    shot("group")
    check("one in it to change", (find(lambda i, n: i == 3), text("base")), (True, "gulliver:edit/04"))
    d.press(SHORTCUT | ord("b"), s=2)
    ready()
    check("back to all", (find(lambda i, n: i == 4), text("base")), (True, "gulliver:list"))
    d.press(HOME, s=1)

    def typed(words, clear):
        for _ in range(clear):
            d.press(29, s=0.1)            # (DEL)
        for c in words:
            d.press(ord(c), s=0.1)
        d.press(RETURN, s=3)
        ready()
    check("one to change", (find(lambda i, n: i == 1), text("base"), word("links")), (True, "gulliver:edit/00", 8))
    shot("edit")
    find(lambda i, n: i == 0)
    shot("editname")
    typed("Page two", 0)
    check("its name", (read(kept)[1], said()), (two + " Page two |  | *", "Changed."))
    find(lambda i, n: i == 2)                   # (the first group: Archives)
    check("into a group that is there", read(kept)[1], two + " Page two | Archives | *")
    shot("editgroup")
    check("the others to choose from, and none", word("links"), 8)
    find(lambda i, n: i == 4)
    typed("My own <one>", 8)
    check("into a new one", read(kept)[1], two + " Page two | My own  one> | *")
    find(lambda i, n: i == 4)
    check("into none", read(kept)[1], two + " Page two |  | *")
    find(lambda i, n: i == 5)
    check("not on the start page", (read(kept)[1], d.byte("favStars")), (two + " Page two", 2))
    find(lambda i, n: i == 1)
    typed("two", 3)
    check("its address the same", read(kept)[1], two + " Page two")
    find(lambda i, n: i == 1)
    typed("example.com/x", 50)
    check("another address", read(kept)[1], "link=http://example.com/x Page two")
    find(lambda i, n: i == 7)
    shot("remove")
    d.click((64 + 17 * 8 + 10) * (1 + (t == "80")), 32 + 72 + 8)
    check("removed? no", (ready(), text("base"), len(read(kept))), (True, "gulliver:edit/00", 8))
    check("no message left", said(), "")
    find(lambda i, n: i == 7)
    d.click((64 + 8 + 20) * (1 + (t == "80")), 32 + 72 + 8)
    d.on(3)
    check("removed", (ready(), text("base"), read(kept)[1], said()), (True, "gulliver:list", "format=1", "The favourite is removed."))
    shot("removed")
    if t == "64":                               # the menu "favourites", its second name
        d.click(100, 7)
        d.on(1)
        shot("favmenu")
        d.click(100, 14 + 14 * 3 + 7)
        d.on(2)
        check("one from the menu", (ready(), text("base")), (True, "http://%s/1" % site))
    with open(kept, "w") as f:
        f.write("\n".join(want[:1] + want[2:]))
    d.press(SHORTCUT | ord("h"), s=2)
    check("one left on the start page", (ready(), word("links")), (True, START + 2))
    d.press(SHORTCUT | ord("a"), s=2)
    d.press(SHORTCUT | ord("c"), s=2)
    ready()
    got = scrap(d, "Text  Scrap") or b""
    check("the start page copied: no icons in it", ([c for c in got[2:] if c > 128], b"Search\r\r" in got, b"BoingSearch" in got), ([], True, True))
    d.press(HOME, s=1)
    ready()
    for title, link, words, want in (("BoingSearch", 4, "two words", "http://boingsearch.com/?q=two%20words"),
                                     ("the search", 3, "geos", "http://frogfind.com/?q=geos")):
        find(lambda i, n: i == link)
        shot("question")
        for c in words:
            d.press(ord(c), s=0.1)
        d.press(RETURN, s=2)
        check("a link that asks: " + title, (ready(), text("base")), (True, want))
        d.press(SHORTCUT | ord("h"), s=2)
        ready()
    for _ in range(4):
        d.press(SPACE, s=0.5)
    ready()
    shot("startend")
    check("help", (find(lambda i, n: i == n - 1), text("base"), text("title")), (True, "gulliver:help", "GUlliver: help"))
    shot("help")
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    comp = os.path.join(os.path.dirname(own), "COMPANION.INI")

    def companion(address):                 # (as the Companion writes it)
        os.makedirs(os.path.dirname(comp), exist_ok=True)
        with open(comp, "w", newline="") as f:
            f.write("[gulliver]\r\nformat=1\r\ngateway=http://%s\r\n" % address)
    check("no Companion: FrogFind", (text("gateHost"), d.byte("gateKind")), ("http://frogfind.com", 0))
    companion("127.0.0.1:1")
    d.press(SHORTCUT | ord("h"), s=2)
    check("the Companion found, on the start page", (ready(), text("gateHost"), d.byte("gateKind")), (True, "http://127.0.0.1:1", 1))
    for _ in range(3):
        d.press(SPACE, s=0.5)
    ready()
    shot("companion")
    links = word("links")
    check("it does not answer: said so, with a link", (go("https://example.com/a"), word("links") - links < 0, word("lines") > 3), (True, True, True))
    shot("nogate")
    check("the links lead through FrogFind and BoingSearch", d.get(d.lbl["linkBuf"], d.lbl["linkBuf"] + 120).split(b"\0")[:2],
          [b"http://frogfind.com/read?a=https://example.com/a", b"http://boingsearch.com/browse/?url=https://example.com/a"])
    companion(site)
    d.press(SHORTCUT | ord("r"), s=2)
    check("its new address is found by itself", (ready(), text("base"), ASKED[-1]),
          (True, "http://%s/read?a=https://example.com/a" % site, "/read?a=https://example.com/a"))
    shot("newgate")
    check("a page over http through the Companion too", (go("http://example.com/b"), text("base"), text("title")),
          (True, "http://%s/read?a=http://example.com/b" % site, "B"))
    LAN[0] = site.replace("127.0.0.1", "127.0.0.2")
    check("one at home: sent on, without it", (go(LAN[0] + "/two"), text("base"), d.byte("direct")), (True, "http://%s/two" % LAN[0], 1))
    companion("127.0.0.1:1")
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    check("the Companion is away: straight to the site", (go(LAN[0] + "/two"), text("base"), d.byte("direct")),
          (True, "http://%s/two" % LAN[0], 0x81))
    check("a site that gives an error alone: other readers offered", (go(LAN[0] + "/none"), text("base"), word("lines") > 3,
          d.get(d.lbl["linkBuf"], d.lbl["linkBuf"] + 140).split(b"\0")[:2]),
          (True, "http://%s/none" % LAN[0], True, [b"http://frogfind.com/read?a=http://%s/none" % LAN[0].encode(),
                                                   b"http://boingsearch.com/browse/?url=http://%s/none" % LAN[0].encode()]))
    shot("refused")
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    companion(site)
    answer("s", "frog", 0.2)
    check("a search too", (ready(), ASKED[-1]), (True, "/?q=frog"))
    companion("127.0.0.1:1")
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    if t == "64":
        d.click(20, 7)
        d.on(1)
        shot("menu")
        check("an open menu in the menu bar's colours", {d.get(0x8C00 + 40 * y + x, 0x8C00 + 40 * y + x)[0]
              for y in range(2, 8) for x in range(12)}, {0xBF})
        d.click(20, 37)
    else:                                   # (GEOS 128 puts the pointer into the menu: the button let go there)
        x = 2 if t == "80" else 1
        d.mouse(10 * x, 7)
        d.v.mem_set(0x8505, b"\x80", APP)
        d.v.mem_set(0x39, bytes([d.v.mem_get(0x39, 0x39, t1.VAR)[0] | 0x20]), t1.VAR)
        d.on(0.5)
        d.mouse(20 * x, 36)
    d.on(2)
    shot("gateway")
    for c in site + "/":
        d.press(ord(c), s=0.1)
    d.press(RETURN, s=3)
    ready()
    check("the gateway set: before the Companion's", (read(own), text("gateHost"), d.byte("gateKind")),
          (["[gulliver]", "gateway=http://" + site, "format=1", ""], "http://" + site, 2))
    answer("s", "two words & more", 0.2)
    if t != "80":
        check("the colours under the menu again", d.get(0x8C00 + 40 * 5 + 3, 0x8C00 + 40 * 5 + 3)[0], 1)
    check("a search through it", (ready(), ASKED[-1]), (True, "/?q=two%20words%20%26%20more"))
    check("a page over https through it", (go("https://example.com/a"), text("base"), ASKED[-1]),
          (True, "http://%s/read?a=https://example.com/a" % site, "/read?a=https://example.com/a"))
    check("above it its own address", text("shownUrl"), "https://example.com/a")
    d.press(SHORTCUT | ord("d"), s=3)
    ready()
    check("kept as its own address, not the gateway's", read(kept)[-2], "link=https://example.com/a T |  | *")
    shot("gated")
    odd = site + "/two?a=%26b%2B%23%22c"
    d.press(SHORTCUT | ord("o"), s=2)
    for c in odd:
        d.press(ord(c), s=0.1)
    d.press(RETURN, s=2)
    check("an address with signs in it", (ready(), text("base")), (True, "http://" + odd))
    d.press(SHORTCUT | ord("d"), s=3)
    check("kept as it is", (ready(), any(("link=http://" + odd) in x for x in read(kept))), (True, True))


def links(d, t, check, ready, text, word, shot):
    """The start page's own links changed (startpage.s)."""
    kept = os.path.join(vicestick.ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "GEOULTRA" + "128" * (t != "64"), "data", "gulliver", "START.INI")
    said = said_by(d, word)

    def read():
        return [x[5:].rstrip() for x in open(kept).read().splitlines() if x.startswith("link=")] if os.path.exists(kept) else None

    def find(number, s=2):
        """The page's link NUMBER clicked, scrolled to first."""
        for turn in range(8):
            if turn:
                d.press(ord(" "), s=2)
            for i in range(d.byte("spots")):
                left, high, row, n = (d.get(d.lbl[k] + i, d.lbl[k] + i)[0] for k in ("spotL", "spotLH", "spotRow", "spotN"))
                if n == number:
                    d.click(left + 256 * high + 2, 33 + 10 * row + 5)
                    d.on(s)
                    return ready()
        return False

    def typed(words, clear):
        for _ in range(clear):
            d.press(29, s=0.1)
        for c in words:
            d.press(ord(c), s=0.1)
        d.press(RETURN, s=3)
        ready()
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    check("the first ones, no file", (word("links"), read()), (START, None))
    check("to change them", (find(START - 2), text("base"), word("links")), (True, "gulliver:p", 3 + 1 + 11 * 5))
    shot("links")
    # the links: new, restore, back, favourites, then five for each: itself, change, up, down, remove
    check("one of them", (find(4 + 5 + 1), text("base"), word("links")), (True, "gulliver:p/01", 6))
    shot("link")
    find(0)
    typed("Boing", 11)
    boing = "http://boingsearch.com/?q= "
    check("its name; the others are kept", (len(read() or ""), (read() or ["", ""])[1], said()), (11, boing + "Boing | Search | the whole web", "Changed."))
    find(2)
    typed("My <pages>", 6)
    check("its section", read()[1], boing + "Boing | My  pages> | the whole web")
    find(3)
    typed("", 13)
    check("no text", read()[1], boing + "Boing | My  pages> |")
    find(1)
    typed("a.org/x", 26)
    check("its address", read()[1], "http://a.org/x Boing | My  pages> |")
    shot("linkdone")
    find(4)
    ready()
    check("up: its section's third is the second now", (find(4 + 5 * 2 + 2), [x.split()[1] for x in read()[:4]]), (True, ["Search", "Boing", "FrogFind", "Wiby"]))
    d.press(HOME, s=1)
    order = [x.split()[1] for x in read()]
    check("down: the second is the third again", (find(4 + 5 + 3), [x.split()[1] for x in read()]), (True, [order[0], order[2], order[1]] + order[3:]))
    d.press(HOME, s=1)
    check("and up", (find(4 + 5 * 2 + 2), [x.split()[1] for x in read()]), (True, order))
    d.press(HOME, s=1)
    find(4 + 4)
    shot("linkremove")
    d.click((64 + 8 + 20) * (1 + (t == "80")), 32 + 72 + 8)
    d.on(3)
    ready()
    check("the first removed", (len(read()), text("base"), word("links")), (10, "gulliver:p", 4 + 10 * 5))
    d.press(HOME, s=1)
    find(0)
    typed("geos.example/", 0)
    check("a new one", (read()[-1], said(), word("links")), ("http://geos.example/  | My places |", "It is under My places.", 4 + 11 * 5))
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    shot("linkstart")
    check("the start page has them", word("links"), START)
    find(START - 2)
    find(1)
    d.click((64 + 8 + 20) * (1 + (t == "80")), 32 + 72 + 8)
    d.on(3)
    check("restored", (ready(), read(), said()), (True, None, "As it was at first."))
    big = "[addresses]\r\nformat=1\r\n" + "".join("link=http://%d.example/ A link of my own | Mine | with a text\r\n" % n for n in range(90))
    open(kept, "w", newline="").write(big)          # (more than GUlliver reads)
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    find(START - 2)
    find(4 + 3)
    d.click((64 + 8 + 20) * (1 + (t == "80")), 32 + 72 + 8)
    d.on(3)
    ready()
    check("a file it cannot read is not written over", open(kept, newline="").read() == big, True)
    os.remove(kept)


def books(d, t, check, go, ready, text, word, shot):
    """The first start without an address book, its groups, the page with the books."""
    folder = os.path.join(vicestick.ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "GEOULTRA" + "128" * (t != "64"), "data", "shared")
    said = said_by(d, word)

    def listed():
        d.press(SHORTCUT | ord("l"), s=2)
        return ready()

    def files():
        other = os.path.join(folder, "books")
        links = [x for x in open(os.path.join(folder, "ADDRESS.INI")).read().splitlines() if x.startswith("link=")]
        return sorted(os.listdir(other)) if os.path.isdir(other) else [], open(os.path.join(folder, "BOOK.TXT")).read(), len(links)

    def find(number):
        """The page's link NUMBER clicked (it is on the screen)."""
        for i in range(d.byte("spots")):
            left, high, row, n = (d.get(d.lbl[k] + i, d.lbl[k] + i)[0] for k in ("spotL", "spotLH", "spotRow", "spotN"))
            if n == number:
                d.click(left + 256 * high + 2, 33 + 10 * row + 5)
                d.on(2)
                return ready()
        return False

    def named(number, words, s=3):
        find(number)
        shot("bookname")
        for c in words:
            d.press(ord(c), s=0.1)
        d.press(RETURN, s=s)
        ready()
    check("no address book: the standard one", files(), ([], "Standard", 30))
    d.press(SHORTCUT | ord("h"), s=2)
    ready()
    check("no board has a star: only the link to all", (word("links"), d.byte("favStars")), (START + 1, 0))
    shot("bookstart")
    check("the list: a folder for each group", (listed(), word("links")), (True, 4))
    shot("booklist")
    check("its boards", (find(0), text("base"), word("links")), (True, "gulliver:list/19", 10 * 2 + 1))
    shot("bookgroup")
    listed()
    check("the books' page", (find(3), text("base"), word("links")), (True, "gulliver:books", 3))
    shot("books")
    named(0, "Web sites")
    check("a new, empty one: its list", (files(), text("base"), word("links"), said()),
          ((["Standard.INI"], "Web sites", 0), "gulliver:list", 1, "This address book is in use now."))
    shot("bookempty")
    find(0)
    shot("books2")
    check("the other one", (word("links"), find(0), files(), text("base"), word("links")), (5, True, (["Web sites.INI"], "Standard", 30), "gulliver:list", 4))
    find(3)
    named(2, "web Sites")          # (0: use the other one, 1: remove it)
    check("a name twice: not done", (files(), said()), ((["Web sites.INI"], "Standard", 30), "Not done: the name is in use, or an error."))
    find(3)
    named(3, "Two")
    check("a new one with our boards", files(), (["Standard.INI", "Web sites.INI"], "Two", 30))
    find(3)
    for x, name, want in ((20, "no", 7), (0, "yes", 5)):        # (links: two or one other, two each)
        gone = (["Standard.INI", "Web sites.INI"] if name == "no" else [x for x in files()[0]][1:], "Two", 30)
        find(1)
        shot("bookremove")
        d.click((64 + 8 + 20 + (128 if name == "no" else 0)) * (1 + (t == "80")), 32 + 72 + 8)
        d.on(3)
        ready()
        check("a book removed? " + name, (files(), text("base"), word("links")), (gone, "gulliver:books", want))
    check("said", said(), "The address book is removed.")


def pictures(d, t, check, go, ready, text, word, shot, scrolled):
    """A page's pictures (pics.s), the gateway being the test's server."""

    def byte(name, n=0):
        return d.get(d.lbl[name] + n, d.lbl[name] + n)[0]
    wide = 75 if t == "80" else 37

    def click(n):
        """Link N (from 0), on the screen, clicked; until its picture is there or not."""
        for i in range(byte("spots")):
            if byte("spotN", i) == n:
                d.click(byte("spotL", i) + 256 * byte("spotLH", i) + 4, 33 + 10 * byte("spotRow", i) + 5)
                break
        d.on(1)
        for _ in range(20):
            if not byte("picking") and byte("want", 1) == 255:
                break
            d.on(1)
        ready()
    check("a page with pictures", (go("https://example.com/p"), word("links"), byte("picCount")), (True, 3, 0))
    lines, base = word("lines"), text("base")
    shot("pictures")
    click(0)
    rows = webgate.picture(PICTURES["one"], wide)[3]
    check("a picture loaded with a click", (byte("picCount"), word("lines"), ASKED[-1], text("base"), word("top")),
          (1, lines + rows + 1, "/pic?a=one&w=%d" % wide, base, 0))
    shot("picture")
    if t != "80":                               # its dots, on the screen from the row after its link's
        dots = webgate.picture(PICTURES["one"], wide)[4:]
        y = 33 + 10 * (byte("spotRow", 0) + 1)
        last = 182 - y                          # (the page's last dot line: the picture goes on below)
        got = b"".join(d.get(at, at + 7)[k:k + 1] for n in (0, 50, last) for x in (0, 17, 36) for at, k in (
            (0xA000 + 320 * ((y + n) // 8) + 8 * (x + 1), (y + n) % 8),))
        check("its dots", got, bytes(dots[wide * n + x] for n in (0, 50, last) for x in (0, 17, 36)))
    keep = d.v.mem_get(0x3A, 0x3C)
    d.v.mem_set(0x3A, bytes([120, 0, 100]))     # (the pointer over the page)
    d.on(1)
    scrolled("over a picture", (DOWN,) * 5)
    scrolled("back over it", (UP,) * 3)
    d.press(HOME, s=1)
    ready()
    d.v.mem_set(0x3A, keep)
    click(0)
    check("once more: it is there already", (byte("picCount"), word("lines")), (1, lines + rows + 1))
    for _ in range(rows):
        d.press(DOWN, s=0.2)
    ready()
    small = webgate.picture(PICTURES["two"], wide)[3]
    click(1)
    check("a second one", (byte("picCount"), word("lines"), ASKED[-1]), (2, lines + rows + small + 2, "/pic?a=two&w=%d" % wide))
    for _ in range(small):
        d.press(DOWN, s=0.2)
    ready()
    top = word("top")
    click(2)
    check("none there: the page as it was", (byte("picCount"), word("lines"), word("top"), ASKED[-1]),
          (2, lines + rows + small + 2, top, "/pic?a=none&w=%d" % wide))
    shot("nopicture")
    if t == "64":                               # the setting, in the menu
        d.click(40, 7)
        d.on(1)
        shot("picmenu")
        check("the whole menu in its colours", {d.get(0x8C00 + 40 * y + x, 0x8C00 + 40 * y + x)[0]
              for y in range(2, 12) for x in range(4, 18)}, {0xBF})
        check("and nothing below it", d.get(0x8C00 + 40 * 13 + 5, 0x8C00 + 40 * 13 + 5), b"\x01")
        d.click(60, 14 + 14 * 5 + 7)
        d.on(3)
        ready()
        own = os.path.join(vicestick.ROOT, "build", "uci", "gulliver-64", "Usb0", "GEOULTRA", "data", "gulliver", "SETTINGS.INI")
        for _ in range(20):                     # (on a busy PC the file comes a little later)
            if os.path.exists(own):
                break
            d.on(1)
        check("always: in the settings", (byte("picsOn"), "pictures=always" in open(own).read()), (0x80, True))
        shot("always")
    else:
        d.v.mem_set(d.lbl["picsOn"], b"\x80", APP)
    d.press(SHORTCUT | ord("r"), s=3)
    ready()
    for _ in range(20):
        if byte("picCount") == 2 and word("picNext") >= 3 and not byte("picking"):
            break
        d.on(1)
    check("all of a page loaded by itself", (ready(), byte("picCount"), word("lines"), word("top")),
          (True, 2, lines + rows + small + 2, top - 1))         # (its first row was at the top: from its link on)
    check("another page: none", (go("https://example.com/a"), byte("picCount"), word("links")), (True, 0, 0))


def scrap(d, name):
    """A scrap's bytes from GeoUltra's store (src/kernal/scrap.s) in a snapshot's REU; None: not there."""
    path = os.path.join(ROOT, "build", "uci", "gulliver-%d.vsf" % os.getpid())
    d.v.dump(path)
    data = open(path, "rb").read()
    if DEBUG:
        os.rename(path, "build/uci/debug.vsf")
    else:
        os.remove(path)
    at = data.index(b"REU1764")
    end = at + int.from_bytes(data[at + 18:at + 22], "little")
    banks = data[end - (16 << 20):end][29 << 16:31 << 16]
    for e in range(2, 256, 32):
        if banks[e] and banks[e + 3:e + 19].rstrip(b"\xa0") == name.encode():
            t, s, out = banks[e + 1], banks[e + 2], b""
            while t:
                block = banks[(t - 246 << 16) + (s << 8):][:256]
                t, s = block[:2]
                out += block[2:] if t else block[2:s + 1]
            return out
    return None


def board(d, t, check, go, ready, text, shot, site, there):
    """A telnet link and a telnet address: GUru's, started with it (net.inc DIAL_*)."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("uci_guru", os.path.join(ROOT, "tests", "uci", "guru.py"))
    guru = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(guru)
    other = guru.Board()
    Web.board = other.port
    if not there:
        d.press(SHORTCUT | ord("o"), s=2)
        for c in "telnet://127.0.0.1:%d" % other.port:
            d.press(ord(c), s=0.1)
        d.press(RETURN, s=6)
        check("GUru is not there", (text("message"), other.con), ("This is a board: GUru could not be started.", None))
        check("and GUlliver goes on", (go(site + "/board"), text("base")), (True, "http://%s/board" % site))
        return
    check("a page", (go(site + "/board"), text("base")), (True, "http://%s/board" % site))
    scale, bank = 2 if t == "80" else 1, [t1.VAR] if t != "64" else []
    at = [d.get(d.lbl[k], d.lbl[k])[0] for k in ("spotL", "spotLH", "spotRow")]
    x, y = at[0] + 256 * at[1] + 2, 33 + 10 * at[2] + 5

    def click(x, y):
        for up in (0, 1):
            d.v.mem_set(0x3A, bytes((x & 255, x >> 8, y)), *bank)
            d.v.mem_set(0x8505, bytes([0x80 * up]), *([APP] if t != "64" else []))
            d.v.mem_set(0x39, bytes([d.v.mem_get(0x39, 0x39, *bank)[0] | 0x20]), *bank)
            d.on(0.7)

    def call():
        other.con = None
        click(x, y)
        for _ in range(25):
            d.on(1)
            if other.con:
                break

    call()
    shot("board")
    lbl = t1.table("guru", "guru.lbl")
    got = lambda n, size: d.get(lbl[n], lbl[n] + size - 1)
    check("GUru calls it", (other.con is not None, got("state", 1)[0], got("host", 10), got("name", 10).split(b"\0")[0]),
          (True, 2, b"127.0.0.1\0", b""))
    # the board hangs up: a key, and the page is there again
    import socket

    def until(what, seconds=30):
        for _ in range(seconds):
            if what():
                return True
            d.on(1)
        return False

    before = ASKED.count("/board")
    other.con.shutdown(socket.SHUT_RDWR)
    check("the board hangs up", until(lambda: got("state", 1)[0] == 3), True)
    d.press(ord(" "), s=6)
    check("a key: GUlliver fetches its page again", (until(lambda: ASKED.count("/board") > before), ready(), text("base")),
          (True, True, "http://%s/board" % site))
    shot("back")
    check("and goes on", (go(site + "/copy"), text("base")), (True, "http://%s/copy" % site))
    # an address in a board, by the right button (guru's menu.s, guru.s Web)
    check("the page again", (go(site + "/board"), text("base")), (True, "http://%s/board" % site))
    call()
    check("called again", (other.con is not None, until(lambda: got("state", 1)[0] == 2)), (True, True))
    before = ASKED.count("/copy")
    other.con.sendall(b"\x0EHTTP://" + site.upper().encode() + b"/\x43\x4F\x50\x59.")
    d.on(2)
    at = 160 if t == "80" else 20
    d.v.mem_set(0x3A, bytes((at, 0, 4)), *bank)
    d.v.mem_set(0xC0E6, bytes([d.get(0xC0E6, 0xC0E6)[0] | 0x40]), *([APP] if t != "64" else []))
    d.on(1)
    check("the address has a menu", got("items", 1)[0], 5)
    shot("web")
    left = int.from_bytes(got("x0", 2), "little")
    click(left + 24, got("ctxTop", 1)[0] * 8 + 8)
    check("the address opened in GUlliver", (until(lambda: ASKED.count("/copy") > before), ready(), text("base")),
          (True, True, "http://%s/copy" % site))
    # an https address: through the Companion, which GUlliver must find without its start page
    comp = os.path.join(ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "GEOULTRA" + "128" * (t != "64"),
                        "data", "gulliver", "COMPANION.INI")
    os.makedirs(os.path.dirname(comp), exist_ok=True)
    open(comp, "w").write("[gulliver]\ngateway=http://%s\n" % site)
    check("the page with the board", (go(site + "/board"), text("base")), (True, "http://%s/board" % site))
    call()
    check("called for https", (other.con is not None, until(lambda: got("state", 1)[0] == 2)), (True, True))
    other.con.sendall(b"\x0EHTTPS://EXAMPLE.COM/A.")
    d.on(2)
    d.v.mem_set(0x3A, bytes((at, 0, 4)), *bank)
    d.v.mem_set(0xC0E6, bytes([d.get(0xC0E6, 0xC0E6)[0] | 0x40]), *([APP] if t != "64" else []))
    d.on(1)
    left = int.from_bytes(got("x0", 2), "little")
    click(left + 24, got("ctxTop", 1)[0] * 8 + 8)
    asked = lambda: "/read?a=https://example.com/a" in ASKED
    check("an https address from a board: through the Companion", (until(asked), ready(), d.byte("gateKind"), text("title")),
          (True, True, 1, "T"))


def right(d, t, check, go, ready, word, text, shot, site):
    """The right button's menus (ctx.s) and what they do."""
    scale, bank = 2 if t == "80" else 1, [t1.VAR] if t != "64" else []
    home = os.path.join(vicestick.ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "GEOULTRA" + "128" * (t != "64"))
    kept = os.path.join(home, "data", "shared", "ADDRESS.INI")
    said = said_by(d, word)

    def bits(at, on, bank=bank):
        d.v.mem_set(at, bytes([d.v.mem_get(at, at, *bank)[0] | on]), *bank)

    def button(x, y, up):
        d.v.mem_set(0x3A, bytes((x & 255, x >> 8, y)), *bank)
        d.v.mem_set(0x8505, bytes([0x80 * up]), *([APP] if t != "64" else []))
        bits(0x39, 0x20)
        d.on(0.7)

    def menu(x, y, count, item, name="", held=False):
        """The menu at a dot of the screen: its ITEM of COUNT clicked (None: beside it).
        HELD: with C= and a click. VICE holds no key down for us: a held fire button of port 1
        pulls a line of the same register, which CbmHeld looks at here instead of C='s."""
        if held:                            # (VICE's joystick by the monitor, not the mouse)
            d.v.resource_set("JoyPort1Device", 37)
            d.v.joyport_set(0, 0xFF)
            d.on(1)
        d.v.mem_set(0x3A, bytes((x & 255, x >> 8, y)), *bank)
        if held:
            code, app = d.get(d.lbl["CbmHeld"], d.lbl["CbmHeld"] + 40), [APP] if t != "64" else []
            at = d.lbl["CbmHeld"] + code.index(b"\x29\x20\x60") + 1
            d.v.mem_set(at, b"\x10", *app)
            d.v.joyport_set(0, 0xEF)
            d.on(0.5)
            d.v.joyport_set(0, 0xFF)
            d.on(1)
            d.v.mem_set(at, b"\x20", *app)
        else:
            bits(0xC0E6, 0x40, [APP] if t != "64" else [])
            d.on(1.5)
        left, high = min(x, (311 if scale == 1 else 624) - 154), min(y, 199 - (14 * count + 2))
        if name:
            d.v.mem_set(0x3A, bytes(((left + 20) & 255, (left + 20) >> 8, high + 1 + 14 * (item or 0) + 7)), *bank)
            d.on(1)
            shot(name)
        if item is None:
            button(left - 10, high + 20, 0)
        else:
            button(left + 20, high + 1 + 14 * item + 7, 0)
        d.on(2)
        return ready()

    def letters():
        data = scrap(d, "Text  Scrap")
        return data and re.sub(rb"\x17...", b"", data[2:], flags=re.S).decode("latin1")

    def link(n):
        i = next(i for i in range(d.byte("spots")) if d.get(d.lbl["spotN"] + i, d.lbl["spotN"] + i)[0] == n)
        at = [d.get(d.lbl[k] + i, d.lbl[k] + i)[0] for k in ("spotL", "spotLH", "spotRow")]
        return at[0] + 256 * at[1] + 2, 33 + 10 * at[2] + 5
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import gptool
    import gwtool
    import mkappsdnp
    disk = glob.glob(os.path.join(ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "*", "x.d81"))[0]

    def document(name, find=gptool.pictures):
        for _ in range(60):                     # (the drive's image is written back by and by)
            try:
                found = dict(find(mkappsdnp.Image(disk)))
                if name in found:
                    return found[name]
            except Exception as e:              # (half written)
                print("  ", repr(e))
            d.on(2)
        return None
    page = "http://%s/copy" % site
    check("a page", (go(site + "/long"), go(site + "/copy")), (True, True))
    empty = (200 * scale, 33 + 5)
    # what was under a menu comes back, and the page is not drawn anew for it: a mark on it stays
    def picture(name):
        return os.path.join(ROOT, "build", "uci", "gulliver-%s%s-%s.png" % (t, ONLY, name))
    mark, app = 0xA000 + 320 * 20 + 8 * 25, [APP] if t != "64" else []

    def papers(before, opened):
        """The paper of the menu bar, and of the open menu over the tools and over the page."""
        above = (0, 0, before.width, before.height * 62 // 100)                     # (not the pointer: it is lower)
        left, top, right, bottom = ImageChops.difference(before.crop(above), opened.crop(above)).getbbox()

        def paper(i, *box):
            return max(i.crop(box).getcolors(1 << 16))[1]
        return [paper(before, left, top + 2, left + 40, top + 24), paper(opened, right - 90, top + 32, right - 50, top + 46),
                paper(opened, right - 44, top + 32, right - 4, top + 46), paper(opened, right - 44, bottom - 36, right - 4, bottom - 18)]

    def put_back(name, opens, x, y):
        button(x * scale, y, 1)                 # (the pointer where it is afterwards)
        shot("before")
        if t != "80":
            d.v.mem_set(mark, b"\x5A", *app)
        opens()
        d.on(2)
        shot("menu-" + name)
        button(x * scale, y, 0)
        d.on(2)
        shot("after")
        kept = t == "80" or d.v.mem_get(mark, mark, *app)[0] == 0x5A
        if t != "80":
            d.v.mem_set(mark, b"\0", *app)
            shot("after")
        with Image.open(picture("before")) as a, Image.open(picture("after")) as b, Image.open(picture("menu-" + name)) as c:
            a, b, c = (i.convert("RGB") for i in (a, b, c))
            box, shown = ImageChops.difference(a, b).getbbox(), ImageChops.difference(a, c).getbbox()
        same = not box or box[2] - box[0] <= 17 and box[3] - box[1] <= 21           # (the pointer)
        check("the menu %s: all as before it" % name, (shown is not None and shown[3] - shown[1] > 40, same, kept, d.byte("redraw"), d.byte("menuOpen")),
              (True, True, True, 0, 0))
        if name != "right":
            found = papers(a, c)
            check("the menu %s in the menu bar's colours" % name, found, found[:1] * 4)
    for name, x in zip(("geos", "page", "go", "favourites"), (9, 27, 42, 65) if t == "80" else (10, 38, 62, 90)):
        put_back(name, lambda: button(x * scale, 7, 0), 230, 150)
    put_back("right", lambda: (d.v.mem_set(0x3A, bytes((60 * scale & 255, 60 * scale >> 8, 60)), *bank), bits(0xC0E6, 0x40, app)), 250, 150)
    menu(*empty, 7, None, "ctxpage")
    check("closed beside it: nothing", (text("base"), said()), (page, ""))
    menu(*empty, 7, 4)
    check("the page's address copied", (said(), letters()), ("The page's address is on the clipboard.", page))
    menu(*empty, 7, 5, held=True)               # (with C= and a click)
    check("all copied", (said(), letters()[:12]), ("The text is on the clipboard.", "Title\r\rSome "))
    menu(*empty, 3, 1, "ctxselected")
    check("what is selected searched for", ASKED[-1][:30], "/?q=Title%20%20Some%20bold%20a")
    d.press(SHORTCUT | ord("b"), s=2)
    ready()
    menu(*empty, 7, 0)
    check("back", text("base"), "http://%s/long" % site)
    menu(*empty, 7, 1)
    check("forward", text("base"), page)
    button(5 * scale, 33 + 25, 0)                # a line dragged over
    for x in (60, 250):
        d.v.mem_set(0x3A, bytes((x * scale & 255, x * scale >> 8, 33 + 26)), *bank)
        d.on(0.7)
    button(250 * scale, 33 + 27, 1)
    check("a line selected", d.byte("selOn"), 1)
    box = PlaceBox(d, t)
    menu(*empty, 3, 2)
    box.wait()
    d.press(*b"art", s=0.3)
    d.press(RETURN, s=6)
    ready()
    gf = document("Cart", gwtool.documents)
    words = re.sub(rb"\x17...|\x11.{26}", b"", gwtool.pages(gf)[0], flags=re.S) if gf else b""
    check("only what was selected saved for geoWrite", words[words.index(b"\r\r") + 2:] if words else said(), b"Some bold and a link.\0")
    check("its page's address goes on", (go(page[7:]), text("base")), (True, page))
    menu(*link(0), 4, 3, "ctxlink")
    check("a link's address copied", (said(), letters(), text("base")), ("The page's address is on the clipboard.", "http://%s/two" % site, page))
    menu(*link(0), 4, 2)
    check("a link kept, its words the name", (said(), open(kept).read().split("\n")[1]),
          ("It is a favourite now.", "link=http://%s/two a link |  | *" % site))
    menu(*link(1), 4, 2)
    check("another one", open(kept).read().split("\n")[3], "link=http://%s/x three |  | *" % site)
    menu(120 * scale, 22, 3, 1, "ctxaddress")
    check("the copied address opened", (text("base"), text("title")), ("http://%s/two" % site, ""))
    menu(*link(0), 4, 0)
    check("a link opened", text("base"), "http://%s/long" % site)
    d.press(SHORTCUT | ord("b"), s=2)
    ready()
    box = PlaceBox(d, t)
    menu(*link(0), 4, 1)
    box.wait()
    check("what a link leads to: where to", box.asked()[2], "long")
    shot("ctxget")
    d.press(RETURN, s=3)
    for _ in range(20):
        d.on(1)
        if said().startswith("The file"):
            break
    ready()
    stick_ = os.path.join(vicestick.ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "Downloads", "long")
    check("saved as it is", (said(), open(stick_).read() == PAGE, text("base")), ("The file is saved.", True, "http://%s/two" % site))
    check("a page with pictures", go("https://example.com/p"), True)
    menu(*link(0), 2, 0, "ctxunloaded")
    d.on(4)
    ready()
    check("a picture shown", d.byte("picCount"), 1)
    menu(100 * scale, 33 + 60, 3, 0, "ctxpicture")
    check("the picture copied", said(), "The picture is on the clipboard.")
    menu(100 * scale, 33 + 60, 3, 1)
    box.wait()
    shot("ctxpaint")
    check("for geoPaint: its name", box.asked()[::2], ("Save for geoPaint as", "one"))
    d.press(RETURN, s=8)
    ready()
    drive = chr(65 + d.get(0x8489, 0x8489)[0] - 8)
    check("saved", said(), "Saved on drive %s." % drive)
    gf = document("one")
    kept_, wide = webgate.picture(PICTURES["one"], 75 if t == "80" else 37)[2:], 75 if t == "80" else 37
    wide, rows, dots = kept_[0], kept_[1], kept_[2:]
    lines = [dots[wide * n:wide * (n + 1)] for n in range(10 * rows)]
    if t == "80":                               # (every second dot)
        lines = [bytes(int("".join("%08d" % int(bin(b)[2:]) for b in n[c:c + 2])[HALF::2], 2) for c in range(0, wide - 1, 2)) for n in lines]
    cards, cols = gptool.cards_of(gf) if gf else ([], [])
    got = [b"".join(card[n % 8:n % 8 + 1] for card in cards[n // 8]) for n in range(8 * len(cards))]
    check("its dots in geoPaint", ([n for n, line in enumerate(lines) if got[n:n + 1] != [line + bytes(80 - len(line))]][:5],
                                   any(b"".join(got[len(lines):])), {c for r in cols[:(len(lines) + 15) // 16 * 2] for c in r}), ([], False, {0xBF}))
    if gf:
        open(os.path.join(ROOT, "build", "uci", "gulliver-%s-one.txt" % t), "w").write(repr([len(r) if r else r for r in gf.records]))
    menu(100 * scale, 33 + 60, 3, 2)
    box.wait()
    check("the original picture asked for", (ASKED[-1], box.asked()[2]), ("/get?a=one", "one"))
    box.cancel()
    ready()


def said_by(d, word):
    def said():
        """The message in the status line."""
        at = word("note")
        return d.get(at, at + 63).split(b"\0")[0].decode("latin1") if at > 255 else ""
    return said


def copying(d, t, check, go, ready, word, shot, scrolled, site):
    """A selection, a picture, an address to the clipboard (select.s, copy.s)."""
    scale = 2 if t == "80" else 1

    def font(style):
        return bytes((23, 9, 0, style))

    def copy():
        d.press(SHORTCUT | ord("c"), s=2)
        ready()
        at = word("note")
        return d.get(at, at + 63).split(b"\0")[0].decode("latin1") if at else ""

    def letters():
        data = scrap(d, "Text  Scrap")
        return data and (data[2:] if int.from_bytes(data[:2], "little") == len(data) - 2 else (len(data), data[:2]))

    def button(x, y, up):
        d.v.mem_set(0x3A, bytes((x & 255, x >> 8, y)), *([t1.VAR] if t != "64" else []))
        if up is not None:
            d.v.mem_set(0x8505, bytes([0x80 * up]), *([APP] if t != "64" else []))
            where = [t1.VAR] if t != "64" else []
            d.v.mem_set(0x39, bytes([d.v.mem_get(0x39, 0x39, *where)[0] | 0x20]), *where)
        d.on(0.7)

    def drag(*places):
        button(*places[0], False)
        for p in places[1:]:
            button(*p, None)
        button(*places[-1], True)
    check("a page to copy", go(site + "/copy"), True)
    check("nothing selected: its address", (copy(), letters()),
          ("The page's address is on the clipboard.", font(0) + b"http://%s/copy" % site.encode()))
    d.press(SHORTCUT | ord("a"), s=2)
    ready()
    shot("all")
    whole = (font(64) + b"Title\r\r" + font(0) + b"Some " + font(64) + b"bold" + font(0) + b" and " + font(128) +
             b"a link" + font(0) + b".\r\r- one\r- " + font(16) + b"two\r" + font(0) + b"- " + font(128) + b"three\r" + font(0) + b"- four\r\rThe end." + b"\r\rMore of it." * 20)
    check("all of it", (copy(), letters()), ("The text is on the clipboard.", whole))
    drag((5 * scale, 33 + 25), (60 * scale, 33 + 26), (250 * scale, 33 + 27))
    shot("selected")
    line = whole[whole.index(b"Some") - 4:whole.index(b"\r\r- one")]
    check("a line dragged over", (d.byte("selOn"), copy(), letters()), (1, "The text is on the clipboard.", line))
    drag((250 * scale, 33 + 45), (60 * scale, 33 + 30), (4 * scale, 33 + 25))
    check("upwards, two lines", letters() if copy() else "", line + b"\r\r- one")
    keep = d.v.mem_get(0x3A, 0x3C, *([t1.VAR] if t != "64" else []))
    d.v.mem_set(0x3A, bytes([120, 0, 100]), *([t1.VAR] if t != "64" else []))
    scrolled("with a selection", (DOWN,))
    drag((8 * scale, 33 + 105), (30 * scale, 190), (31 * scale, 190), (32 * scale, 120))
    check("dragged below the page: it scrolls", (word("top") > 1, d.byte("selOn")), (True, 1))
    d.v.mem_set(0x3A, keep, *([t1.VAR] if t != "64" else []))
    d.press(HOME, s=1)
    ready()
    d.click(200 * scale, 33 + 5)
    ready()
    check("a click: no selection", d.byte("selOn"), 0)
    check("the page with pictures", go("https://example.com/p"), True)
    d.click(d.byte("spotL") + 4, 33 + 10 * d.byte("spotRow") + 5)
    d.on(4)
    ready()
    d.click(100 * scale, 33 + 60)
    d.on(1)
    shot("picselected")
    wide = 75 if t == "80" else 37
    pic = webgate.picture(PICTURES["one"], wide)
    dots, high = pic[4:], min(144, 10 * pic[3])
    want = b""
    for y in range(high):
        row = dots[y * wide:(y + 1) * wide]
        if wide == 75:                          # (every second dot)
            bits = "".join("{:08b}".format(b) for b in row)[:37 * 16:2]
            row = bytes(int(bits[n:n + 8], 2) for n in range(0, len(bits), 8))
        want += bytes([0x80 + 37]) + row
    said, data = copy(), scrap(d, "Photo Scrap")
    many = 37 * ((high + 7) // 8)
    colours = b"\x7f\xbf" * (many // 127) + (bytes((many % 127, 0xBF)) if many % 127 else b"")
    check("a picture clicked and copied", (said, data[:3], data[3:] == want + colours, len(data)),
          ("The picture is on the clipboard.", bytes((37, high, 0)), True, 3 + len(want) + len(colours)))


BOX = os.path.join(ROOT, "build", "placebox", "placebox")
CANCEL_AT, REPLACE = (137, 179), 2                      # (placebox.s: units of 2 dots, lines)


class PlaceBox:
    """The place box (src/placebox) over GUlliver."""
    def __init__(self, d, t):
        self.d, self.scale = d, 4 if t == "80" else 2
        self.lbl = {p[2].lstrip("."): int(p[1], 16) for p in map(str.split, open(BOX + ".lbl"))}
        self.code = open(BOX + ".bin", "rb").read(48)

    def text(self, at, n=100):
        return self.d.get(at, at + n).split(b"\0")[0].decode("latin1")

    def up(self):
        return self.d.get(0x6000, 0x602F) == self.code

    def wait(self, up=True, n=40):
        for _ in range(n):
            if self.up() == up:
                self.d.on(1.5)
                return up
            self.d.on(0.5)
        return not up

    def asked(self):
        """The title, the folder and the name proposed."""
        return self.text(self.d.lbl["message"], 63), self.text(self.lbl["path"]), self.text(self.lbl["name"], 40)

    def at(self, u, y, s=2):
        self.d.click(u * self.scale + 1, y)
        self.d.on(s)

    def cancel(self):
        self.at(*CANCEL_AT)

    def place(self, name):
        names = [self.text(self.lbl["placeName"] + 9 * i, 8) for i in range(self.d.get(self.lbl["places"], self.lbl["places"])[0])]
        self.at(self.d.get(self.lbl["placeL"] + names.index(name), self.lbl["placeL"] + names.index(name))[0] + 3, 48)

    def enter(self, row):
        """A double click in the list."""
        self.at(22, 72 + 1 + 10 * row + 5, 0.2)
        self.d.v.mem_set(0x8515, b"\x1e", *([APP] if hasattr(self.d, "kernal") else []))
        self.at(22, 72 + 1 + 10 * row + 5)

    def mode(self):
        return self.d.get(self.lbl["mode"], self.lbl["mode"])[0]


def down(d, t, check, go, ready, word, shot, site, hole):
    """Files saved on the stick and on a drive (down.s), an image mounted."""
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import gwtool
    import mkappsdnp
    root = os.path.join(ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0")
    disk = glob.glob(os.path.join(root, "*", "x.d81"))[0]
    scale = 2 if t == "80" else 1
    box = PlaceBox(d, t)
    drives = lambda: [i for i, v in enumerate(d.get(0x848E, 0x8491)) if v]
    mine = drives()[0]
    drive = "AB"[mine] if mine < 2 else "?"
    FILES["/files/geos.cvt"] = (open(CVT, "rb").read(), True, "")
    FILES["/files/disk.d64"] = FILES["/files/Two.D64"] = (image(), True, "")
    FILES["/read?a=https://example.com/f/zip.zip"] = (noise(700), True, "")

    def said():
        at = word("note")
        if 0 < at < 0x400:                      # (its low byte is there, the high one not yet)
            d.on(0.2)
            at = word("note")
        return d.get(at, at + 63).split(b"\0")[0].decode("latin1") if at else ""

    def ask(address):
        """The address typed; the place box: its title, the folder, the name."""
        d.press(SHORTCUT | ord("o"), s=1)
        for c in address:
            d.press(ord(c), s=0.1)
        d.press(RETURN, s=1)
        box.wait()
        shot("down")
        return box.asked()

    def ok(name="", seconds=60):
        for c in name:
            d.press(ord(c), s=0.2)
        d.press(RETURN, s=1)
        was = ""
        for _ in range(seconds):
            d.on(1)
            was = said()
            if was and not d.byte("loading"):
                break
        ready()
        shot("downed")
        return was

    def cancel():
        box.cancel()
        for _ in range(15):
            if said():
                break
            d.on(1)
        return said()

    def got(name):
        p = os.path.join(root, "Downloads", name)
        return open(p, "rb").read() if os.path.exists(p) else None
    FOLDER = "Save the file as", "/USB0/Downloads"
    SAVED = "The file is saved."
    page = "http://%s/copy" % site
    check("a page before", go(site + "/copy"), True)
    f = site + "/files/"
    if ONLY == "down":
        check("a file: the box", ask(f + "program.prg"), (*FOLDER, "program.prg"))
        check("saved", ok(), SAVED)
        check("its bytes", got("program.prg") == FILES["/files/program.prg"][0], True)
        base = d.get(d.lbl["base"], d.lbl["base"] + 254).split(b"\0")[0].decode("latin1")
        check("the page before it again", (ready(), base, word("lines") > 5), (True, page, True))
        d.on(2)
        check("its title over it", word("titleW") < 20, True)       # ("C"; "GUlliver" is wider)
        open(os.path.join(root, "Downloads", "program.prg"), "wb").write(b"old")
        ask(f + "program.prg")
        d.press(RETURN, s=3)
        check("the name is there: replace it?", (box.up(), box.mode()), (True, REPLACE))
        check("replaced", (ok(), got("program.prg") == FILES["/files/program.prg"][0], got("program.prg~")), (SAVED, True, None))
        check("no length, a query, a space", ask(f + "no%20length.bin?x=1"), (*FOLDER, "no_length.bin"))
        check("saved too", (ok(), got("no_length.bin") == noise(4096)), (SAVED, True))
        check("one byte", (ask(f + "one.bin")[2], ok(), got("one.bin")), ("one.bin", SAVED, b"1"))
        check("a long name", (ask(f + "more-than-thirty-two-letters-long.txt")[2], ok()), ("more-than-thirty-two-letters-long.txt"[-32:], SAVED))
        check("cut off", (ask(f + "short.bin")[2], ok(), got("short.bin")), ("short.bin", "Not saved: the file did not come whole.", None))
        ask(f + "slow.bin")
        d.press(RETURN, s=4)
        shot("slow")
        d.press(KEY_STOP, s=3)
        check("stopped", (said(), got("slow.bin")), ("Stopped: the file is not saved.", None))
        ready()
        ask(f + "one.bin")
        check("Cancel", (cancel(), ready()), ("The file is not saved.", True))
        check("through the Companion", (ask("https://example.com/f/zip.zip"), ok(), got("zip.zip") == noise(700)), ((*FOLDER, "zip.zip"), SAVED, True))
        check("from Gopher", (ask(hole + "9a%20program"), ok(), (got("a_program") or b"")[:7]), ((*FOLDER, "a_program"), SAVED, b"1Found\t"))
        os.makedirs(os.path.join(root, "Aaa"))          # (the first folder there)
        ask(f + "one.bin")
        box.place("USB0")
        box.enter(1)
        check("another folder", box.asked()[1:], ("/usb0/Aaa", "one.bin"))
        check("saved there", (ok(), open(os.path.join(root, "Aaa", "one.bin"), "rb").read()), (SAVED, b"1"))
        check("the next one is proposed there", ask(f + "one.bin")[1:], ("/usb0/Aaa", "one.bin"))
        cancel()
        return
    # to a drive
    ask(f + "huge.bin")
    box.place(drive)
    check("a drive", box.asked()[1:], ("/" + drive.lower(), "huge.bin"))
    shot("drive")
    d.press(RETURN, s=1)
    box.wait(False)
    box.wait()
    check("no room there", box.asked(), ("No room there: save it as", "/" + drive.lower(), "huge.bin"))
    cancel()
    ready()
    waiting = os.path.join(root, "Downloads", "for a drive")
    check("a CVT to the drive", (ask(f + "geos.cvt")[1:], ok(), os.listdir(waiting)), (("/" + drive.lower(), "geos.cvt"), "Saved on drive %s." % drive, []))
    FILES["/files/tool.prg"] = FILES["/files/program.prg"]
    ask(f + "tool.prg")
    check("a program to the drive", (ok(), os.listdir(waiting)), ("Saved on drive %s." % drive, []))
    tool = b""
    for _ in range(60):                         # (the image is written back by and by)
        img = mkappsdnp.Image(disk)
        found = [e for e in img.entries() if e[3:19].rstrip(b"\xa0") == b"tool"]
        if found:
            tool = b"".join(b[2:] if b[0] else b[2:b[1] + 1] for b in img.chain(found[0][1], found[0][2]))
            break
        d.on(2)
    check("the program's bytes", tool == FILES["/files/tool.prg"][0], True)
    files = dict(gwtool.files_of(mkappsdnp.Image(disk)))
    check("the CVT is a GEOS file again", ("geos" in files, files["geos"].records == files["GUlliver"].records), (True, True))
    # images
    os.makedirs(os.path.join(root, "Downloads"), exist_ok=True)

    def on_stick(name):
        ask(f + name)
        box.place("USB0")
        box.enter(1)
        folder = box.asked()[1]
        d.press(RETURN, s=1)
        for _ in range(90):
            d.on(1)
            if d.byte("more") == 1:
                break
        d.on(2)
        return folder
    check("on the stick", on_stick("disk.d64"), "/usb0/Downloads")
    shot("mount")
    free = next(i for i in range(4) if i not in drives())
    at = d.lbl["message"]
    check("an image: mount it?", d.get(at, at + 40).split(b"\0")[0].decode("latin1"), "Saved. Mount it on drive %s?" % "ABCD"[free])
    d.click((64 + 8 + 20) * scale, 32 + 72 + 8)      # Yes
    for _ in range(20):
        d.on(1)
        if said().startswith("Mounted"):
            break
    ready()
    shot("mounted")
    ini = open(os.path.join(os.path.dirname(disk), "MOUNTS.INI")).read().lower()
    check("mounted", (said(), free in drives(), "/usb0/downloads/disk.d64" in ini, got("disk.d64") == FILES["/files/disk.d64"][0]),
          ("Mounted on drive %s." % "ABCD"[free], True, True, True))
    on_stick("Two.D64")
    d.click((64 + 17 * 8 + 20) * scale, 32 + 72 + 8)                                    # No
    d.on(3)
    ready()
    check("not mounted", (said(), len(drives())), (SAVED, 2))


def saving(d, t, check, go, ready, word, shot, site):
    """Pages as geoWrite documents on the stick's disk (save.s), read back with tools/gwtool.py."""
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import gwtool
    import mkappsdnp
    disk = glob.glob(os.path.join(ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "*", "x.d81"))[0]

    def save(name, back):
        """C= W, `back` letters of the name rubbed out, `name` typed; the status line."""
        d.press(SHORTCUT | ord("w"), s=3)
        PlaceBox(d, t).wait()
        shot("saveas")
        for _ in range(back):
            d.press(29 if t == "64" else 29, s=0.2)
        for c in name:
            d.press(ord(c), s=0.2)
        d.press(RETURN, s=6)
        ready()
        at = word("note")
        shot("saved")
        return d.get(at, at + 63).split(b"\0")[0].decode("latin1") if at else ""

    def document(name):
        for _ in range(60):                     # (the drive's image is written back by and by)
            try:
                found = dict(gwtool.documents(mkappsdnp.Image(disk)))
                if name in found:
                    return found[name]
            except Exception as e:              # (half written)
                print("  ", repr(e))
            d.on(2)
        return None

    def plain(gf):
        """Its text without styles and rulers, a picture as {width x height}; what is wrong with its pages."""
        out, wrong, records = "", [], gwtool.pages(gf)
        for n, r in enumerate(records):
            if r[0] != 17 or r[27] != 23:
                wrong.append((n, "start"))
            i, last = 27, 0
            while i < len(r):
                if r[i] == 23:
                    if last == 23:
                        wrong.append((n, "two styles"))
                    last, i = 23, i + 4
                    continue
                last = r[i]
                if r[i] == 16:
                    out += "{%d x %d: %d}" % (r[i + 1], r[i + 2] + 256 * r[i + 3], r[i + 4])
                    i += 5
                    continue
                if r[i] == 0 and (n < len(records) - 1 or i < len(r) - 1):
                    wrong.append((n, "zero"))
                out += chr(r[i]) if r[i] else ""
                i += 1
            if (r[-1] == 0) != (n == len(records) - 1):
                wrong.append((n, "end"))
        return out, wrong
    check("a page to save", go(site + "/copy"), True)
    drive = "%s" % chr(65 + d.get(0x8489, 0x8489)[0] - 8)
    check("saved, by its title and a name", save("opy", 0), "Saved on drive %s." % drive)
    gf = document("Copy")
    check("the document is there", gf is not None and gwtool.version(gf), "2.1")
    check("an inch from both edges", gwtool.pages(gf)[0][1:25], b"".join(x.to_bytes(2, "little") for x in [80] + 9 * [560] + [80]) + b"\x10\0")
    today = "20%02d-%02d-%02d" % tuple(d.get(0x8516, 0x8518))       # (GEOS's: in the fast emulation it may be tomorrow)
    top = "C\rhttp://%s/copy\rSaved %s\r\r" % (site, today)
    check("its text", plain(gf), (top + "Title\r\rSome bold and a link.\r\r- one\r- two\r- three\r- four\r\rThe end." + "\r\rMore of it." * 20, []))
    box = PlaceBox(d, t)
    d.press(SHORTCUT | ord("w"), s=3)
    box.wait()
    check("the box, on a drive only", (box.asked(), box.text(box.lbl["placeName"], 8)), (("Save for geoWrite as", "/" + drive.lower(), "C"), drive))
    d.press(*b"opy", s=0.3)
    d.press(RETURN, s=3)
    check("the same name again: replace it?", (box.up(), box.mode()), (True, REPLACE))
    box.cancel()
    ready()
    check("Cancel: nothing saved", (document("Copy") is not None, sorted(n for n, _gf in gwtool.documents(mkappsdnp.Image(disk)))), (True, ["Copy"]))
    d.press(SHORTCUT | ord("w"), s=3)
    box.wait()
    d.press(*b"opy", s=0.3)
    d.press(RETURN, s=3)
    d.press(RETURN, s=6)
    ready()
    check("replaced", box.text(word("note"), 60), "Saved on drive %s." % drive)
    again = document("Copy")
    check("its text again", plain(again) if again else None, (top + "Title\r\rSome bold and a link.\r\r- one\r- two\r- three\r- four\r\rThe end." + "\r\rMore of it." * 20, []))
    PAGES["/slash"] = "<title>/pub/cbm/geos/deskacc/</title><p>Files"
    check("a title with slashes", go(site + "/slash"), True)
    d.press(SHORTCUT | ord("w"), s=3)
    box.wait()
    check("its name", box.asked()[1:], ("/" + drive.lower(), "pub-cbm-geos-des"))
    box.cancel()
    ready()
    check("a long page", go(site + "/long"), True)
    said = save("", 0)
    check("saved", said, "Saved on drive %s." % drive)
    name = next(iter(re.findall("<title>(.*?)</title>", PAGE)), "")[:16].rstrip()
    gf = document(name)
    got, wrong = plain(gf) if gf else ("", ["none"])
    words = lambda s: "".join(re.sub(r"<[^>]*>", "", s).split())
    copied = d.press(SHORTCUT | ord("a"), s=3) or d.press(SHORTCUT | ord("c"), s=3)
    clip = re.sub(rb"\x17...", b"", scrap(d, "Text  Scrap")[2:], flags=re.S).decode("latin1")
    # (without line ends: none are left at a page's top)
    check("all of its text, in pages", (len(gwtool.pages(gf)) > 1, wrong, got.split("\r\r", 1)[1].replace("\r", "").startswith(clip.replace("\r", ""))), (True, [], True))
    PAGES["/run"] = "<title>Run</title><p>" + "word " * 690 + "x" * 6000 + " end"      # (no space where a page must end)
    check("a page with a run of letters", go(site + "/run"), True)
    check("saved", save("", 0), "Saved on drive %s." % drive)
    gf = document("Run")
    got, wrong = plain(gf) if gf else ("", ["none"])
    check("all of it, in pages", (wrong, got.count("word"), got.count("x"), got.rstrip()[-4:], gf and max(map(len, gwtool.pages(gf))) < 0xFF0), ([], 690, 6000, " end", True))
    check("the page with pictures", go("https://example.com/p"), True)
    d.click(d.byte("spotL") + 4, 33 + 10 * d.byte("spotRow") + 5)
    d.on(4)
    ready()
    check("saved with a picture", save(" too", 0), "Saved on drive %s." % drive)
    gf = document("Pictures too")
    got, wrong = plain(gf) if gf else ("", ["none"])
    pic = gf.records[64]
    open(os.path.join(ROOT, "build", "uci", "gulliver-%s.d81" % t), "wb").write(open(disk, "rb").read())
    check("the picture in its place", (wrong, re.search(r"\r\[" + list(PICTURES)[0] + r"\]\r\{37 x %d: 64\}\r\w" % pic[1], got) is not None, pic[0], len(pic)), ([], True, 37, 5487))


def main():
    machine = sys.argv[1]
    del sys.argv[1:]
    with c64() if machine == "64" else c128(int(machine)) as d:
        d.lbl = t1.table("gulliver", "gulliver.lbl")
        run(d, machine)
        sys.exit(0 if d.ok else 1)


def run(d, t):
    def shot(name):
        d.shot("gulliver-%s%s-%s" % (t, ONLY, name))

    def check(title, got, want):            # (what follows needs it: the first that fails ends the test)
        d.check("%s: %s" % (t, title), got, want)
        if not d.ok:
            shot("failed")
            sys.exit(1)

    def word(name):
        return int.from_bytes(d.get(d.lbl[name], d.lbl[name] + 1), "little")

    def text(name):
        return d.get(d.lbl[name], d.lbl[name] + 254).split(b"\0")[0].decode("latin1")

    def ready(seconds=20):
        for n in range(seconds):
            d.on(1)
            if DEBUG:
                print(" ", n, *("%s %d" % (k, f(k)) for k, f in (("loading", d.byte), ("redraw", d.byte), (
                    "drawn", d.byte), ("lines", word), ("total", word), ("hState", d.byte))))
            if not d.byte("loading") and not d.byte("redraw") and d.byte("drawn") >= min(ROWS, word("lines")):
                d.on(0.5)                   # (the bar and the status line after it)
                return True
        return False

    def go(address):
        d.press(SHORTCUT | ord("o"), s=2)
        for c in address:
            d.press(ord(c), s=0.1)
        shot("typed")
        d.press(RETURN, s=0.2)
        return ready()
    check("the start page", (ready(), text("base")), (True, "gulliver:start"))
    shot("start" + THEME)
    # the menu bar, the title bar, the buttons, the address, the page, the scroll bar, the status line
    colours = {"": "BF BF BF 01 01 BF 1C", "Night": "10 3B 10 FB FB FB 30", "Wheels": "61 B3 61 01 01 61 B3"}
    if t != "80":
        got = [d.get(0x8C00 + 40 * y + x, 0x8C00 + 40 * y + x)[0]
               for x, y in ((3, 0), (20, 1), (2, 2), (30, 3), (5, 10), (39, 10), (9, 24))]
        want = list(bytes.fromhex(colours[THEME]))
        if THEME == "Wheels":                               # (a solid title bar: ink and paper changed places)
            want[1] = 0x3B
        check("the theme's colours", got, want)
    if THEME:
        return
    server = http.server.ThreadingHTTPServer(("", 0), Web)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    site = "127.0.0.1:%d" % server.server_port
    gopher = socketserver.ThreadingTCPServer(("127.0.0.1", 0), Gopher)
    threading.Thread(target=gopher.serve_forever, daemon=True).start()
    check("a page sent on", (go(site + "/moved"), text("base")), (True, "http://%s/long" % site))
    for path in ("/mail", "/far"):              # (once: not the same address again and again)
        check("a page sent nowhere: " + path, (go(site + path), ASKED.count(path), [a for a in ASKED if "ff" in a]), (True, 1, []))
    check("a page sent on again", (go(site + "/moved"), text("base")), (True, "http://%s/long" % site))
    shot("long")
    widths = d.get(d.lbl["widths"], d.lbl["widths"] + 95)
    doc = webread.read(PAGE.encode())[0]
    model = weblay.layout(doc, word("layWidth"), d.byte("layStep"),
                          lambda c, s: d.byte("fixW") if s & weblay.S_PRE else widths[c - 32] + bool(s & (weblay.S_BOLD | weblay.S_HEAD)))
    check("its lines", word("lines"), len(model))

    def scrolled(name, keys, pause=1.5):
        """The picture moved by the keys is the one drawn anew there."""
        for k in keys:
            d.press(k, s=pause)
        ready()
        at, links = word("top"), sorted(spots())
        d.on(1)
        shot("moved")
        poke(d.lbl["redraw"], b"\1")
        ready()
        for _ in range(4):                  # (80 columns: the pointer, drawn too, is off for a moment
            d.on(1)                         # when the kernal draws)
            shot("anew")
            with Image.open(picture("moved")) as a, Image.open(picture("anew")) as b:
                box = ImageChops.difference(a.convert("RGB"), b.convert("RGB")).getbbox()
            same = not box or t == "80" and box[2] - box[0] <= 16 and box[3] - box[1] <= 20     # (in one of them only)
            if same:
                break
        check("scrolled %s: as drawn anew" % name, (same, links == sorted(spots()), word("top") == at, at > 0), (True,) * 4)

    def poke(address, data):
        d.v.mem_set(address, data, *([APP] if t != "64" else []))

    def spots():
        n = d.byte("spots")
        return list(zip(*(d.get(d.lbl[k], d.lbl[k] + n - 1) for k in (
            "spotRow", "spotL", "spotLH", "spotR", "spotRH", "spotN", "spotNH")))) if n else []

    def picture(name):
        return os.path.join(ROOT, "build", "uci", "gulliver-%s%s-%s.png" % (t, ONLY, name))
    if ONLY == "start":                         # (icons and headings on the last line, half of them left behind)
        d.press(SHORTCUT | ord("h"), s=2)
        ready()

        def bottom():
            return bytes(d.v.mem_get(0xA000 + 23 * 320, 0xA000 + 25 * 320 - 1, *([APP] if t != "64" else [])))
        said = bottom() if t != "80" else b""
        for n in range(1, 13):
            scrolled("the start page, line %d" % n, (DOWN,), 0.5)
        if said:
            check("the bottom line as it was", bottom() == said, True)
        # (a full line of a link: its last space, underlined, reaches the page's last cell)
        check("links as wide as the page", go(site + "/edge"), True)
        for n in (1, 2, 3):
            scrolled("wide links, line %d" % n, (DOWN,), 0.5)
        return
    if ONLY == "favs":
        addresses(d, t, check, go, ready, text, word, shot, site, "gopher://127.0.0.1:%d/" % gopher.server_address[1])
        return
    def keys():
        """The kernal's keyboard (keytabs.inc): the letter Y and Z change places at."""
        lbl = open(os.path.join(ROOT, "build", "kernal%s.lbl" % ("64" if t == "64" else "128"))).read()
        at = int(re.search(r"al (\w+) \.keyNormal\n", lbl)[1], 16)
        rows = [bytes(d.v.mem_get(at + 9, at + 12, *bank)) for bank in ([[]] if t == "64" else [[t1.VAR], [APP]])]
        return "".join(chr(r[3]) for r in rows if r[:3] == b"3wa"[:3] or r[:3] == b"wa4")
    if ONLY in ("en", "nl"):                    # (the two pictures are to be the same: signs())
        check("a page with signs", (go(site + "/signs~[a]@{b}|c"), text("base")), (True, "http://%s/signs~[a]@{b}|c" % site))
        d.on(1)
        shot("signs-" + ONLY)
        if ONLY == "nl":
            page = []
            for name in ("en", "nl"):
                with Image.open(picture("signs-" + name).replace(t + "nl-", t + name + "-")) as im:
                    im = im.convert("RGB")
                    page.append([im.crop((0, 0, im.width, im.height // 13)).tobytes(), im.crop((0, im.height // 4, im.width, im.height)).tobytes()])
            check("the English keyboard", keys(), "z")
            d.press(SHORTCUT | ord("q"), s=6)
            check("the setting's afterwards", keys(), "y")
            check("as in English (run `en` first)", (page[0][0] == page[1][0], page[0][1] == page[1][1]), (True, True))
        return
    if ONLY == "links":
        links(d, t, check, ready, text, word, shot)
        return
    if ONLY == "books":
        books(d, t, check, go, ready, text, word, shot)
        return
    if ONLY in ("board", "noboard"):
        board(d, t, check, go, ready, text, shot, site, ONLY == "board")
        return
    if ONLY:                                    # (the gateway as the Companion writes it)
        comp = os.path.join(ROOT, "build", "uci", "gulliver-" + t + ONLY, "Usb0", "GEOULTRA" + "128" * (t != "64"),
                            "data", "gulliver", "COMPANION.INI")
        os.makedirs(os.path.dirname(comp), exist_ok=True)
        open(comp, "w").write("[gulliver]\ngateway=http://%s\n" % site)
        d.press(SHORTCUT | ord("h"), s=2)
        ready()
        if ONLY == "copy":
            copying(d, t, check, go, ready, word, shot, scrolled, site)
        elif ONLY in ("down", "drive"):
            down(d, t, check, go, ready, word, shot, site, "gopher://127.0.0.1:%d/" % gopher.server_address[1])
        elif ONLY == "right":
            right(d, t, check, go, ready, word, text, shot, site)
        elif ONLY == "save":
            saving(d, t, check, go, ready, word, shot, site)
        else:
            pictures(d, t, check, go, ready, text, word, shot, scrolled)
        return
    keep = d.v.mem_get(0x3A, 0x3C)
    d.v.mem_set(0x3A, bytes([120, 0, 100]))         # the pointer over the page
    d.on(1)
    scrolled("a line", (DOWN,))
    scrolled("by the wheel", (WHEEL_DOWN,) * 3)
    scrolled("back", (UP, WHEEL_UP))
    was, moved = word("top"), []
    for bits in (0x88, 0x84):                       # (a click of the wheel as the mouse driver leaves it: guMouse2)
        poke(0xC0E6, bytes([bits]))
        d.on(1)
        ready()
        moved.append(word("top") - was)
    check("the mouse's wheel, down and up", (moved[0] > 0, moved[1]), (True, 0))
    scrolled("many keys at once", (DOWN,) * 7 + (WHEEL_UP, DOWN, WHEEL_DOWN, UP, UP, DOWN), 0.05)
    scrolled("a page and back", (SPACE, SPACE, LEFT))
    d.press(HOME, s=1)
    d.v.mem_set(0x3A, keep)
    check("at the top again", (ready(), word("top")), (True, 0))
    for _ in range(2):
        d.press(SPACE, s=2)
    check("two pages down", (word("top"), ready()), (2 * (ROWS - 1), True))
    shot("down")
    spot = [d.byte(k) for k in ("spotL", "spotLH", "spotRow")]
    d.click(spot[0] + 256 * spot[1] + 4, 33 + 10 * spot[2] + 5)
    d.on(2)
    check("a link clicked", (ready(), text("base")), (True, "http://%s/two" % site))
    shot("two")
    d.press(BACK, s=2)
    check("back, where it was", (ready(), text("base"), word("top")), (True, "http://%s/long" % site, 2 * (ROWS - 1)))
    for _ in range(20):
        d.press(SPACE, s=0.3)
    check("the page's end", (ready(), word("top")), (True, len(model) - ROWS))
    shot("end")
    wide = 1 + (t == "80")
    top = word("top")
    for title, x, y, want in (("the arrow up", 315, 35, top - 1), ("and down", 315, 180, top),
                              ("above the thumb", 315, 60, top - (ROWS - 1)), ("below it", 315, 172, top)):
        d.click(x * wide, y)
        d.on(1)
        check("the scroll bar: " + title, (ready(), word("top")), (True, want))
    for title, x, want in (("home", 56, "gulliver:start"), ("back", 8, "http://%s/long" % site),
                           ("forward", 24, "gulliver:start"), ("load again", 40, "gulliver:start")):
        d.click(x * wide, 23)
        d.on(2)
        check("the button: " + title, (ready(), text("base")), (True, want))
    d.click(200 * wide, 23)                                 # (the address: asked for)
    d.on(2)
    shot("ask")
    for c in site + "/two":
        d.press(ord(c), s=0.1)
    d.press(RETURN, s=0.2)
    check("a click on the address", (ready(), text("base")), (True, "http://%s/two" % site))
    feed = webread.read(webread.feed_html(FEED.encode()))
    check("idreamtin8bits.com's posts", (go(site + "/u64-feed.json"), word("links")), (True, len(feed[1])))
    shot("feed")
    spot = [d.byte(k) for k in ("spotL", "spotLH", "spotRow")]
    d.click(spot[0] + 256 * spot[1] + 4, 33 + 10 * spot[2] + 5)
    d.on(2)
    check("a post", (ready(), text("base"), word("lines") > 100),
          (True, "http://%s%s" % (site, urllib.parse.urlsplit(feed[1][0].decode()).path), True))
    shot("post")
    check("a text file in the fixed font", (go(site + "/table.txt"), word("lines")), (True, len(TABLE.splitlines())))
    shot("table")
    addresses(d, t, check, go, ready, text, word, shot, site, "gopher://127.0.0.1:%d/" % gopher.server_address[1])
    pictures(d, t, check, go, ready, text, word, shot, scrolled)
    copying(d, t, check, go, ready, word, shot, scrolled, site)
    saving(d, t, check, go, ready, word, shot, site)
    check("no server there", (go("127.0.0.1:1/x"), word("lines") > 2, d.byte("loading")), (True, True, 0))
    shot("none")


if __name__ == "__main__":
    main()
