"""The Companion's window: opens in English and German with nothing cut
off, also at its smallest size; add an Ultimate, find its start folder,
the search, an upgrade from an archive and from (fake) GitHub, all through
the widgets' own commands against the fake Ultimate of fakes.py.
Skipped without a display or without tkinter.

Usage: tests/companion/test_window.py [folder for screenshots]
       (or make test-companion; screenshots need ImageMagick's import)
"""
import faulthandler
import gc
import os
import subprocess
import sys
import tempfile
import threading
import time

from fakes import (NEW_CRT, OLD_CRT, RUNS, START, FakeUltimate, check, finish, members, versioned,
                   zipped)
from companion import github, i18n, info, prints, psread, settings, ultimate, webgate

try:
    import tkinter as tk
    from tkinter import simpledialog, ttk
    tk.Tk().destroy()
except (ImportError, RuntimeError) as e:
    print("skipped: no tkinter (%s)" % e)
    sys.exit(0)
except tk.TclError as e:
    print("skipped: no display (%s)" % e)
    sys.exit(0)

from companion import window       # noqa: E402

SHOTS = sys.argv[1] if len(sys.argv) > 1 else ""


class TestApp(window.App):
    """The window with its boxes answered; what they said is kept."""
    __test__ = False

    def __init__(self, ports, splash=False):
        gc.collect()                    # (the window before this one, in this thread)
        self.boxes, self.answer, self.password = [], True, "geheim"
        super().__init__(ports, splash)

    def show_error(self, text):
        self.boxes.append(("error", text))

    def show_info(self, text):
        self.boxes.append(("info", text))

    def ask(self, text):
        self.boxes.append(("ask", text))
        return self.answer

    def ask_password(self, address):
        self.boxes.append(("password", address))
        return self.password

    def report_callback_exception(self, *args):
        self.boxes.append(("exception", args[1]))
        super().report_callback_exception(*args)

    def wait(self, seconds=20):
        """Until the job is done."""
        end = time.time() + seconds
        while self.job and time.time() < end:
            self.update()
            time.sleep(0.01)
        self.update()
        return self.job is None


def widgets(parent):
    for child in parent.winfo_children():
        yield child
        if not isinstance(child, tk.Toplevel):
            yield from widgets(child)


def pictures(top):
    return [w for w in widgets(top) if isinstance(w, tk.Label) and w["image"]]


def too_narrow(top):
    """The screen is narrower than the window asks for (GitHub's Apple
    silicon Mac: 1024 pixels, the German window 1056)."""
    return top.winfo_reqwidth() > top.winfo_screenwidth()


def opened(app):
    """The window's state; as wide as such a screen, macOS calls it zoomed."""
    state = app.state()
    return "normal" if state == "zoomed" and too_narrow(app) else state


def cut_off(top):
    """The widgets with a text that get less room than they ask for; on a
    screen too narrow for the window only their height is looked at."""
    top.update()
    narrow = too_narrow(top)
    out = []
    for w in widgets(top):
        # (what is on a tab behind, or hidden while idle, is not looked at)
        if w.winfo_viewable() and isinstance(w, (tk.Label, ttk.Label, ttk.Button,
                                                 ttk.Checkbutton, ttk.Radiobutton)):
            if (not narrow and (w.winfo_width() < w.winfo_reqwidth() or w.winfo_rootx()
                                + w.winfo_width() > top.winfo_rootx() + top.winfo_width())
                    or w.winfo_height() < w.winfo_reqheight()
                    or w.winfo_rooty() + w.winfo_height() > top.winfo_rooty()
                    + top.winfo_height()):
                out.append(str(w["text"]))
    return out


def tab(app, name):
    app.tabs.select(window.TABS.index(name))
    app.update()


def all_tabs(app):
    """cut_off() of every tab; the one shown before is shown again."""
    before, out = app.tab, []
    for name in window.TABS:
        tab(app, name)
        out += cut_off(app)
    tab(app, before)
    return out


def shot(top, name):
    if SHOTS:
        top.update()
        time.sleep(0.3)
        top.update()
        menu = top.bar.winfo_reqheight() if isinstance(top, window.App) else 0
        subprocess.run(["import", "-window", "root", "-crop", "%dx%d+%d+%d" % (
            top.winfo_width(), top.winfo_height() + menu,
            top.winfo_rootx(), top.winfo_rooty() - menu),
            "+repage", os.path.join(SHOTS, name + ".png")], check=True)


