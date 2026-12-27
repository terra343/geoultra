#!/usr/bin/env python3
"""The Companion's gateway to the web (tools/companion/webgate.py), against a web
server of the test's own on this PC: pages made simple, links led through the
gateway, redirects, other files, errors, and what it must refuse.
Usage: tests/companion/test_webgate.py   (or make test-companion)
"""
import http.client
import http.server
import json
import random
import re
import threading
import urllib.parse

from fakes import check, finish
from companion import webgate

PAGE = """<!doctype html><html><head><title>A \u201cpage\u201d &amp; more</title>
<style>p { color: red }</style><script>if (a < b) document.write("<p>no</p>")</script></head>
<body><nav><a href="/menu">Menu</a></nav><main><h1>Heading</h1>
<p>Some   text with <strong>bold</strong>, <em>slanted</em> and a <a href="other.html?x=1&amp;y=2#part">link</a>.</p>
<ul><li>One<li>Two</ul><img src="a.png" alt="A picture"><pre>  two
    lines</pre><table><tr><td>a</td><td>b</td></tr></table>
<a href="javascript:alert(1)">none</a><a href="#here">place</a> \u20ac \u2013 caf\u00e9 &lt;tag&gt;<div hidden>secret</div></main>
<footer>Foot</footer></body></html>"""
FILE = random.Random(1).randbytes(3000)


class Site(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        seen.append((self.path, self.headers["User-Agent"]))
        others.append(self.headers["API-Key"])
        where = self.path.split("?")[0]
        if where == "/small":
            keys.append(self.headers["API-Key"])
        status, kind, data, more = {
            "/wiki-en/w/api.php": (200, "application/json", json.dumps({"query": {"search": [{
                "title": "GEOS (8-bit)", "snippet": 'An <span class="x">old</span> system'}]}}).encode(), ()),
            "/small": (200, "application/json", b'{"results": [{"title": "Small site", "url": "http://a.b/", '
                       b'"description": "Words"}]}', ()) if self.headers["API-Key"] == "my key"
            else (429, "application/json", b"{}", ()),
            "/page": (200, "text/html; charset=utf-8", PAGE.encode(), ()),
            "/old": (200, "text/html", "<title>Alt</title><p>Gr\u00f6\u00dfe".encode("latin1"), ()),
            "/moved": (301, "text/html", b"", (("Location", "/page"),)),
            "/round": (302, "text/html", b"", (("Location", "/round"),)),
            "/inside": (302, "text/html", b"", (("Location", "http://192.168.1.1/"),)),
            "/file": (200, "application/octet-stream", FILE, ()),
            "/text": (200, "text/plain", b"a < b\n  c", ()),
        }.get(where, (404, "text/html", b"<h1>Gone</h1>", ()))
        self.send_response(status)
        for key, value in (("Content-Type", kind), ("Content-Length", str(len(data))), *more):
            self.send_header(key, value)
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_args):
        pass


seen, keys, others = [], [], []


