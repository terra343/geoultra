"""The Companion's prints without a window (prints.py): safe names on the PC,
nothing written over, a file still being written left alone, what is
fetched again, Delete and its limits, open and print commands; all against
the fake Ultimate of fakes.py, with a clock of the test's own.

Usage: tests/companion/test_prints.py   (or make test-companion)
"""
import json
import os
import sys
import tempfile
import time
from pathlib import Path

from fakes import USER_FILES, FakeUltimate, check, finish
from companion import errors, info, prints, psread, settings, ultimate

HOME = "/USB0/GEOULTRA"
PRINT = HOME + "/print"
ADDRESS = "127.0.0.1"
PNG = b"\x89PNG\r\n\x1a\n" + b"x" * 40 + b"IEND\xaeB`\x82"
PDF = b"%PDF-1.4\none page\n%%EOF\n"
MORE = PDF + b"a second page\n%%EOF\n"
OURS = psread.sample()


class Clock:
    def __init__(self):
        self.now = 1000.0

    def __call__(self):
        return self.now


def error(work, *args):
    try:
        work(*args)
    except errors.CompanionError as e:
        return type(e).__name__
    except AssertionError:
        return "assert"
    return ""


def names():
    for remote, want in (
            ("letter.pdf", "letter.pdf"), ("Letter.PS", "Letter.ps"),
            ("../../evil.pdf", "evil.pdf"), ("..\\..\\evil.pdf", "evil.pdf"),
            ("a:b*c?d\"e<f>g|h.ps", "a_b_c_d_e_f_g_h.ps"), ("con.pdf", "_con.pdf"),
            ("COM7.x.ps", "_COM7.x.ps"), ("Lpt1 .pdf", "_Lpt1.pdf"), (".hidden.pdf", "hidden.pdf"),
            (" . .pdf", "print.pdf"), ("x\x01y.pdf", "x_y.pdf"), ("n" * 300 + ".pdf",
                                                                  "n" * 100 + ".pdf"),
            ("Brief für Jörg.pdf", "Brief für Jörg.pdf")):
        check("name %r" % remote[:30], prints.local_name(remote), want)
    check("name: another type", error(prints.local_name, "x.exe"), "Refused")
    check("is a print", [prints.is_print(n) for n in (
        "a.pdf", "a.PS", "gupdf.tmp", "epson-001.png", "a/b.pdf", "a\r.pdf", "a.pdf.exe")],
          [True, True, False, True, False, False, False])


def saving(folder):
    first = prints.save(folder, "a.pdf", b"one")
    check("save: the name", os.path.basename(first), "a.pdf")
    check("save: the same again", prints.save(folder, "a.pdf", b"one"), first)
    second = prints.save(folder, "a.pdf", b"two")
    check("save: other contents get another name", os.path.basename(second), "a-2.pdf")
    check("save: the first as it was", Path(first).read_bytes(), b"one")
    check("grow: not a longer copy of it", prints.grow(first, prints.sha256(b"one"), b"two"),
          False)
    Path(first).write_bytes(b"one, noted on")
    check("grow: changed on the PC, kept",
          (prints.grow(first, prints.sha256(b"one"), b"one more"), Path(first).read_bytes()),
          (False, b"one, noted on"))
    check("grow: a longer copy", (prints.grow(second, prints.sha256(b"two"), b"two and more"),
                                  Path(second).read_bytes()), (True, b"two and more"))
    check("save: no temporary files left", sorted(os.listdir(folder)), ["a-2.pdf", "a.pdf"])
    check("whole", [prints.ends_whole(d) for d in (
        PDF, b"%!\n%%EOF\r\n\x04", b"%!\nshowpage\n", b"%%EOF\nmore" + b"x" * 80, b"")],
          [True, True, False, False, False])