def session(language, folder):
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, language + ".json")
    archive_file = os.path.join(folder, "geoultra-0.9.9-beta9-crt.zip")
    with open(archive_file, "wb") as f:
        f.write(zipped(members()))
    with FakeUltimate(password="geheim") as u:
        app = TestApp(u.ports)
        app.language.set(language)
        app.change_language()
        t = language + ": "
        check(t + "empty window: starts on the Ultimates", app.tab, "ultimates")
        check(t + "empty window: the line says none", app.chosen_line["text"],
              i18n._("No Ultimate chosen. Add one on the Ultimates tab."))
        print("%s: screen %dx%d, usable %s, window %dx%d, asks for %dx%d, state %s" % (
            language, app.winfo_screenwidth(), app.winfo_screenheight(), app.maxsize(),
            app.winfo_width(), app.winfo_height(), app.winfo_reqwidth(), app.winfo_reqheight(),
            app.state()))
        check(t + "empty window, nothing cut off", all_tabs(app), [])
        check(t + "idle: no progress line, no message box",
              (app.progress_box.winfo_ismapped(), app.log_frame.winfo_ismapped()), (0, 0))
        check(t + "no upgrade without an Ultimate", app.start_button.instate(["disabled"]))
        shot(app, "companion-%s-empty" % language)

        # Help > Info
        app.about()
        box = next(w for w in app.winfo_children() if isinstance(w, window.InfoBox))
        check(t + "info, nothing cut off", cut_off(box), [])
        check(t + "info: both logos", len(pictures(box)), 2)
        box.copy_button.invoke()
        check(t + "info: copied", app.clipboard_get(), info.text(box.tk_version))
        check(t + "info: the copy has no Ultimate and no path",
              [x for x in ("127.0.0.1", folder) if x in app.clipboard_get()], [])
        shot(box, "companion-%s-info" % language)
        box.destroy()

        # add an Ultimate, its start folder found
        app.list_buttons["add"].invoke()
        box = next(w for w in app.winfo_children() if isinstance(w, window.UltimateBox))
        box.name.set("U64 (study)")
        box.address.set("127.0.0.1")
        box.find_button.invoke()
        check(t + "find: ends", app.wait())
        check(t + "find: asked for the password", ("password", "127.0.0.1") in app.boxes)
        check(t + "find: the folder", box.folder.get(), START)
        check(t + "add box, nothing cut off", cut_off(box), [])
        shot(box, "companion-%s-add" % language)
        box.ok_button.invoke()
        check(t + "check: ends", app.wait())
        check(t + "the list", [app.tree.item(i, "values") for i in app.tree.get_children()],
              [("U64 (study)", "127.0.0.1", START, "C64", "Ultimate 64 Elite 3.15a", "0.9.3")])
        with open(os.environ["GEOULTRA_COMPANION_SETTINGS"], encoding="utf-8") as f:
            check(t + "no password in the settings", "geheim" in f.read(), False)

        # the search
        app.password = None
        box = window.SearchBox(app, ["192.168.7.2"])
        box.search(lambda host: ultimate.Info("Ultimate 64 Elite", "3.15a", "study-u64")
                   if host.endswith(".64") else None)
        check(t + "search: ends", app.wait())
        check(t + "search: found", box.list.get(0, "end"),
              ("192.168.7.64   Ultimate 64 Elite 3.15a   study-u64",))
        check(t + "search box, nothing cut off", cut_off(box), [])
        shot(box, "companion-%s-search" % language)
        box.close()

        check(t + "the line: the chosen one and its version", app.chosen_line["text"],
              i18n._("{name} ({address}): GeoUltra {version}").format(
                  name="U64 (study)", address="127.0.0.1", version="0.9.3"))
        tab(app, "upgrade")
        app.chosen_line.invoke()
        app.update()
        check(t + "a click on the line: the Ultimates", app.tab, "ultimates")
        app.log_button.invoke()
        app.update()
        check(t + "all messages on request", app.log_frame.winfo_ismapped(), 1)
        check(t + "with messages, nothing cut off", cut_off(app), [])
        app.log_button.invoke()
        app.update()
        shot(app, "companion-%s-ultimates" % language)

        # the tabs by keyboard
        app.tabs.focus_force()
        app.update()
        app.tabs.event_generate("<Key-Right>")
        app.update()
        check(t + "the arrow keys change the tab", app.tab, "upgrade")

        # an upgrade from an archive: refused while GeoUltra runs, then done
        app.source.set("file")
        app.load_file(archive_file)
        app.pc_copy.set(True)
        app.settings.pc_folder = folder
        app.manuals.set(True)
        app.refresh()
        check(t + "ready, nothing cut off", cut_off(app), [])
        shot(app, "companion-%s-ready" % language)
        u.memory = RUNS
        app.boxes.clear()
        app.start_button.invoke()
        check(t + "running: ends", app.wait())
        check(t + "running: asked, then an error", [b[0] for b in app.boxes], ["ask", "error"])
        check(t + "running: nothing changed", u.start_files()["geoultra64.crt"], OLD_CRT)
        u.memory = (bytes(9), b"\x1b")
        app.boxes.clear()
        app.answer = False
        app.start_button.invoke()
        check(t + "answer no: nothing starts", app.job, None)
        app.answer = True
        app.start_button.invoke()
        check(t + "stop button during an upgrade", app.stop_button.instate(["!disabled"]))
        check(t + "upgrade: ends", app.wait())
        check(t + "upgrade: a last box", app.boxes[-1][0], "info")
        check(t + "upgrade: done", u.start_files()["geoultra64.crt"], NEW_CRT)
        check(t + "upgrade: the user's files as before", u.user_files_same())
        check(t + "after it, nothing cut off", cut_off(app), [])
        shot(app, "companion-%s-done" % language)

        # from GitHub
        data = zipped(members("0.9.10"))
        found = github.Found("0.9.10", "2027-01-05", False, github.FILES + "x", len(data), "")
        real = github.newest, github.download
        github.newest = lambda betas: found if betas else None
        github.download = lambda f, step: real[1](f, step, lambda url, limit, s: data)
        try:
            app.source.set("github")
            app.refresh()
            check(t + "GitHub: betas on by default", app.betas.get())
            app.betas_box.invoke()
            app.github_button.invoke()
            app.wait()
            check(t + "GitHub: only betas", app.start_button.instate(["disabled"]))
            app.betas_box.invoke()
            app.github_button.invoke()
            app.wait()
            app.start_button.invoke()
            app.wait()
            check(t + "GitHub: the last box", app.boxes[-1][0], "info")
            check(t + "GitHub: installed", app.settings.ultimates[0]["installed"]["version"],
                  "0.9.10")
        finally:
            github.newest, github.download = real

        app.geometry("%dx%d" % app.minsize())
        app.update()
        check(t + "smallest size, nothing cut off", all_tabs(app), [])
        for name in window.TABS:
            tab(app, name)
            shot(app, "companion-%s-narrow-%s" % (language, name))
        check(t + "no fault in a callback", [b for b in app.boxes if b[0] == "exception"], [])
        tab(app, "prints")
        app.leave()
        app = TestApp(u.ports)
        app.update()
        check(t + "next start: the last tab and Ultimate", (app.tab, app.chosen()["name"]),
              ("prints", "U64 (study)"))
        tab(app, "ultimates")
        app.list_buttons["remove"].invoke()
        check(t + "removed from the list", app.settings.ultimates, [])
        app.leave()


