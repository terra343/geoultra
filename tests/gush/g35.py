#!/usr/bin/env python3
"""Scrolling back in gush (#69; src/gush/back.s): a file of 450 lines shown, then
C= with cursor up and down and the wheel's codes. The screen is read from the
bitmap with gush's font and compared with the lines that must be there; past
the oldest line kept (380) nothing moves, and any key brings the present
screen back, dot by dot.
Usage: tests/gush/g35.py
"""
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT, ROOT, COLS, ROWS_TEXT  # noqa: E402

UP, DOWN, WHEEL_UP, WHEEL_DOWN = 0x90, 0x91, 0xFE, 0xFF
KEPT, STEP, CLICK, LINES = 380, 12, 1, 450


def font():
    data = []
    for line in open(os.path.join(ROOT, "build", "gen", "gushfont.inc")):
        data += [int(h, 16) for h in re.findall(r"\$([0-9A-F]{2})", line.split(";")[0])]
    glyphs = {}
    for i in range(0, len(data), 8):
        glyphs.setdefault(bytes(data[i:i + 8]), chr(32 + i // 8))
    return glyphs                               # (empty ones: a space)


def lower(image):
    """The file's name in lower case (c1541 writes capitals)."""
    at = image.index(b"LINES\xA0")
    image[at:at + 5] = b"lines"


def main():
    os.makedirs(OUT, exist_ok=True)
    text = ["line %03d %s" % (n, "x" * (n * 7 % 44)) for n in range(LINES)]
    text = [t.rstrip() for t in text]
    path = os.path.join(OUT, "lines")
    open(path, "wb").write("".join(t + "\r" for t in text).encode())
    g = Gush("g35", 6935, [path + ",s"], patch=lower)
    check, v, glyphs = g.check, g.v, font()

    def bitmap():
        return bytes(v.mem_get(0xA000, 0xBF3F))

    def read(bits, row, invert=0):
        out = ""
        for c in range(COLS):
            cell = []
            for y in range(8):
                at, bit = row * 320 + (c * 6 // 8) * 8 + y, c * 6 % 8
                two = bits[at] << 8 | (bits[at + 8] if at + 8 < 8000 else 0)
                cell.append((two >> (8 - bit) & 0xFC) ^ invert)
            out += glyphs.get(bytes(cell), "?")
        return out.replace("\x7f", "").rstrip()    # (without the cursor)

    def shown():
        bits = bitmap()
        return [read(bits, r) for r in range(1, ROWS_TEXT + 1)]

    def settled():
        """The lines when they have stopped changing."""
        last = None
        while (now := shown()) != last:
            last = now
            v.resume()
            time.sleep(1.5)
            v.ping()
        return now

    def word(name):
        return int.from_bytes(bytes(v.mem_get(g.lbl[name], g.lbl[name] + 1)), "little")

    def key(code, times=1):
        step = {UP: STEP, DOWN: -STEP, WHEEL_UP: CLICK, WHEEL_DOWN: -CLICK}[code]
        for _ in range(times):
            at = min(max(word("backAt") + step, 0), word("backCount"))
            g.keys([code], settle=0.3)
            g.until(lambda: word("backAt"), at)                     # (taken)

    try:
        g.start()
        g.keys([UP])
        check("nothing kept yet: nothing moves", (word("backAt"), g.lines()[-1]), (0, "$"))
        g.run("cat /b/lines", settle=4)
        g.until(lambda: g.lines()[-1], "$", 90)
        present, screen = shown(), g.screen()
        check("the end of the file", (present[:2], word("backCount")), (text[-23:-21], KEPT))
        before = bitmap()
        whole = text + ["$"]

        def view(title, back):
            check(title + ": so far back", word("backAt"), back)
            first = len(whole) - ROWS_TEXT - back
            want = whole[first:first + ROWS_TEXT]
            check(title + ": the lines", g.until(shown, want), want)
            check(title + ": the status line",
                  g.until(lambda: ("Lines back: %d (a key ends it)" % back) in read(bitmap(), 0, 0xFC), True), True)
        key(WHEEL_UP)
        view("a click of the wheel", CLICK)
        g.png("g35-back")
        key(UP)
        view("a key", CLICK + STEP)
        check("the present screen's text is kept", g.screen(), screen)
        key(UP, 2)
        view("beyond a screen", CLICK + 3 * STEP)
        key(DOWN)
        view("on again", CLICK + 2 * STEP)
        key(WHEEL_DOWN, 2)
        view("two clicks on", 2 * STEP - CLICK)
        key(DOWN, 2)
        check("the present: not scrolled back", word("backAt"), 0)
        check("the present: dot by dot", g.until(lambda: bitmap()[320:], before[320:]), before[320:])
        check("the status line has the path", g.until(lambda: "/" in read(bitmap(), 0, 0xFC), True), True)
        key(DOWN)
        key(WHEEL_DOWN)
        check("no further than the present", g.until(lambda: (word("backAt"), bitmap()[320:] == before[320:]), (0, True)), (0, True))
        key(UP, KEPT // STEP + 2)
        view("the oldest line", KEPT)
        g.keys("e")
        g.until(lambda: (g.screen()[-1], shown()[-1]), ("$ e", "$ e"))      # (all of it drawn anew)
        check("a letter: the present, with it", (word("backAt"), shown()[-1], g.screen()[-1]), (0, "$ e", "$ e"))
        rest = before[320:320 * ROWS_TEXT]
        check("a letter: the rest dot by dot", g.until(lambda: bitmap()[320:320 * ROWS_TEXT], rest), rest)
        key(WHEEL_UP, 2)
        g.run("cho hello")
        want = ["$ echo hello", "hello", "$"]
        check("typed after a little way back: run", g.until(lambda: shown()[-3:], want), want)
        key(UP)
        g.click(100, 100)
        check("a click: the present again", g.until(lambda: (word("backAt"), shown() == g.screen()), (0, True)), (0, True))
        key(UP, 4)
        view_rows = settled()
        key(WHEEL_UP)
        want = (view_rows[:-CLICK], KEPT)
        check("the ring's end passed: still in order",
              g.until(lambda: (shown()[CLICK:], word("backCount")), want), want)
        g.keys([0x10])                          # cursor up: the history, not the lines
        check("cursor up is the history's", g.until(lambda: (word("backAt"), g.screen()[-1]), (0, "$ echo hello")),
              (0, "$ echo hello"))
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