class Session:
    """A look at the fake, the clock moved on between."""

    def __init__(self, fake, folder):
        self.fake, self.folder, self.clock = fake, folder, Clock()
        self.prints = prints.Prints(self.clock)

    def look(self, later=5.0, again=False):
        self.clock.now += later
        with ultimate.Stick(ADDRESS, port=self.fake.ports["ftp"]) as stick:
            return self.prints.look(stick, ADDRESS, self.folder, again)

    def delete(self, name, folder=PRINT):
        with ultimate.Stick(ADDRESS, port=self.fake.ports["ftp"]) as stick:
            self.prints.delete(stick, ADDRESS, (folder + "/" + name).lower())

    def put(self, name, data, modify="20261223120000"):
        self.fake.fs.files[PRINT + "/" + name] = data
        self.fake.fs.modify[PRINT + "/" + name] = modify

    def saved(self):
        return sorted(os.listdir(self.folder)) if os.path.isdir(self.folder) else []


def fetched(look):
    return sorted(r["name"] for r in look.new)


def sessions(temp):
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(temp, "s.json")
    files = {k: v for k, v in USER_FILES.items() if not k.startswith(PRINT)}
    with FakeUltimate(files) as u:
        s = Session(u, os.path.join(temp, "pc"))
        look = s.look()
        check("no print folder: nothing, no error", (look.new, look.waiting),
              ([], {}))

        s.put("letter.pdf", PDF[:12])
        s.put("doc.ps", OURS[:200])
        s.put("own.tmp", b"x")
        check("first look: nothing is taken at once", s.look().waiting,
              {"letter.pdf": prints.WRITING, "doc.ps": prints.WRITING})
        s.put("letter.pdf", PDF)
        look = s.look()
        check("still growing: waits", look.waiting["letter.pdf"], prints.WRITING)
        check("unchanged but no end: waits", look.waiting["doc.ps"], prints.UNFINISHED)
        check("nothing saved yet", s.saved(), [])
        check("too soon: waits", s.look(1.0).waiting["letter.pdf"], prints.WRITING)
        look = s.look()
        check("unchanged and whole: fetched", fetched(look), ["letter.pdf"])
        check("saved", (s.saved(), Path(look.new[0]["pdf"]).read_bytes()), (["letter.pdf"], PDF))
        s.put("doc.ps", OURS)
        s.look()
        look = s.look()
        check("GeoUltra's PostScript: fetched with its PDF",
              (fetched(look), s.saved()), (["doc.ps"], ["doc.pdf", "doc.ps", "letter.pdf"]))
        check("the .ps as on the stick", Path(look.new[0]["local"]).read_bytes(), OURS)
        check("its PDF", Path(look.new[0]["pdf"]).read_bytes(), psread.convert(OURS).pdf)
        check("nothing new a look later", (s.look().new, s.look().messages), ([], []))
        check("nothing changed on the stick", u.fs.files[PRINT + "/letter.pdf"], PDF)

        # a PDF that gets a page: the copy grows with it
        s.put("letter.pdf", MORE, "20261223120100")
        s.look()
        look = s.look()
        check("grown: fetched into the same file",
              (fetched(look), Path(look.new[0]["pdf"]).name, Path(look.new[0]["pdf"]).read_bytes()),
              (["letter.pdf"], "letter.pdf", MORE))
        # other contents under the same name: a new file, the old one stays
        s.put("letter.pdf", b"%PDF-1.4\nanother\n%%EOF\n", "20261223130000")
        s.look()
        look = s.look()
        check("other contents: another name", Path(look.new[0]["pdf"]).name, "letter-2.pdf")
        check("the older copy kept", (Path(s.folder) / "letter.pdf").read_bytes(), MORE)

        # gupdf.tmp holds the PDFs back, not the PostScript
        s.put("colour.pdf", PDF)
        s.put("gupdf.tmp", b"c" * 80)
        s.look()
        look = s.look()
        check("gupdf.tmp: the PDF waits", look.waiting, {"colour.pdf": prints.COLOUR})
        s.put("gupdf.tmp", b"c" * 160)
        check("gupdf.tmp growing: still", s.look(700).waiting, {"colour.pdf": prints.COLOUR})
        check("a left-over gupdf.tmp counts no more", fetched(s.look(700)), ["colour.pdf"])
        del u.fs.files[PRINT + "/gupdf.tmp"]

        # another program's PostScript: taken, marked, no PDF
        s.put("PS.TEST.ps", b"%!PS-Adobe-3.0\n%%Title: geoLaser\nshowpage\n")
        s.look()
        check("no end: waits", s.look().waiting, {"PS.TEST.ps": prints.UNFINISHED})
        look = s.look(prints.LONG_QUIET)
        check("no end, long unchanged: taken and marked",
              (look.new[0]["note"], look.new[0]["pdf"], len(look.messages)), ("no_pdf", "", 2))
        s.put("other.ps", b"%!PS\nshowpage\n%%EOF\n")
        s.look()
        look = s.look()
        check("not GeoUltra's: kept as .ps, said",
              (look.new[0]["note"], look.new[0]["pdf"], "PostScript" in look.messages[0]),
              ("no_pdf", "", True))
        damaged = OURS.replace(b" 60 W", b" 60 rmoveto")
        s.put("bad.ps", damaged)
        s.look()
        look = s.look()
        check("damaged: kept as .ps, no PDF", (look.new[0]["pdf"], "bad.pdf" in s.saved()),
              ("", False))

        # a page of the Ultimate's printer emulation, a PNG (issue #169)
        s.put("epson-001.png", PNG[:-6])
        s.look()
        check("a PNG without its end: waits", s.look(prints.LONG_QUIET).waiting,
              {"epson-001.png": prints.UNFINISHED})
        s.put("epson-001.png", PNG)
        s.look()
        look = s.look()
        check("whole: fetched as it is, no PDF, no message",
              (fetched(look), look.new[0]["pdf"], look.new[0]["note"], look.messages,
               Path(look.new[0]["local"]).read_bytes()), (["epson-001.png"], "", "", [], PNG))
        check("Open and Print take the PNG", prints.shown_file(look.new[0]),
              os.path.abspath(look.new[0]["local"]))
        check("no Make PDF for it", prints.can_convert(look.new[0]), False)
        s.delete("epson-001.png")
        check("delete: the PNG too", PRINT + "/epson-001.png" in u.fs.files, False)

        # a hostile name stays inside the folder
        s.put("..\\..\\up.pdf", PDF)
        s.put("con.pdf", PDF + b"%%EOF")
        s.look()
        look = s.look()
        check("hostile names", sorted(Path(r["pdf"]).name for r in look.new), ["_con.pdf"])
        check("nothing beside the folder", sorted(os.listdir(temp)), sorted(
            ["pc", "s-prints.json"]))

        # a new program run remembers
        s.prints = prints.Prints(s.clock)
        check("after a restart: nothing fetched twice", (s.look().new, s.look().new), ([], []))
        # a copy removed on the PC: only the button brings it again
        os.remove(os.path.join(s.folder, "doc.ps"))
        os.remove(os.path.join(s.folder, "doc.pdf"))
        check("removed on the PC: the watch leaves it", s.look().new, [])
        check("removed on the PC: Fetch brings it", fetched(s.look(again=True)), ["doc.ps"])

        # Delete
        s.put("letter.pdf", b"%PDF-1.4\nchanged\n%%EOF\n", "20261223140000")
        check("delete: changed since, refused", error(s.delete, "letter.pdf"), "Refused")
        check("delete: still there", PRINT + "/letter.pdf" in u.fs.files)
        check("delete: not fetched, refused", error(s.delete, "own.tmp"), "Refused")
        check("delete: still there", PRINT + "/own.tmp" in u.fs.files)
        before = dict(u.fs.files)
        os.rename(os.path.join(s.folder, "colour.pdf"), os.path.join(s.folder, "away"))
        check("delete: no copy on the PC, refused", error(s.delete, "colour.pdf"), "Refused")
        check("delete: still there", PRINT + "/colour.pdf" in u.fs.files)
        os.rename(os.path.join(s.folder, "away"), os.path.join(s.folder, "colour.pdf"))
        s.delete("colour.pdf")
        check("delete: that file only", set(before) - set(u.fs.files), {PRINT + "/colour.pdf"})
        check("delete: the copy on the PC stays", "colour.pdf" in s.saved())
        record = next(r for r in s.prints.listed(ADDRESS) if r["name"] == "colour.pdf")
        check("delete: listed as gone", record["gone"], True)
        del u.fs.files[PRINT + "/doc.ps"]
        s.look()
        check("gone by itself: marked", [r["gone"] for r in s.prints.listed(ADDRESS)
                                         if r["name"] == "doc.ps"], [True])
        with ultimate.Stick(ADDRESS, HOME, port=u.ports["ftp"]) as stick:
            for folder, name in ((HOME, "SETTINGS.INI"), (HOME, "letter.pdf"), (PRINT, "own.tmp"),
                                 (PRINT, "a/b.pdf"), (PRINT + "/..", "x.pdf"),
                                 ("/USB0", "work.pdf"), (PRINT, "x.pdf\r\nDELE y")):
                check("delete_print refuses %s %r" % (folder, name),
                      error(stick.delete_print, folder, name), "assert")

        # one look of the button
        s.put("button.pdf", PDF)
        waited = []

        def pause(seconds):
            waited.append(seconds)
            s.clock.now += seconds
        with ultimate.Stick(ADDRESS, port=u.ports["ftp"]) as stick:
            look = prints.fetch(s.prints, stick, ADDRESS, s.folder, pause=pause)
        check("Fetch: two looks, fetched", "button.pdf" in fetched(look))
        check("Fetch: waited", prints.SETTLE <= sum(waited) < prints.SETTLE + 2)

        # copies that go wrong: nothing is kept of them
        whole = b"%PDF-1.4\n" + b"x" * 100000 + b"\n%%EOF\n"
        s.put("cut.pdf", whole)
        s.look()
        u.ftp.half = "cut.pdf"
        look = s.look()
        check("a short copy answered as whole: not kept",
              (look.new, look.waiting, "cut.pdf" in s.saved()),
              ([], {"cut.pdf": prints.WRITING}, False))
        u.ftp.breaks = True
        check("the connection breaks in the copy", error(s.look), "NotReachable")
        check("then: nothing kept", "cut.pdf" in s.saved(), False)
        u.ftp.half, u.ftp.breaks = None, False

        def grows(path):
            if path.endswith("cut.pdf"):
                s.put("cut.pdf", whole + b"more %%EOF\n", "20261223150000")
        u.ftp.after_retr = grows
        look = s.look()
        check("changed during the copy: not kept",
              (look.waiting.get("cut.pdf"), "cut.pdf" in s.saved()), (prints.WRITING, False))
        u.ftp.after_retr = None
        s.look()
        s.look()
        check("fetched later", (Path(s.folder) / "cut.pdf").stat().st_size, len(whole) + 11)

    # the records file damaged: started anew, kept
    file = Path(temp) / "s-prints.json"
    check("records: a file beside the settings", list(json.loads(file.read_text())["ultimates"]),
          [ADDRESS])
    file.write_text("{")
    check("records damaged: empty", prints.Prints().listed(ADDRESS), [])
    check("records damaged: kept aside", (Path(temp) / "s-prints.json.damaged").read_text(), "{")