def dialogues(language, folder):
    """Boxes over an open dialogue, faults in callbacks, the search's
    progress and its Stop."""
    t = language + ": "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, "dialogues.json")
    with FakeUltimate() as u:
        app = TestApp(u.ports)
        app.add("127.0.0.1", "U64")
        box = next(w for w in app.winfo_children() if isinstance(w, window.UltimateBox))
        entry = [w for w in box.body.winfo_children() if w.winfo_class() == "TEntry"][1]

        def typing(seen):
            """Where the keys and the grab are while a dialogue of the system
            over BOX is open, and after it."""
            dialogue = [w for w in box.winfo_children() + app.winfo_children()
                        if isinstance(w, simpledialog.Dialog)][0]
            seen.append(dialogue.master is box)
            dialogue.cancel()
        entry.focus_force()
        app.update()
        seen = []
        app.after(300, typing, seen)
        window.App.ask_password(app, "127.0.0.1")
        app.update()
        check(t + "password box: belongs to the open dialogue", seen, [True])
        check(t + "password box: the dialogue has the grab again", app.grab_current(), box)
        check(t + "password box: the keys are where they were", app.focus_get(), entry)

        real = window.messagebox.showerror
        parents = []
        window.messagebox.showerror = lambda title, text, parent: parents.append(parent)
        try:
            window.App.show_error(app, "x")
        finally:
            window.messagebox.showerror = real
        check(t + "error box: over the open dialogue", parents, [box])

        app.boxes.clear()
        app.after_idle(lambda: 1 / 0)
        app.update()
        check(t + "a fault in a callback is shown",
              [(b[0], "division by zero" in str(b[1])) for b in app.boxes],
              [("exception", True), ("error", True)])

        real = ultimate.find_start_folders
        go = threading.Event()

        def slow(stick, step=None, found=None):
            step("/USB0")
            found.append(START)
            step("/USB0/deep")
            go.wait(10)
            step("/USB0/deeper")
            return found
        ultimate.find_start_folders = slow
        try:
            box.find_button.invoke()
            end = time.monotonic() + 10
            while "/USB0/deep" not in str(box.note["text"]) and time.monotonic() < end:
                app.update()
                time.sleep(0.01)
            check(t + "search: says where it is", "/USB0/deep" in str(box.note["text"]))
            check(t + "search: found ones at once", box.folders.cget("values"), (START,))
            check(t + "search: Find is Stop", (box.find_button["text"],
                  box.find_button.instate(["!disabled"])), (i18n._("Stop"), True))
            box.find_button.invoke()
            go.set()
            check(t + "search: stops", app.wait())
            check(t + "search: stopped, the found folder kept", (box.folder.get(),
                  box.find_button["text"]), (START, i18n._("Find")))
        finally:
            go.set()
            ultimate.find_start_folders = real
        box.close()
        app.update()
        app.leave()


def versions(language, folder):
    """The list shows the cartridge's version; the folder GeoUltra uses."""
    t = language + ": "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, "versions.json")
    files = {START + "/geoultra64.crt": versioned(OLD_CRT, 0, 9, 4),
             "/USB0/GEOULTRA/SETTINGS.INI": b"[system]\nhome=sd\nversion=0.9.3\n",
             "/SD/GEOULTRA/SETTINGS.INI": b"[system]\nhome=usb0\nversion=0.9.2\n"}
    with FakeUltimate(files) as u:
        app = TestApp(u.ports)
        app.settings.ultimates = []
        app.keep(None, u.entry)
        check(t + "version: check ends", app.wait())
        check(t + "version: of the cartridge in the list", app.tree.item("0", "values")[5], "0.9.4")
        said = "\n".join(app.log_lines[-2:])
        check(t + "version: the last started, and its folder",
              ["0.9.3" in said, "/USB0/GEOULTRA" in said, "0.9.2" in said], [True, True, False])
        app.leave()


def prints_tab(language, folder):
    """The Prints tab: Fetch, Open, Print, Delete and the watch switch."""
    t = language + ": prints: "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, language + "-prints.json")
    pc, home = os.path.join(folder, language + "-pc"), "/USB0/GEOULTRA/print/"
    pdf = b"%PDF-1.4\npage\n%%EOF\n"
    opened = []
    real = prints.SETTLE, prints.open_file, prints.print_file, window.WATCH_MS
    prints.SETTLE, window.WATCH_MS = 0.3, 100
    prints.open_file = lambda path: opened.append(("open", os.path.basename(path)))
    prints.print_file = lambda path: opened.append(("print", os.path.basename(path)))

    def until(wanted, seconds=15):
        end = time.monotonic() + seconds
        while not wanted() and time.monotonic() < end:
            app.update()
            time.sleep(0.01)
        return wanted()

    def fetched(name):         # (a line while it is being written has no size)
        return any(v[0] == name and v[2] for v in (
            app.print_list.item(i, "values") for i in app.print_list.get_children()))

    def rows():
        return sorted(app.print_list.item(i, "values")[0] for i in app.print_list.get_children())
    files = {START + "/geoultra64.crt": OLD_CRT, "/USB0/GEOULTRA/SETTINGS.INI": b"[system]\n",
             home + "first.pdf": pdf, home + "doc.ps": psread.sample()}
    try:
        with FakeUltimate(files) as u:
            app = TestApp(u.ports)
            app.language.set(language)
            app.change_language()
            app.settings.ultimates, app.settings.print_folder = [], pc
            app.keep(None, u.entry)
            app.wait()
            tab(app, "prints")
            check(t + "empty, nothing cut off", cut_off(app), [])
            check(t + "nothing to open yet", app.print_buttons["open"].instate(["disabled"]))
            app.print_buttons["fetch"].invoke()
            check(t + "fetch ends", app.wait())
            check(t + "listed", rows(), ["doc.ps", "first.pdf"])
            check(t + "saved, with the PDF", sorted(os.listdir(pc)),
                  ["doc.pdf", "doc.ps", "first.pdf"])
            check(t + "Fetch opens nothing by itself", opened, [])
            check(t + "with prints, nothing cut off", cut_off(app), [])
            shot(app, "companion-%s-prints" % language)

            key = next(i for i in app.print_list.get_children()
                       if app.print_list.item(i, "values")[0] == "doc.ps")
            app.print_list.selection_set(key)
            app.update()
            app.print_buttons["open"].invoke()
            app.print_buttons["print"].invoke()
            check(t + "open and print use the PDF", opened,
                  [("open", "doc.pdf"), ("print", "doc.pdf")])
            app.answer = False
            app.print_buttons["delete"].invoke()
            app.wait()
            check(t + "delete, answered no", home + "doc.ps" in u.fs.files)
            app.answer = True
            app.print_buttons["delete"].invoke()
            app.wait()
            check(t + "delete, answered yes",
                  (home + "doc.ps" in u.fs.files, home + "first.pdf" in u.fs.files), (False, True))
            check(t + "the copy stays", os.path.isfile(os.path.join(pc, "doc.pdf")))
            check(t + "nothing left to delete there",
                  app.print_buttons["delete"].instate(["disabled"]))

            # several at once
            def key_of(name):
                return next(i for i in app.print_list.get_children()
                            if app.print_list.item(i, "values")[0] == name)
            for n in range(12):
                u.fs.files[home + "many%02d.pdf" % n] = pdf
            u.fs.files[home + "other.ps"] = psread.sample()
            app.print_buttons["fetch"].invoke()
            app.wait()
            os.remove(os.path.join(pc, "other.pdf"))
            app.print_list.selection_set(key_of("other.ps"), key_of("first.pdf"))
            app.update()
            check(t + "two chosen: no single Open", app.print_buttons["open"].instate(["disabled"]))
            check(t + "a .ps without its PDF: Make PDF",
                  app.print_buttons["convert"].instate(["!disabled"]))
            app.print_buttons["convert"].invoke()
            check(t + "convert ends", app.wait())
            check(t + "the PDF is there again", os.path.isfile(os.path.join(pc, "other.pdf")))
            app.print_buttons["all"].invoke()
            app.update()
            check(t + "Select all", len(app.print_list.selection()),
                  len(app.print_list.get_children()))
            app.print_list.selection_set(())
            app.print_list.focus_force()
            app.update()
            app.print_list.event_generate("<Control-a>")
            app.update()
            check(t + "Ctrl+A", len(app.print_list.selection()),
                  len(app.print_list.get_children()))
            shot(app, "companion-%s-prints-selected" % language)

            app.print_list.selection_set(key_of("many00.pdf"), key_of("many01.pdf"))
            app.update()
            del app.boxes[:]
            app.print_buttons["delete"].invoke()
            app.wait()
            asked = [b[1] for b in app.boxes if b[0] == "ask"]
            check(t + "delete two: one question, with both names",
                  (len(asked), "many00.pdf" in asked[0], "many01.pdf" in asked[0]),
                  (1, True, True))
            check(t + "delete two: those only", sorted(
                n for n in ("many00", "many01", "many02") if home + n + ".pdf" in u.fs.files),
                ["many02"])

            # one that cannot be deleted (no copy on the PC): the others are
            os.remove(os.path.join(pc, "many05.pdf"))
            del app.boxes[:]
            app.print_buttons["delete_all"].invoke()
            app.wait()
            asked = [b[1] for b in app.boxes if b[0] == "ask"]
            check(t + "delete all: one question, the list shortened",
                  (len(asked), i18n.ngettext("and {n} more", "and {n} more", 2).format(n=2)
                   in asked[0] or "more" in asked[0] or "weitere" in asked[0]), (1, True))
            check(t + "delete all: all but the one not copied",
                  sorted(n for n in u.fs.files if n.startswith(home)), [home + "many05.pdf"])
            errors = [b[1] for b in app.boxes if b[0] == "error"]
            check(t + "delete all: the failure is told",
                  (len(errors), "many05.pdf" in errors[0]), (1, True))
            del app.boxes[:]
            shot(app, "companion-%s-prints-deleted" % language)

            # watching: what is there already is fetched but not opened
            del opened[:]
            u.fs.files[home + "there.pdf"] = pdf
            app.open_new.set(True)
            app.change_auto()
            app.watch_box.invoke()
            check(t + "a file being written is listed", until(lambda: "there.pdf" in rows()))
            check(t + "watch fetches", until(lambda: fetched("there.pdf")))
            check(t + "what was there is not opened", opened, [])
            u.fs.files[home + "new.pdf"] = pdf
            check(t + "a new one is fetched", until(lambda: fetched("new.pdf")))
            check(t + "and opened at once", opened, [("open", "new.pdf")])
            check(t + "the window stays usable",
                  app.print_buttons["fetch"].instate(["!disabled"]))
            app.watch_box.invoke()
            app.geometry("%dx%d" % app.minsize())
            app.update()
            check(t + "smallest size, nothing cut off", cut_off(app), [])
            check(t + "no error box, no fault",
                  [b for b in app.boxes if b[0] in ("error", "exception")], [])
            app.leave()
    finally:
        prints.SETTLE, prints.open_file, prints.print_file, window.WATCH_MS = real


