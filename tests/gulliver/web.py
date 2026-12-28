#!/usr/bin/env python3
"""GUlliver's addresses (url.s) and HTTP (http.s, body.s) on a 6502 emulator,
without VICE: links joined as Python's urljoin does; pages from a made-up server
through FE_UCI's network commands, in pieces of any length, slow, elsewhere,
broken. Usage: tests/gulliver/web.py [--live URL ...]: the real thing, over this
PC's network in place of the Ultimate's.
"""
import random
import socket
import sys
from urllib.parse import quote, urldefrag, urljoin, urlsplit

from read import shown
from sim import Sim
from webread import feed_html, post_html, read

WAIT, MORE, DONE, REDIRECT, ERROR = range(5)
SCHEMES = ["http", "https", "gopher", "telnet"]
BASES = ["http://a.org/b/c/d.html", "http://a.org/b/c/", "http://a.org", "https://a.org:8080/x?y=/z/", "http://a.org/?q",
         "http://1.2.3.4:8064/read?a=https://b.org/c/d"]
LINKS = ["", "#x", "?p=1", "/", "/x/y", "e", "e/f?g=h/../i#j", "../e", "../../e", "../../../../e", "./e", "e/./f/../g", ".", "..", "../",
         "//b.net/x", "//b.net", "http://b.net", "HTTP://b.net/x", "https://b.net/a b", "http://b.net?x=1", "gopher://g.org/1/x",
         "telnet://bbs.org:6510", "..e", "e.", "/.x/..y/...", "/a//b", "http://b.net/a/../../c"]
OTHER = ["mailto:x@y.z", "javascript:void(0)", "ftp://x/y", "data:text/html,x", "http:x"]


class Net:
    """The Ultimate's network target with one made-up server, or the real network."""

    def __init__(self, answer=None, rnd=None, live=False, refuse=False, bare=False):
        self.bare = bare
        self.answer, self.rnd, self.live, self.refuse = answer, rnd, live, refuse
        self.sent, self.to, self.open, self.at = b"", None, False, 0

    def engine(self, sim):
        def hook(c):
            m = c.memory
            assert c.a == 30, "FE_UCI"
            command = bytes(m[sim.word(2):sim.word(2) + m[4]])
            assert 2 <= len(command) <= 128 and command[0] == 3, command
            reply, c.x = self.command(command), 0
            m[10:12] = b"00"
            if self.bare and command[1] == 0x10 and reply[:2] in (b"\0\0", b"\xff\xff"):
                m[10:12] = b"01" if reply[0] == 0 else b"02"    # (as VICE's emulated Ultimate: no length)
                reply = b""
            if reply is None:
                c.x, reply = 0x4F, b""
            assert len(reply) <= sim.word(8), "a reply that is too long"
            to = sim.word(6)
            m[to:to + len(reply)] = reply
            m[8], m[9] = len(reply) & 255, len(reply) >> 8
        return hook

    def command(self, b):
        if b[1] == 7:
            assert not self.open and b[-1] == 0, "one socket, a zero after the host"
            self.to = (b[4:-1].decode(), b[2] + 256 * b[3])
            if self.refuse:
                return None
            if self.live:
                self.s = socket.create_connection(self.to, 15)
                self.s.settimeout(15)
            self.open = True
            return b"\x07"
        assert b[2] == 7, "the socket"
        if b[1] == 9:
            assert self.open, "closed twice"
            self.open = False
            if self.live:
                self.s.close()
            return b""
        assert self.open
        if b[1] == 0x11:
            assert len(b) > 3
            self.sent += b[3:]
            if self.live:
                self.s.sendall(b[3:])
            return b""
        assert b[1] == 0x10, "a command firmware 3.14d has"
        most = b[3] + 256 * b[4]
        assert most <= 892, "3.14d's longest read"
        if self.live:
            data = self.s.recv(most)
        else:
            assert self.sent.endswith(b"\r\n\r\n"), "asked before it reads"
            if self.at < len(self.answer) and self.rnd.random() < .2:
                return b"\xff\xff"
            data = self.answer[self.at:self.at + self.rnd.choice((1, 2, 7, 100, 512, 512, 512))][:most]
            self.at += len(data)
        return bytes((len(data) & 255, len(data) >> 8)) + data


class Web:
    def __init__(self):
        self.sim = Sim("web", ["read", "feed", "url", "http", "body"], {"DocOut": None, "FileEngine": None, "LinkOut": None}, [
            "title", "url", "base", "gate", "scheme", "location", "status", "kind", "UrlJoin", "UrlGate", "UrlBase", "HttpStart",
            "HttpStep", "HttpStop"])
        self.order = sorted(self.sim.hooks)

    def join(self, base, link):
        """(the scheme or None, the address)"""
        s = self.sim
        s.fresh()
        s.put("base", base)
        s.m[0x3000:0x3000 + len(link) + 1] = link.encode() + b"\0"
        a, _x, bad = s.call("UrlJoin", 0x00, 0, 0x30)
        return (None, "") if bad else (a, s.text("url") if a < 4 else "")

    def fetch(self, url, net):
        """(the last answer, X, doc, links, title)"""
        s, doc, links = self.sim, [], []

        def writer(to):
            def hook(c):
                to.append(c.a)
                c.a = c.x = c.y = 0xEE
            return hook
        s.fresh()
        s.hooks = dict(zip(self.order, (writer(doc), net.engine(s), writer(links))))
        s.put("url", url)
        s.m[s.lbl["scheme"]] = 0
        _a, x, _c = s.call("HttpStart")
        a = ERROR if x else WAIT
        while a in (WAIT, MORE):
            a, x, _c = s.call("HttpStep")
        return a, x, bytes(doc), bytes(links).split(b"\0")[:-1], s.text("title") if doc else ""


