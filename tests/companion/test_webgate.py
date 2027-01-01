#!/usr/bin/env python3
"""The Companion's gateway to the web (tools/companion/webgate.py), against a web
server of the test's own on this PC: pages made simple, links led through the
gateway, redirects, other files, errors, and what it must refuse.
Usage: tests/companion/test_webgate.py   (or make test-companion)
"""
import http.client
import http.server
import io
import json
import random
import re
import threading
import urllib.parse

from fakes import check, finish
from companion import errors, settings, webgate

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
            "/boing": (200, "text/html; charset=utf-8", b'<p>Search results for: <hr>' + 2 * (
                b'<h3>Site &amp; more</h3> <h4>\n i.j </h4> <a href="/browse/?url=http://i.j/?a=1&amp;b=2">[Simplified page]</a> | '
                b'<a href="http://i.j/?a=1&amp;b=2">[Full version]</a> <br> <small>\n All of it </small> <hr>'), ()),
            "/wiby": (200, "application/json", b'[{"URL": "http://g.h/", "Title": "Old site", "Snippet": "C&#39;64"}, {"NextOffset": "12"}]', ()),
            "/brave": (200, "application/json", b'{"web": {"results": [{"title": "Big <b>site</b>", "url": "http://c.d/", '
                       b'"description": "All"}]}}', ()) if self.headers["X-Subscription-Token"] == "my key"
            else (422, "application/json", b"{}", ()),
            "/searx/search": (200, "application/json", b'{"results": [{"title": "Own", "url": "http://e.f/", "content": "Mine"}]}', ()),
            "/closed/search": (403, "text/html", b"<h1>403</h1>", ()),
            "/busy/search": (429, "text/html", b"<h1>429</h1>", ()),
            "/router/search": (200, "text/html", b"<h1>Router</h1>", ()),
            "/away/search": (302, "text/html", b"", (("Location", "http://192.168.1.1/"),)),
            "/page": (200, "text/html; charset=utf-8", PAGE.encode(), ()),
            "/old": (200, "text/html", "<title>Alt</title><p>Gr\u00f6\u00dfe".encode("latin1"), ()),
            "/moved": (301, "text/html", b"", (("Location", "/page"),)),
            "/round": (302, "text/html", b"", (("Location", "/round"),)),
            "/inside": (302, "text/html", b"", (("Location", "http://192.168.1.1/"),)),
            "/file": (200, "application/octet-stream", FILE, ()),
            "/x.cvt": (200, "", b"\x83\0\0NAME" + FILE, ()),
            "/x.prg": (200, "text/plain", b"\x01\x08" + FILE, ()),
            "/utf16": (200, "text/html", "<p>Wide</p>".encode("utf-16"), ()),
            "/large": (200, "application/zip", FILE * 3000, ()),
            "/cut": (200, "application/zip", FILE, ()),
            "/pieces": (200, "application/zip", b"%x\r\n%s\r\n0\r\n\r\n" % (len(FILE), FILE), (("Transfer-Encoding", "chunked"),)),
            "/broken": (200, "application/zip", b"%x\r\n%s\r\n9999\r\nx" % (len(FILE), FILE), (("Transfer-Encoding", "chunked"),)),
            "/nofile": (404, "application/zip", b"x", ()),
            "/text": (200, "text/plain", b"a < b\n  c", ()),
        }.get(where, (404, "text/html", b"<h1>Gone</h1>", ()))
        self.send_response(status)
        for key, value in ((("Content-Type", kind),) if kind else ()) + (() if where in ("/pieces", "/broken") else (("Content-Length", "5000" if where == "/cut" else str(len(data))),)) + more:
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
    looked, known = [], webgate.socket.getfqdn  # (slow on a Mac: the window stood still, 2027-01-01)
    webgate.socket.getfqdn = lambda *a: looked.append(a) or "x"
    gate = webgate.Gate(0, "127.0.0.1", resolve)
    webgate.socket.getfqdn = known
    check("the start asks the network for no name", looked, [])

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
        check("links to nowhere are text", "none place" in text)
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
        for name, start in (("/x.cvt", b"\x83\0\0NAME"), ("/x.prg", b"\x01\x08")):
            status, data, a = read(there + name)
            check("a file sent without a type, or as text: " + name, (status, data == start + FILE, a.headers["Content-Type"]),
                  (200, True, "application/octet-stream"))
        check("a page in UTF-16 is not a file", read(there + "/utf16")[2].headers["Content-Type"], "text/html; charset=utf-8")
        status, data, a = read(there + "/large")
        check("a large one, passed on with its length", (status, data == FILE * 3000, a.headers["Content-Length"]), (200, True, "9000000"))
        con = http.client.HTTPConnection("127.0.0.1", gate.port, timeout=30)
        con.request("GET", "/read?a=" + urllib.parse.quote(there + "/cut", safe=""))
        a = con.getresponse()
        try:
            a.read()
            whole = True
        except http.client.IncompleteRead as e:
            whole = e.partial == FILE
        check("one that is cut off is not whole", (whole, a.headers["Content-Length"]), (True, "5000"))
        for odd in ("http://[", "http://a:b/"):
            status, data, a = read(odd)
            check("no address: " + odd, (status, b"no web address" in data), (502, True))
        status, data, a = read(there + "/pieces")
        check("one in pieces: whole, and with its length", (status, data == FILE, a.headers["Content-Length"]), (200, True, str(len(FILE))))
        status, data, a = read(there + "/broken")
        check("one in pieces that breaks off: an error, no file", (status, b"did not come to its end" in data), (502, True))
        check("no such file: said so", b"404" in read(there + "/nofile")[1])

        def get(address):
            return ask("/get?a=" + urllib.parse.quote(address, safe=""))
        for name in ("/file", "/text", "/old"):
            status, data, a = get(there + name)
            check("a file as the site has it: " + name, (status, data, a.headers["Content-Type"]),
                  (200, webgate.fetch(there + name, resolve)[-1], "application/octet-stream"))
        check("a large one too", get(there + "/large")[1] == FILE * 3000)
        check("none there, or inside the network: said so", [(get(a)[0], b"<h1>No file</h1>" in get(a)[1]) for a in (there + "/nofile", "http://192.168.1.1/")],
              [(502, True)] * 2)
        status, data, answer = read(there + "/text")
        check("a text over http: left to GUlliver", (status, answer.getheader("Location")), (302, there + "/text"))
        check("a text file", b"<pre>a &lt; b\n  c</pre>" in webgate.simple("https://a.b/t", None, b"a < b\n  c", "text/plain"))
        gopher = webgate.simple("http://a.b/", None, b'<a href="gopher://c.d/1/x y">Hole</a>')
        check("a link to Gopher stays one", b'<a href="gopher://c.d/1/x y">Hole</a>' in gopher)
        check("a page that is gone is shown", b"<h1>Gone</h1>" in read(there + "/none")[1])
        for bad in ("http://127.0.0.1/", "http://192.168.1.1/", "http://[::1]/", "http://[::ffff:10.0.0.1]/",
                    "http://169.254.1.1/", "http://localhost/", "http://0.0.0.0/", "http://2130706433/", there + "/inside"):
            status, data, answer = read(bad)
            if bad.startswith(there):
                check("not fetched: sent on inside the network", (status, b"not on the Internet" in data), (502, True))
            else:
                check("not fetched, left to the Ultimate: " + bad, (status, answer.getheader("Location"), data), (302, bad, b""))
        status, data, _a = read("https://192.168.1.1/")
        check("not fetched: https inside", (status, b"not on the Internet" in data), (502, True))
        for bad in ("file:///etc/passwd", "ftp://site.test/", "http://", "http://site.test:99999/"):
            check("refused: " + bad, read(bad)[0], 502)
        webgate.WIKIPEDIA, webgate.MARGINALIA = there + "/wiki-%s", there + "/small?count=%d&query="
        webgate.WIBY, webgate.BOING = there + "/wiby?q=", there + "/boing?q="
        status, data, _a = ask("/?q=commodore+%3C64%3E")
        text = data.decode()
        check("a search: Wikipedia's results", status == 200 and '<p><a href="/read?a=%s">GEOS (8-bit)</a><br>An old system'
              % urllib.parse.quote(there + "/wiki-en/wiki/GEOS_%288-bit%29", safe="") in text)
        check("a search: the words as text", "<h1>commodore &lt;64&gt;</h1>" in text)
        check("a search: Wiby's results", "<h2>Wiby</h2>" in text and ">Old site</a><br>C'64" in text)
        check("a search: BoingSearch's results, each once", (text.count("<br>All of it"), ">Site &amp; more</a><br>All of it" in text), (1, True))
        check("a search: FrogFind offered", '<a href="http://frogfind.com/?q=commodore+%3C64%3E">' in text)
        check("a search: no key, no Marginalia", "Marginalia" in text, False)
        gate.server.web = web = settings.searches({"on": ["marginalia", "wikipedia"], "marginalia": "my key"})
        text = ask("/?q=geos")[1].decode()
        check("a search: Marginalia with the key", "Small site</a><br>Words" in text and keys, ["my key"])
        web["marginalia"] = "bad"
        check("a search: one does not answer, the other does",
              [w in ask("/?q=geos")[1].decode() for w in ("Marginalia does not answer", "GEOS (8-bit)")], [True, True])
        webgate.BRAVE = there + "/brave?count=%d&q="
        web.update(on=["brave"], brave="my key")
        text = ask("/?q=geos")[1].decode()
        check("a search: Brave with the key", ("<h2>Brave Search</h2>" in text, "Big site</a><br>All" in text, "<h2>Marginalia" in text), (True, True, False))
        check("a search: one alone, the others a link", (text.count("<h2>"), '<a href="/?with=wiby&amp;q=geos">Wiby</a>' in text, "SearXNG" in text), (2, True, False))
        text = ask("/?with=wiby&q=geos")[1].decode()
        check("a search: from such a link", ("<h2>Wiby</h2>" in text, "<h2>Brave" in text, "with=brave" in text), (True, False, True))
        web.update(on=["searxng", "boing", "brave"], searxng="127.0.0.1:%d/searx/" % site.server_port)
        text = ask("/?q=geos")[1].decode()
        check("a search: SearXNG in the home network", ("<h2>SearXNG</h2>" in text, "Own</a><br>Mine" in text), (True, True))
        check("a search: in the user's order", [text.index("<h2>" + n) for n in ("SearXNG", "BoingSearch", "Brave", "Search else")],
              sorted(text.index("<h2>" + n) for n in ("SearXNG", "BoingSearch", "Brave", "Search else")))
        webgate.BOING = there + "/page?q="
        web = gate.server.web = settings.searches({"on": ["searxng", "boing"], "order": ["wiby", 3, "wiby"]})
        check("read from the settings: each once, none without its address",
              (web["order"][:2], len(web["order"]), web["on"]), (["wiby", "boing"], 6, ["boing"]))
        check("a search: BoingSearch with another page", "BoingSearch does not answer" in ask("/?q=geos")[1].decode(), True)
        check("a search: nothing entered: not asked", "SearXNG" in ask("/?q=geos")[1].decode(), False)

        def tried(service, value, how=resolve):
            try:
                webgate.try_out(service, settings.searches({service: value}), "en", how)
            except errors.Refused as e:
                return str(e)
            return "works"
        own = "http://127.0.0.1:%d" % site.server_port
        for title, got, wanted in (
                ("Brave", tried("brave", "my key"), "works"), ("a wrong key", tried("brave", "x"), "does not accept this key"),
                ("used up", tried("marginalia", "x"), "no more searches now"), ("SearXNG", tried("searxng", own + "/searx"), "works"),
                ("no JSON", tried("searxng", own + "/closed"), "add json"), ("too many", tried("searxng", own + "/busy"), "no more searches"),
                ("another server", tried("searxng", own + "/router"), "is not SearXNG"),
                ("sent on inside the network", tried("searxng", own + "/away", webgate.outside), "not on the Internet"),
                ("nobody there", tried("searxng", "127.0.0.1:1"), "does not answer"), ("no address", tried("searxng", "http://a:b"), "no web address")):
            check("tried out: " + title, wanted in got or got, True)
        check("the names are the settings'", set(webgate.SERVICES), set(settings.FREE + settings.OWN))
        webgate.fetch(there + "/moved", resolve, {"API-Key": "secret"})
        check("a key goes to the first address only", others[-2:], ["secret", None])
        check("nothing else", ask("/etc/passwd")[0], 404)
        check("it says that it works", b"gateway to the web" in ask("/")[1])
        deep = ("<div>" * 20000 + "x").encode()
        check("a page with 20000 tags in each other", b"x" in webgate.simple("http://a.b/", None, deep))
        def pictures(text):
            return webgate.simple("https://a.b/x/", None, b"<title>T</title><p>" + text)
        there2 = "/pic?a=https%3A%2F%2Fa.b%2F"
        check("a picture: its description loads it", ('<a href="%sx%%2Fp.jpg">[A cat]</a>' % there2).encode() in pictures(b'<img src=p.jpg alt="A cat">'))
        check("without a description", b">[picture]</a>" in pictures(b"<img src=p.jpg>"))
        check("loaded later by a program", ("%sq.png" % there2).encode() in pictures(b'<img src="data:image/gif;base64,R0" data-src=/q.png alt=Q>'))
        long = b"https://c.d/" + b"y" * 300 + b".jpg?w=1&h=2"
        name = re.search(rb'"/pic[?]n=([0-9a-f]{16})"', pictures(b'<img src="' + long.replace(b"&", b"&amp;") + b'">'))
        check("a long address gets a short name", name and webgate.LONG[name[1].decode()], long.decode())
        for title, tag in (("an ornament", b'<img src=p.jpg alt="" width=60 height=60>'), ("an icon", b'<img src=p.png width=16 height=16>'),
                           ("no address", b"<img>")):
            check(title + ": left out", b"[" in pictures(tag), False)
        check("SVG: its description only", (b"[Logo]" in pictures(b"<img src=l.svg alt=Logo>"), b"/pic?" in pictures(b"<img src=l.svg alt=Logo>")), (True, False))
        check("a title is not said twice", re.sub(b' href="[^"]*"', b"", pictures(b'<li><a href=/x>A title</a><img src=p.jpg alt="A title"><h3>A title</h3>')).split(b"<li>")[1].split(b"</h3>")[0],
              b"<a>A title</a> <a>[picture]</a> \n<h3>A title")
        check("labels in a row", [t in pictures(h) for t, h in ((b"C64 demo", b"<span class=t>C64</span><span class=t>demo</span>"), (b"Once", b"<span>O</span><span>nce</span>"),
              (b"a=1", b"<pre><span class=x>a</span><span class=y>=1</span></pre>"))], [True] * 3)
        inside = pictures(b'See <a href=/big><img src=p.jpg alt="A cat"></a> now')
        check("in a link: both can be clicked", re.sub(rb' href="[^"]*%2F(\w+)[^"]*"', rb" \1", inside).split(b"</h1>")[-1].split(b"\n</body")[0].split(b"See ")[1],
              b"<a p>[picture]</a> <a big>A cat</a> now")
        try:
            from PIL import Image
        except ImportError:
            print("skipped: pictures (no Pillow)")
        else:
            half = Image.new("RGB", (640, 310), "white")
            half.paste("black", (0, 0, 320, 310))
            for kind in ("PNG", "JPEG", "GIF"):
                f = io.BytesIO()
                half.save(f, kind)
                for wide, line, rows, ink in ((37, 37, 15, 18), (76, 76, 15, 38)):
                    got = webgate.picture(f.getvalue(), wide)
                    check("%s in %d bytes" % (kind, wide), (got[:4], len(got)), (b"GP" + bytes((line, rows)), 4 + line * rows * 10))
                    check("%s in %d: black at the left, white at the right" % (kind, wide), (got[4], got[4 + ink - 2], got[4 + line - 2]), (255, 255, 0))
            f = io.BytesIO()
            Image.new("RGBA", (20, 12), (0, 0, 0, 0)).save(f, "PNG")
            check("a small one keeps its size; no colour is white", webgate.picture(f.getvalue()), b"GP\3\2" + bytes(60))
            for n in range(60):                 # damaged files: only our own error
                r, bad = random.Random(n), bytearray(f.getvalue())
                for _i in range(4):
                    bad[r.randrange(len(bad))] = r.randrange(256)
                try:
                    webgate.picture(bytes(bad[:r.randrange(len(bad))]))
                except webgate.GateError:
                    pass
            check("60 damaged pictures: no other error", True)
        says = webgate.simple("https://a.b/", None, b"<title>Just a moment...</title><script>x</script>")
        check("a check for robots: said so", b"check for robots" in says and b"<h1>a.b</h1>" in says)
        says = webgate.simple("https://a.b/", None, b"<title>App</title><script src=x></script><p>Hello")
        check("made by a program: said so", b"JavaScript" in says and b"Hello" in says)
        check("a short page is just a page", b"JavaScript" in webgate.simple("https://a.b/", None, b"<title>App</title><p>Hello"), False)
        long = b"<title>Just a moment in time</title><script>x</script><p>" + b"A story. " * 200
        check("a long page of that name too", b"check for robots" in webgate.simple("https://a.b/", None, long), False)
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