def several(temp):
    """delete_many and convert: each file by itself."""
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(temp, "m.json")
    files = {"/USB0/GEOULTRA/SETTINGS.INI": b"[system]\n", PRINT + "/a.pdf": PDF,
             PRINT + "/b.pdf": PDF, PRINT + "/c.pdf": PDF, PRINT + "/d.ps": psread.sample()}
    with FakeUltimate(files) as u:
        s = Session(u, os.path.join(temp, "pc"))
        s.look()
        s.look()
        keys = {r["name"]: r["key"] for r in s.prints.listed(ADDRESS)}

        os.remove(os.path.join(s.folder, "d.pdf"))
        record = next(r for r in s.prints.listed(ADDRESS) if r["name"] == "d.ps")
        check("convert: a .ps without PDF", prints.can_convert(record))
        check("convert: made", s.prints.convert(ADDRESS, [keys["d.ps"], keys["a.pdf"]]),
              (1, []))
        check("convert: the file", "d.pdf" in s.saved())

        def stick():
            return ultimate.Stick(ADDRESS, port=u.ports["ftp"])
        os.remove(os.path.join(s.folder, "b.pdf"))
        report = prints.Deleted()
        s.prints.delete_many(stick, ADDRESS, [keys[n] for n in ("a.pdf", "b.pdf", "c.pdf")],
                             report)
        check("delete many: the others although one fails",
              (report.deleted, [n for n, _why in report.failed], report.left),
              (["a.pdf", "c.pdf"], ["b.pdf"], []))
        check("delete many: that one is still there", PRINT + "/b.pdf" in u.fs.files)

        report = prints.Deleted()
        s.prints.delete_many(stick, ADDRESS, [keys["d.ps"]], report, cancelled=lambda: True)
        check("delete many: stopped, nothing deleted",
              (report.deleted, report.left, PRINT + "/d.ps" in u.fs.files), ([], ["d.ps"], True))

        def gone():
            raise errors.NotReachable("x")
        report = prints.Deleted()
        s.prints.delete_many(gone, ADDRESS, [keys["d.ps"], keys["b.pdf"]], report)
        check("delete many: no answer, the rest is not tried",
              ([n for n, _why in report.failed], report.left), (["d.ps"], ["b.pdf"]))

        # only the chosen ones come back
        os.remove(os.path.join(s.folder, "d.ps"))
        check("Fetch with others chosen: left", s.look(again={keys["b.pdf"]}).new[0]["name"],
              "b.pdf")
        check("Fetch with it chosen: back", fetched(s.look(again={keys["d.ps"]})), ["d.ps"])


