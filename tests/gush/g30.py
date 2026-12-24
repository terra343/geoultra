#!/usr/bin/env python3
"""gush in VICE: aliases, the function keys and read -n (#82; src/gush/alias.s,
test.s; docs/design/GUSH.md "Aliases"). alias: set, listed (a quote in it),
one shown, replaced, through a file and source; in a pipe, with words after
it, naming itself, two naming each other; quoted no alias; not in a script;
not among set's variables; bad names, too long names, a line that gets too
long, a full table. unalias: one, a missing one, -a, no name. F1-F8: run,
put in at the cursor, not set, after text typed. read -n: a key, a count
from a file, RETURN before the count, wrong counts.
Usage: tests/gush/g30.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gushvice import Gush, OUT  # noqa: E402

F1, F2, F3, F8 = 1, 2, 3, 15    # (geos.inc KEY_F1 ...)
WORDS = "wrong words (see help)"


def main():
    work = os.path.join(OUT, "g30")
    os.makedirs(work, exist_ok=True)

    def file(name, data):
        path = os.path.join(work, name)
        open(path, "wb").write(data)
        return path + ",s"
    g = Gush("g30", 6893, [
        file("say", b"greet script\r"),             # (a script uses no alias)
        file("letters", b"abcdef\rsecond\r"),
        file("fill", b"for i in 1 2 3 4 5 6 7 8 9\rdo alias f$i=\"" + b"x" * 190 + b"\"\rdone\r")])
    check, answer = g.check, g.answer

    def key(code, wait=2.0):
        g.run("clear", settle=0.3)
        g.until(g.lines, ["$"])
        g.keys([code])
        g.v.resume()
        return g
    try:
        g.start()
        g.run("cd /b")
        check("no alias yet", answer("alias"), [])
        check("set and used, words after it", answer("alias greet='echo hello'; greet you"), ["hello you"])
        check("typed later", answer("greet"), ["hello"])
        check("one shown", answer("alias greet"), ["alias greet='echo hello'"])
        g.run("alias q=\"echo it's\" ls='ls -l' a-b.c=pwd")
        check("listed, a quote in one", sorted(answer("alias")),
              ["alias a-b.c='pwd'", "alias greet='echo hello'", "alias ls='ls -l'", "alias q='echo it'\\''s'"])
        check("not among the variables", [r for r in answer("set") if "greet" in r or "pwd" in r], [])
        check("it names itself: once", answer("ls SAY")[0][:5], "- seq")
        check("a - and a . in a name", answer("a-b.c"), ["/b"])
        check("replaced", answer("alias greet='echo bye'; greet"), ["bye"])
        check("quoted: no alias", answer("'greet'"), ["gush: greet: not found"])
        check("as a word: no alias", answer("echo greet"), ["greet"])
        check("in both stages of a pipe", answer("alias c=cat; greet all | c"), ["bye all"])
        check("a pipe in an alias", answer("alias p='echo piped | cat'; p"), ["piped"])
        check("a script's commands have none", answer("SAY"), ["gush: greet: not found"])
        check("two that name each other end", answer("alias x=y y=x; x"), ["gush: x: not found"])
        g.run("alias > ALIASES; unalias -a", settle=3)
        check("unalias -a", answer("alias"), [])
        g.run("source ALIASES", settle=3)
        check("the list read back", answer("greet; alias q"), ["bye", "alias q='echo it'\\''s'"])
        check("unalias one", answer("unalias greet; greet"), ["gush: greet: not found"])
        check("unalias a missing one: failed", answer("unalias greet; echo $?"), ["gush: greet: not found", "1"])
        check("unalias without a name", answer("unalias"), ["gush: unalias: " + WORDS])
        check("alias: a missing one: failed", answer("alias none; echo $?"), ["gush: none: not found", "1"])
        check("alias: a bad name", answer("alias 'a b=c'"), ["gush: a b=c: no name for an alias"])
        check("alias: no name", answer("alias =c"), ["gush: =c: no name for an alias"])
        check("15 characters", answer("alias abcdefghijklmno='echo 15'; abcdefghijklmno"), ["15"])
        check("16 characters", answer("alias abcdefghijklmnop=x; echo $?"),
              ["gush: abcdefghijklmnop=x: no name for an alias", "1"])
        check("a line that gets too long",
              answer("alias big='echo %s'" % ("z" * 90)) + answer("alias t='big %s'" % ("y" * 90))
              + answer("t %s; echo $?" % ("w" * 90)), ["gush: line too long with its aliases", "1"])
        check("the next line works", answer("pwd"), ["/b"])
        got = answer("source FILL")
        check("the table full: said", got[:1], ["gush: no room for more variables"])
        g.run("unalias -a", settle=2)
        check("room again", answer("alias k='echo kept'; k"), ["kept"])

        # the function keys
        g.run("alias F1='echo key one' F2='echo typed ' F8=pwd")
        key(F1)
        check("F1 runs", g.until(g.lines, ["$ echo key one", "key one", "$"]), ["$ echo key one", "key one", "$"])
        key(F8)
        check("F8 runs", g.until(g.lines, ["$ pwd", "/b", "$"]), ["$ pwd", "/b", "$"])
        key(F3)
        g.keys("echo x")
        check("F3 has none", g.until(g.lines, ["$ echo x"]), ["$ echo x"])
        g.keys([F1])
        check("F1 instead of a line typed", g.until(lambda: g.lines()[-2:], ["key one", "$"]), ["key one", "$"])
        key(F2)
        g.keys("on\r")
        check("F2 is typed on", g.until(g.lines, ["$ echo typed on", "typed on", "$"]),
              ["$ echo typed on", "typed on", "$"])

        # read -n
        g.run("clear", settle=0.3)
        g.keys("read -n 1 K; echo got $K\r")
        g.queue("z")
        check("read -n 1: a key, no RETURN", g.until(lambda: g.lines()[-2:], ["got z", "$"]), ["got z", "$"])
        g.run("clear", settle=0.3)
        g.keys("read -n 5 K; echo got $K\r")
        g.queue("ab\r")
        check("read -n 5: RETURN before", g.until(lambda: g.lines()[-2:], ["got ab", "$"]), ["got ab", "$"])
        check("read -n 3 from a file", answer("read -n 3 K < LETTERS; echo $K"), ["abc"])
        check("read a whole line", answer("read K < LETTERS; echo $K"), ["abcdef"])
        for bad in ("-n", "-n 1", "-n 0 K", "-n 251 K", "-n x K", "-x K", ""):
            check("read %s" % bad, answer(("read " + bad).strip()), ["gush: read: " + WORDS])
        g.png("g30")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
