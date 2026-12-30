#!/usr/bin/env python3
"""gush's texts by number in VICE, in English or German (docs/design/
LOCALISATION.md; lang/texts.txt, the SH_ texts), read from gush's text
shadow: first every SH_ text through gush's Say, whole on the screen; then
the messages that VICE can produce, by the commands that give them (help
for every command, the errors, the questions with the language's y/n/a
letters, more, df, free, validate, scripts, control flow, wc, gufetch, a
start without the overlays). German is chosen by guLang (VICE has no
SETTINGS.INI). Screens: build/harness/gush/lang-gush-*.png.

Not producible in VICE (their texts are only checked by Say): the Ultimate's
(ifconfig's labels, wget, turbo's lines, resize's result and grow question
on a DNP, hidden files), RUN/STOP (stopped), an error without a text.

Usage: tests/lang/gush.py [en|de]
"""
import os
import re
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for part in (("tests", "gush"), ("tools", "dev"), ("tools",)):
    sys.path.insert(0, os.path.join(ROOT, *part))
from gushvice import COLS, Gush, KEY_STUB, OUT  # noqa: E402
import mktexts  # noqa: E402
import packs  # noqa: E402
import letters  # noqa: E402  (tools/fonts, found by mktexts)

LANG = sys.argv[1] if len(sys.argv) > 1 else "en"
STUB = 0x7F42                                   # (free RAM above gush's HIGHBSS)
BATCH = 16

TEXTS = mktexts.source(os.path.join(ROOT, "lang", "texts.txt"))
if LANG == "en":
    WORDS = {name: text for _, name, _, text, _ in TEXTS}
else:
    WORDS = {name: text for _, name, _, text in
             mktexts.translated(TEXTS, os.path.join(ROOT, "lang", LANG + ".po"))[0]}
NUMBER = {name: num for num, name, _, _, _ in TEXTS}
CHARS = {letters.FIRST + i: c for i, c in enumerate(letters.LETTERS[LANG])}
YES, NO, ALL = WORDS["SH_YNA"]
WORK = os.path.join(OUT, "lang-" + (sys.argv[1] if len(sys.argv) > 1 else "en"))    # (g4 has files of the same names)


def t(name, *parts):
    """Text NAME with its %1, %2, %3."""
    return re.sub(r"%([123])", lambda m: str(parts[int(m[1]) - 1]), WORDS[name])


def number(row):
    """ROW with each number as #: in some languages it is not the first word."""
    return re.sub(r"\d+( KB)?", "#", row)


def err(cmd, word, name):
    return "gush: %s: %s%s" % (cmd, word + ": " if word else "", t(name))


def script(name, data):
    path = os.path.join(WORK, name)
    open(path, "wb").write(data)
    return path + ",s"


def program():
    line = bytes([0x99]) + b' "PRG OK"' + b"\0"
    nxt = 0x0801 + 4 + len(line)
    path = os.path.join(WORK, "bp")
    open(path, "wb").write(b"\x01\x08" + bytes([nxt & 0xFF, nxt >> 8, 10, 0]) + line + b"\0\0")
    return path


def at(track, sector):
    return ((track - 1) * 40 + sector) * 256


def entry(image, name):
    """File NAME's directory entry on a D81 (its place in the image)."""
    track, sector = 40, 3
    while track:
        d = at(track, sector)
        for e in range(d, d + 256, 32):
            if image[e + 5:e + 21].rstrip(b"\xA0") == name:
                return e
        track, sector = image[d], image[d + 1]
    raise ValueError("%s: not on the disk" % name)


def damage(image):
    """S4's third block links nowhere (its name lower case again)."""
    e = entry(image, b"S4")
    image[e + 5:e + 7] = b"s4"
    block = at(image[e + 3], image[e + 4])
    for _ in range(2):
        block = at(image[block], image[block + 1])
    image[block:block + 2] = bytes((99, 0))


def no_overlays(image):
    """gush's first overlay record starts on a track that does not exist."""
    e = entry(image, b"gush")
    index = at(image[e + 3], image[e + 4])          # (the VLIR index: record 1
    image[index + 4:index + 6] = bytes((99, 0))     # is the first overlay)


