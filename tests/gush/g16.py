#!/usr/bin/env python3
"""gush's pipes in VICE (docs/design/GUSH.md): two and
three stages, ls into a pipe, read from a pipe, a pipe into a file, a
pipe as an if's condition, a quoted | as text. Scripts in pipes: first, in the
middle, last, two, one that runs another, in a script's own pipe, with an
error or an exit inside, with pipes of its own while it reads its input (a
pipe or a file), as a condition, five levels.
Usage: tests/gush/g16.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT, ROOT  # noqa: E402


def main():
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "words")
    open(path, "wb").write(b"alpha beta\rsecond line\r")
    files = [path]
    for name, text in (
            ("two", "echo one\recho two\r"),
            ("upper", "while read L; do echo +$L; done\r"),          # (a filter)
            ("nest", "echo start\rTWO\recho end\r"),
            ("inner", "TWO | cat\recho after\r"),                    # (a pipeline of its own)
            ("bad", "echo a\rcat NOPE\rnothing\recho b\r"),
            ("quit", "echo q\rexit 3\recho never\r"),
            ("own", "read A\recho x y | cat\recho x | cat | cat\rread B\recho $A $B\r"),
            ("first", "read A\rcat | wc\recho A $A\r"),             # (its first stage reads its input)
            ("deep1", "read A\recho 1$A | DEEP2\rread A\recho 1$A\r"),
            ("deep2", "read A\recho 2$A | DEEP3\r"),
            ("deep3", "read A\recho 3$A\r"),
            ("deep4", "read A\recho 4$A | cat | cat\recho $? $A\r"),
            ("deep5", "read A\recho 5$A | DEEP4\rread C\recho $C\r"),
            ("lev", "echo $1\rLEV $1x\recho $1\r")):
        files.append(os.path.join(OUT, "g16-" + name, name))
        os.makedirs(os.path.dirname(files[-1]), exist_ok=True)
        open(files[-1], "wb").write(text.encode("latin1"))
        files[-1] += ",s"
    files.append(os.path.join(ROOT, "build", "cmds", "wc.cvt"))
    g = Gush("g16", 6586, files)
    check = g.check

    def out(line, n=1, settle=3.0):
        g.run(line, settle=settle)
        rows = g.lines()
        return rows[-1 - n:-1] if n > 1 else rows[-2]
    try:
        g.start()
        g.run("cd /b")
        check("echo | cat", out("echo hello | cat"), "hello")
        check("three stages", out("echo x | cat | cat"), "x")
        check("ls | cat: a name per line", out("ls gush WORDS | cat", 2), ["gush", "WORDS"])
        check("read from a pipe", out("echo one two three | read A B; echo $A / $B"), "one / two three")
        g.run("cat WORDS | cat > OUT")
        check("a pipe into a file", out("cat OUT", 2), ["alpha beta", "second line"])
        check("a pipe as a condition", out("if echo x | cat; then echo ok; fi", 2), ["x", "ok"])
        check("a quoted | is text", out('echo "a | b"'), "a | b")
        answer = g.answer
        check("a script first", answer("TWO | cat; echo $?"), ["one", "two", "0"])
        check("a script last", answer("cat WORDS | UPPER"), ["+alpha beta", "+second line"])
        check("in the middle", answer("cat WORDS | UPPER | cat"), ["+alpha beta", "+second line"])
        check("three scripts", answer("TWO | UPPER | UPPER"), ["++one", "++two"])
        check("one that runs another", answer("NEST | UPPER"), ["+start", "+one", "+two", "+end"])
        check("a pipeline inside a script", answer("INNER"), ["one", "two", "after"])
        check("the line goes on after the pipe", answer("TWO | cat; echo x | cat"), ["one", "two", "x"])
        check("errors inside one: said, the rest there", answer("BAD | UPPER; echo $?"),
              ["gush: cat: NOPE: no such file or folder", "gush: nothing: not found", "+a", "+b", "1"])
        check("exit inside one", answer("QUIT | cat; echo $?"), ["q", "0"])
        check("exit in the last: its status", answer("echo x | QUIT; echo $?"), ["q", "3"])
        two = ["x y", "x"]
        check("its own pipes; its input goes on after them", answer("cat WORDS | OWN"),
              two + ["alpha beta second line"])
        check("the same with < file", answer("OWN < WORDS"), two + ["alpha beta second line"])
        rows = answer("cat WORDS | FIRST")
        check("its pipe's first stage reads its input", [rows[0].split(), rows[1:]],
              [["1", "2", "12"], ["A alpha beta"]])
        check("a pipe inside a script whose output is piped: refused, said", answer("INNER | cat; echo $?"),
              ["gush: one output redirection at a time", "after", "0"])
        check("scripts in pipes in scripts", answer("cat WORDS | DEEP1"), ["321alpha beta", "1second line"])
        check("no area left: said, the input kept", answer("cat WORDS | DEEP5"),
              ["gush: no room in the REU", "1 5alpha beta", "second line"])
        check("a condition", answer("if TWO | cat; then echo ok; fi"), ["one", "two", "ok"])
        check("a loop's body", answer("for I in 1 2; do TWO | cat; done"), ["one", "two"] * 2)
        check("four scripts deep, a fifth refused", answer("LEV y | cat"),
              ["gush: LEV: scripts nested too deep (4 at most)", "y", "yx", "yxx", "yxxx", "yxxx", "yxx", "yx", "y"])
        check("afterwards: a pipe, a script", answer("echo x | cat | cat; TWO"), ["x", "one", "two"])
        g.png("g16")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