def both_versions(temp):
    """GEOULTRA and GEOULTRA128 on one stick: the prints of both, a name in
    both twice, each deleted from its own folder."""
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(temp, "v.json")
    p128 = "/USB1/GEOULTRA128/print"
    files = {"/USB1/GEOULTRA/SETTINGS.INI": b"[system]\n", "/USB1/GEOULTRA/print/a.pdf": PDF,
             p128 + "/a.pdf": MORE, p128 + "/b.ps": psread.sample()}
    with FakeUltimate(files) as u:
        s = Session(u, os.path.join(temp, "both"))
        s.look()
        check("both versions: all fetched", sorted((r["folder"], r["name"]) for r in s.look().new),
              [("/USB1/GEOULTRA/print", "a.pdf"), (p128, "a.pdf"), (p128, "b.ps")])
        report = prints.Deleted()
        key = next(r["key"] for r in s.prints.listed(ADDRESS)
                   if (r["folder"], r["name"]) == (p128, "a.pdf"))
        s.prints.delete_many(lambda: ultimate.Stick(ADDRESS, port=u.ports["ftp"]), ADDRESS, [key], report)
        check("both versions: deleted there only", (report.deleted, p128 + "/a.pdf" in u.fs.files,
              "/USB1/GEOULTRA/print/a.pdf" in u.fs.files), (["a.pdf"], False, True))
    with FakeUltimate({"/USB1/GEOULTRA128/geoultra128.crt": b"x", p128 + "/a.pdf": PDF}) as u:
        s = Session(u, os.path.join(temp, "only"))
        s.look()
        check("only GeoUltra128: fetched", fetched(s.look()), ["a.pdf"])
        with ultimate.Stick(ADDRESS, port=u.ports["ftp"]) as stick:
            check("only GeoUltra128: its start folder found", ultimate.find_start_folders(stick),
                  ["/USB1/GEOULTRA128"])