class Screen:
    def __init__(self, g):
        self.g, self.v = g, g.v
        self.say = g.lbl["Say"]

    def rows(self):
        return [r.translate(CHARS) for r in self.g.lines()]

    def flat(self):
        return "".join(r.ljust(COLS) for r in self.rows())

    def language(self):
        if LANG != "en":
            packs.use(self.v, LANG)

    def stub(self, code):
        """CODE (which ends in rts) run once from MainLoop; done when
        appMain is back."""
        v = self.v
        app = bytes(v.mem_get(0x849B, 0x849C))
        v.mem_set(STUB, bytes([0xA9, app[0], 0x8D, 0x9B, 0x84, 0xA9, app[1], 0x8D, 0x9C, 0x84]) + bytes(code))
        v.mem_set(0x849B, bytes([STUB & 0xFF, STUB >> 8]))
        self.g.until(lambda: bytes(v.mem_get(0x849B, 0x849C)) == app, True)
        self.g.until(lambda: True, True)
        v.resume()
        time.sleep(0.3)
        v.ping()

    def says(self, names):
        """NAMES' texts, one Say each, on a cleared screen."""
        clear = self.g.lbl["ConClear"]
        code = [0x20, clear & 0xFF, clear >> 8]
        for name in names:
            a = 0xD800 + NUMBER[name]
            code += [0xA9, a & 0xFF, 0xA0, a >> 8, 0x20, self.say & 0xFF, self.say >> 8]
        self.stub(code + [0x60])
        return self.rows()

    def prompt(self, timeout=30.0):
        """Until the command has ended: output or not, a new prompt."""
        return self.g.until(lambda: len(self.g.lines()) > 1 and self.g.lines()[-1] == "$", True, timeout)

    def clear(self):
        self.g.keys("clear\r")
        self.g.until(lambda: self.g.lines(), ["$"])

    def out(self, line, timeout=30.0):
        """LINE run on a cleared screen; what it said."""
        self.clear()
        self.g.keys(line + "\r")
        self.prompt(timeout)
        return self.rows()[1:-1]                        # (the line: one row, scrolled sideways)

    def asked(self, line, question):
        """LINE typed on a cleared screen, up to QUESTION on it."""
        self.clear()
        self.g.keys(line + "\r")
        got = self.g.until(lambda: question in self.flat(), True)
        if not got:
            print("  the screen:", self.rows())
        return got

    def answer(self, key):
        self.g.queue(key, settle=0.5)
        self.prompt()


def check_text(check, title, rows, want):
    """WANT on the screen, however it wrapped."""
    flat = "".join(r.ljust(COLS) for r in rows)
    lines = "".join(want[i:i + COLS].ljust(COLS) for i in range(0, len(want), COLS))
    check(title, rows if lines.rstrip() not in flat else want, want)