def web_pages(language, folder):
    """The switch for GUlliver's gateway: its address on the stick, for both machines."""
    import urllib.request
    t = language + ": web pages: "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, language + "-web.json")

    def until(wanted, seconds=15):
        end = time.monotonic() + seconds
        while not wanted() and time.monotonic() < end:
            app.update()
            time.sleep(0.01)
        return bool(wanted())
    homes = ["/USB0/GEOULTRA", "/USB0/GEOULTRA128"]
    with FakeUltimate({h + "/SETTINGS.INI": b"[system]\n" for h in homes}) as u:
        app = TestApp(u.ports)
        app.language.set(language)
        app.change_language()
        app.keep(None, u.entry)
        app.wait()
        app.web_box.invoke()
        check(t + "the address is told", until(lambda: app.web_told), True)
        own = b"[gulliver]\r\nformat=1\r\ngateway=http://127.0.0.1:%d\r\n" % app.gate.port
        check(t + "in a file of its own, for both", [u.fs.files.get(h + "/data/gulliver/COMPANION.INI") for h in homes], [own] * 2)
        check(t + "nothing half left", [n for n in u.fs.files if n.lower().endswith(".part")], [])
        check(t + "the firewall is named until a page is asked", i18n._(FIREWALL) in app.web_info["text"], True)
        app.geometry("%dx%d" % app.minsize())
        app.update()
        check(t + "smallest size, nothing cut off", cut_off(app), [])
        shot(app, "companion-%s-web" % language)
        page = urllib.request.urlopen("http://127.0.0.1:%d/" % app.gate.port, timeout=10).read()
        app.refresh()
        check(t + "it answers, and that is seen", (b"works" in page, i18n._(FIREWALL) in app.web_info["text"]), (True, False))
        u.fs.files[homes[0] + "/data/gulliver/COMPANION.INI"] = b"old"
        app.web_told = None
        app.after_cancel(app.web_timer)
        app.web_tick()
        check(t + "an old address is replaced", (until(lambda: app.web_told), u.fs.files[homes[0] + "/data/gulliver/COMPANION.INI"]), (True, own))
        app.leave()
        app = TestApp(u.ports)          # (kept: on again)
        check(t + "on again at the next start", until(lambda: app.gate and app.web_told), True)
        app.web_button.invoke()
        box = next(w for w in app.winfo_children() if isinstance(w, window.WebSearchBox))
        for service in settings.FREE:
            box.on[service].set(False)
        box.ok()
        check(t + "search: one at least", (box.alive(), box.note["text"]), (True, i18n._("Tick one at least.")))
        box.on["brave"].set(True)
        box.on["wiby"].set(True)
        box.ok()
        check(t + "search: a key is wanted", (box.alive(), i18n._("Enter the key first.") in box.note["text"]), (True, True))
        for _n in range(3):
            box.rows["brave"][1].invoke()
        check(t + "search: Brave the first, no higher", box.rows["brave"][1].instate(["disabled"]), True)
        real, asked = webgate.ask, []
        webgate.ask = lambda service, words, lang, web, resolve: asked.append((service, web["brave"])) or []
        box.entries["brave"].insert(0, " my key ")
        box.tests["brave"].invoke()
        app.wait()
        webgate.ask = real
        check(t + "search: tried out", (asked, i18n._("It works.") in box.note["text"]), ([("brave", "mykey")], True))
        app.update()
        check(t + "search: nothing cut off", cut_off(box), [])
        shot(box, "companion-%s-websearch" % language)
        box.ok()
        web = {"order": ["brave", "boing", "wikipedia", "wiby", "marginalia", "searxng"], "on": ["brave", "wiby"],
               "brave": "mykey", "marginalia": "", "searxng": ""}
        check(t + "search: kept, and used at once", (settings.Settings.load().web_search, app.gate.server.web), (web, web))
        if os.name == "posix":
            check(t + "search: the file is the user's alone", os.stat(settings.path()).st_mode & 0o777, 0o600)
        app.web_box.invoke()
        check(t + "off", (app.gate, app.web_timer, settings.Settings.load().web), (None, None, False))
        check(t + "no error box, no fault", [b for b in app.boxes if b[0] in ("error", "exception")], [])
        app.leave()