def wanted(base, link):
    if link == "http://b.net/a/../../c":        # (tidied as browsers do; urljoin leaves a whole address)
        return "http://b.net/c"
    link = link.replace("HTTP:", "http:")
    url = urldefrag(urljoin(base, link))[0].replace(" ", "%20")
    p = urlsplit(url)
    return url if p.path else url.replace(p.netloc, p.netloc + "/", 1)


def main():
    web, passed, failed = Web(), 0, 0

    def check(title, good, *more):
        nonlocal passed, failed
        passed, failed = passed + bool(good), failed + (not good)
        if not good:
            print("FAIL", title, *more)
    if sys.argv[1:2] == ["--live"]:
        for url in sys.argv[2:]:
            for _n in range(5):
                a, x, doc, links, title = web.fetch(url, Net(live=True))
                print("%s: %s %d, status %s, %r, %d bytes, %d links" % (
                    url, "WAIT MORE DONE REDIRECT ERROR".split()[a], x, bytes(web.sim.m[web.sim.lbl["status"]:][:3]), title, len(doc), len(links)))
                if a != REDIRECT:
                    print(shown(doc)[:900], links[:4])
                    break
                scheme, to = web.join(url, web.sim.text("location"))
                print("  to", to)
                if scheme != 0:
                    break
                url = to
        return
    for base in BASES:
        for link in LINKS:
            want = wanted(base, link)
            check("%s + %s" % (base, link), web.join(base, link) == (SCHEMES.index(urlsplit(want).scheme), want), web.join(base, link), want)
    for link in OTHER:
        check(link, web.join(BASES[0], link)[0] == 4, web.join(BASES[0], link))
    long = "http://b.net/" + "x" * 241
    check("254 letters", web.join(BASES[0], long) == (0, long))
    check("255 letters", web.join(BASES[0], long + "x")[0] is None)
    check("no host", web.join(BASES[0], "http:///x")[0] is None)
    for url in ("https://en.wikipedia.org/wiki/GEOS_(8-bit_operating_system)?a=1&b=%20c+d", "https://x.org/~u/"):
        s = web.sim
        s.fresh()
        s.put("url", url)
        s.put("gate", "http://10.0.0.2:8064/read?a=")
        _a, _x, bad = s.call("UrlGate")
        check("the gateway's", not bad and s.text("url") == "http://10.0.0.2:8064/read?a=" + quote(url, safe="/:"), s.text("url"))

    rnd = random.Random(1)
    page = b"<title>T</title><p>Hello <a href=/x>there</a>" + b"<p>More text." * 300
    text = b"a <b>\n  c & d\n"
    feed = b'{"blogs":[{"title":"A","date":"2026-01-02","slug":"s","summary":"B"}]}'
    ok = b"HTTP/1.1 200 OK\r\n"

    def fetched(title, url, answer, want, model=None):
        net = Net(answer, rnd, bare=rnd.random() < .3)
        a, x, doc, links, name = web.fetch(url, net)
        good = a == want and not net.open and (model is None or (doc, links, name) == model)
        check(title, good, a, x, shown(doc)[:200], links, repr(name), net.open)
        return net
    for n in range(6):
        fetched("a page %d" % n, "http://a.org/", ok + b"Content-Type: text/html; charset=utf-8\r\n\r\n" + page, DONE, read(page))
        fetched("a page with its length %d" % n, "http://a.org/", ok + b"CONTENT-LENGTH:  %d\r\nX: y\r\n\r\n" % len(page) + page + b"no more", DONE, read(page))
    fetched("a page not found, with a page", "http://a.org/", b"HTTP/1.0 404 Not Found\n\n<h1>Oh", DONE, read(b"<h1>Oh"))
    fetched("plain text", "http://a.org/x.txt", ok + b"Content-Type: text/plain\r\n\r\n" + text, DONE, read(b"<pre>a &lt;b>\n  c &amp; d\n"))
    fetched("our feed", "http://b/u64-feed.json", ok + b"Content-type: application/json\r\n\r\n" + feed, DONE, read(feed_html(feed)))
    fetched("a post", "http://b/u64-feed/s.txt", ok + b"Content-type: text/plain\r\n\r\n" + text, DONE, read(post_html(text)))
    fetched("a picture", "http://a.org/p", ok + b"Content-type: image/png\r\n\r\n\x89PNG<b>", DONE, read(b""))
    fetched("nothing in it", "http://a.org/", ok + b"Content-Length: 0\r\n\r\n", DONE, read(b""))
    fetched("elsewhere", "http://a.org/", b"HTTP/1.1 301 Moved\r\nLocation: https://a.org/x\r\nContent-Length: 5\r\n\r\nhello", REDIRECT)
    check("elsewhere: where", web.sim.text("location") == "https://a.org/x", web.sim.text("location"))
    for title, answer in (("no HTTP", b"SSH-2.0-OpenSSH\r\n"), ("nothing", b""), ("half the headers", ok + b"A: b\r\n"), ("a short status", b"HTTP/1.1\r\n\r\n")):
        fetched(title, "http://a.org/", answer, ERROR)
    path = "/a?" + "q" * 220
    net = fetched("a long request", "http://a.org:8064" + path, ok + b"\r\nx", DONE, read(b"x"))
    check("the request", net.to == ("a.org", 8064) and net.sent.startswith(b"GET " + path.encode() + b" HTTP/1.0\r\nHost: a.org\r\nUser-Agent: "), net.to, net.sent)
    net = Net(b"", rnd, refuse=True)
    check("no such host", web.fetch("http://nowhere/", net)[:2] == (ERROR, 0x4F) and not net.open)
    print("%d passed, %d failed" % (passed, failed))
    sys.exit(failed > 0)


if __name__ == "__main__":
    main()
