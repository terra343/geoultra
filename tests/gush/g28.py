#!/usr/bin/env python3
"""gush's cp, mv and rm with more files than a command line holds (#89;
src/gush/globs.s), and files that are no scripts, in VICE: 40 files by a
pattern copied into a folder, moved, removed ("a" to the question); RUN/STOP
at the question ends it; a pattern with few matches as before; another
command still says "too many words"; a program or data file typed by its
name or given to source is refused, not run line by line.
Usage: tests/gush/g28.py
"""
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT  # noqa: E402

N = 40


def main():
    os.makedirs(OUT, exist_ok=True)
    paths = []

    def put(name, data):
        path = os.path.join(OUT, name.lower())     # (c1541: lower case is GEOS upper case)
        open(path, "wb").write(data)
        paths.append(path + ",s")
    names = ["F%02d" % i for i in range(1, N + 1)]
    for n in names:
        put(n, b"text of %s\r" % n.encode())
    put("BIN.PRG", bytes([1, 8, 11, 8, 10, 0, 158]) + b"2061" + bytes(300))
    put("DATA", b"echo no\r\0\1\2")
    put("SCRIPT", b"#\ta tab is text\recho a script runs\r")
    g = Gush("g28", 6593, paths)
    check = g.check

    def files(path):
        g.run("clear")
        g.run("ls " + path, settle=2)
        return sorted(re.findall(r"\bF\d\d\b", " ".join(g.lines())))

    def last(line, n=1, settle=1.0):
        g.run("clear")
        g.run(line, settle=settle)
        return g.lines()[-1 - n:-1]

    def done(limit=90):
        """Until the prompt is back (a long command; the PC may be busy)."""
        for _ in range(limit):
            g.v.resume()
            time.sleep(1)
            g.v.ping()
            text = g.lines()
            if len(text) > 1 and text[-1].strip() == "$":
                return
    try:
        g.start()
        g.run("cd /b")
        g.run("mkdir -t 10 DST")
        g.run("cp F0* DST", settle=8)
        check("a pattern with few matches", files("DST"), names[:9])
        g.run("rm -f DST/F0*", settle=5)
        check("... removed", files("DST"), [])
        check("many into one file: refused", last("cp F* ONE"), ["gush: cp: ONE: not a folder"])
        check("... also as words", last("mv -f F01 F02 ONE"), ["gush: mv: ONE: not a folder"])
        check("a pattern of many as the target: refused", last("cp ONE F*"), ['gush: a source and a target, please'])
        check("... nothing written or gone", (last("ls ONE")[0][-22:], files(".")), ("no such file or folder", names))
        g.run("clear")
        g.run("cp F* DST", settle=3)
        done()
        check("40 files copied: their number", [l.strip() for l in g.lines()[-3:]], ["$ cp F* DST", "40 files", "$"])
        check("they are there", files("DST"), names)
        check("the last one's text", last("cat DST/F40"), ["text of F40"])
        g.run("clear")
        g.run("rm DST/F*", settle=2)
        check("rm asks about the first", g.lines()[-1].strip(), "gush: rm: remove DST/F01? (y/n/a)")
        g.queue("Y")                          # (a capital: the C128's CAPS LOCK)
        g.queue("n")
        g.queue("\x16")                         # (RUN/STOP)
        check("yes, no, RUN/STOP: one file gone, no more questions", files("DST"), names[1:])
        g.run("rm DST/F*", settle=2)
        g.queue("a")
        done()
        check("a: all of them", files("DST"), [])
        g.run("cp F03 DST", settle=3)
        g.run("clear")
        g.run("cp F01 F02 F03 DST", settle=6)
        check("a question after the count: on its own line", [l.strip() for l in g.lines()[-2:]],
              ["2 files", "gush: cp: overwrite F03? (y/n/a)"])
        g.queue("n")
        g.run("clear")
        g.run("cp -f F01 F02 DST > LOG; cat LOG; echo end", settle=8)
        check("the count is not in a redirected file", [l.strip() for l in g.lines()[-3:]], ["2 files", "end", "$"])
        g.run("rm -f DST/F0*", settle=5)
        g.run("clear")
        g.run("mv F* DST", settle=3)
        done()
        check("moved: their number", g.lines()[-2].strip(), "40 files")
        check("moved", (files("DST"), files(".")), (names, []))
        check("echo of too many", last("echo DST/F*"), ["gush: too many words (32 at most)"])
        last("rm DST/G*")
        check("nothing matches: the word itself", g.lines()[-1], "gush: rm: remove DST/G*? (y/n/a)")
        g.queue("n")
        g.png("g28")
        check("source of a program", last("source BIN.PRG", n=2),
              ["gush: BIN.PRG: no text file, not run as a script", "a PRG runs from a GEOS drive: cp it there"])
        check("data typed by its name", last("DATA"), ["gush: DATA: no text file, not run as a script"])
        check("$? after it", last("DATA; echo $?"), ["1"])
        check("a script still runs", last("SCRIPT"), ["a script runs"])
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
