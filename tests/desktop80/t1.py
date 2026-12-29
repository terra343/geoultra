#!/usr/bin/env python3
"""The C128's tasks (src/kernal/task.s, task128.s; docs/design/C128.md, "Tasks
and hibernation") in x128, 40 or 80 columns: the popup and the close question
leave the picture as it was; a new task; there and back, each with its own
memory in both RAM blocks (patterns), zero page and picture; a task in the
other screen mode; close; four tasks, no fifth.
Usage: tests/desktop80/t1.py 40|80 switch|close [folder for pictures]
"""
import sys
import time

import w1
from w1 import APP, DOWN, LEFT, RETURN, TOP, VAR, Desk, start128, table

UP, STOP, HOME = 16, 22, 18
P_COUNT, P_ITEMS = 0x9FF0, 0x9FF5
NEW, CLOSE = 0x80, 0x81
SESSION = [0x82, 0x83, 0x84]     # hibernate now, reboot, reboot fresh
MARKS = (("ram00", 0x0400, 0x0DFF), ("ram00", 0x2000, 0x7FFF), ("ram00", 0x8000, 0x9FFF),
         ("ram00", 0x00FB, 0x00FE), ("ram01", 0x7F40, 0x7FFF))


class Tasks(Desk):
    def __init__(self, v, columns):
        super().__init__(v)
        self.wide = columns == 80
        if not self.wide:
            self.lbl = table("desktop", "desktop.lbl")

    def kbyte(self, name):
        return self.v.mem_get(self.kernal[name], self.kernal[name], APP)[0]

    def picture(self):
        if self.v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80:
            return super().picture()
        last = None
        for _ in range(30):
            self.move(300, 180)
            self.on(0.7)
            w, h, pix = self.v.screen_pixels()
            x, y = (w - 320) // 2, (h - 200) // 2       # (the clock's lines left out)
            now = b"".join(bytes(pix[(y + n) * w + x:(y + n) * w + x + 320]) for n in range(16, 200))
            if now == last:
                return now
            last = now
        return last

    def note(self):
        """In 40 columns: the lines of text on the 80-column screen (sidenote.s)."""
        w, h, pix = self.v.screen_pixels(vdc=True)
        rows = [bytes(pix[(TOP + y) * w + LEFT:(TOP + y) * w + LEFT + 640]) for y in range(200)]
        ground = max(set(rows[150]), key=rows[150].count)
        ink = [any(c != ground for c in r) for r in rows]
        return sum(b and not a for a, b in zip([False] + ink, ink)) if any(c != rows[150][0] for r in rows for c in r) else 0

    def popup(self):
        self.v.mem_set(self.kernal["taskReq"], b"\x80", APP)
        self.on(3)

    def items(self):
        n = self.v.mem_get(P_COUNT, P_COUNT, APP)[0]
        return list(self.v.mem_get(P_ITEMS, P_ITEMS + n - 1, APP))

    def press(self, *codes, s=1.0):
        for c in codes:
            head = self.kbyte("qHead")
            self.v.mem_set(self.kernal["keyQueue"] + head, bytes([c]), APP)
            self.v.mem_set(self.kernal["qHead"], bytes([(head + 1) & 15]), APP)
            self.v.mem_set(0x39, bytes([self.v.mem_get(0x39, 0x39, VAR)[0] | 0x80]), VAR)
            self.on(s)

    def mark(self, seed):
        for bank, a, b in MARKS:
            self.v.mem_set(a, bytes((n * 7 + (n >> 8) + seed) & 255 for n in range(a, b + 1)), bank)

    def marks(self, seed):
        """The first place where this seed's patterns are not whole."""
        for bank, a, b in MARKS:
            for n, c in enumerate(self.v.mem_get(a, b, bank), a):
                if c != (n * 7 + (n >> 8) + seed) & 255:
                    return "%s $%04X" % (bank, n)
        return None

    def same(self, a, b):
        """Where the pictures differ; the status line (the number of tasks)
        left out."""
        w = 640 if self.v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80 else 320
        for n in range(len(a) - (8 if w == 640 else 10) * w):
            if a[n] != b[n]:
                return divmod(n, w)
        return None

    def again(self):
        """The picture with the first row selected, as pic0: the desktop reads
        its folder again after a switch, without a selection."""
        self.key(HOME)
        return self.picture()

    def state(self):
        """Which screen is on: graphMode, 2 MHz, the VIC-II's picture. (The kernal
        goes to 1 MHz for each REU transfer: seen so in 80 columns, look again.)"""
        for _ in range(5):
            now = (self.v.mem_get(0x3F, 0x3F, VAR)[0] >> 7, self.v.mem_get(0xD030, 0xD030, "io")[0] & 1,
                   self.v.mem_get(0xD011, 0xD011, "io")[0] >> 4 & 1)
            if now[:2] != (1, 0):
                break
            self.on(0.1)
        return now