def no_geoultra(temp):
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(temp, "n.json")
    with FakeUltimate({"/USB0/x": b"x"}) as u:
        s = Session(u, os.path.join(temp, "none"))
        check("no GEOULTRA folder", error(s.look), "Refused")


def xdg_open(temp):
    """A shell script as xdg-open (not on Windows, which has no such scripts)."""
    path, bin_folder = os.path.join(temp, "v.pdf"), os.path.join(temp, "bin")
    Path(path).write_bytes(PDF)
    os.mkdir(bin_folder)
    tool, out = Path(bin_folder, "xdg-open"), Path(temp, "out")
    before, os.environ["PATH"] = os.environ["PATH"], bin_folder + os.pathsep + os.environ["PATH"]
    try:
        for name, script, wanted in (
                ("opens", 'printf "%s" "$1" > "' + str(out) + '"', ""),
                ("an error is said", "echo no viewer >&2; exit 3", "CompanionError"),
                ("the viewer stays open", "sleep 8 & sleep 8", "")):
            tool.write_text("#!/bin/sh\n" + script + "\n")
            tool.chmod(0o755)
            at = time.monotonic()
            check("xdg-open: " + name, error(prints.open_file, path, "linux"), wanted)
            check("xdg-open: %s, not waited for" % name, time.monotonic() - at < 5, True)
        check("xdg-open: got the file", out.read_text(), path)
    finally:
        os.environ["PATH"] = before


