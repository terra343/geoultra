#!/usr/bin/env python3
"""GUlliver's HTML reader (src/gulliver/read.s) on a 6502 emulator (py65), without
VICE: every page must give the same text, codes, links and title as webread.py;
pages of our own, small cases with what they must give, and damaged ones. Says how
many cycles a byte takes. Usage: tests/gulliver/read.py [PAGE.html ...]
"""
import multiprocessing
import os
import random
import subprocess
import sys

from py65.devices.mpu6502 import MPU

from webread import feed_html, post_html, read

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "gulliver", "test")
STUB = """
        .export DocOut, LinkOut
        .export RunStart, RunByte, RunEnd
        .import RdStart, RdByte, RdEnd, FeedStart, FeedByte, PostStart, PostByte
        .export RunFeedStart, RunFeedByte, RunPostStart, RunPostByte
        .segment "CODE"
DocOut:  sta $F000
        ldx #$EE                        ; (what it may destroy, it does)
        ldy #$EE
        lda #$EE
        rts
LinkOut: sta $F001
        ldx #$EE
        ldy #$EE
        lda #$EE
        rts
RunStart = RdStart
RunByte = RdByte
RunEnd = RdEnd
RunFeedStart = FeedStart
RunFeedByte = FeedByte
RunPostStart = PostStart
RunPostByte = PostByte
"""
CFG = """MEMORY { ZP: start = $80, size = $60; M: start = $0400, size = $4000, file = %O; B: start = $5000, size = $1000; }
SEGMENTS { ZEROPAGE: load = ZP, type = zp; CODE: load = M, type = ro; RODATA: load = M, type = ro; BSS: load = B, type = bss; }
"""
CASES = [
    ("Hello  big\n world", "Hello big world"), ("a<b>b</b> c", "a{5}b{6} c"), ("a <b> b</b>c", "a {5} b{6}c"),
    ("1 < 2 && 3", "1 < 2 && 3"), ("&lt;x&gt; &#65;&#x42; &unknown; &amp", "<x> AB &unknown &"),
    ("caf\u00e9 \u20ac5 \u201cx\u201d \u4e2d", 'cafe EUR5 "x" ?'), ("<p>a<p><p>b</p>", "a{2}b{2}"),
    ("<h2>T</h2>x", "{3}{2}T{4}x"), ("<ul><li>a<ul><li>b</ul></ul>", "{10}{1}a{2}{10}{2}b{2}"),
    ("<!-- <b> - -- > --->x<!-->y<!doctype html>z", "xyz"), ("<script>a<b </scrip </SCRIPT x>y", "y"),
    ('<style type="text/css">p{}</style>t', "t"), ("<pre>a  b\r\n\tc</pre>", "{11}a  b{1}    c{12}"),
    ('see <a href="x?a=1&amp;b=2">this</a>.', "see {13}this{14}."), ("<a href=#top>up</a><a name=x>n</a>", "upn"),
    ("<a href='a'>1<a href=b >2", "{13}1{14}{13}2{14}"), ('<img alt="A cat" src=c.png><img src=x>', "[A cat]"),
    ("<table><tr><th>a<td>b<td>c</table>", "{5}a b c{2}"), ("<title> My  page </title>x<title>no</title>", "xno"),
    ("a<br/>b<hr>c</ >d<3e", "a{1}b{9}cd<3e"), ("<A HREF = 'q' HREF=z>k</A>", "{13}k{14}"),
]


class Reader:
    def __init__(self):
        os.makedirs(OUT, exist_ok=True)
        at = {n: os.path.join(OUT, n) for n in ("stub.s", "stub.o", "read.o", "feed.o", "t.cfg", "t.bin", "t.lbl")}
        open(at["stub.s"], "w").write(STUB)
        open(at["t.cfg"], "w").write(CFG)
        src = os.path.join(ROOT, "src", "gulliver")
        for source, to in ((os.path.join(src, "read.s"), "read.o"), (os.path.join(src, "feed.s"), "feed.o"), (at["stub.s"], "stub.o")):
            subprocess.run(["ca65", "-g", "-I", src, "-o", at[to], source], check=True)
        subprocess.run(["ld65", "-C", at["t.cfg"], "-Ln", at["t.lbl"], "-o", at["t.bin"], at["read.o"], at["feed.o"], at["stub.o"]], check=True)
        self.lbl = {p[2].lstrip("."): int(p[1], 16) for p in (line.split() for line in open(at["t.lbl"]))}
        self.code = open(at["t.bin"], "rb").read()

    def run(self, page, kind=""):
        c = MPU()
        m = c.memory
        m[0x80:0xE0] = [0xAA] * 0x60
        m[0x5000:0x6000] = [0xAA] * 0x1000      # (nothing may rely on a zero)
        m[0x400:0x400 + len(self.code)] = self.code
        out = ([], [])

        class Memory(list):
            def __setitem__(self, a, v):
                if a in (0xF000, 0xF001):
                    out[a - 0xF000].append(v)
                list.__setitem__(self, a, v)
        c.memory = m = Memory(m)

        def call(name, a=0):
            c.sp, c.a, c.pc = 0xFD, a, self.lbl[name]
            list.__setitem__(m, 0x1FF, 0xFF)
            list.__setitem__(m, 0x1FE, 0xFE)
            until = c.processorCycles + 200000
            while c.pc != 0xFFFF:
                c.step()
                if c.processorCycles > until:
                    raise RuntimeError("%s hangs at $%04X" % (name, c.pc))
        call("Run%sStart" % kind)
        for b in page:
            call("Run%sByte" % kind, b)
        call("RunEnd")
        t = self.lbl["title"]
        title = bytes(m[t:t + 64]).split(b"\0")[0].decode("latin1")
        return bytes(out[0]), bytes(out[1]).split(b"\0")[:-1], title, c.processorCycles


