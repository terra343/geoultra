#!/usr/bin/env python3
"""GUlliver's layout (src/gulliver/lay.s) on a 6502 emulator (py65): every page must
give the same lines as weblay.py, in 40 and 80 columns' widths; small cases with what
they must look like, pages, and streams of random codes. No line may be wider than
the page, and together they must hold every letter once.
Usage: tests/gulliver/lay.py [PAGE.html ...]
"""
import multiprocessing
import os
import random
import sys

from read import CASES as PAGES
from sim import Sim
from weblay import S_BLANK, S_PRE, S_RULE, layout, words
from webread import feed_html, post_html, read

STEP = 16
CASES = [                               # (page, what 100 dots, 12 or more letters a line, show)
    ("aaaa bbbb cccc dddd", ["aaaa bbbb", "cccc dddd"]), ("<p>one<p>two", ["one", "", "two"]),
    ("a<br>b<br><br>c", ["a", "b", "", "c"]), ("<br><p>a<br></p><br>b<p>", ["a", "", "b"]),
    ("<h1>T</h1>x", ["T", "", "x"]), ("<ul><li>a<ul><li>b</ul><li>c</ul>d", [" *a", "   *b", " *c", "", "d"]),
    ("<ul><li>aaaa bbbb cccc</ul>", [" *aaaa bbbb", "  cccc"]), ("<li><p>a<p>b", [" *a", "", "b"]),
    ("a<hr>b", ["a", "----", "b"]), ("<pre>\na\n\n b</pre>c", ["a", "", " b", "", "c"]),
    ("<p><b></b></p>", []), ("abcdefghijklmnopqrstuvwxyz", ["abcdefghijkl", "mnopqrstuvwx", "yz"]),
]


def char_width(c, style):
    """Letters of different widths; <pre> 4 dots, bold one more."""
    return 4 if style & S_PRE else 8 + (style & 1) if 97 <= c <= 122 else 3 + c % 9 + (style & 1)


class Lay:
    def __init__(self):
        self.sim = Sim("lay", ["lay"], {"CharWidth": None, "LineOut": None}, [
            "LayStart", "LayByte", "line", "layWidth", "layStep"])

    def run(self, doc, width):
        sim, lines = self.sim, []

        def measure(c):
            c.a = char_width(c.a, c.x)
            c.x = c.y = 0xEE

        def take(c):
            n = sim.m[sim.lbl["line"]:sim.lbl["line"] + 8]
            lines.append((n[0] | n[1] << 8 | n[2] << 16, n[3], n[4] | n[5] << 8, n[6], n[7]))
            c.a = c.x = c.y = 0xEE
        names = sorted(sim.hooks)               # (as the stub has them: CharWidth, LineOut)
        sim.hooks = dict(zip(names, (measure, take)))
        sim.fresh()
        at = sim.lbl["layWidth"]
        sim.m[at], sim.m[at + 1], sim.m[sim.lbl["layStep"]] = width & 255, width >> 8, STEP
        sim.call("LayStart")
        for b in doc:
            sim.call("LayByte", b)
        cycles = sim.c.processorCycles
        sim.hooks = dict.fromkeys(names)
        return lines, cycles


def sound(doc, lines, width):
    """What must hold for every page, whatever the model says."""
    seen, letters, skip = [], [], False
    for n, b in enumerate(doc):
        if b >= 32 and not skip:
            letters.append(n)
        skip = b in (3, 10) and not skip
    known = set(letters)
    for p, style, _links, x, count in lines:
        if style & (S_BLANK | S_RULE):
            if count:
                return "a line without letters has some"
            continue
        here = [n for n in range(p, p + count) if n in known]
        seen += here
        while here and doc[here[-1]] == 32:
            here.pop()
        if x + sum(char_width(doc[n], S_PRE if style & S_PRE else 0) for n in here) > width:
            return "a line too wide"
    return None if seen == letters else "letters left out or twice"


def main():
    lay, failed, passed = Lay(), 0, 0
    jobs = [("%r" % p, read(p.encode())[0], 100, want) for p, want in CASES]
    docs = [(repr(p), read(p.encode())[0]) for p, _w in PAGES]
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pages")
    docs += [("the feed", read(feed_html(open(os.path.join(here, "u64-feed.json"), "rb").read()))[0]),
             ("a post", read(post_html(open(os.path.join(here, "u64-bbcbasic-release.txt"), "rb").read()))[0])]
    docs += [(os.path.basename(f), read(open(f, "rb").read()[:60000])[0]) for f in sys.argv[1:]]
    for n in range(150):
        rnd = random.Random(n)
        doc = bytearray()
        text = rnd.choice((0.5, 0.9, 0.99))
        for _i in range(rnd.randrange(900)):
            if rnd.random() < text:
                doc.append(rnd.choice(b"abcdefgh iIWM. ") if n % 5 else 97)
            else:
                code = rnd.randrange(1, 15)
                doc.append(code)
                if code in (3, 10):
                    doc.append(rnd.randrange(8))
        docs.append(("random %d" % n, bytes(doc) + b"\0"))
    jobs += [("%s, %d dots" % (t, w), d, w, None) for t, d in docs for w in (290, 460)]
    with multiprocessing.Pool(min(4, os.cpu_count() or 1)) as pool:
        results = pool.starmap(lay.run, [(d, w) for _t, d, w, _w in jobs], 8)
    for (title, doc, width, want), (lines, cycles) in zip(jobs, results):
        model = layout(doc, width, STEP, char_width)
        wrong = "not as the model" if lines != model else sound(doc, lines, width)
        if not wrong and want is not None and words(doc, lines) != want:
            wrong = "not as it must look"
        passed, failed = passed + (not wrong), failed + bool(wrong)
        if wrong:
            first = next((n for n, (a, b) in enumerate(zip(lines + [None], model + [None])) if a != b), 0)
            print("FAIL %s: %s (%s)\n  6510  %s\n  model %s" % (
                title[:80], wrong, words(doc, lines)[:8], lines[first:first + 3], model[first:first + 3]))
        if title.startswith("a post"):
            print("%s: %d bytes, %d lines, %d cycles a byte (without the widths)" % (
                title, len(doc), len(lines), cycles // len(doc)))
    print("%d layouts the same in both, %d not" % (passed, failed))
    sys.exit(failed > 0)


if __name__ == "__main__":
    main()
