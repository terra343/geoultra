#!/usr/bin/env python3
"""The desktop's sidebar: its sections folded with a click on their heading,
kept as SETTINGS.INI's [desktop] folded= (fold.s, inifile.s; 2027-01-01).
folding.py 64|40|80. The emulated Ultimate of programs.py."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import programs  # noqa: E402

HEADS = ("drives", "Ultimate", "favourites", "recent")


def main():
    which = sys.argv[1]
    t = which + ": "
    roots, plain = [], programs.stick

    def stick(machine, part):
        root = plain(machine, part + "-fold")
        home = os.path.join(root, "Usb0", "GEOULTRA" + "128" * (machine != "64"))
        with open(os.path.join(home, "SETTINGS.INI"), "a", newline="") as f:
            f.write("[desktop]\r\nfolded=ux\r\nsort=date\r\n[favourites]\r\n/usb0\r\n")
        with open(os.path.join(home, "RECENT.INI"), "w", newline="") as f:
            f.write("[recent]\r\n/usb0/none.doc\r\n")
        roots.append(home)
        return root
    programs.stick = stick
    with programs.machine(which, "") as d:
        def mem(name, n=1):
            return d.get(d.lbl[name], d.lbl[name] + n - 1)

        def kinds():
            """The lines on the screen, by section."""
            codes = list(mem("sideLetters", mem("sideCount")[0])) if mem("sideCount")[0] else []
            return (any(0x61 <= c <= 0x7A for c in codes), any(c < 0x61 for c in codes),
                    any(0x80 <= c < 0x90 for c in codes), any(c >= 0x90 for c in codes))

        def saved():
            text = open(os.path.join(roots[0], "SETTINGS.INI"), newline="").read()
            return [line[7:] for line in text.split("\r\n") if line.startswith("folded=")], text

        def click(n):
            d.click(30, mem("headTops", 4)[n] + 3)
            d.on(5)

        d.check(t + "folded=ux at the start: the Ultimate's", (mem("sideFold")[0], kinds()), (2, (True, False, True, True)))
        d.check(t + "sort= read after it", mem("sortMode")[0] & 7, 1)
        d.check(t + "all four headings", sorted(mem("headTops", 4)) == list(mem("headTops", 4)) and mem("headTops")[0] > 0, True)
        d.shot("folding-start-" + which)
        click(1)
        d.check(t + "a click: open again, saved", (kinds(), saved()[0]), ((True,) * 4, ["-"]))
        d.shot("folding-open-" + which)
        want, letters = [True] * 4, ""
        for n, name in enumerate(HEADS):
            click(n)
            want[n] = False
            letters = "dufr"[n] + letters
            d.check(t + "%s folded, saved" % name, (kinds(), saved()[0]), (tuple(want), [letters]))
        d.shot("folding-all-" + which)
        text = saved()[1]
        d.check(t + "the other settings kept", all(x in text for x in ("sort=date", "/usb0\r\n", "version=")), True)
        click(0)
        d.check(t + "the drives back", (kinds(), saved()[0]), ((True, False, False, False), ["rfu"]))
        tops = mem("sideTops", 16)
        codes = mem("sideLetters", mem("sideCount")[0])
        d.click(30, tops[codes.index(b"c")] + 3)            # the lines still work
        d.on(4)
        d.check(t + "a click on drive C", mem("path", 3), b"/c\0")
        click(2)
        d.key(0x80 | ord("f"), 6)                           # (overlay 7's add, then the sidebar, overlay 3)
        d.check(t + "add favourite: there and saved", (mem("counts")[0], "/c\r\n" in saved()[1].split("[favourites]")[1]), (2, True))
        d.click(30, mem("sideTops", 16)[codes.index(b"a")] + 3)
        d.on(4)
        d.check(t + "the desktop lives: drive A", mem("path", 3), b"/a\0")
        d.shot("folding-end-" + which)
    sys.exit(not d.ok)


if __name__ == "__main__":
    main()