def opening(temp):
    """open_file with a real program in xdg-open's place, and what the
    standalone program for Linux gives the programs it starts."""
    if os.name != "nt":
        xdg_open(temp)
    for text, frozen, had, wanted in (
            ("as before", True, {"LD_LIBRARY_PATH": "/ours", "LD_LIBRARY_PATH_ORIG": "/theirs"},
             {"LD_LIBRARY_PATH": "/theirs"}),
            ("none before", True, {"LD_LIBRARY_PATH": "/ours", "X": "1"}, {"X": "1"}),
            ("from the source: untouched", False, {"LD_LIBRARY_PATH": "/theirs"},
             {"LD_LIBRARY_PATH": "/theirs"})):
        sys.frozen, system, sys.platform = frozen, sys.platform, "linux"
        try:
            info.own_libraries_only(had)
        finally:
            sys.platform = system
            del sys.frozen
        check("library path: " + text, had, wanted)


def commands(temp):
    path = os.path.join(temp, "o.pdf")
    Path(path).write_bytes(PDF)
    record = {"name": "o.pdf", "pdf": path, "local": path}
    check("open: the file", prints.shown_file(record), path)
    Path(temp, "fake.pdf").write_bytes(b"MZ\x90\x00")
    check("open: not a PDF inside", error(prints.shown_file,
          {"name": "fake.pdf", "pdf": "", "local": os.path.join(temp, "fake.pdf")}), "Refused")
    check("open: gone", error(prints.shown_file, {"name": "x", "pdf": "", "local": "/nowhere.ps"}),
          "Refused")
    ran = []

    class Started:
        def wait(self, _seconds):
            return 0

    class Done:
        returncode, stderr = 0, b""

    def run(command, **options):
        ran.append(command)
        return Done
    for platform in ("linux", "darwin"):
        prints.open_file(path, platform, lambda command, **_: ran.append(command) or Started())
        prints.print_file(path, platform, run)
    check("commands", ran, [["xdg-open", path], ["lp", "--", path], ["open", path],
                            ["lp", "--", path]])
    started = []
    prints.open_file(path, "win32", start=lambda *a: started.append(a))
    prints.print_file(path, "win32", start=lambda *a: started.append(a))
    check("Windows", started, [(path, "open"), (path, "print")])
    Done.returncode, Done.stderr = 1, b"lp: no default destination\n"
    check("a print that fails is said", error(prints.print_file, path, "linux", run),
          "CompanionError")

    def missing(command, **options):
        raise FileNotFoundError(2, "No such file or directory")
    check("no such program", error(prints.open_file, path, "linux", missing), "CompanionError")


def kept(temp):
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(temp, "k.json")
    s = settings.Settings.load()
    check("settings: nothing is opened or printed by itself", (s.open_new, s.print_new,
          s.print_folder), (False, False, ""))
    s.open_new, s.print_new, s.print_folder = True, True, temp
    s.save()
    s = settings.Settings.load()
    check("settings: kept", (s.open_new, s.print_new, s.print_folder), (True, True, temp))


if __name__ == "__main__":
    names()
    for part in (saving, sessions, several, both_versions, no_geoultra, commands, opening, kept):
        with tempfile.TemporaryDirectory() as temp:
            part(temp)
    finish()
