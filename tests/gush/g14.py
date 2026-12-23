#!/usr/bin/env python3
"""gush's scripts in VICE (docs/design/GUSH.md): a script
by name and with source, $0 $1 $#, comments, exit N and $?, variables
shared, a script running a script, a script's output into a file, a
script found along PATH. A script that cannot be read to its end (its
third block's link on the disk broken) is not run at all, by name, with
source and as gushrc (the home folder is /b here), and gush says so (#96).
Usage: tests/gush/g14.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import COLS, Gush, OUT  # noqa: E402

S1 = b"# a comment\recho first $1 $#\rX='set by S1'\recho $0\rexit 3\recho never\r"
S2 = b"S1 inner\recho after\r"
S4 = b"echo part\r" * 80                      # (four blocks)
NOT_RUN = ": the script could not be read and was not run"


def break_chain(image, name):
    """File NAME's third block links to a track that does not exist; its
    name in lower case (c1541 writes capitals)."""
    at = lambda t, s: ((t - 1) * 40 + s) * 256
    t, s = 40, 3
    while t:
        d = at(t, s)
        for e in range(d, d + 256, 32):
            if image[e + 5:e + 21].rstrip(b"\xA0") == name:
                image[e + 5:e + 5 + len(name)] = name.lower()
                b = at(image[e + 3], image[e + 4])
                for _ in range(2):
                    b = at(image[b], image[b + 1])
                image[b:b + 2] = bytes((99, 0))
                return
        t, s = image[d], image[d + 1]
    raise ValueError("%s: not on the disk" % name)


def damage(image):
    break_chain(image, b"S4")
    break_chain(image, b"GUSHRC")


def main():
    os.makedirs(OUT, exist_ok=True)
    files = []
    for name, data in (("s1", S1), ("s2", S2), ("s4", S4), ("gushrc", S4)):
        path = os.path.join(OUT, name)
        open(path, "wb").write(data)
        files.append(path + ",s")             # (SEQ: a PRG would run in BASIC)
    g = Gush("g14", 6580, files, home="/b/", patch=damage)
    check = g.check
    try:
        g.start(wait=6)
        said = "".join(r.ljust(COLS) for r in g.lines())
        check("gushrc read in part: said", "gushrc" + NOT_RUN in said, True)
        check("and none of its lines run", "part" in said, False)
        g.run("cd /b")
        g.run("clear")
        g.run("s4", settle=3)
        said = "".join(r.ljust(COLS) for r in g.lines())
        check("a script read in part, by name: said", "gush: s4" + NOT_RUN in said, True)
        check("none of its lines run", "part" in said, False)
        g.run("clear")
        g.run("source s4", settle=3)
        said = "".join(r.ljust(COLS) for r in g.lines())
        check("with source", ("gush: s4" + NOT_RUN in said, "part" in said), (True, False))
        g.run("echo $?")
        check("its status", g.lines()[-2], "1")
        g.run("clear")
        g.run("S1 a b", settle=3)
        check("a script by name: $1 $#, $0, exit ends it", g.lines()[-3:-1], ["first a 2", "S1"])
        g.run("echo $?")
        check("exit 3: its status", g.lines()[-2], "3")
        check("its variable shared", (g.run("echo $X") or g.lines()[-2]), "set by S1")
        g.run("source S1 z", settle=3)
        check("source", g.lines()[-3], "first z 1")
        g.run("S2", settle=4)
        check("a script running a script", g.lines()[-4:-1], ["first inner 1", "S1", "after"])
        g.run("S2 > OUT", settle=4)
        check("a script's output into a file", g.lines()[-2], "$ S2 > OUT")
        g.run("cat OUT")
        check("the file", g.lines()[-4:-1], ["first inner 1", "S1", "after"])
        g.run("mkdir -t 3 BIN")
        g.run("cp S1 BIN/S3")
        g.run("PATH=/b/BIN")
        g.run("cd /a")
        g.run("S3 p", settle=3)
        check("along PATH", g.lines()[-3], "first p 1")
        g.png("g14")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