FIREWALL = ("Nothing has asked for a page yet. If GUlliver says that the gateway does not answer, allow "
            "GeoUltra Companion for private networks in this PC's firewall.")


def pointers_tab(language, folder):
    """Drawing with the mouse, the files on the PC and on the Ultimate, the
    import boxes, the question before a drawing is lost."""
    t = language + ": pointers: "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, language + "-pointers.json")
    with FakeUltimate({"/USB0/GEOULTRA/SETTINGS.INI": b"[system]\n"}) as u:
        app = TestApp(u.ports)
        app.language.set(language)
        app.change_language()
        app.keep(None, u.entry)
        app.wait()
        tab(app, "pointers")
        p = app.pointer_tab
        check(t + "nothing cut off", cut_off(app), [])

        def mouse(*dots, button=1):
            """Pressed on the first dot, moved over the others."""
            cw, ch = p.cell()
            for i, (x, y) in enumerate(dots):
                kind = "<B%d-Motion>" % button if i else "<ButtonPress-%d>" % button
                p.canvas.event_generate(kind, x=x * cw + 3, y=y * ch + 3)
            p.canvas.event_generate("<ButtonRelease-%d>" % button, x=0, y=0)
            app.update()
        mouse((2, 2), (6, 2), (6, 6))
        rows = app.pointer_editor.now.main.rows
        check(t + "a stroke", (rows[2][:8], rows[5][:8]), ("..#####.", "......#."))
        mouse((3, 2), (4, 2), button=3)
        check(t + "the right button erases", app.pointer_editor.now.main.rows[2][:8], "..#..##.")
        p.tools["undo"].invoke()
        p.tools["undo"].invoke()
        check(t + "each stroke one step back", app.pointer_editor.now.main.empty)
        p.tools["redo"].invoke()
        p.tool.set("hot")
        mouse((6, 6))
        check(t + "the hot spot", app.pointer_editor.now.main.hot, (6, 6))
        p.tool.set("#")

        p.buttons["save"].invoke()
        check(t + "a name first", app.boxes[-1][0], "error")
        app.pointer_wide.set(True)
        p.show()
        check(t + "80 columns, nothing cut off", cut_off(app), [])
        p.tools["make80"].invoke()
        app.pointer_name.set("Corner")
        p.colour.current(3)
        p.chose_colour()
        shot(app, "companion-%s-pointers" % language)
        app.boxes.clear()
        p.buttons["save"].invoke()
        for _i in range(3):
            app.wait()
        kept = app.pointer_editor.now
        check(t + "saved, without a question", (app.boxes, p.list.get(0, "end"), app.pointer_editor.changed),
              ([], ("Corner",), False))
        p.start(3)
        check(t + "New: the hand, nothing asked", (app.boxes, p.editor.now.main.hot), ([], (4, 0)))
        p.list.selection_set(0)
        app.refresh()
        p.buttons["open"].invoke()
        app.wait()
        check(t + "opened again: the same", (app.pointer_editor.now, app.pointer_name.get()), (kept, "Corner"))
        app.answer = False
        p.buttons["save"].invoke()
        app.wait()
        check(t + "a name in use: asked", [b[0] for b in app.boxes], ["ask"])

        p.tools["inverted"].invoke()
        p.start(0)
        check(t + "a drawing not saved: asked, kept", (len(app.boxes), app.pointer_editor.changed), (2, True))
        app.language.set("de" if language == "en" else "en")
        app.change_language()
        check(t + "it stays in another language", app.pointer_editor.changed)
        app.language.set(language)
        app.change_language()
        tab(app, "pointers")
        p = app.pointer_tab
        app.leave()
        check(t + "the window stays when the answer is no", bool(app.winfo_exists()))
        app.answer = True

        path = os.path.join(folder, "Mine.ini")
        p.store_file(path, "Mine")
        p.start(1)
        p.load_file(path)
        check(t + "a file on the PC and back", (app.pointer_name.get(), app.boxes[-1][0]), ("Mine", "ask"))
        app.boxes.clear()

        gif = os.path.join(folder, "bild.gif")
        image = tk.PhotoImage(master=app, width=48, height=42)
        image.put("#ffffff", to=(0, 0, 48, 42))
        image.put("#000000", to=(0, 0, 24, 42))
        image.write(gif, format="gif")
        for wide in (False, True):
            app.pointer_wide.set(wide)
            box = p.load_import(gif)
            box.update()
            check(t + "import, nothing cut off", cut_off(box), [])
            shot(box, "companion-%s-import%d" % (language, wide))
            box.take_button.invoke()
            check(t + "a picture of twice the size", p.picture.rows[0],
                  "#" * 8 + "." * 8 if wide else "#" * 12 + "." * 12)
        spd = os.path.join(folder, "a.spd")
        one = bytes([0x80, 0, 1] * 21)
        with open(spd, "wb") as f:
            f.write(b"SPD\5\0\2\0" + bytes(13) + one + b"\x86" + one + b"\2")
        box = p.load_import(spd)
        check(t + "a multicolour sprite cannot be taken", box.take_button.instate(["disabled"]))
        check(t + "sprites, nothing cut off", cut_off(box), [])
        box.number.set(2)
        box.show()
        box.take_button.invoke()
        check(t + "the second sprite, in 40 columns", (p.wide, p.picture.rows[0]), (False, "#" + "." * 22 + "#"))
        p.load_import(os.path.join(folder, "none.png"))
        with open(os.path.join(folder, "bad.png"), "wb") as f:
            f.write(b"not a picture")
        p.load_import(os.path.join(folder, "bad.png"))
        check(t + "no file, no picture: said so", [b[0] for b in app.boxes], ["error", "error"])

        ask, window.simpledialog.askstring = window.simpledialog.askstring, lambda *a, **k: "Corner 2"
        try:
            p.list.selection_clear(0, "end")
            p.list.selection_set(0)
            app.refresh()
            p.buttons["rename"].invoke()
            app.wait()
        finally:
            window.simpledialog.askstring = ask
        check(t + "renamed", p.list.get(0, "end"), ("Corner 2",))
        p.list.selection_set(0)
        app.refresh()
        p.buttons["delete"].invoke()
        app.wait()
        check(t + "deleted", p.list.get(0, "end"), ())
        check(t + "no fault", [b for b in app.boxes if b[0] == "exception"], [])
        app.leave()