def main():
    site = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Site)
    threading.Thread(target=site.serve_forever, daemon=True).start()
    there = "http://site.test:%d" % site.server_address[1]

    def resolve(host, port):                    # (the test's site alone is "outside")
        return "127.0.0.1" if host == "site.test" else webgate.outside(host, port)
    gate = webgate.Gate(0, "127.0.0.1", resolve)

    def ask(path):
        con = http.client.HTTPConnection("127.0.0.1", gate.port, timeout=30)
        con.request("GET", path)
        answer = con.getresponse()
        return answer.status, answer.read(), answer

    def read(address):
        return ask("/read?a=" + urllib.parse.quote(address, safe=""))
    try:
        status, data, _a = read(there + "/page")
        text = data.decode()
        check("a page", status, 200)
        check("its title, plain quotes", '<title>A "page" &amp; more</title>' in text)
        check("text, bold and slanted", "<p>Some text with <b>bold</b>, <i>slanted</i> and a <a" in text)
        link = "/read?a=" + urllib.parse.quote(there + "/other.html?x=1&y=2", safe="")
        check("a link leads through the gateway", '<a href="%s">link</a>.' % link in text)
        check("no script, style, menu, foot or hidden part",
              [w for w in ("document", "color", "Menu", "Foot", "secret", "alert") if w in text], [])
        check("lists", "<li>One" in text and "<li>Two" in text)
        check("a picture's text", "[A picture]" in text)
        check("<pre> as it was", "<pre>  two\n    lines</pre>" in text)
        check("cells in a row", "<p>a b" in text)
        check("other characters, and < kept as text", "\u20ac - caf\u00e9 &lt;tag&gt;" in text)
        check("links to nowhere are text", "noneplace" in text)
        check("its own name is given", seen[0], ("/page", webgate.AGENT))
        check("no paragraph without text", re.search(r"<p>\s*<", text.replace("<p><a", "").replace("<p><b", "")), None)
        long = "Words and words. " * 40
        menu = webgate.simple("http://a.b/", None, ('<div class="top-menu"><a href="/x">Item</a></div><p>%s' % long).encode())
        check("a menu by its class: not shown", b"Item" in menu, False)
        menu = webgate.simple("http://a.b/", None, b'<div class="top-menu"><a href="/x">Item</a></div><p>Hello')
        check("but when little else is there, it is", b"Item" in menu)
        check("a page without a character set", "Gr\u00f6\u00dfe" in read(there + "/old")[1].decode())
        check("moved", b"<h1>Heading</h1>" in read(there + "/moved")[1])
        check("moved in a circle", (read(there + "/round")[0], len([s for s in seen if s[0] == "/round"])), (502, 6))
        check("another file as it is", read(there + "/file")[1] == FILE)
        check("a text file", b"<pre>a &lt; b\n  c</pre>" in read(there + "/text")[1])
        check("a page that is gone is shown", b"<h1>Gone</h1>" in read(there + "/none")[1])
        for bad in ("http://127.0.0.1/", "http://192.168.1.1/", "http://[::1]/", "http://[::ffff:10.0.0.1]/",
                    "http://169.254.1.1/", "http://localhost/", "http://0.0.0.0/", "http://2130706433/", there + "/inside"):
            status, data, _a = read(bad)
            check("not fetched: " + bad.replace(there, ""), (status, b"not on the Internet" in data), (502, True))
        for bad in ("file:///etc/passwd", "ftp://site.test/", "http://", "http://site.test:99999/"):
            check("refused: " + bad, read(bad)[0], 502)
        webgate.WIKIPEDIA, webgate.MARGINALIA = there + "/wiki-%s", there + "/small?count=%d&query="
        status, data, _a = ask("/?q=commodore+%3C64%3E")
        text = data.decode()
        check("a search: Wikipedia's results", status == 200 and '<p><a href="/read?a=%s">GEOS (8-bit)</a><br>An old system'
              % urllib.parse.quote(there + "/wiki-en/wiki/GEOS_%288-bit%29", safe="") in text)
        check("a search: the words as text", "<h1>commodore &lt;64&gt;</h1>" in text)
        check("a search: FrogFind offered", '<a href="http://frogfind.com/?q=commodore+%3C64%3E">' in text)
        check("a search: no key, no Marginalia", "Marginalia" in text, False)
        gate.server.key = "my key"
        text = ask("/?q=geos")[1].decode()
        check("a search: Marginalia with the key", "Small site</a><br>Words" in text and keys, ["my key"])
        gate.server.key = "bad"
        check("a search: one does not answer, the other does",
              [w in ask("/?q=geos")[1].decode() for w in ("Marginalia does not answer", "GEOS (8-bit)")], [True, True])
        webgate.fetch(there + "/moved", resolve, {"API-Key": "secret"})
        check("a key goes to the first address only", others[-2:], ["secret", None])
        check("nothing else", ask("/etc/passwd")[0], 404)
        check("it says that it works", b"gateway to the web" in ask("/")[1])
        deep = ("<div>" * 20000 + "x").encode()
        check("a page with 20000 tags in each other", b"x" in webgate.simple("http://a.b/", None, deep))
        for n in range(200):                    # damaged pages: never an error
            r = random.Random(n)
            broken = bytearray(PAGE.encode())
            for _i in range(20):
                broken[r.randrange(len(broken))] = r.choice(b"<>/&\"'=\x00\xff a")
            webgate.simple("http://a.b/", None, bytes(broken[:r.randrange(len(broken))]))
        check("200 damaged pages: no error", True)
    finally:
        gate.stop()
        site.shutdown()
    finish()


if __name__ == "__main__":
    main()
