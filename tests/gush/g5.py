#!/usr/bin/env python3
"""gush in VICE (docs/design/GUSH.md, "Starting programs", "help"):
help, help CMD, starting an application by name (gush itself: a fresh
screen), by path and from a drive's root when it is not in the current
directory; a file that is no program; an unknown name.
Usage: tests/gush/g5.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT  # noqa: E402


def main():
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "alpha")
    open(path, "wb").write(bytes(range(10)))
    g = Gush("g5", 6566, [path + ",s"])           # (a SEQ: a script; a PRG
                                                    # runs in BASIC, g23)
    check = g.check

    def fresh():
        rows = g.lines()
        return len(rows) == 2 and rows[0].startswith("gush, the GeoUltra shell") and rows[1] == "$"
    try:
        g.start()
        g.run("help")
        check("help", g.lines()[-8:-1], ["commands: [ alias cat cd clear cp date df echo exit",
                                          "false free help history ifconfig ls mkdir mkimg more",
                                          "mount mv ntp pwd read reboot resize rm rmdir set",
                                          "source test true turbo umount unalias unset validate",
                                          "wget; in /e/bin: gufetch info lp wc;",
                                          "if/while/for; NAME=value, $NAME; help NAME: its use.",
                                          "a program's, document's or script's name starts it."])
        g.run("help cp")
        check("help cp", g.lines()[-2], "cp [-frRu] source... target")
        for name, use in (("wget", "wget [-O name] http://host[:port]/path"), ("alias", "alias [name[=text]...]"),
                          ("wc", "wc [path...]"), ("lp", "lp [path...]")):
            g.run("help " + name)               # (the ends of the uses' two rows)
            check("help " + name, g.lines()[-2], use)
        g.run("help frob")
        check("help for nothing", g.lines()[-2], "gush: no help for frob")
        g.run("cd /b")
        g.run("ALPHA")
        check("a plain file with other bytes than text: no script", g.lines()[-2],
              "gush: ALPHA: no text file, not run as a script")
        g.run("frob")
        check("an unknown name", g.lines()[-2], "gush: frob: not found")
        g.run("gush", settle=5)
        check("an application by name: gush again, a fresh screen", fresh(), True)
        g.run("echo marker")
        g.run("/b/gush", settle=5)
        check("by path", fresh(), True)
        g.run("cd /a")
        g.run("gush", settle=5)
        check("from drive B's root, the current directory being /a", fresh(), True)
        g.png("g5-started")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