def disk_box(language, folder):
    """Prints > From a disk image: the box, a PDF of each document, opened."""
    import test_documents
    t = language + ": disk image: "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, language + "-disk.json")
    temp, pc = os.path.join(folder, language + "-image"), os.path.join(folder, language + "-pdfs")
    os.makedirs(temp)
    image, opened, real = test_documents.image(temp, "d81"), [], prints.open_file
    prints.open_file = lambda path: opened.append(os.path.basename(path))
    app = TestApp(None)
    try:
        app.language.set(language)
        app.change_language()
        app.settings.print_folder = pc
        tab(app, "prints")
        check(t + "the button works without an Ultimate", app.print_buttons["disk"].instate(["!disabled"]))
        check(t + "nothing of the tab cut off", cut_off(app), [])
        app.load_disk(os.path.join(temp, "letter.md"))
        app.wait()
        check(t + "no image: said", [b[0] for b in app.boxes], ["error"])
        app.boxes.clear()
        app.load_disk(image)
        app.wait()
        box = next(w for w in app.winfo_children() if isinstance(w, window.DiskBox))
        check(t + "its list", [box.list.item(i, "values")[0] for i in box.list.get_children()],
              ["Colours", "Dear all"])
        check(t + "nothing chosen: no PDF", box.pdf_button.instate(["disabled"]))
        box.list.selection_set(box.list.get_children())
        app.update()
        box.pdf_button.invoke()
        app.wait()
        check(t + "two PDFs", sorted(os.listdir(pc)), ["Colours.pdf", "Dear all.pdf"])
        check(t + "said", all(w in box.state["text"] for w in ("2", "PDF")))
        check(t + "nothing of the box cut off", cut_off(box), [])
        shot(box, language + "-disk-image")
        box.open_button.invoke()
        check(t + "Open: the last one", opened, ["Dear all.pdf"])
        asked, pdf = [], box.disk.pdf
        box.disk.pdf = lambda *args, **kw: asked.append(kw) or pdf(*args, **kw)
        box.list.selection_set(box.list.get_children()[1])
        for letters in ("dots", "smooth"):
            box.letters.set(letters)
            box.pdf_button.invoke()
            app.wait()
        check(t + "dots, then smooth letters", asked, [{"smooth": False}, {"smooth": True}])
        box.close()
        check(t + "no error", app.boxes, [])
    finally:
        prints.open_file = real
        app.leave()