def main():
    os.makedirs(WORK, exist_ok=True)
    files = [script("words", b"alpha beta\rsecond line here\r"),
             script("big", b"x" * 8000), script("huge", b"y\r" * 9000),
             script("deep", b"DEEP\r"), script("s4", b"echo part\r" * 80),
             script("fill", b"".join(b"V%02d=%s\r" % (n, b"z" * 60) for n in range(60))),
             script("many", b"echo line\r" * 40),
             program(), os.path.join(ROOT, "build", "cmds", "wc.cvt"),
             os.path.join(ROOT, "build", "cmds", "gufetch.cvt")]
    g = Gush("lang-gush-" + LANG, 6750 if LANG == "en" else 6751, files, patch=damage)
    check, s = g.check, Screen(g)

    def is_said(line, *want, timeout=30.0):
        got = s.out(line, timeout)
        if len(want) == 1 and len(want[0]) >= COLS:
            check_text(check, line, got, want[0])
        else:
            check(line, got, [w.rstrip() for w in want])

    try:
        g.start(wait=6)
        s.language()
        names = [name for _, name, _, _, _ in TEXTS if name.startswith("SH_")]
        wrong = []
        for i in range(0, len(names), BATCH):
            part = names[i:i + BATCH]
            got = s.says(part)
            want = [WORDS[n][j:j + COLS].rstrip() for n in part     # (a line of 53: an empty one
                    for j in range(0, len(WORDS[n]) + 1, COLS)]      # after it)
            while want and not want[-1]:
                want.pop()
            if got != want:
                wrong += [(a, b) for a, b in zip(got + [""] * len(want), want) if a != b][:3]
        check("all %d SH_ texts through Say" % len(names), wrong, [])

        s.clear()
        g.keys("gush\r")
        g.until(lambda: len(g.lines()) == 2, True, 40)
        s.language()
        check("the hello line", s.rows()[0], t("SH_HELLO"))
        for _ in range(3):                      # (all below needs /b: once, under
            g.run("cd /b", settle=0.5)          # load, every file was missing)
            s.prompt()
            where = s.out("pwd")
            if where == ["/b"]:
                break
            print("  cd /b, then pwd said", where, "screen", s.rows(), flush=True)
        check("in /b", where, ["/b"])

        is_said("help", *[t("SH_HELP%d" % n) for n in range(1, 8)])
        uses = [name for name in names if name.startswith("SH_U_")]
        for name in uses:
            command = WORDS[name].split()[0]
            is_said("help " + command, t(name))
        g.png("lang-gush-%s-help" % LANG)
        is_said("help frob", "gush: " + t("SH_NOHELP", "frob"))
        is_said("frob", "gush: " + t("SH_NOTFOUND", "frob"))
        is_said("/a/JOYSTICK", "gush: " + t("SH_NOPROG", "/a/JOYSTICK"))
        is_said("echo" + " x" * 32, t("SH_TOOMANY"))

        # errors
        is_said("cat nofile", err("cat", "nofile", "SH_E_NOTFOUND"))
        is_said("cd WORDS", err("cd", "WORDS", "SH_E_NOTFOLDER"))
        is_said("cp /e/bin x", err("cp", "/e/bin", "SH_E_ISFOLDER"))
        is_said("cp -x words y", err("cp", "", "SH_E_BADPATH"))
        is_said("turbo 1", err("turbo", "", "SH_E_NOTURBO"))
        is_said("reboot now", err("reboot", "", "SH_E_WORDS"))
        is_said("umount /b", err("umount", "/b", "SH_E_OWNDRIVE"))
        is_said("echo a > r1 | cat", err("echo", "r1", "SH_E_ONEREDIR"))
        is_said("gush a b", err("gush", "a", "SH_E_ONEDOC"))
        is_said("wget ftp://x", err("wget", "ftp://x", "SH_E_URL"))
        is_said("resize /a", err("resize", "/a", "SH_E_TRACKS"))
        is_said("DEEP", err("DEEP", "", "SH_E_DEEP"), timeout=40)
        is_said("source HUGE", err("source", "", "SH_E_LONG"), timeout=60)

        # scripts and control flow
        is_said("if true", t("SH_OPEN"))
        is_said("fi", t("SH_NOIF"))
        is_said("done", t("SH_NOLOOP"))
        is_said("for", t("SH_BADFOR"))
        is_said("; ".join(["if true; then"] * 17), t("SH_BLOCKDEEP"), t("SH_OPEN"))
        is_said("source s4", "gush: " + t("SH_NOTREAD", "s4"))
        # aliases (tests/gush/g30.py has the rest)
        is_said("alias =x", "gush: " + t("SH_ALIAS_NAME", "=x"))
        s.out("alias big='echo %s'; alias t='big %s'" % ("z" * 80, "y" * 80), 60)
        is_said("t " + "w" * 90, "gush: " + t("SH_ALIAS_LONG"))
        s.out("unalias -a")

        got = s.out("source FILL", 60)
        check("variables full", t("SH_VARSFULL") if t("SH_VARSFULL") in got else got[-3:], t("SH_VARSFULL"))

        # cp, rm and their questions
        is_said("cp words", t("SH_CP_ARGS"))
        g.run("cp WORDS w2", settle=0.5)
        s.prompt()
        q = "gush: cp: " + t("SH_Q_OVERWRITE", "WORDS")      # (cp names the source)
        check("cp: the overwrite question", s.asked("cp WORDS w2", q.rstrip()), True)
        s.answer(NO)
        check("answered %s: no" % NO, s.rows()[-2].endswith("n"), True)
        check("cp: the question again", s.asked("cp WORDS w2", q.rstrip()), True)
        g.png("lang-gush-%s-ask" % LANG)
        s.answer(YES)
        check("answered %s: yes, echoed" % YES, s.rows()[-2].endswith(") " + YES), True)
        q = "gush: rm: " + t("SH_Q_REMOVE", "w2")
        check("rm: the question", s.asked("rm w2", q.rstrip()), True)
        s.answer("y")
        check("y works in every language", s.rows()[-2].endswith(") y"), True)
        is_said("cat w2", err("cat", "w2", "SH_E_NOTFOUND"))
        g.run("cp WORDS w3; cp WORDS w4", settle=0.5)
        s.prompt()
        q = "gush: rm: " + t("SH_Q_REMOVE", "w3")
        check("rm two: the question", s.asked("rm w3 w4", q.rstrip()), True)
        s.answer(ALL)
        is_said("ls w3 w4", err("ls", "w3", "SH_E_NOTFOUND"), err("ls", "w4", "SH_E_NOTFOUND"))
        # RunPrg's question (overlay 1's, called from the core): right after
        # rm's "all" it still asks; with another overlay loaded it comes too.
        q = ("gush: BP: " + t("SH_Q_RUN", "BP")).rstrip()
        check("BP after an answer all: asked", s.asked("BP", q), True)
        s.answer(NO)
        s.out("test 1 = 1")
        check("BP after test (overlay 2): asked", s.asked("BP", q), True)
        s.answer(NO)
        s.out("cp WORDS w5")
        got = s.out("cp BIG big2", 60)
        check("cp: the progress line", bool(got) and re.sub(r"\d+", "#", got[-1].strip()) ==
              re.sub(r"%\d", "#", WORDS["SH_CP_BLOCKS"]), True)

        # more, df, free
        s.clear()
        g.keys("more MANY\r")
        check("more: its question", g.until(lambda: t("SH_MORE") in s.rows()[-1:], True), True)
        g.queue(" ", settle=2)
        g.queue(" ", settle=2)
        s.prompt()
        check("more: the question wiped", any(t("SH_MORE") in r for r in s.rows()), False)
        got = s.out("df")
        check("df", [re.sub(r"\d+", "#", r) for r in got], [re.sub(r"%\d", "#", WORDS["SH_DF"])])
        got = s.out("free")
        total = re.sub(r"%\d", "#", WORDS["SH_FREE_TOTAL"])
        check("free: the last line", bool(got) and re.sub(r"\d+", "#", "".join(got[-2:] if len(total) > COLS
                                                          else got[-1:])).endswith(total[-20:]), True)
        check("free: a drive's line", bool(got) and number(got[0]).endswith(number(t("SH_FREE_BANKS", "1"))), True)

        # validate
        got = s.out("validate", 60)                     # (drive B: S4's chain is broken)
        g.png("lang-gush-%s-validate" % LANG)
        check("validate: a bad file", [re.sub(r"\d+/\d+", "#/#", r) for r in got],
              ["s4: " + t("SH_V_FILE")] + [re.sub(r"%\d/%\d", "#/#", WORDS["SH_V_" + n])
                                           for n in ("LINK", "BEFORE")])
        got = s.out("validate /a", 90)                  # (the GEOS disk's copy)
        pattern = [re.sub(r"\d+", "#", r) for r in got]
        used = [re.sub(r"%\d", "#", WORDS["SH_V_" + n]) for n in ("1F1B", "NF1B", "1FNB", "NFNB")]
        anew = [re.sub(r"%\d", "#", WORDS["SH_V_" + n]) for n in ("BAM1", "BAM")]
        check("validate: files and blocks", bool(pattern) and pattern[0] in used, True)
        check("validate: the BAM written anew", len(pattern) > 1 and pattern[1] in anew, True)

        # modules
        is_said("wc", t("SH_WC_NOINPUT"))
        is_said("lp", t("SH_LP_NOINPUT"))
        is_said("lp /b/gush", t("SH_LP_DOC", "/b/gush"))
        got = s.out("gufetch -s", 60)
        flat = "\n".join(got)
        labels = ("BUILD", "MACHINE", "SPEED", "MEMORY", "TASKS", "PRINTING", "THEME", "ADDRESS", "DATE")
        check("gufetch: the labels", [n for n in labels if not any(r.startswith(WORDS["SH_F_" + n]) for r in got)], [])
        for title, want in (("no Ultimate", "SH_F_NOULT"), ("nothing waiting", "SH_F_NOTHING"),
                            ("no network", "SH_F_NONET"), ("an empty drive", "SH_F_EMPTY"),
                            ("the system disk", "SH_F_SYSTEM")):
            check("gufetch: " + title, WORDS[want] in flat, True)
        check("gufetch: drive a", any(r.startswith(t("SH_F_DRIVE", "a")) and
                                      number(r).endswith(number(t("SH_F_FREE", "1"))) for r in got), True)
        check("gufetch: the REU line", any(re.sub(r"\d+ KB", "%1 KB", r).endswith(WORDS["SH_F_REU"])
                                           for r in got), True)
        g.png("lang-gush-%s-gufetch" % LANG)
    finally:
        g.stop()

    g = Gush("lang-gush-ovl-" + LANG, 6752 if LANG == "en" else 6753, patch=no_overlays)
    try:
        g.start(wait=6)
        s = Screen(g)
        s.language()
        g.keys("gush\r")
        want = [t("SH_NOOVL1"), t("SH_NOOVL2")]         # (the first start's are there in English)
        g.check("without the overlays", g.until(lambda: s.rows()[1:3], want, 40), want)
    finally:
        g.stop()
    sys.exit(0 if check.__self__.ok and g.ok else 1)


if __name__ == "__main__":
    main()
