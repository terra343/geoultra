#!/usr/bin/env python3
"""GUlliver on GeoUltra128 in 40 or 80 columns, x128 with an emulated Ultimate,
its web server a small one here (no page from the Internet): the start page; an
address typed; a page that is sent on to another; its lines as weblay.py makes them
with the program's own letter widths; the end of it; a link clicked; back, where it
was; a page that does not come. Pictures: build/uci/gulliver-*.png.
Usage: tests/uci/gulliver.py 40|80
"""
import http.server
import importlib.util
import os
import subprocess
import sys
import threading

import vicestick
import t1
from t1 import APP, HOME, RETURN

ROOT = vicestick.ROOT
sys.path.insert(0, os.path.join(ROOT, "tests", "gulliver"))
import weblay  # noqa: E402
import webread  # noqa: E402

spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
h1 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(h1)

DEBUG = os.environ.get("GULLIVER_DEBUG")
ROWS, SHORTCUT, BACK, SPACE, DOWN = 16, 0x80, 20, 32, 17        # web.inc, geos.inc
PAGE = "<title>T</title><h1>A long page</h1>" + "".join(
    "<p>Paragraph %d has <b>bold</b> and <i>italic</i> words and <a href=/two>link %d</a>, enough of them for "
    "more than one line in both widths.<ul><li>one<li>two</ul>" % (n, n) for n in range(40)) + "<pre>a  b\n  c</pre><hr>The end"
PAGES = {"/long": PAGE, "/two": "<h2>Page two</h2><p>Here is <a href=long>the long one</a>."}


class Web(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = PAGES.get(self.path)
        self.send_response(302 if self.path == "/moved" else 200 if body else 404)
        if self.path == "/moved":
            self.send_header("Location", "/long")
        self.send_header("Content-Type", "text/html")
        self.end_headers()
        self.wfile.write((body or "<p>Not here").encode())

    def log_message(self, *args):
        pass


def main():
    columns = int(sys.argv.pop(1))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Web)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    site = "127.0.0.1:%d" % server.server_port
    root = vicestick.stick("gulliver-%d" % columns)
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    disk = os.path.join(home, "a.d81")
    subprocess.run(["c1541", "-format", "gulliver,gu", "d81", disk, "-geoswrite",
                    os.path.join(ROOT, "build", "gulliver", "gulliver.cvt")], check=True, capture_output=True)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.d81\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=0.9.5\r\n[desktop]\r\n")
    vicestick.use128()
    with h1.start(root, columns) as v:
        d = t1.Tasks(v, columns)
        t = "%d: " % columns

        def shot(name):
            import screen128
            screen128.save_png(v.screen_pixels(vdc=columns == 80),
                               os.path.join(ROOT, "build", "uci", "gulliver-%d-%s.png" % (columns, name)), columns == 80)

        def word(name):
            return int.from_bytes(bytes(v.mem_get(d.lbl[name], d.lbl[name] + 1, APP)), "little")

        def text(name):
            return bytes(v.mem_get(d.lbl[name], d.lbl[name] + 254, APP)).split(b"\0")[0].decode("latin1")

        took = [0]

        def ready(seconds=20):
            for _ in range(seconds):
                d.on(1)
                took[0] += 1
                if DEBUG:
                    print(" ", took[0], *("%s %d" % (n, f(n)) for n, f in (("loading", d.byte), ("redraw", d.byte), (
                        "drawn", d.byte), ("lines", word), ("total", word), ("hState", d.byte), ("menuNumber", lambda _n: v.mem_get(
                            0x84B7, 0x84B7, APP)[0]))))
                if not d.byte("loading") and not d.byte("redraw") and d.byte("drawn") >= min(ROWS, word("lines")):
                    return True
            return False

        def go(address):
            d.press(SHORTCUT | ord("o"), s=2)
            for c in address:
                d.press(ord(c), s=0.1)
            shot("typed")
            took[0] = 0
            d.press(RETURN, s=0.2)
            return ready()

        def check(title, got, want):            # (what follows needs it: the first that fails ends the test)
            d.check(t + title, got, want)
            if not d.ok:
                shot("failed")
                sys.exit(1)
        check("the desktop", h1.desktop(d), True)
        for key, s in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.5), (RETURN, 5)):
            d.key(key, s)
        d.lbl = t1.table("gulliver", "gulliver.lbl")
        check("the start page", (ready(), text("base")), (True, "gulliver:start"))
        shot("start")
        check("a page sent on", (go(site + "/moved"), text("base")), (True, "http://%s/long" % site))
        print("  (%s: %d bytes, %d s)" % (t[:-2], len(PAGE), took[0]))
        shot("long")
        widths = bytes(v.mem_get(d.lbl["widths"], d.lbl["widths"] + 95, APP))
        doc = webread.read(PAGE.encode())[0]
        model = weblay.layout(doc, word("layWidth"), d.byte("layStep"),
                              lambda c, s: widths[c - 32] + bool(s & (weblay.S_BOLD | weblay.S_HEAD)))
        check("its lines", word("lines"), len(model))
        for _ in range(2):
            d.press(SPACE, s=2)
        check("two pages down", (word("top"), ready()), (2 * (ROWS - 1), True))
        shot("down")
        n = 0
        spot = [v.mem_get(d.lbl[k] + n, d.lbl[k] + n, APP)[0] for k in ("spotL", "spotLH", "spotRow")]
        d.click(spot[0] + 256 * spot[1] + 4, 28 + 10 * spot[2] + 5)
        d.on(2)
        check("a link clicked", (ready(), text("base")), (True, "http://%s/two" % site))
        shot("two")
        d.press(BACK, s=2)
        check("back, where it was", (ready(), text("base"), word("top")),
                (True, "http://%s/long" % site, 2 * (ROWS - 1)))
        for _ in range(30):
            d.press(SPACE, s=0.5)
        check("the page's end", (ready(), word("top")), (True, len(model) - ROWS))
        shot("end")
        check("no server there", (go("127.0.0.1:1/x"), word("lines") > 2, d.byte("loading")), (True, True, 0))
        shot("none")
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
