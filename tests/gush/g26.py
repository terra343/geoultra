#!/usr/bin/env python3
"""gush's options from issue #67 in VICE (docs/design/GUSH.md, "Commands"):
drive C a native (DNP) image, whose folders nest. echo -n (no new line;
the prompt on a line of its own), cd - (OLDPWD; none yet: an error),
mkdir -p (the folders above made; one there already no error), rm -r
(asked once: n leaves it, y deletes it with everything in it; without
-r a folder is refused), history (numbered, the oldest first), help cat.
Usage: tests/gush/g26.py
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")


def image():
    """g26-c.dnp: an empty native image of 4 tracks."""
    dnp = os.path.join(OUT, "g26-c.dnp")
    if os.path.exists(dnp):
        os.remove(dnp)
    subprocess.run([sys.executable, GEOSDISK, "new", dnp, "--name=g26", "--tracks=4"],
                   check=True, capture_output=True)
    return dnp


def main():
    os.makedirs(OUT, exist_ok=True)
    os.environ["APPRUN_DRIVE_C"] = image()
    path = os.path.join(OUT, "words")
    open(path, "wb").write(b"alpha beta\r")
    g = Gush("g26", 6806, [path])
    check = g.check

    def out(line, settle=2.0):
        g.run(line, settle=settle)
        return g.lines()[-2]

    def ls(path):
        g.run("ls " + path, settle=2)
        row = g.lines()[-2]
        return [] if row.startswith("$ ls") else sorted(row.split())
    try:
        g.start()
        check("cd - before any cd", out("cd -"), "gush: cd: -: no such file or folder")
        check("echo -n: the words, the prompt below", g.lines()[-2:] if out("echo -n abc") else None,
              ["abc", "$"])
        check("echo -nx is a word", out("echo -nx y"), "-nx y")
        out("echo -n ab > /c/NOLF")
        check("echo -n into a file: no CR", out("cat /c/NOLF"), "ab")
        g.run("cd /b")
        g.run("cd /c")
        check("cd -: back, and said", out("cd -"), "/b")
        check("pwd after cd -", out("pwd"), "/b")
        check("OLDPWD", out("echo $OLDPWD"), "/c")
        check("cd - again", out("cd -"), "/c")
        out("mkdir -p /c/A/B/C", settle=4)
        check("mkdir -p: the folders above made", (ls("/c/A"), ls("/c/A/B")), (["B"], ["C"]))
        check("mkdir -p of one there: no error", out("mkdir -p /c/A/B; echo $?", settle=3), "0")
        check("mkdir without -p of one there", out("mkdir /c/A"), "gush: mkdir: /c/A: exists already")
        g.run("cp /b/WORDS /c/A/X", settle=4)
        g.run("cp /b/WORDS /c/A/B/C/Y", settle=4)
        check("rm -f of a folder without -r", out("rm -f /c/A"), "gush: rm: /c/A: is a folder")
        g.run("rm -r /c/A", settle=1.5)
        check("rm -r asks once", g.lines()[-1], "gush: rm: remove /c/A? (y/n/a)")
        g.queue("n")
        check("n: still there", ls("/c/A"), ["B", "X"])
        g.run("rm -r /c/A", settle=1.5)
        g.queue("y", settle=6)
        check("y: deleted with everything in it", "A" in ls("/c"), False)
        g.run("mkdir -p /c/P/Q", settle=4)
        g.run("rm -rf /c/P", settle=6)
        check("rm -rf: without asking", ls("/c"), ["NOLF"])
        g.run("history")
        rows = g.lines()
        check("history: numbered, this line last", rows[-2].split(None, 1)[1], "history")
        check("history: the line before it", rows[-3].split(None, 1)[1], "ls /c")
        n = int(rows[-2].split()[0])
        check("history: numbered in order", int(rows[-3].split()[0]), n - 1)
        check("help cat", out("help cat"), "cat [path...]")
        check("help lists history", "history" in " ".join(g.lines()[-9:]) if out("help") else None, True)
        g.png("g26-options")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
