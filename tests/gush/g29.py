#!/usr/bin/env python3
"""gush in VICE: a document's name starts its program with that document (#83;
src/gush/docrun.s, docs/design/GUSH.md "Starting programs"), and /e/bin's
info (src/cmds/info.s). DocPeek (tests/gush/docpeek.s) is the program: it
keeps what GEOS passed it at $5000. The document in the program's folder, in
another folder of a native drive C, below the program on a D81 (GEOS looks
in no folder above there), by relative and absolute paths, no such program, a file that is no document, a document with words after it, a name
that is not there, a folder. info: a document, an application, a plain file,
a folder, several names, a missing one, no name, a long comment, a header
without author, a date in the last century.
Usage: tests/gush/g29.py [en|de]
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cvtfile  # noqa: E402
from gushvice import Gush, OUT, ROOT  # noqa: E402

GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
PEEK = 0x5000
GU_LANG = 0xC0ED
BANK_DE = 13                    # (reumap.inc REU_TEXTS_DE)
LANG = sys.argv[1] if len(sys.argv) > 1 else "en"
COMMENT = ("A note about this document, long enough to need more than one line "
           "of the console.\rAnd a second")
SAYS = {"en": {"noapp": "gush: LOST: its program NoSuchProg was not found",
               "words": "gush: PEEKDOC: wrong words (see help)",
               "noprog": "gush: DATA: no program",
               "nothing": "gush: NOPE: not found",
               "doc": ["Kind: GEOS document", "Size: 2 blocks", "Date: 2026-12-24 10:31",
                       "Class: Peek Doc    V1.0", "Author: A. Writer", "Program: DocPeek     V0.1"]},
        "de": {"noapp": "gush: LOST: Programm NoSuchProg nicht gefunden",
               "doc": ["Art: GEOS-Dokument"]}}[LANG]


def native(path, *folders):
    """A native image at PATH; FOLDERS: (folder, CVT files) put there."""
    if os.path.exists(path):
        os.remove(path)

    def disk(*args):
        subprocess.run([sys.executable, GEOSDISK, *args], check=True, capture_output=True)
    disk("new", path, "--name=g29", "--tracks=4")
    for folder, files in folders:
        if folder:
            disk("mkdir", path, folder)
        disk("add", path, *files, *(["--folder=" + folder] if folder else []))
    return path


def peek(g, line):
    """r0L, curDrive and the document's name that DocPeek was given (None: it
    did not start in a minute)."""
    g.v.mem_set(PEEK + 0x30, bytes(1))
    g.run(line, settle=1)
    g.until(lambda: g.v.mem_get(PEEK + 0x30, PEEK + 0x30)[0], 0xA5, 60)
    m = g.v.mem_get(PEEK, PEEK + 0x30)
    if m[0x30] != 0xA5:
        print(g.lines())
        return None
    return m[0], m[1], bytes(m[20:37]).split(b"\0")[0].rstrip(b"\xa0").decode("latin1")


def folders(work, doc):
    """The only DocPeek in a folder of native drive C: a document in another
    folder and in the root, from C and from B; each in a VICE of its own (the
    program does not come back). A document on C: the kernal swaps drives B
    and C for the program (drvswap.s), so it finds it on B."""
    program = os.path.join(ROOT, "build", "gush", "docpeek.cvt")
    good = True
    for title, cd, line in (("another folder, a name alone", "/c/DOCS", "PEEKDOC"),
                            ("another folder, a relative path", "/c/PROGS", "../DOCS/PEEKDOC"),
                            ("the root, from another drive", "/b", "/c/PEEKDOC"),
                            ("the program's folder", "/c", "PROGS/PEEKDOC"),
                            (". and .. in the path", "/c/PROGS", ".././DOCS/../PEEKDOC")):
        os.environ["APPRUN_DRIVE_C"] = native(os.path.join(work, "c.dnp"), ("PROGS", [program, doc]),
                                              ("DOCS", [doc]), ("", [doc]))
        g = Gush("g29-c", 6896)
        try:
            g.start()
            g.run("cd " + cd)
            g.check("drive C, " + title, peek(g, line), (0x80, 9, "PEEKDOC"))
        finally:
            g.stop()
        good = good and g.ok
    return good


def main():
    work = os.path.join(OUT, "g29-" + LANG)     # (en and de may run side by side)
    os.makedirs(work, exist_ok=True)

    def at(name):
        return os.path.join(work, name)
    open(at("plain"), "wb").write(b"plain text\r")
    files = [os.path.join(ROOT, "build", "gush", "docpeek.cvt"),
             os.path.join(ROOT, "build", "cmds", "info.cvt"), at("plain") + ",s",
             cvtfile.make(at("peekdoc.cvt"), "PEEKDOC", b"some data", cls="Peek Doc", author="A. Writer",
                          parent="DocPeek     V0.1", comment=COMMENT),
             cvtfile.make(at("lost.cvt"), "LOST", b"some data", cls="Lost Doc", parent="NoSuchProg  V1.0",
                          date=(89, 1, 2, 3, 4)),
             cvtfile.make(at("data.cvt"), "DATA", b"some data", cls="Some Data")]
    g = Gush("g29-" + LANG, 6891 if LANG == "en" else 6892, files)
    check = g.check

    try:
        g.start()
        if LANG == "de":
            g.v.mem_set(GU_LANG, bytes([BANK_DE]))
        g.run("cd /b")
        check("no such program", g.answer("LOST"), [SAYS["noapp"]])
        rows = g.answer("info PEEKDOC")
        if LANG == "de":
            check("info in German", rows[1], SAYS["doc"][0])
            g.png("g29-de")
            g.stop()
            sys.exit(0 if g.ok else 1)
        check("it failed", g.answer("LOST; echo $?")[-1], "1")
        check("still in its folder", g.answer("pwd"), ["/b"])
        check("info: a document", rows,
              ["PEEKDOC"] + SAYS["doc"]
              + ["A note about this document, long enough to need more", "than one line of the console.",
                 "And a second"])
        check("info: no author, no comment, 1989", g.answer("info LOST"),
              ["LOST", "Kind: GEOS document", "Size: 2 blocks", "Date: 1989-01-02 03:04",
               "Class: Lost Doc    V1.0", "Program: NoSuchProg  V1.0"])
        rows = g.answer("info DocPeek PLAIN")
        check("info: an application, no program line", rows[1:2] + [r for r in rows if r.startswith("Program")],
              ["Kind: GEOS application"])
        check("info: then a plain file", rows[rows.index(""):], ["", "PLAIN", "Kind: CBM file", "Size: 1 block"])
        check("info: a missing file, and the next", g.answer("info NOPE PLAIN; echo $?"),
              ["gush: info: NOPE: no such file or folder", "", "PLAIN", "Kind: CBM file", "Size: 1 block", "1"])
        check("info without a name", g.answer("info"), ["gush: info: wrong words (see help)"])
        g.run("info PEEKDOC > INFO", settle=2)
        check("info into a file", g.answer("cat INFO")[:2], ["PEEKDOC", SAYS["doc"][0]])
        check("a document with a word", g.answer("PEEKDOC PLAIN"), [SAYS["words"]])
        check("no document", g.answer("DATA; echo $?"), [SAYS["noprog"], "1"])
        check("no such name", g.answer("NOPE"), [SAYS["nothing"]])
        g.run("mkdir -t 3 SUB", settle=2)
        check("info: a folder", g.answer("info SUB")[:2], ["SUB", "Kind: folder"])
        g.run("cp PEEKDOC SUB/INSUB", settle=3)
        check("in a 1581 folder below the program: GEOS does not find it", g.answer("SUB/INSUB; echo $?"),
              ["gush: SUB/INSUB: its program DocPeek was not found", "1"])
        g.run("cd /b")
        g.png("g29")
        check("PEEKDOC: DocPeek with it", peek(g, "PEEKDOC"), (0x80, 9, "PEEKDOC"))
    finally:
        if g.proc.poll() is None:
            g.stop()
    good = folders(work, at("peekdoc.cvt"))
    sys.exit(0 if g.ok and good else 1)


if __name__ == "__main__":
    main()