def main():
    columns, part = int(sys.argv.pop(1)), sys.argv.pop(1)
    with start128.system128(options=["-VDC64KB"], columns=columns) as v:
        d = Tasks(v, columns)
        check, seen = d.check, (1, 1, 0) if d.wide else (0, 0, 1)
        for _ in range(60):
            d.on(1)
            if int.from_bytes(bytes(v.mem_get(0x849B, 0x849C, APP)), "little") == d.lbl["ClockTick"]:
                break
        d.key(RETURN)
        d.key(HOME)
        d.mark(1)
        pic0 = d.picture()
        t = "%d: " % columns
        d.popup()
        check(t + "the popup: the desktop, new task", d.items(), [0, NEW] + SESSION)
        w, _, pix = v.screen_pixels(vdc=d.wide)
        d.save("t1-popup") if d.wide else (len(sys.argv) > 1 and v.display(sys.argv[1] + "/t1-popup40.png"))
        d.press(STOP)
        check(t + "RUN/STOP: the picture as before", d.same(pic0, d.picture()), None)
        check(t + "the memory too", d.marks(1), None)
        d.popup()                       # the cursor keys: only the two rows change,
        box = d.picture()               # nothing is drawn anew (an item's word, changed
        had = v.mem_get(P_ITEMS + 2, P_ITEMS + 2, APP)      # here, would show)
        v.mem_set(P_ITEMS + 2, bytes([NEW]), APP)
        d.press(DOWN)
        check(t + "the cursor down: another picture", d.same(box, d.picture()) is None, False)
        if d.wide:
            d.save("t1-down")
        d.press(DOWN, UP, UP)
        check(t + "down and up again: the box as before, not drawn anew", d.same(box, d.picture()), None)
        v.mem_set(P_ITEMS + 2, bytes(had), APP)
        d.press(STOP)
        d.popup()
        d.press(DOWN)
        d.press(RETURN, s=8)
        check(t + "new task: slot 1, the same screen", (d.kbyte("taskCur"), d.state()), (1, seen))
        d.key(HOME)
        for _ in range(3):
            d.key(DOWN, 0.6)
        d.mark(90)
        pic1 = d.picture()
        d.save("t1-task1") if d.wide else None
        check(t + "its picture is another", d.same(pic0, pic1) is None, False)

        def go(*codes):
            d.popup()
            d.press(*codes[:-1])
            d.press(codes[-1], s=5)

        def switching():
            go(UP, RETURN)
            check(t + "back to task 0: its memory", (d.kbyte("taskCur"), d.marks(1), d.state()), (0, None, seen))
            check(t + "its picture", d.same(pic0, d.again()), None)
            d.key(DOWN)
            d.key(UP)
            check(t + "it goes on: the cursor down and up", d.same(pic0, d.picture()), None)
            go(DOWN, RETURN)
            check(t + "to task 1: its memory", (d.kbyte("taskCur"), d.marks(90), d.state()), (1, None, seen))
            d.again()
            for _ in range(3):
                d.key(DOWN, 0.6)
            check(t + "its picture", d.same(pic1, d.picture()), None)

            # task 1 in the other screen mode (SetNewMode), beside task 0
            stub = [0xA5, 0x3F, 0x49, 0x80, 0x85, 0x3F, 0x20, 0xDD, 0xC2]
            d.call(None, stub, 3)
            other = (0, 0, 1) if d.wide else (1, 1, 0)
            for _ in range(10):                         # (a busy PC: the switch takes longer)
                if d.state() == other:
                    break
                d.on(1)
            check(t + "task 1 in the other mode", d.state(), other)
            go(UP, RETURN)
            check(t + "task 0 beside it", (d.kbyte("taskCur"), d.marks(1), d.state()), (0, None, seen))
            check(t + "its picture", d.same(pic0, d.again()), None)
            go(DOWN, RETURN)
            check(t + "task 1, still in the other mode", (d.kbyte("taskCur"), d.state()), (1, other))

        def closing():
            d.popup()
            check(t + "the popup: two tasks, new, close", d.items(), [0, 1, NEW, CLOSE] + SESSION)
            d.press(DOWN, DOWN)
            d.press(RETURN, s=3)
            d.save("t1-close") if d.wide else (len(sys.argv) > 1 and v.display(sys.argv[1] + "/t1-close40.png"))
            x = 64 + 8 + 20
            d.mouse(x * 2 if d.wide else x, 32 + 72 + 8, s=2)       # Yes
            d.mouse(x * 2 if d.wide else x, 32 + 72 + 8, up=True, s=5)
            check(t + "closed: task 0", (d.kbyte("taskCur"), d.marks(1), d.state()), (0, None, seen))
            check(t + "its picture", d.same(pic0, d.again()), None)
            for n in (1, 2, 3, 3):                              # (the popup's "new task": after the tasks)
                d.popup()
                d.press(*[DOWN] * (len([i for i in d.items() if i < NEW]) - d.kbyte("taskCur")))
                d.press(RETURN, s=8)
                check(t + "new task: slot %d" % n, d.kbyte("taskCur"), n)
            d.popup()
            d.press(UP, UP, UP)
            d.press(RETURN, s=5)
            check(t + "back in task 0", (d.kbyte("taskCur"), d.marks(1)), (0, None))
            check(t + "its picture", d.same(pic0, d.again()), None)

        if part == "switch":
            switching()
        else:
            closing()
    print("all pass" if d.ok else "FAILED")
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