def disks_tab(language, folder):
    """The tab "Disk images": two panes, everything through its buttons and keys."""
    import test_diskimage as made
    from companion import diskimage, disktab
    t = language + ": disk images: "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, language + "-files.json")
    pc = os.path.join(folder, language + "-files")
    os.makedirs(os.path.join(pc, "Old disks"))
    open(os.path.join(pc, "notes.txt"), "w").write("text")
    dnp = diskimage.create(os.path.join(pc, "Work.dnp"), "Work", 4)
    dnp.make_folder("Letters")
    dnp.add([made.geos_file("Records", made.VLIR), made.geos_file("Address book", data=made.SEQ)])
    app = TestApp(None)
    try:
        app.language.set(language)
        app.change_language()
        for place in app.disk_places:
            place.pc = pc
        tab(app, "disks")
        disks = app.disk_tab
        disks.shown()
        left, right = disks.panes

        def names(pane):
            return [pane.lines[i].name for i in pane.list.get_children()]

        def choose(pane, *wanted):
            disks.activate(pane.number)
            pane.list.selection_set([i for i, f in pane.lines.items() if f.name in wanted])
            app.update()

        def press(key):
            disks.buttons[key].invoke()
            app.wait()
        check(t + "the PC's folder", names(left),
              ["Old disks", "notes.txt", "Work.backup.dnp", "Work.dnp"])
        check(t + "nothing chosen: only a new image", [k for k in disks.buttons if disks.can(k)], ["new"])
        choose(right, "Work.dnp")
        right.open()
        app.wait()
        check(t + "the image", names(right), ["Letters", "Records", "Address book"])
        choose(left, "notes.txt")
        press("copy")
        check(t + "copied to it", names(right)[-1], "NOTES")
        choose(right, "Records")
        shot(app, language + "-files")
        press("about")
        box = next(w for w in app.winfo_children() if isinstance(w, disktab.AboutBox))
        check(t + "about: nothing cut off", cut_off(box), [])
        check(t + "about: its records", box.lines[-2][1] if box.lines[-1][0] == i18n._("Description:")
              else box.lines[-1][1], "5 (0: 700, 2: 1, 3: 254, 4: 508, 6: 3)")
        shot(box, language + "-files-about")
        check(t + "nothing to see in this kind", box.view, None)
        box.close()
        import test_viewer
        test_viewer.fill(right.place.image)
        disks.shown()
        choose(right, "Letter")
        press("about")
        box = next(w for w in app.winfo_children() if isinstance(w, disktab.AboutBox))
        check(t + "a document's text", "quick brown fox" in box.view.text)
        check(t + "a document: nothing cut off", cut_off(box), [])
        shot(box, language + "-files-letter")
        box.ask_file = lambda types: os.path.join(pc, "Letter.docx")
        box.buttons["save"].invoke()
        check(t + "saved for Word", os.path.getsize(os.path.join(pc, "Letter.docx")) > 1000)
        box.buttons["after"].invoke()
        app.update()
        check(t + "the next file", (box.entry.name, box.which["text"]), ("Album", i18n._("{n} of {all}").format(
            n=1, all=2) + ": First"))
        box.turn[1].invoke()
        app.update()
        check(t + "its next picture", (box.number, box.photo.width()), (1, 48))
        check(t + "an album: nothing cut off", cut_off(box), [])
        shot(box, language + "-files-album")
        box.ask_file = lambda types: os.path.join(pc, "second")
        box.buttons["save"].invoke()
        check(t + "saved as a picture", open(os.path.join(pc, "second.png"), "rb").read(4), b"\x89PNG")
        box.close()
        disks.undo()
        app.wait()
        # a real double click: the first click of it chooses the file (hand test, 2026-12-29)
        for large in (False, True):
            app.disk_icons.set(large)
            disks.change_view()
            app.update()
            x, y = (60, 30) if large else (60, 0)
            if not large:
                box_at = right.list.bbox(right.list.get_children()[0])
                x, y = box_at[0] + 60, box_at[1] + box_at[3] // 2
            for _n in (1, 2):
                right.list.event_generate("<ButtonPress-1>", x=x, y=y)
                right.list.event_generate("<ButtonRelease-1>", x=x, y=y)
            app.update()
            app.update()
            check(t + "a double click opens (large icons: %s)" % large, right.where["text"].endswith("> Letters"))
            if right.place.way:
                right.up()
        app.disk_icons.set(False)
        disks.change_view()
        was = names(right)
        right.sort_by("#0")
        check(t + "sorted by a click on Name", names(right), sorted(was, key=lambda n: (n != "Letters", n.lower())))
        right.sort_by("#0")
        check(t + "again: backwards, folders first", names(right),
              ["Letters", *sorted((n for n in was if n != "Letters"), key=str.lower, reverse=True)])
        check(t + "the arrow on the title", right.rows.heading("#0")["text"][-1], "\u25bc")
        shot(app, language + "-files-sorted")
        right.sort_by("size")
        right.sort_by("size")
        right.sort_by("size")
        check(t + "a third time: as on the disk", names(right), was)
        choose(right, "Records")
        menu = disks.file_menu(right)
        check(t + "the right button's menu", [menu.entrycget(n, "state") for n in range(menu.index("end") + 1)],
              ["disabled"] + 5 * ["normal"])
        menu.destroy()
        disks.ask_name = lambda title, text, old="": "Renamed"
        press("rename")
        check(t + "renamed", names(right)[1], "Renamed")
        press("undo")
        check(t + "undone", names(right)[1], "Records")
        choose(right, "Records")
        press("copy")
        check(t + "to the PC", os.path.exists(os.path.join(pc, "Records.cvt")))
        app.answer = False
        choose(right, "Records", "Letters")
        press("delete")
        check(t + "delete: no", names(right)[:2], ["Letters", "Records"])
        app.answer = True
        press("delete")
        check(t + "delete: yes", names(right), ["Address book", "NOTES"])
        disks.ask_name = lambda title, text, old="": "Inner"
        press("folder")
        choose(right, "Inner")
        right.open()
        check(t + "into a folder", (names(right), right.where["text"].endswith("> Inner")), ([], True))
        right.up()
        app.disk_icons.set(True)
        disks.change_view()
        app.update()
        check(t + "large icons: the same files", names(right), ["Inner", "Address book", "NOTES"])
        right.list.event_generate("<ButtonPress-1>", x=178, y=30)
        right.list.event_generate("<ButtonRelease-1>", x=178, y=30)
        check(t + "large icons: a click", [f.name for f in right.chosen()], ["Address book"])
        right.list.focus_force()
        app.update()
        right.list.event_generate("<Shift-Right>")
        check(t + "large icons: the keys", [f.name for f in right.chosen()], ["Address book", "NOTES"])
        shot(app, language + "-files-icons")
        # dragged to the other side: copied
        x = left.list.winfo_rootx() - right.list.winfo_rootx() + 30
        right.list.event_generate("<ButtonPress-1>", x=178, y=30, warp=True)
        right.list.event_generate("<B1-Motion>", x=150, y=30, state=0x100, warp=True)
        check(t + "the picture beside the pointer", right.dragged and right.dragged["text"].strip(),
              i18n.ngettext("{n} file", "{n} files", 2).format(n=2))
        shot(app, language + "-files-drag")
        right.list.event_generate("<ButtonRelease-1>", x=x, y=30, state=0x100, warp=True)
        app.wait()
        check(t + "dragged to the PC: both chosen files", sorted(f for f in os.listdir(pc) if f[0] in "AN"),
              ["Address book.cvt", "NOTES.seq"])
        check(t + "the picture is gone", right.dragged, None)
        app.disk_icons.set(False)
        disks.change_view()
        choose(right, "Inner")
        right.open()
        disks.dropped(right, [os.path.join(pc, "notes.txt"), os.path.join(pc, "gone.txt")])
        app.wait()
        check(t + "dropped from outside: copied", names(right), ["NOTES"])
        disks.dropped(left, [dnp.path])
        app.wait()
        check(t + "an image dropped on a PC folder: opened", left.place.image is right.place.image)
        left.up()
        # the same image on the other side: both see a change
        left.open_image(dnp.path)
        app.wait()
        choose(left, "Address book")
        press("copy")
        check(t + "from one folder of it to another", names(right), ["NOTES", "Address book"])
        check(t + "the same image, one object", left.place.image is right.place.image)
        right.up()
        check(t + "up", names(right) == names(left) and "Inner" in names(right))
        app.update()                            # (the other side's focus arrives)
        # a folder deleted here while the other side is in it: that side goes up
        disks.ask_name = lambda title, text, old="": "Short lived"
        disks.activate(0)
        press("folder")
        choose(right, "Short lived")
        right.open()
        choose(left, "Short lived")
        press("delete")
        check(t + "its folder deleted: the other side is one up",
              (right.place.way, names(right)), ([], names(left)))
        was = names(left)
        choose(left, was[0])
        disks.move(1)
        app.wait()
        check(t + "one place down, still chosen", (names(left)[:2], [f.name for f in left.chosen()]),
              ([was[1], was[0]], [was[0]]))
        left.list.focus_force()
        left.list.event_generate("<Alt-Up>")
        app.wait()
        check(t + "back with the keys", names(left), was)
        disks.by_name()
        app.wait()
        check(t + "by name, folders first", names(left),
              [f.name for f in sorted(left.lines.values(), key=lambda f: (not f.folder, f.name.lower()))])
        check(t + "the other side shows it too", names(right), names(left))
        left.up()
        check(t + "out of the image", "Work.dnp" in names(left))
        disks.activate(0)
        disks.buttons["new"].invoke()
        new = next(w for w in app.winfo_children() if isinstance(w, disktab.NewBox))
        check(t + "new: nothing cut off", cut_off(new), [])
        shot(new, language + "-files-new")
        new.name.set("Fresh")
        new.ok()
        app.update()
        check(t + "new: made and opened", (names(left), left.place.image.title), ([], "Fresh"))
        check(t + "nothing of the tab cut off", cut_off(app), [])
        check(t + "no error", [b for b in app.boxes if b[0] != "ask"], [])
        app.language.set("en" if language == "de" else "de")
        app.change_language()
        check(t + "another language: the places stay", app.disk_tab.panes[0].place.image.title, "Fresh")
    finally:
        app.leave()