def shown(doc):
    out, skip = "", 0
    for b in doc[:-1]:
        out += "{%d}" % b if b < 32 or skip else chr(b)
        skip = b in (3, 10) and not skip
    return out


def main():
    r, failed, passed = Reader(), 0, 0

    def check(title, page, want=None, kind="", html=None, result=None):
        nonlocal failed, passed
        doc, links, name, cycles = result or r.run(page, kind)
        model = read(html(page) if html else page)
        good = (doc, links, name) == model and (want is None or shown(doc) == want)
        passed, failed = passed + good, failed + (not good)
        if not good:
            print("FAIL", title, "\n  6510 ", shown(doc)[:300], links[:4], repr(name), "\n  model", shown(model[0])[:300],
                  model[1][:4], repr(model[2]), *(["\n  want ", want] if want is not None else []))
        return cycles
    for page, want in CASES:
        check(repr(page), page.encode(), want)
    for f in sys.argv[1:]:
        page = open(f, "rb").read()[:60000]
        cycles = check(os.path.basename(f), page)
        print("%s: %d bytes, %d cycles a byte, %d bytes of text and codes" % (
            os.path.basename(f), len(page), cycles // max(1, len(page)), len(read(page)[0])))
    damaged = []
    whole = "".join(p for p, _w in CASES).encode()
    for n in range(400):
        rnd = random.Random(n)
        page = bytearray(whole * 2)
        for _i in range(rnd.randrange(60)):
            at = rnd.randrange(len(page))
            page[at:at + rnd.randrange(3)] = bytes(rnd.choice(b"<>/&;#\"'=-! \n\x00\x80\xc3\xe2\xffabx1") for _j in range(rnd.randrange(3)))
        damaged.append(("damaged page %d" % n, bytes(page), "", None))
    check("a long address", b"<a href=" + b"x" * 254 + b">a</a><a href=" + b"x" * 255 + b">b</a>", "{13}a{14}b")
    check("long names and a long title", b"<" + b"a" * 300 + b" " + b"b" * 300 + b"=1><title>" + b"T" * 90 + b"</title>&" + b"c" * 30, None)
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pages")
    feed = open(os.path.join(here, "u64-feed.json"), "rb").read()
    post = open(os.path.join(here, "u64-bbcbasic-release.txt"), "rb").read()
    check("the feed", feed, None, "Feed", feed_html)
    check("a post", post, None, "Post", post_html)
    small = (b'{"about": "x", "blogs": [{"slug":"a-b", "title":"A \\"b\\" \\u201cc\\u201d <d> & e\\\\", "x":{"y":1},'
             b'"title2":"no"},{"title":"T","date":"2026-01-02","slug":"t","summary":"S\\nt"}]}')
    check("a small feed", small.replace(b'"x":{"y":1},', b""), "{3}{1}IDreamtIn8Bits.com{4}{3}{2}{13}A \"b\" \"c\" <d> & e\\{14}{4}{2}"
          "{3}{2}{13}T{14}{4}{2}2026-01-02: S t", "Feed", feed_html)
    check("a small post", b"a <b>\nc & d\r\n\n\n\ne\n", "a <b> c & d{2}e", "Post", post_html)
    for n in range(60):
        rnd = random.Random(n)
        page = bytearray(small * 2)
        for _i in range(rnd.randrange(1, 25)):
            at = rnd.randrange(len(page))
            page[at:at + rnd.randrange(3)] = bytes(rnd.choice(b'"{}[]:,\\u<&a \n') for _j in range(rnd.randrange(3)))
        damaged.append(("damaged feed %d" % n, bytes(page), "Feed", feed_html))
    with multiprocessing.Pool(min(4, os.cpu_count() or 1)) as pool:
        results = pool.starmap(r.run, [(page, kind) for _t, page, kind, _h in damaged], 10)
    for (title, page, kind, html), result in zip(damaged, results):
        check(title, page, None, kind, html, result)
    print("%d pages the same in both, %d not" % (passed, failed))
    sys.exit(failed > 0)


if __name__ == "__main__":
    main()