def disks_stick(language, folder):
    """Disk images to and from the Ultimate's stick."""
    from companion import diskimage
    t = language + ": disk images on the stick: "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, language + "-stick.json")
    pc = os.path.join(folder, language + "-stick")
    os.makedirs(pc)
    disk = diskimage.create(os.path.join(pc, "New.d81"), "New")
    open(os.path.join(pc, "notes.txt"), "w").write("text")
    with FakeUltimate({"/USB0/disks/Old.d64": bytes(174848), "/USB0/readme.txt": b"read me"}) as u:
        app = TestApp(u.ports)
        try:
            app.language.set(language)
            app.change_language()
            for place in app.disk_places:
                place.pc = pc
            tab(app, "disks")
            disks = app.disk_tab
            disks.shown()
            left, right = disks.panes

            def names(pane):
                return [f.name for f in pane.lines.values()]

            def choose(pane, *wanted):
                disks.activate(pane.number)
                pane.list.selection_set([i for i, f in pane.lines.items() if f.name in wanted])
                app.update()

            def settle(work):
                work()
                app.wait()
                app.wait()
            settle(right.show_stick)
            check(t + "no Ultimate: said", [b[0] for b in app.boxes], ["info"])
            app.boxes.clear()
            app.settings.ultimates.append(dict(u.entry))
            app.fill_list(0)
            settle(right.show_stick)
            check(t + "its devices", "USB0" in names(right))
            choose(left, "New.d81")
            check(t + "not to its top", disks.can("copy"), False)
            for name in ("USB0", "disks"):
                choose(right, name)
                settle(right.open)
            check(t + "a folder", (names(right), right.place.remote), (["Old.d64"], "/USB0/disks"))
            choose(left, "notes.txt")
            check(t + "only disk images go there", disks.can("copy"), False)
            choose(left, "New.d81")
            shot(app, language + "-files-stick")
            settle(disks.buttons["copy"].invoke)
            check(t + "sent, whole, nothing else there", (names(right), u.fs.files["/USB0/disks/New.d81"] == open(
                disk.path, "rb").read()), (["New.d81", "Old.d64"], True))
            disk.add([])                                    # (another state of the image)
            disk.rename_disk("Changed")
            u.memory = RUNS
            settle(disks.shown)
            choose(left, "New.d81")
            settle(disks.buttons["copy"].invoke)
            check(t + "GeoUltra runs: not replaced", ([b[0] for b in app.boxes], u.fs.files["/USB0/disks/New.d81"] == open(
                disk.path, "rb").read()), (["error"], False))
            app.boxes.clear()
            u.memory = (bytes(9), b"\x1b")
            app.answer = False
            choose(left, "New.d81")
            settle(disks.buttons["copy"].invoke)
            check(t + "asked, no: not replaced", u.fs.files["/USB0/disks/New.d81"] == open(disk.path, "rb").read(), False)
            app.answer = True
            choose(left, "New.d81")
            settle(disks.buttons["copy"].invoke)
            check(t + "asked, yes: replaced", u.fs.files["/USB0/disks/New.d81"] == open(disk.path, "rb").read())
            check(t + "no part left", [f for f in u.fs.files if f.endswith(".part")], [])
            choose(right, "Old.d64")
            settle(disks.buttons["copy"].invoke)
            check(t + "fetched", open(os.path.join(pc, "Old.d64"), "rb").read() == bytes(174848))
            settle(right.up)
            settle(right.up)
            settle(right.up)
            check(t + "up, and back to the PC", (right.place.stick, "New.d81" in names(right)), (None, True))
            check(t + "nothing cut off", cut_off(app), [])
            check(t + "no error", [b for b in app.boxes if b[0] != "ask"], [])
        finally:
            app.leave()


def splash(language, folder):
    """The splash screen: its shortest time, a click, a fault in it."""
    t = language + ": splash: "
    os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, "splash.json")
    kept = settings.Settings.load()
    kept.language = language
    kept.save()

    def until_there(app, seconds=5):
        end = time.monotonic() + seconds
        while opened(app) != "normal" and time.monotonic() < end:
            app.update()
            time.sleep(0.01)
        app.update()
        return time.monotonic()
    before = time.monotonic()
    app = TestApp(None, True)
    check(t + "there, the window is not", (bool(app.splash), app.state()), (True, "withdrawn"))
    check(t + "nothing cut off", cut_off(app.splash), [])
    check(t + "both logos", len(pictures(app.splash)), 2)
    check(t + "the icons", [i.width() // app.icons[-1].width() for i in app.icons], [16, 4, 2, 1])
    middle = app.splash.winfo_rootx() + app.splash.winfo_width() / 2
    check(t + "in the middle", abs(middle - app.winfo_screenwidth() / 2) <= 2)
    shot(app.splash, "companion-%s-splash" % language)
    took = until_there(app) - before
    check(t + "1.5 seconds", 1.5 <= took < 4)
    check(t + "gone, the window is there", (app.splash, opened(app),
          [w for w in app.winfo_children() if isinstance(w, window.Splash)]), (None, "normal", []))
    app.leave()

    for event in ("<Button-1>", "<Key-space>"):
        before = time.monotonic()
        app = TestApp(None, True)
        app.splash.focus_force()
        app.update()
        app.splash.event_generate(event)
        check(t + "gone at once on " + event, until_there(app) - before < 1.4)
        time.sleep(0.1)
        app.update()
        check(t + event + ": no fault", app.boxes, [])
        app.leave()

    real = window.picture, window.info.build
    for title, fault in (("no picture", lambda *a: None), ("a fault", real[0])):
        window.picture = fault
        if fault is real[0]:
            window.info.build = lambda: 1 / 0
        try:
            app = TestApp(None, True)
            until_there(app)
            check(t + title + ": the window opens", (opened(app), app.boxes), ("normal", []))
            app.leave()
        finally:
            window.picture, window.info.build = real
    app = TestApp(None)
    check(t + "--no-splash", (app.splash, opened(app)), (None, "normal"))
    app.leave()


if __name__ == "__main__":
    faulthandler.dump_traceback_later(400, exit=True)   # (where it hangs, if it does)
    if SHOTS:
        os.makedirs(SHOTS, exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        for code in i18n.LANGUAGES:
            if os.environ.get("ONLY"):          # (one part, while working on it)
                globals()[os.environ["ONLY"]](code, temp)
                continue
            session(code, temp)
            dialogues(code, temp)
            versions(code, temp)
            prints_tab(code, temp)
            disk_box(code, temp)
            disks_tab(code, temp)
            disks_stick(code, temp)
            pointers_tab(code, temp)
            web_pages(code, temp)
            splash(code, temp)
    finish()
