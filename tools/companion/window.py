"""The Companion's window (tkinter). Work with the network runs in a Job
(a thread) that talks to the window through a queue only; tkinter itself
is used in the main thread alone. Everything the actions do is in the
other modules.

Layout (docs/design/COMPANION.md, "The window"): one line with the chosen
Ultimate, large tabs under it (Ultimates, Upgrade, Prints, Pointers: pointertab.py,
Disk images: disktab.py), then progress and
messages, which take little or no room while nothing happens.

Grid with weights, labels that wrap at the width they have, and
the smallest window size taken from the widgets, so that longer texts of
another language fit (tests/companion/test_window.py checks it).
"""
import contextlib
import gc
import os
import queue
import sys
import threading
import time
import tkinter as tk
import tkinter.font
import webbrowser
from tkinter import filedialog, messagebox, simpledialog, ttk

from . import (VERSION, archive, documents, github, i18n, info, pointers, prints, psread, settings, ultimate,
               upgrade, webgate)
from .errors import Cancelled, CompanionError, DownloadError, NeedPassword, NotReachable
from .i18n import _, ngettext

PAD = 8
ISSUES = "https://github.com/xahmol/geoultra/issues"
PAPER, INK, BAND = "#b2b2b2", "#4a4a4a", "#000000"      # as GeoUltra's start screen
SPLASH_MS = 1500                        # the splash screen's shortest time
WEB_MS = 30000                          # between two looks at this PC's own address
WATCH_MS = 5000                         # between two looks for new prints
TABS = settings.TABS                    # ("ultimates", "upgrade", ...)
SHOWN_NAMES = 10                        # of the files a question names
# the tabs: the chosen one dark blue, the others grey, in every system's theme
LAST_LINE = 150                         # characters of the last message shown
TAB_ON, TAB_OFF, TAB_OVER, TAB_PAD = "#0b57a4", "#c9c9c9", "#dbe6f2", 18


def fault(error):
    """The text for a fault of the program."""
    return _("Unexpected error in the Companion: {error}. Please report it: {page}").format(
        error="%s: %s" % (type(error).__name__, error), page=ISSUES)


class Job(threading.Thread, upgrade.Ui):
    """WORK(job) in a thread; the window polls .events."""

    def __init__(self, work):
        super().__init__(daemon=True)
        self.work, self.events, self.stop = work, queue.Queue(), threading.Event()

    def run(self):
        try:
            self.events.put(("done", self.work(self)))
        except CompanionError as e:
            self.events.put(("error", e))
        except Exception as e:          # a fault of the program: shown, never swallowed
            import traceback
            traceback.print_exc()
            self.events.put(("error", CompanionError(fault(e))))

    # upgrade.Ui
    def say(self, text):
        self.events.put(("say", text))

    def progress(self, done, total):
        self.events.put(("progress", (done, total)))

    def ask(self, question):
        answer = queue.Queue()
        self.events.put(("ask", (question, answer)))
        return answer.get()

    def cancelled(self):
        return self.stop.is_set()


def wrapping(parent, **options):
    """A label whose text wraps at the width the layout gives it."""
    label = ttk.Label(parent, justify="left", anchor="w", **options)
    label.wraps = 0

    def wrap(event):
        # only when it changes: setting it lays out again, which on macOS can report the
        # size once more, and so on (the window hung now and then on an Intel Mac)
        room = max(event.width - 4, 80)
        if room != label.wraps:
            label.wraps = room
            label.configure(wraplength=room)
    label.bind("<Configure>", wrap)
    return label


def picture(master, name, times=1):
    """One of GeoUltra's or idi8b's pictures (tools/dev/splash/mkcompanion.py),
    TIMES as large, on a screen with small pixels more (PhotoImage.zoom
    repeats the pixels: always whole factors); None when it cannot be read."""
    try:
        times *= max(1, round(master.winfo_fpixels("1i") / 96))
        return tk.PhotoImage(master=master, file=os.path.join(
            i18n.root(), "tools", "companion", "pictures", name + ".png")).zoom(times)
    except tk.TclError:
        return None


def picture_label(parent, image, text=""):
    """IMAGE on its parent's ground, TEXT when there is none."""
    label = tk.Label(parent, background=parent["background"], borderwidth=0, padx=0, pady=0)
    if image:
        label.configure(image=image)
        label.image = image             # (kept: tkinter does not)
    else:
        label.configure(text=text, foreground=INK)
    return label


def shortened(text):
    """TEXT in one paragraph of two lines at most; all of it is in the box."""
    text = " ".join(text.split())
    if len(text) <= LAST_LINE:
        return text
    return text[:LAST_LINE].rsplit(" ", 1)[0] + " ..."


def names_list(names):
    """NAMES one below the other, a long list shortened."""
    lines = names[:SHOWN_NAMES]
    rest = len(names) - len(lines)
    if rest:
        lines.append(ngettext("and {n} more", "and {n} more", rest).format(n=rest))
    return "\n".join(lines)


class Splash(tk.Toplevel):
    """The picture at the start, like GeoUltra's own start screen; the App
    decides when it goes. SKIP is called on a click or a key."""

    def __init__(self, app, skip):
        super().__init__(app, background=PAPER)
        self.withdraw()                 # (until it has its place)
        self.overrideredirect(True)
        picture_label(self, picture(self, "splash", 2), "GeoUltra Companion").pack()
        band = tk.Frame(self, background=BAND, padx=16, pady=10)
        band.pack(fill="x")
        picture_label(band, picture(band, "idi8b", 2), "idi8b").pack(side="left", padx=(0, 20))
        for text in (_("Version {version}").format(version=VERSION), info.build(),
                     "(C) " + info.rights()):
            tk.Label(band, text=text, background=BAND, foreground=PAPER, borderwidth=0,
                     pady=0).pack(anchor="w")
        self.update_idletasks()
        self.geometry("+%d+%d" % ((self.winfo_screenwidth() - self.winfo_reqwidth()) // 2,
                                  (self.winfo_screenheight() - self.winfo_reqheight()) // 2))
        self.bind("<Button>", skip)     # (also of its labels: they pass events up)
        self.bind("<Key>", skip)
        self.deiconify()
        self.lift()
        self.focus_force()


class App(tk.Tk):
    def __init__(self, ports=None, splash=False):
        super().__init__(className="geoultra-companion")
        self.ports = ports              # (the tests' servers; None: the Ultimate's)
        self.settings = settings.Settings.load()
        i18n.use(self.settings.language)
        self.job, self.passwords = None, {}
        self.faulted = False            # (a fault's box is open)
        self.status = {}                # (address, folder) -> (model, version)
        self.release = self.found = None
        if self.tk.call("tk", "windowingsystem") == "x11":
            ttk.Style(self).theme_use("clam")
        self.icons = [i for i in (picture(self, "icon%d" % size) for size in (256, 64, 32, 16))
                      if i]             # (tkinter does not keep them)
        try:
            self.iconphoto(True, *self.icons)
        except tk.TclError:
            pass                        # (without its icon)
        self.language = tk.StringVar(self, self.settings.language)
        self.source = tk.StringVar(self, "github")
        self.betas = tk.BooleanVar(self, self.settings.betas)
        self.manuals = tk.BooleanVar(self, False)
        self.samples = tk.BooleanVar(self, False)
        self.pc_copy = tk.BooleanVar(self, False)
        self.prints = prints.Prints()
        self.watch = tk.BooleanVar(self, False)
        self.open_new = tk.BooleanVar(self, self.settings.open_new)
        self.print_new = tk.BooleanVar(self, self.settings.print_new)
        self.web = tk.BooleanVar(self, self.settings.web)
        self.gate = self.teller = self.web_timer = None     # the gateway, the Job that tells its address
        self.web_told, self.web_error = None, ""            # ((Ultimate, address), why not)
        self.watcher, self.watch_timer = None, None     # the look's Job, the next one
        self.watch_start = {}           # address: what was there when watching began
        self.watch_said = ""
        self.waiting = {}               # address: {name: why not fetched yet}
        # the pointer being drawn stays when the window is built again (language)
        self.pointer_editor, self.pointer_names = pointers.Editor(), []
        self.pointer_name = tk.StringVar(self, "")
        self.pointer_wide = tk.BooleanVar(self, False)
        self.pointer_tool = tk.StringVar(self, pointers.INK)
        from .disktab import Place      # (it uses this module)
        self.disk_places = [Place(folder) for folder in self.settings.disk_folders]
        self.disk_icons = tk.BooleanVar(self, self.settings.disk_icons)
        # the tab to start on: the last one, the Ultimates when there is none
        self.tab = self.settings.tab if self.settings.ultimates else "ultimates"
        self.show_log = False
        self.sized = False              # (the window has no size of its own yet)
        self.tab_pad = TAB_PAD
        self.protocol("WM_DELETE_WINDOW", self.leave)
        self.splash, self.timer, self.begun, self.skipped = None, None, False, False
        shown = time.monotonic()
        self.withdraw()                 # (until begin(): on the screen when it is whole)
        if splash:
            self.show_splash()
        self.build()
        if self.splash and not self.skipped:
            gone = int(1000 * (time.monotonic() - shown))
            self.timer = self.after(max(SPLASH_MS - gone, 0), self.begin)
        else:
            self.begin()

    # --- the start ---------------------------------------------------------

    def show_splash(self):
        """The splash screen instead of the window, until begin(). Whatever
        goes wrong with it, the Companion starts without."""
        def skip(_event):
            self.skipped = True
            if hasattr(self, "log"):    # (the window is built)
                self.begin()
        try:
            self.splash = Splash(self, skip)
            self.update()               # (on the screen before the window is built)
        except Exception:
            self.skipped = True

    def begin(self):
        """The splash screen away, the window there; once."""
        if self.begun:
            return
        self.begun = True
        if self.timer:
            self.after_cancel(self.timer)
        splash, self.splash = self.splash, None
        try:
            if splash:
                splash.destroy()
        except tk.TclError:
            pass
        self.deiconify()
        if self.web.get():              # (it was on)
            self.after_idle(self.change_web)
        if self.settings.damaged:
            self.after_idle(lambda: self.show_error(
                _("The settings file could not be read. It was renamed to {file}; the Companion "
                  "starts with empty settings.").format(file=self.settings.damaged)))

    # --- the widgets -------------------------------------------------------

    def build(self):
        """Everything in the window, in the language in use."""
        for child in self.winfo_children():
            if child is not self.splash:
                child.destroy()
        gc.collect()                    # (what is left of them, here: Box.destroy says why)
        self.title("GeoUltra Companion")
        self.build_menu()
        self.tab_style()
        top = ttk.Frame(self, padding=PAD)
        top.grid(sticky="nsew")
        self.columnconfigure(0, weight=1)
        self.rowconfigure(0, weight=1)
        top.columnconfigure(0, weight=1)
        top.rowconfigure(1, weight=1)
        # the chosen Ultimate, on every tab; a click goes to the list
        self.chosen_line = ttk.Button(top, style="Chosen.TButton",
                                      command=self.show_ultimates)
        self.chosen_line.grid(row=0, sticky="ew", pady=(0, PAD))
        self.tabs = ttk.Notebook(top, style="Big.TNotebook")
        self.tabs.grid(row=1, sticky="nsew")
        self.tab_titles = (_("Ultimates"), _("Upgrade"), _("Prints"), _("Pointers"), _("Disk images"))
        from .pointertab import PointerTab      # (it uses this module)
        pages = [self.build_list(self.tabs), self.build_upgrade(self.tabs), self.build_prints(self.tabs)]
        self.pointer_tab = PointerTab(self.tabs, self)      # (last: it asks for the chosen Ultimate)
        from .disktab import DiskTab
        ttk.Style(self).configure("Files.Treeview", rowheight=max(
            24, tk.font.nametofont("TkDefaultFont").metrics("linespace") + 4))     # (an icon has 21)
        self.disk_tab = DiskTab(self.tabs, self)
        for page, title in zip([*pages, self.pointer_tab, self.disk_tab], self.tab_titles, strict=True):
            self.tabs.add(page, text=title)
        self.tabs.select(TABS.index(self.tab))
        self.tabs.enable_traversal()    # (Ctrl+Tab; the arrows work on a tab)
        self.tabs.bind("<<NotebookTabChanged>>", lambda e: self.tab_changed())
        self.tabs.bind("<Configure>", self.spread_tabs)
        self.progress_box = self.build_progress(top)
        self.progress_box.grid(row=2, sticky="ew", pady=(PAD, 0))
        self.build_log(top).grid(row=3, sticky="nsew", pady=(PAD, 0))
        keys = ["Control"] + (["Command"] if self.tk.call("tk", "windowingsystem") == "aqua"
                              else [])
        for key in keys:
            for letter in ("a", "A"):
                self.bind("<%s-%s>" % (key, letter), self.select_all_key)
        self.fill_list()
        self.smallest()

    def smallest(self):
        """The smallest window: what the widgets ask for, the progress line
        included, which is not there while nothing happens. The window then
        gets a size of its own (kept when it has one): it must not follow
        what its widgets ask for, or the tabs, spread over its width, would
        make it wider, be spread again, and so on without end."""
        self.progress_box.grid()
        self.pad_tabs(TAB_PAD)
        self.update_idletasks()
        width, height = self.winfo_reqwidth(), self.winfo_reqheight()
        if not self.show_log:           # (room for a message of two lines)
            height += 2 * tk.font.nametofont("TkDefaultFont").metrics("linespace")
        self.minsize(width, height)
        if not self.sized:
            self.sized = True
            self.geometry("%dx%d" % (width, height))
        self.refresh()
        self.update_idletasks()
        self.spread_tabs()

    # --- the tabs ----------------------------------------------------------

    def tab_style(self):
        """Large tabs that look like tabs. The systems' own themes (Windows,
        macOS) take no colours, so the tab's parts come from the theme
        "clam", which does, whatever theme the rest has."""
        style = ttk.Style(self)
        for name, part in (("Big.tab", "Notebook.tab"), ("Big.padding", "Notebook.padding"),
                           ("Big.label", "Notebook.label")):
            with contextlib.suppress(tk.TclError):      # (there already)
                style.element_create(name, "from", "clam", part)
        style.layout("Big.TNotebook.Tab", [("Big.tab", {"sticky": "nswe", "children": [
            ("Big.padding", {"side": "top", "sticky": "nswe", "children": [
                ("Big.label", {"side": "top", "sticky": ""})]})]})])
        base = tk.font.nametofont("TkDefaultFont").actual()
        # (a tuple, no Font object: that would be freed from any thread)
        self.tab_font = (base["family"], int(base["size"] * 1.3), "bold")
        style.configure("Big.TNotebook", tabposition="nw", tabmargins=(0, 0, 0, 0))
        style.configure("Big.TNotebook.Tab", font=self.tab_font, focuscolor="white")
        style.map("Big.TNotebook.Tab",
                  background=[("selected", TAB_ON), ("active", TAB_OVER), ("!selected", TAB_OFF)],
                  foreground=[("selected", "#ffffff"), ("!selected", "#000000")],
                  lightcolor=[("selected", TAB_ON), ("!selected", TAB_OFF)])
        self.pad_tabs(self.tab_pad)
        style.configure("Chosen.TButton", anchor="w", padding=(PAD, 4))

    def pad_tabs(self, pad):
        style = ttk.Style(self)
        self.tab_pad = pad
        # (the map too: a theme may give the chosen tab a padding of its own)
        style.configure("Big.TNotebook.Tab", padding=(pad, 10))
        style.map("Big.TNotebook.Tab", padding=[("selected", (pad, 10))],
                  expand=[("selected", (0, 0, 0, 0))])

    def spread_tabs(self, _event=None):
        """The tabs over the whole width."""
        width = self.tabs.winfo_width()
        # (on macOS <Configure> comes before smallest() has given the window its
        # size: spreading then never ends, as said there)
        if width <= 1 or not self.sized:        # (not on the screen yet)
            return
        text = sum(int(self.tk.call("font", "measure", self.tab_font, t))
                   for t in self.tab_titles)
        pad = max(TAB_PAD, (width - text) // (2 * len(TABS)) - 4)
        if pad != self.tab_pad:
            self.pad_tabs(pad)

    def tab_changed(self):
        self.tab = self.settings.tab = TABS[self.tabs.index("current")]

    def show_ultimates(self):
        self.tabs.select(TABS.index("ultimates"))
        self.tree.focus_set()

    def build_menu(self):
        bar = tk.Menu(self, tearoff=False)
        languages = tk.Menu(bar, tearoff=False)
        for code, name in [("", _("As the PC"))] + list(i18n.LANGUAGES.items()):
            languages.add_radiobutton(label=name, value=code, variable=self.language,
                                      command=self.change_language)
        about = tk.Menu(bar, tearoff=False)
        about.add_command(label=_("Releases on GitHub"),
                          command=lambda: webbrowser.open(github.PAGE))
        about.add_command(label=_("Info about GeoUltra Companion"), command=self.about)
        bar.add_cascade(label=_("Language"), menu=languages)
        bar.add_cascade(label=_("Help"), menu=about)
        self.bar = bar
        self.configure(menu=bar)

    def build_list(self, parent):
        box = ttk.Frame(parent, padding=PAD)
        box.columnconfigure(0, weight=1)
        box.rowconfigure(0, weight=1)
        columns = (("name", _("Name"), 130), ("address", _("Address"), 115),
                   ("folder", _("Start folder"), 170), ("machine", _("Computer"), 80),
                   ("model", _("Model"), 200), ("version", _("Version"), 120))
        self.tree = ttk.Treeview(box, columns=[c[0] for c in columns], show="headings",
                                 height=6, selectmode="browse")
        measure = tk.font.nametofont("TkDefaultFont").measure
        for key, title, width in columns:
            self.tree.heading(key, text=title, anchor="w")
            width = max(width, measure(title) + 24)
            self.tree.column(key, width=width, minwidth=60, stretch=key in ("folder", "model"))
        self.tree.grid(row=0, column=0, sticky="nsew")
        scroll = ttk.Scrollbar(box, command=self.tree.yview)
        scroll.grid(row=0, column=1, sticky="ns")
        self.tree.configure(yscrollcommand=scroll.set)
        self.tree.bind("<<TreeviewSelect>>", lambda e: self.chose())
        self.tree.bind("<Double-1>", lambda e: self.tree.identify_row(e.y) and self.edit())
        buttons = ttk.Frame(box)
        buttons.grid(row=1, column=0, columnspan=2, sticky="w", pady=(PAD, 0))
        self.list_buttons = {}
        for i, (key, text, command) in enumerate((
                ("add", _("Add..."), self.add), ("search", _("Search..."), self.search),
                ("edit", _("Edit..."), self.edit), ("remove", _("Remove"), self.remove),
                ("check", _("Check"), self.check))):
            self.list_buttons[key] = ttk.Button(buttons, text=text, command=command)
            self.list_buttons[key].grid(row=0, column=i, padx=(0, PAD))
        self.web_box = ttk.Checkbutton(box, text=_("Web pages for GUlliver"), variable=self.web,
                                       command=self.change_web)
        self.web_box.grid(row=2, column=0, columnspan=2, sticky="w", pady=(PAD, 0))
        self.web_button = ttk.Button(box, text=_("Web search..."), command=lambda: WebSearchBox(self))
        self.web_button.grid(row=2, column=0, columnspan=2, sticky="e", pady=(PAD, 0))
        self.web_info = wrapping(box)
        self.web_info.grid(row=3, column=0, columnspan=2, sticky="ew", padx=(3 * PAD, 0))
        return box

    def build_upgrade(self, parent):
        box = ttk.Frame(parent, padding=PAD)
        box.columnconfigure(1, weight=1)
        ttk.Radiobutton(box, text=_("Newest release on GitHub"), value="github",
                        variable=self.source, command=self.refresh).grid(row=0, column=0, sticky="w")
        self.github_info = wrapping(box)
        self.github_info.grid(row=0, column=1, sticky="ew", padx=PAD)
        self.github_button = ttk.Button(box, text=_("Check for a release"),
                                        command=self.check_github)
        self.github_button.grid(row=0, column=2, sticky="ew")
        self.betas_box = ttk.Checkbutton(box, text=_("Betas too"), variable=self.betas,
                                         command=self.change_betas)
        self.betas_box.grid(row=1, column=0, sticky="w", padx=(3 * PAD, 0))
        ttk.Radiobutton(box, text=_("Release archive on this PC"), value="file",
                        variable=self.source, command=self.refresh).grid(row=2, column=0, sticky="w")
        self.file_info = wrapping(box)
        self.file_info.grid(row=2, column=1, sticky="ew", padx=PAD)
        self.file_button = ttk.Button(box, text=_("Choose..."), command=self.choose_file)
        self.file_button.grid(row=2, column=2, sticky="ew")
        ttk.Separator(box).grid(row=3, columnspan=3, sticky="ew", pady=PAD)
        for row, (text, variable) in enumerate((
                (_("Copy the manuals (PDF) to the start folder"), self.manuals),
                (_("Copy the sample documents to the start folder"), self.samples),
                (_("First copy the GEOULTRA folder to this PC, into:"), self.pc_copy)), 4):
            ttk.Checkbutton(box, text=text, variable=variable, command=self.refresh).grid(
                row=row, column=0, columnspan=2, sticky="w")
        self.pc_button = ttk.Button(box, text=_("Choose..."), command=self.choose_pc_folder)
        self.pc_button.grid(row=6, column=2, sticky="ew")
        self.pc_info = wrapping(box)
        self.pc_info.grid(row=7, column=0, columnspan=3, sticky="ew", padx=(3 * PAD, 0))
        last = ttk.Frame(box)
        last.grid(row=8, column=0, columnspan=3, sticky="ew", pady=(PAD, 0))
        last.columnconfigure(0, weight=1)
        self.target = wrapping(last)
        self.target.grid(row=0, column=0, sticky="ew")
        self.start_button = ttk.Button(last, text=_("Upgrade..."), command=self.start)
        self.start_button.grid(row=0, column=1, padx=(PAD, 0))
        return box

    def build_prints(self, parent):
        box = ttk.Frame(parent, padding=PAD)
        box.columnconfigure(0, weight=1)
        box.rowconfigure(1, weight=1)
        self.print_info = wrapping(box)
        self.print_info.grid(row=0, column=0, columnspan=2, sticky="ew", pady=(0, PAD))
        columns = (("name", _("Name"), 260), ("date", _("Date on the Ultimate"), 130),
                   ("size", _("Size"), 70), ("status", _("State"), 260))
        self.print_list = ttk.Treeview(box, columns=[c[0] for c in columns], show="headings",
                                       height=6, selectmode="extended")
        measure = tk.font.nametofont("TkDefaultFont").measure
        for key, title, width in columns:
            self.print_list.heading(key, text=title, anchor="w")
            self.print_list.column(key, width=max(width, measure(title) + 24), minwidth=60,
                                   stretch=key in ("name", "status"))
        self.print_list.grid(row=1, column=0, sticky="nsew")
        scroll = ttk.Scrollbar(box, command=self.print_list.yview)
        scroll.grid(row=1, column=1, sticky="ns")
        self.print_list.configure(yscrollcommand=scroll.set)
        self.print_list.bind("<<TreeviewSelect>>", lambda e: self.refresh())
        self.print_list.bind("<Double-1>", lambda e: (self.print_list.identify_row(e.y)
                                                      and self.open_print()))
        buttons = ttk.Frame(box)
        buttons.grid(row=2, column=0, columnspan=2, sticky="w", pady=(PAD, 0))
        self.print_buttons = {}
        for row, column, key, text, command in (
                (0, 0, "fetch", _("Fetch"), self.fetch_prints),
                (0, 1, "open", _("Open"), self.open_print),
                (0, 2, "print", _("Print..."), self.print_print),
                (0, 3, "convert", _("Make PDF"), self.convert_prints),
                (1, 0, "all", _("Select all"), self.select_all),
                (1, 1, "delete", _("Delete..."), self.delete_print),
                (1, 2, "delete_all", _("Delete all..."), self.delete_all),
                (1, 3, "disk", _("From a disk image..."), self.open_disk)):
            self.print_buttons[key] = ttk.Button(buttons, text=text, command=command)
            self.print_buttons[key].grid(row=row, column=column, sticky="ew", padx=(0, PAD),
                                         pady=(0, PAD // 2))
        self.watch_box = ttk.Checkbutton(buttons, text=_("Watch for new prints"),
                                         variable=self.watch, command=self.change_watch)
        self.watch_box.grid(row=0, column=4, sticky="w", padx=(PAD, 0))
        for row, (text, variable) in enumerate((
                (_("While watching, open a new print at once"), self.open_new),
                (_("While watching, print a new print at once"), self.print_new)), 3):
            ttk.Checkbutton(box, text=text, variable=variable, command=self.change_auto).grid(
                row=row, column=0, columnspan=2, sticky="w", pady=(PAD if row == 3 else 0, 0))
        last = ttk.Frame(box)
        last.grid(row=5, column=0, columnspan=2, sticky="ew", pady=(PAD, 0))
        last.columnconfigure(0, weight=1)
        self.folder_info = wrapping(last)
        self.folder_info.grid(row=0, column=0, sticky="ew")
        self.folder_button = ttk.Button(last, text=_("Choose..."), command=self.choose_print_folder)
        self.folder_button.grid(row=0, column=1, padx=(PAD, 0))
        self.print_rows = self.shown_print = None
        return box

    def build_progress(self, parent):
        box = ttk.Frame(parent)
        box.columnconfigure(0, weight=1)
        self.bar_value = ttk.Progressbar(box, maximum=1000)
        self.bar_value.grid(row=0, column=0, sticky="ew")
        self.stop_button = ttk.Button(box, text=_("Stop"), command=self.stop)
        self.stop_button.grid(row=0, column=1, padx=(PAD, 0))
        return box

    def build_log(self, parent):
        """The last message in one line; all of them on request."""
        old = getattr(self, "log_lines", [])
        box = ttk.Frame(parent)
        box.columnconfigure(0, weight=1)
        box.rowconfigure(1, weight=1)
        self.parent_of_log = parent
        self.last_line = wrapping(box)
        self.said_for = None                # the Ultimate chosen when that line was written
        self.last_line.grid(row=0, column=0, sticky="ew")
        self.log_button = ttk.Button(box, command=self.toggle_log)
        self.log_button.grid(row=0, column=1, sticky="ne", padx=(PAD, 0))
        self.log_frame = ttk.Frame(box)
        self.log_frame.grid(row=1, column=0, columnspan=2, sticky="nsew", pady=(PAD, 0))
        self.log_frame.columnconfigure(0, weight=1)
        self.log_frame.rowconfigure(0, weight=1)
        self.log = tk.Text(self.log_frame, height=8, width=40, wrap="word", state="disabled",
                           font="TkDefaultFont", relief="flat")
        self.log.grid(row=0, column=0, sticky="nsew")
        scroll = ttk.Scrollbar(self.log_frame, command=self.log.yview)
        scroll.grid(row=0, column=1, sticky="ns")
        self.log.configure(yscrollcommand=scroll.set)
        self.log_lines = []
        self.place_log()
        for line in old:
            self.say(line)
        return box

    def place_log(self):
        if self.show_log:
            self.log_frame.grid()
            self.last_line.grid_remove()
            self.log_button["text"] = _("Hide messages")
        else:
            self.log_frame.grid_remove()
            self.last_line.grid()
            self.log_button["text"] = _("All messages")
        self.parent_of_log.rowconfigure(3, weight=1 if self.show_log else 0)

    def toggle_log(self):
        """The window grows by the messages, and shrinks again."""
        self.update_idletasks()
        width, height = self.winfo_width(), self.winfo_height()
        self.show_log = not self.show_log
        self.place_log()
        self.update_idletasks()
        more = self.log_frame.winfo_reqheight() + PAD
        self.smallest()
        self.geometry("%dx%d" % (width, height + more if self.show_log else height - more))
        self.log.see("end")

    # --- what is shown -----------------------------------------------------

    # --- the gateway for GUlliver (webgate.py) -------------------------------

    def change_web(self):
        """The switch: the gateway on, and its address told to the chosen Ultimate; or off."""
        if self.web.get() and not self.gate:
            try:
                self.gate = webgate.Gate(self.ports["web"] if self.ports else webgate.PORT,
                                         language=self.settings.language or i18n.system_language(),
                                         web=self.settings.web_search)
            except OSError as e:
                self.web.set(False)
                self.show_error(_("The gateway for web pages could not be started: {reason}")
                                .format(reason=e.strerror or e))
        elif not self.web.get():
            self.stop_web()
        self.web_told, self.web_error = None, ""
        self.settings.web = self.web.get()
        self.save()
        if self.gate and not self.web_timer:
            self.web_tick()
        self.refresh()

    def stop_web(self):
        if self.web_timer:
            self.after_cancel(self.web_timer)
            self.web_timer = None
        gate, self.gate = self.gate, None
        if gate:
            gate.stop()

    def web_tick(self):
        """Is the address on the chosen Ultimate this PC's own of now? In the background;
        it does not make the window busy."""
        self.web_timer = None
        if not self.gate:
            return
        u = self.chosen()
        if not u or self.job or self.watcher or self.teller:
            self.web_timer = self.after(1000, self.web_tick)
            return
        address, told, port = u["address"], self.web_told, self.gate.port

        def work(_job):
            try:
                own = "%s:%d" % (webgate.own_address(address), port)
            except OSError as e:
                raise NotReachable(_("The connection to the Ultimate at {address} broke or could "
                                     "not be made.").format(address=address)) from e
            if told != (address, own):
                with self.stick(address) as stick:
                    webgate.tell(stick, own)
            return address, own
        self.teller = Job(work)
        self.teller.start()
        self.after(50, self.web_poll)

    def web_poll(self):
        try:
            what, value = self.teller.events.get_nowait()
        except queue.Empty:
            self.after(50, self.web_poll)
            return
        self.teller = None
        if not self.gate:
            return
        if what == "done":
            self.web_told, self.web_error = value, ""
        else:                           # (an Ultimate that is off: tried again)
            self.web_told, self.web_error = None, str(value)
        self.web_timer = self.after(WEB_MS, self.web_tick)
        self.refresh()

    def web_text(self, u):
        if not self.gate:
            return _("While this is on, GUlliver, GeoUltra's web browser, gets its https pages and "
                     "searches through this PC. It finds the address by itself.")
        if not u:
            return _("Add an Ultimate first: by its address, or with Search.")
        if self.web_told and self.web_told[0] == u["address"]:
            return _("On: {name} has this PC's address, {address}.").format(name=u["name"], address=self.web_told[1]) + (
                "" if self.gate.asked else " " + _(
                    "Nothing has asked for a page yet. If GUlliver says that the gateway does not answer, allow "
                    "GeoUltra Companion for private networks in this PC's firewall."))
        return _("On, but {name} does not have this PC's address yet.").format(name=u["name"]) + (
            " " + self.web_error if self.web_error else "")

    def fill_list(self, select=None):
        chosen = select if select is not None else self.chosen_index()
        if chosen is None:              # (at the start: the one of last time)
            chosen = next((i for i, u in enumerate(self.settings.ultimates)
                           if [u["address"], u["folder"]] == self.settings.chosen), None)
        self.tree.delete(*self.tree.get_children())
        for i, u in enumerate(self.settings.ultimates):
            model, version = self.status.get((u["address"], u["folder"]),
                                             (_("not checked"), ""))
            self.tree.insert("", "end", str(i), values=(
                u["name"], u["address"], u["folder"], u["machine"], model, version))
        count = len(self.settings.ultimates)
        if count:
            self.tree.selection_set(str(min(chosen or 0, count - 1)))
            self.tree.see(str(min(chosen or 0, count - 1)))
        self.refresh()

    def chose(self):
        """An Ultimate chosen in the list: kept for the next start."""
        u = self.chosen()
        if u:
            self.settings.chosen = [u["address"], u["folder"]]
        self.refresh()

    def chosen_index(self):
        chosen = self.tree.selection()
        return int(chosen[0]) if chosen else None

    def chosen(self):
        i = self.chosen_index()
        return self.settings.ultimates[i] if i is not None else None

    def refresh(self):
        """Texts and buttons after any change."""
        if not hasattr(self, "log"):
            return                      # (still being built)
        busy, u = self.job is not None, self.chosen()

        def enable(widget, on):
            widget.state(["!disabled" if on and not busy else "disabled"])
        self.chosen_line["text"] = self.chosen_text(u)
        if not busy and self.said_for != (u or {}).get("address"):
            self.last_line["text"] = ""     # (it was about another Ultimate; the log keeps it)
            self.said_for = (u or {}).get("address")
        self.web_info["text"] = self.web_text(u)
        if self.gate and self.web_timer and u and self.web_told and self.web_told[0] != u["address"]:
            self.web_told = None        # (another one was chosen: told soon)
            self.after_cancel(self.web_timer)
            self.web_timer = self.after(1000, self.web_tick)
        if busy:
            self.progress_box.grid()
        else:
            self.progress_box.grid_remove()
        enable(self.list_buttons["add"], True)
        enable(self.list_buttons["search"], True)
        for key in ("edit", "remove", "check"):
            enable(self.list_buttons[key], u)
        from_github = self.source.get() == "github"
        enable(self.github_button, from_github)
        enable(self.betas_box, from_github)
        enable(self.file_button, not from_github)
        enable(self.pc_button, self.pc_copy.get())
        if self.found:
            self.github_info["text"] = (
                _("version {version} (beta) of {date}") if self.found.beta
                else _("version {version} of {date}")).format(version=self.found.version,
                                                              date=self.found.date)
        else:
            self.github_info["text"] = _("not checked")
        self.file_info["text"] = (_("version {version}").format(version=self.release.version)
                                  if self.release else _("none chosen"))
        self.pc_info["text"] = (self.settings.pc_folder or _("no folder chosen")
                                ) if self.pc_copy.get() else ""
        new = self.found if from_github else self.release
        if not u:
            text = _("Add an Ultimate first: by its address, or with Search.")
        elif not new:
            text = _("Choose the new version above.")
        else:
            text = _("{name} ({address}), {folder}: version {version}").format(
                name=u["name"], address=u["address"], folder=u["folder"], version=new.version)
        self.target["text"] = text
        enable(self.start_button, u and new)
        self.stop_button.state(["!disabled" if busy and not self.job.stop.is_set() else "disabled"])
        self.bar.entryconfigure(0, state="disabled" if busy else "normal")
        self.fill_prints()
        enable(self.print_buttons["fetch"], u)
        records = self.chosen_prints()
        record = records[0] if len(records) == 1 else None
        here = bool(record) and any(p and os.path.isfile(p)
                                    for p in (record["pdf"], record["local"]))
        enable(self.print_buttons["open"], here)
        enable(self.print_buttons["print"], here)
        enable(self.print_buttons["disk"], True)
        enable(self.print_buttons["convert"], any(map(prints.can_convert, records)))
        listed = self.prints.listed(u["address"]) if u else []
        enable(self.print_buttons["all"], listed)
        enable(self.print_buttons["delete"], any(not r["gone"] for r in records))
        enable(self.print_buttons["delete_all"], any(not r["gone"] for r in listed))
        self.pointer_tab.refresh()
        self.disk_tab.refresh()
        self.watch_box.state(["!disabled" if u or self.watch.get() else "disabled"])
        self.folder_button.state(["!disabled" if not busy else "disabled"])
        self.print_info["text"] = (
            _("The files in the print folder on {name} ({address}). They stay there until you "
              "delete them.").format(name=u["name"], address=u["address"]) if u else
            _("Add an Ultimate first: by its address, or with Search."))
        self.folder_info["text"] = _("Saved on this PC in: {folder}").format(
            folder=self.print_folder())

    def chosen_text(self, u):
        """The line at the top: the chosen Ultimate and its GeoUltra."""
        if not u:
            return _("No Ultimate chosen. Add one on the Ultimates tab.")
        model, version = self.status.get((u["address"], u["folder"]), ("", None))
        if version == _("unknown"):
            text = _("{name} ({address}): GeoUltra version unknown")
        elif version:
            text = _("{name} ({address}): GeoUltra {version}")
        elif version == "":
            text = _("{name} ({address}): no answer")
        elif u["installed"]:            # (not looked yet: what was put there)
            text = _("{name} ({address}): GeoUltra {version}, installed by the Companion")
            version = u["installed"]["version"]
        else:
            text = _("{name} ({address}): GeoUltra version not checked")
        return text.format(name=u["name"], address=u["address"], version=version)

    # --- the prints --------------------------------------------------------

    def print_folder(self):
        return self.settings.print_folder or prints.default_folder()

    def chosen_prints(self):
        """The records of the chosen lines (a file not fetched yet has none)."""
        u, chosen = self.chosen(), set(self.print_list.selection())
        if not u or not chosen:
            return []
        return [r for r in self.prints.listed(u["address"]) if r["key"] in chosen]

    def chosen_print(self):
        """The record when exactly one line is chosen."""
        records = self.chosen_prints()
        return records[0] if len(records) == 1 else None

    def select_all(self):
        self.print_list.selection_set(self.print_list.get_children())
        self.refresh()

    def select_all_key(self, _event):
        if self.tab == "prints" and not self.job:
            self.select_all()
            return "break"

    def print_state(self, r):
        if not any(p and os.path.isfile(p) for p in (r["pdf"], r["local"])):
            text = _("no longer on this PC")
        elif r["note"] == "no_pdf":
            text = _("fetched as PostScript, no PDF")
        elif r["note"] == "no_end":
            text = _("fetched, perhaps not whole")
        else:
            text = _("fetched")
        return _("{state}; no longer on the Ultimate").format(state=text) if r["gone"] else text

    def fill_prints(self):
        """The list of the chosen Ultimate's prints; changed only when its
        lines change, so that the choice and the scrolling stay."""
        u = self.chosen()
        rows = []
        if u:
            why = {prints.WRITING: _("being written"),
                   prints.COLOUR: _("colours still being added"),
                   prints.UNFINISHED: _("not finished")}
            waiting = self.waiting.get(u["address"], {})
            rows += [("wait:" + name, (name, "", "", why[w]))
                     for name, w in sorted(waiting.items())]
            for r in self.prints.listed(u["address"]):
                when = r["modify"]
                if len(when) >= 12 and when[:12].isdigit():
                    when = "%s-%s-%s %s:%s" % (when[:4], when[4:6], when[6:8], when[8:10],
                                               when[10:12])
                rows.append((r["key"], (r["name"], when,
                                        _("{n} KB").format(n=(r["size"] + 1023) // 1024),
                                        self.print_state(r))))
        if rows == self.print_rows:
            return
        chosen = self.print_list.selection()
        self.print_list.delete(*self.print_list.get_children())
        for key, values in rows:
            if not self.print_list.exists(key):
                self.print_list.insert("", "end", key, values=values)
        self.print_list.selection_set([k for k in chosen if self.print_list.exists(k)])
        self.print_rows = rows

    def got_prints(self, address, look, auto):
        """What a look brought: the messages, the list; AUTO: the new ones
        that are to be opened or printed at once."""
        self.waiting[address] = look.waiting
        for text in look.messages:
            self.say(text)
        for r in look.new:
            self.say(_("New print: {name}, saved as {file}").format(
                name=r["name"], file=r["pdf"] or r["local"]))
        self.refresh()
        # (the newest is chosen, but several chosen by the user stay)
        if look.new and len(self.print_list.selection()) < 2:
            key = look.new[-1]["key"]
            if self.print_list.exists(key):
                self.print_list.selection_set(key)
                self.print_list.see(key)
                self.shown_print = key          # (chosen here, not by the user)
        for r in auto:
            for wanted, action in ((self.open_new.get(), prints.open_file),
                                   (self.print_new.get(), prints.print_file)):
                if wanted:
                    try:
                        action(prints.shown_file(r))
                    except (CompanionError, OSError) as e:
                        self.say(str(e))

    def fetch_prints(self):
        u, folder = self.chosen(), self.print_folder()
        if not u or self.job:
            return
        address = u["address"]
        # with lines chosen, only those come back when their copy is gone (not
        # when the only one is the newest, which got_prints chose)
        again = {r["key"] for r in self.chosen_prints()}
        if not again or again == {self.shown_print}:
            again = True

        def work(job):
            def step(done, total):
                if job.cancelled():
                    raise Cancelled(_("Stopped."))
                job.progress(done, total)
            with self.stick(address) as stick:
                return prints.fetch(self.prints, stick, address, folder, again=again, step=step,
                                    cancelled=job.cancelled)

        def done(look):
            self.got_prints(address, look, [])
            if not look.new and not look.waiting:
                self.say(_("{name}: no new prints.").format(name=u["name"]))
        self.run_job(work, done, address)

    def change_watch(self):
        """The switch: a look now and then every few seconds, or no more."""
        if self.watch_timer:
            self.after_cancel(self.watch_timer)
            self.watch_timer = None
        self.watch_start, self.watch_said = {}, ""
        if self.watch.get():
            self.watch_tick()
        else:
            if self.watcher:
                self.watcher.stop.set()
            self.waiting.clear()
        self.refresh()

    def watch_tick(self):
        """One look in the background; it does not make the window busy."""
        self.watch_timer = None
        if not self.watch.get():
            return
        u = self.chosen()
        if not u or self.job or self.watcher:
            self.watch_timer = self.after(WATCH_MS, self.watch_tick)
            return
        address, folder = u["address"], self.print_folder()

        def work(job):
            def step(_done, _total):
                if job.cancelled():
                    raise Cancelled(_("Stopped."))
            with self.stick(address) as stick:
                return self.prints.look(stick, address, folder, step=step)
        self.watcher = Job(work)
        self.watcher.start()
        self.after(50, lambda: self.watch_poll(address))

    def watch_poll(self, address):
        try:
            what, value = self.watcher.events.get_nowait()
        except queue.Empty:
            self.after(50, lambda: self.watch_poll(address))
            return
        self.watcher = None
        if not self.watch.get():
            self.refresh()
            return
        try:
            if what == "done":
                self.watch_said = ""
                # (what was there when watching began is not opened or printed)
                first = self.watch_start.setdefault(address, value.present)
                self.got_prints(address, value,
                                [r for r in value.new
                                 if (r["key"], r["size"], r["modify"]) not in first])
            elif isinstance(value, NeedPassword):
                self.watch.set(False)
                password = self.ask_password(address)
                if password:
                    self.passwords[address] = password.strip()
                    self.watch.set(True)
                self.change_watch()
                return
            elif str(value) != self.watch_said:     # (said once, then tried again)
                self.watch_said = str(value)
                self.say(str(value))
        finally:
            if self.watch.get() and not self.watch_timer:
                self.watch_timer = self.after(WATCH_MS, self.watch_tick)

    def open_print(self):
        self.use_print(prints.open_file)

    def print_print(self):
        record = self.chosen_print()
        if record and self.ask(_("Print {name} on this PC's default printer?")
                               .format(name=record["name"])):
            self.use_print(prints.print_file)

    def use_print(self, action):
        record = self.chosen_print()
        if not record:
            return
        try:
            action(prints.shown_file(record))
        except (CompanionError, OSError) as e:
            self.say(str(e))
            self.show_error(str(e))

    def convert_prints(self):
        keys = [r["key"] for r in self.chosen_prints() if prints.can_convert(r)]
        u = self.chosen()
        if not keys or self.job:
            return
        address = u["address"]

        def work(job):
            return self.prints.convert(address, keys, job.progress, job.cancelled)

        def done(result):
            made, messages = result
            for text in messages:
                self.say(text)
            self.say(ngettext("{n} PDF made.", "{n} PDFs made.", made).format(n=made))
            self.refresh()
        self.run_job(work, done, address)

    def open_disk(self):
        file = filedialog.askopenfilename(
            parent=self, title=_("A disk image with geoWrite documents or geoPaint pictures"),
            filetypes=[(_("Disk images"), "*.d64 *.d71 *.d81 *.dnp *.D64 *.D71 *.D81 *.DNP"),
                       (_("All files"), "*")])
        if file:
            self.load_disk(file)

    def load_disk(self, file):
        def done(disk):
            if disk.documents:
                DiskBox(self, disk)
            else:
                self.show_info(_("{file}: no geoWrite documents and no geoPaint pictures.")
                               .format(file=os.path.basename(file)) + (" " + unread(disk)).rstrip())
        self.run_job(lambda job: documents.Disk(file), done)

    def delete_print(self):
        self.delete_prints(self.chosen_prints(), everything=False)

    def delete_all(self):
        u = self.chosen()
        if u:
            self.delete_prints(self.prints.listed(u["address"]), everything=True)

    def delete_prints(self, records, everything):
        """One question, then each file by itself: one that fails is reported,
        the others are still deleted."""
        u = self.chosen()
        records = [r for r in records if not r["gone"]]
        if not records or self.job:
            return
        question = ngettext(
            "Delete {n} file from the print folder on {ultimate}? The copy on this PC stays.",
            "Delete {n} files from the print folder on {ultimate}? The copies on this PC stay.",
            len(records)).format(n=len(records), ultimate=u["name"])
        question += "\n\n" + names_list([r["name"] for r in records])
        if everything:
            question += "\n\n" + _("Files that are not fetched yet are not deleted.")
        if not self.ask(question):
            return
        address, keys = u["address"], [r["key"] for r in records]
        report = prints.Deleted()       # (kept: the job runs again after a password)

        def work(job):
            self.prints.delete_many(lambda: self.stick(address), address, keys, report,
                                    job.progress, job.cancelled)
            return report

        def done(result):
            self.refresh()
            lines = [ngettext("{n} file deleted from the Ultimate.",
                              "{n} files deleted from the Ultimate.",
                              len(result.deleted)).format(n=len(result.deleted))]
            if result.failed:
                lines.append(_("Not deleted:") + "\n" + names_list(
                    ["%s: %s" % failure for failure in result.failed]))
            if result.left:
                lines.append(_("Not tried:") + "\n" + names_list(result.left))
            for line in lines:
                self.say(line)
            if result.failed or result.left:
                self.show_error("\n\n".join(lines))
        self.run_job(work, done, address)

    def change_auto(self):
        self.settings.open_new = self.open_new.get()
        self.settings.print_new = self.print_new.get()
        self.save()

    def choose_print_folder(self):
        folder = filedialog.askdirectory(parent=self, mustexist=True,
                                         initialdir=self.print_folder()
                                         if os.path.isdir(self.print_folder()) else None)
        if folder:
            self.settings.print_folder = folder
            self.save()
            self.refresh()

    def say(self, text):
        self.log_lines.append(text)
        self.log.configure(state="normal")
        self.log.insert("end", text + "\n")
        self.log.configure(state="disabled")
        self.log.see("end")
        self.last_line["text"] = shortened(text)
        self.said_for = (self.chosen() or {}).get("address")

    def front(self):
        """The dialogue that is open, else the window."""
        boxes = [w for w in self.winfo_children() if isinstance(w, Box) and w.winfo_viewable()]
        return boxes[-1] if boxes else self

    @contextlib.contextmanager
    def over_front(self):
        """The parent for a box of the system: over an open dialogue it must
        belong to that one, or it can open behind it, and its end leaves the
        dialogue without its grab and the keyboard."""
        parent = self.front()
        try:
            focus = self.focus_get()
        except KeyError:                # (in a list that tkinter does not know)
            focus = None
        try:
            yield parent
        finally:
            if parent is not self and parent.winfo_exists():
                parent.grab_set()
                if not (focus and focus.winfo_exists() and focus.winfo_toplevel() is parent):
                    focus = parent
                focus.focus_set()

    # (the boxes: methods, so that a test can answer them)
    def show_error(self, text):
        with self.over_front() as parent:
            messagebox.showerror("GeoUltra Companion", text, parent=parent)

    def show_info(self, text):
        with self.over_front() as parent:
            messagebox.showinfo("GeoUltra Companion", text, parent=parent)

    def ask(self, text):
        with self.over_front() as parent:
            return messagebox.askyesno("GeoUltra Companion", text, icon="warning",
                                       default="no", parent=parent)

    def ask_password(self, address):
        with self.over_front() as parent:
            return simpledialog.askstring(
                _("Network password"),
                _("The Ultimate at {address} has a network password. It is kept until the "
                  "Companion ends and never saved. The Ultimate's connections are not encrypted: "
                  "the password goes over the local network as plain text.")
                .format(address=address), show="*", parent=parent)

    def report_callback_exception(self, kind, error, trace):
        """A fault in a click or a timer: tkinter only prints it, where
        nobody may look; shown in a box, one at a time."""
        super().report_callback_exception(kind, error, trace)
        if not self.faulted:
            self.faulted = True
            try:
                self.show_error(fault(error))
            finally:
                self.faulted = False

    # --- jobs --------------------------------------------------------------

    def run_job(self, work, done, address=None, failed=None, progress=None):
        """WORK(job) in the background, then DONE(its result) here. When the
        Ultimate at ADDRESS wants a password it is asked for and WORK runs
        again."""
        self.job = Job(work)
        self.bar_value["value"] = 0
        self.refresh()
        self.job.start()

        def end():
            self.job = None
            self.bar_value["value"] = 0
            self.refresh()

        def handle(what, value):
            if what == "say":
                self.say(value)
                self.bar_value["value"] = 0
            elif what == "progress":
                self.bar_value["value"] = 1000 * value[0] // max(value[1], 1)
                if progress:
                    progress(*value)
            else:
                answer = False
                try:
                    answer = self.ask(value[0])
                finally:                # (the job waits for it)
                    value[1].put(answer)

        def poll():
            job = self.job
            while True:
                try:
                    what, value = job.events.get_nowait()
                except queue.Empty:
                    self.after(50, poll)
                    return
                if what in ("say", "progress", "ask"):
                    try:                # (a fault here must not end the polling)
                        handle(what, value)
                    except Exception:
                        self.report_callback_exception(*sys.exc_info())
                elif what == "done":
                    end()
                    done(value)
                    return
                else:
                    end()
                    if isinstance(value, NeedPassword) and address:
                        password = self.ask_password(address)
                        if password:
                            self.passwords[address] = password.strip()
                            self.run_job(work, done, address, failed, progress)
                            return
                    self.say(str(value))
                    if failed:
                        failed(value)
                    elif not isinstance(value, Cancelled):
                        self.show_error(str(value))
                    return
        self.after(50, poll)

    def stop(self):
        if self.job:
            self.job.stop.set()
            self.refresh()

    def leave(self):
        if self.job:
            self.show_info(_("The Companion is still working. Use Stop first; the last step of an "
                             "upgrade is always finished."))
            return
        if not self.pointer_tab.may_leave():
            return
        self.save()
        self.watch.set(False)
        if self.watch_timer:
            self.after_cancel(self.watch_timer)
        if self.watcher:
            self.watcher.stop.set()
        self.stop_web()
        self.destroy()

    def save(self):
        try:
            self.settings.save()
        except OSError as e:
            self.show_error(_("The settings could not be saved: {reason}")
                            .format(reason=e.strerror or e))

    def rest(self, address):
        return ultimate.Rest(address, password=self.passwords.get(address, ""),
                             **({"port": self.ports["http"]} if self.ports else {}))

    def stick(self, address, folder="/"):
        return ultimate.Stick(address, folder, password=self.passwords.get(address, ""),
                              **({"port": self.ports["ftp"]} if self.ports else {}))

    # --- the menu ----------------------------------------------------------

    def change_language(self):
        self.settings.language = self.language.get()
        i18n.use(self.settings.language)
        self.save()
        self.build()

    def about(self):
        InfoBox(self)

    # --- the list of Ultimates ---------------------------------------------

    def add(self, address="", name=""):
        UltimateBox(self, None, {"name": name, "address": address, "folder": "",
                                 "machine": "C64", "installed": None})

    def edit(self):
        if self.chosen() and not self.job:
            UltimateBox(self, self.chosen_index(), self.chosen())

    def keep(self, index, entry):
        """An entry from UltimateBox into the list, then checked."""
        if index is None:
            self.settings.ultimates.append(entry)
            index = len(self.settings.ultimates) - 1
        else:
            self.settings.ultimates[index] = entry
        self.save()
        self.fill_list(index)
        self.check()

    def remove(self):
        i, u = self.chosen_index(), self.chosen()
        if self.ask(_("Remove {name} from the list? Nothing changes on the Ultimate.")
                    .format(name=u["name"])):
            del self.settings.ultimates[i]
            self.save()
            self.fill_list()

    def search(self):
        SearchBox(self)

    def check(self):
        """The chosen Ultimate: model, the version of the cartridge in the
        start folder and the one GeoUltra last started."""
        u = self.chosen()

        def work(job):
            info = self.rest(u["address"]).info()
            with self.stick(u["address"], u["folder"]) as stick:
                cartridge, name = b"", ""
                here = stick.listing(u["folder"]) if stick.is_folder(u["folder"]) else {}
                for name in (archive.CRT, archive.CRT128):      # (the C64's first)
                    entry = here.get(name)
                    there = entry is not None and not entry.is_folder
                    if there:
                        if entry.size <= archive.MAX_SIZE[name]:
                            cartridge = stick.read(u["folder"], entry.name, archive.MAX_SIZE[name])
                        break
                home, started = ultimate.home_and_version(
                    stick, "GEOULTRA128" if there and name == archive.CRT128 else "GEOULTRA")
            installed = archive.crt_version(cartridge)
            ours = u["installed"]       # (knows the "-beta5" too)
            if ours and cartridge and ours["sha256"] == upgrade.sha256(cartridge):
                installed = ours["version"]
            return info, there, installed, home, started

        def show(model, version):
            self.status[(u["address"], u["folder"])] = (model, version)
            self.fill_list()

        def done(result):
            info, there, installed, home, started = result
            show(info.model, installed or started or _("unknown"))
            if not there:
                self.say(_("{name}: {model}, but no geoultra64.crt or geoultra128.crt in {folder}. Edit the entry to "
                           "choose the start folder.").format(name=u["name"], model=info.model,
                                                              folder=u["folder"]))
                return
            self.say(_("{name}: {model}, GeoUltra in {folder}, installed version: {version}")
                     .format(name=u["name"], model=info.model, folder=u["folder"],
                             version=installed or _("unknown")))
            if home:
                self.say(_("Last started version: {version}, as noted in {folder}.")
                         .format(version=started or _("unknown"), folder=home))
        self.run_job(work, done, u["address"], failed=lambda e: show(_("no answer"), ""))

    # --- the new version ---------------------------------------------------

    def change_betas(self):
        self.settings.betas = self.betas.get()
        self.found = None
        self.refresh()

    def check_github(self):
        betas = self.betas.get()

        def done(found):
            self.found = found
            if not found:
                text = (_("There is no release for the Companion on GitHub yet.") if betas else
                        _("There is no finished release on GitHub yet, only betas. Tick \"Betas "
                          "too\" to use the newest beta."))
                self.say(text)
                self.show_info(text)
            self.refresh()
        self.run_job(lambda job: github.newest(betas), done)

    def choose_file(self):
        file = filedialog.askopenfilename(
            parent=self, title=_("Release archive (geoultra-<version>-crt.zip)"),
            filetypes=[(_("Zip archives"), "*.zip"), (_("All files"), "*")])
        if file:
            self.load_file(file)

    def load_file(self, file):
        try:
            self.release = archive.load(file)
        except CompanionError as e:
            self.release = None
            self.say(str(e))
            self.show_error(str(e))
        else:
            self.say(_("{file}: GeoUltra {version}, {count}").format(
                file=os.path.basename(file), version=self.release.version,
                count=ngettext("{n} file to use", "{n} files to use", len(self.release.files))
                .format(n=len(self.release.files))))
            if self.release.c128:
                self.say(_("The archive also has GeoUltra for the C128; the Companion cannot "
                           "install that yet."))
        self.refresh()

    def choose_pc_folder(self):
        folder = filedialog.askdirectory(parent=self, mustexist=True,
                                         initialdir=self.settings.pc_folder or None)
        if folder:
            self.settings.pc_folder = folder
            self.save()
            self.refresh()

    # --- the upgrade -------------------------------------------------------

    def start(self):
        u, from_github = self.chosen(), self.source.get() == "github"
        new = self.found if from_github else self.release
        pc_folder = ""
        if self.pc_copy.get():
            pc_folder = self.settings.pc_folder
            if not os.path.isdir(pc_folder):
                self.show_error(_("Choose the folder on this PC for the copy of GEOULTRA first."))
                return
        old = self.status.get((u["address"], u["folder"]), ("", ""))[1]
        old_key, new_key = archive.version_key(old), archive.version_key(new.version)
        question = _("Install GeoUltra {version} on {name} ({address}) in {folder}?\n\n"
                     "The old geoultra64.crt and geoultra64.cfg stay there under the old version's "
                     "name. The files in GEOULTRA (settings, disk images, fonts, prints) stay as "
                     "they are.").format(version=new.version, name=u["name"],
                                         address=u["address"], folder=u["folder"])
        if old_key and new_key < old_key:
            question += "\n\n" + _("Note: {version} is older than the version there ({old}).").format(
                version=new.version, old=old)
        if not self.ask(question):
            return
        manuals, samples = self.manuals.get(), self.samples.get()

        def work(job):
            release = self.release
            if from_github:
                job.say(_("Downloading GeoUltra {version} from GitHub")
                        .format(version=new.version))

                def step(n):
                    if job.cancelled():
                        raise Cancelled(_("Stopped. Nothing was changed on the stick."))
                    job.progress(n, new.size)
                release = github.download(new, step)
            return upgrade.Upgrade(u, release, job, self.passwords.get(u["address"], ""),
                                   manuals, samples, pc_folder, self.ports).run()

        self.say(_("Upgrade of {name} to {version}").format(name=u["name"], version=new.version))
        self.run_job(work, lambda result: self.finished(u, new.version, result), u["address"])

    def finished(self, u, version, result):
        u["installed"] = {"version": version, "sha256": result.sha256}
        self.save()
        key = (u["address"], u["folder"])
        if key in self.status:          # (the list shows what is there now)
            self.status[key] = (self.status[key][0], version)
            self.fill_list()
        lines = []
        if result.pc_copy:
            lines.append(_("The GEOULTRA folder is copied to {folder}.")
                         .format(folder=result.pc_copy))
        if not result.changed:
            lines.append(_("GeoUltra {version} was already on {name}; nothing was changed on the "
                           "stick.").format(version=version, name=u["name"]))
        else:
            lines.append(_("GeoUltra {version} is on {name}, in {folder}.").format(
                version=version, name=u["name"], folder=u["folder"]))
            if result.kept:
                lines.append(_("Kept from before: {files}").format(files=", ".join(result.kept)))
            lines.append(_(
                "Start geoultra64.crt in the Ultimate's file browser. The first start after an "
                "upgrade says once that GeoUltra was updated. A session hibernated by the old "
                "version cannot be resumed; it is kept as HIBERNAT.OLD. If GeoUltra does not start "
                "normally, hold CTRL while it starts: a safe start with the defaults."))
        for line in lines:
            self.say(line)
        self.show_info("\n\n".join(lines))


class Box(tk.Toplevel):
    """A dialogue over the window."""

    def __init__(self, app, title):
        super().__init__(app)
        self.app = app
        self.title(title)
        self.transient(app)
        self.body = ttk.Frame(self, padding=PAD)
        self.body.grid(sticky="nsew")
        self.columnconfigure(0, weight=1)
        self.rowconfigure(0, weight=1)
        self.protocol("WM_DELETE_WINDOW", self.close)
        self.bind("<Escape>", lambda e: self.close())

    def ready(self, focus):
        self.update_idletasks()
        self.minsize(self.winfo_reqwidth(), self.winfo_reqheight())
        self.geometry("+%d+%d" % (self.app.winfo_rootx() + 40, self.app.winfo_rooty() + 40))
        self.wait_visibility()
        self.grab_set()
        focus.focus_set()

    def close(self):
        """Closed; a job of this box is stopped, its results are ignored."""
        if self.app.job:
            self.app.stop()
        self.destroy()

    def destroy(self):
        """Its tkinter variables are freed here, in the main thread: left to
        a later garbage collection they could go in a job's thread, where
        tkinter must not be called."""
        super().destroy()
        self.app.after_idle(gc.collect)

    def alive(self):
        return bool(self.winfo_exists())


class InfoBox(Box):
    """Help > Info: what this program is, to copy for a bug report."""

    def __init__(self, app):
        super().__init__(app, _("Info about GeoUltra Companion"))
        self.tk_version = self.tk.call("info", "patchlevel")
        body = self.body
        body.columnconfigure(1, weight=1)
        head = tk.Frame(body)
        head.grid(row=0, columnspan=2, sticky="ew", pady=(0, PAD))
        for name, times, ground, high in (("header", 1, PAPER, 14), ("idi8b", 2, BAND, 8)):
            part = tk.Frame(head, background=ground, pady=high)
            part.pack(fill="x")
            picture_label(part, picture(part, name, times)).pack()
        for row, (what, value) in enumerate(info.lines(self.tk_version), 1):
            ttk.Label(body, text=what).grid(row=row, column=0, sticky="nw", padx=(0, 2 * PAD),
                                            pady=2)
            label = ttk.Label(body, text=value)
            label.grid(row=row, column=1, sticky="w", pady=2)
            if value == info.PROJECT:
                label.configure(foreground="#0b57a4", cursor="hand2")
                label.bind("<Button-1>", lambda e: webbrowser.open(info.PROJECT))
        buttons = ttk.Frame(body)
        buttons.grid(row=20, columnspan=2, sticky="e", pady=(PAD, 0))
        self.copied = ttk.Label(buttons, text="")
        self.copied.pack(side="left", padx=(0, PAD))
        self.copy_button = ttk.Button(buttons, text=_("Copy"), command=self.copy)
        self.copy_button.pack(side="left", padx=(0, PAD))
        close = ttk.Button(buttons, text=_("Close"), command=self.destroy)
        close.pack(side="left")
        self.protocol("WM_DELETE_WINDOW", self.destroy)     # (a job of the window goes on)
        self.bind("<Escape>", lambda e: self.destroy())
        self.ready(close)

    def copy(self):
        self.clipboard_clear()
        self.clipboard_append(info.text(self.tk_version))
        self.copied["text"] = _("Copied")


class WebSearchBox(Box):
    """What GUlliver's search asks (webgate.py): one service or more, in the user's order."""

    def __init__(self, app):
        super().__init__(app, _("Web search"))
        web, body = app.settings.web_search, self.body
        body.columnconfigure(0, weight=1)
        wrapping(body, text=_("GUlliver's search asks the services with a tick, and shows what they find in this order. "
                              "With one tick the page is short. A key stays on this PC and goes only to its own service.")
                 , wraplength=520).grid(row=0, sticky="ew", pady=(0, PAD))
        texts = {"boing": _("BoingSearch: the whole web"), "wikipedia": _("Wikipedia: the encyclopedia"),
                 "wiby": _("Wiby: small sites in the old style"), "brave": _("Brave Search: the whole web, with a key"),
                 "marginalia": _("Marginalia: small sites with much text, with a key"),
                 "searxng": _("SearXNG: a search server of your own")}
        self.order = list(web["order"])
        self.on = {k: tk.BooleanVar(self, k in web["on"]) for k in self.order}
        self.values = {k: tk.StringVar(self, web[k]) for k in settings.OWN}
        listed = ttk.Frame(body)
        listed.grid(row=1, sticky="ew")
        listed.columnconfigure(0, weight=1)
        self.rows, self.tests, self.entries = {}, {}, {}
        for service in self.order:
            self.rows[service] = (
                ttk.Checkbutton(listed, text=texts[service], variable=self.on[service]),
                ttk.Button(listed, text="\u25b2", width=3, command=lambda s=service: self.move(s, -1)),
                ttk.Button(listed, text="\u25bc", width=3, command=lambda s=service: self.move(s, 1)))
        own = ttk.Frame(body)
        own.grid(row=2, sticky="ew", pady=PAD)
        own.columnconfigure(1, weight=1)
        for row, service in enumerate(settings.OWN):
            label = "{} ({})".format(webgate.SERVICES[service], _("Address") if service == "searxng" else _("Key"))
            ttk.Label(own, text=label).grid(row=row, column=0, sticky="w", padx=(0, PAD))
            self.entries[service] = ttk.Entry(own, width=30, textvariable=self.values[service])
            self.entries[service].grid(row=row, column=1, sticky="ew", pady=2)
            ttk.Button(own, text=_("How to get it"), command=lambda s=service: webbrowser.open(webgate.ABOUT[s])
                       ).grid(row=row, column=2, padx=(PAD, 0))
            self.tests[service] = ttk.Button(own, text=_("Test"), command=lambda s=service: self.test(s))
            self.tests[service].grid(row=row, column=3, padx=(PAD, 0))
        self.note = wrapping(body)
        self.note.grid(row=3, sticky="ew", pady=(0, PAD))
        buttons = ttk.Frame(body)
        buttons.grid(row=4, sticky="e")
        self.ok_button = ttk.Button(buttons, text=_("OK"), command=self.ok)
        for button in (self.ok_button, ttk.Button(buttons, text=_("Cancel"), command=self.close)):
            button.pack(side="left", padx=(PAD, 0))
        self.bind("<Return>", lambda e: self.ok())
        self.place_rows()
        self.ready(self.ok_button)

    def place_rows(self):
        for row, service in enumerate(self.order):
            tick, up, down = self.rows[service]
            tick.grid(row=row, column=0, sticky="w")
            up.grid(row=row, column=1, padx=(PAD, 0))
            down.grid(row=row, column=2)
            up.state(["!disabled" if row else "disabled"])
            down.state(["!disabled" if row < len(self.order) - 1 else "disabled"])
            for part in (tick, up, down):       # (Tab goes through them as they stand)
                part.lift()

    def move(self, service, by):
        at = self.order.index(service)
        self.order.insert(at + by, self.order.pop(at))
        self.place_rows()

    def web(self, service=None):
        """What is entered, or None with the reason shown: for the ticked ones, or SERVICE to be tried."""
        web = {k: "".join(v.get().split()) for k, v in self.values.items()}
        web |= {"order": list(self.order), "on": [k for k in self.order if self.on[k].get()]}
        for k in [service] if service else web["on"]:
            if not web.get(k, "-"):
                self.note["text"] = webgate.SERVICES[k] + ": " + (
                    _("Enter the address first, for example 192.168.1.20:8080.") if k == "searxng" else _("Enter the key first."))
                return None
        if not all(c.isascii() and c.isprintable() for k in settings.OWN for c in web[k]):
            self.note["text"] = _("There is a letter in it that cannot be right.")
            return None
        if not web["on"] and not service:
            self.note["text"] = _("Tick one at least.")
            return None
        return web

    def test(self, service):
        web = self.web(service)
        if not web or self.app.job:
            return
        language = self.app.settings.language or i18n.system_language()

        def say(text):
            if self.alive():
                self.note["text"] = webgate.SERVICES[service] + ": " + text
                self.tests[service].state(["!disabled"])
        self.note["text"] = _("One moment...")
        self.tests[service].state(["disabled"])
        self.app.run_job(lambda job: webgate.try_out(service, web, language),
                         lambda _none: say(_("It works.")), None, lambda e: say(str(e)))

    def ok(self):
        web = self.web()
        if web is None:
            return
        self.app.settings.web_search = web
        if self.app.gate:
            self.app.gate.server.web = web
        self.app.save()
        self.destroy()


class UltimateBox(Box):
    """Name, address, start folder and computer of one Ultimate."""

    def __init__(self, app, index, entry):
        super().__init__(app, _("Ultimate"))
        self.index, self.entry = index, entry
        self.searching = False
        self.name = tk.StringVar(self, entry["name"])
        self.address = tk.StringVar(self, entry["address"])
        self.folder = tk.StringVar(self, entry["folder"])
        self.machine = tk.StringVar(self, entry["machine"])
        body = self.body
        body.columnconfigure(1, weight=1)
        for row, text in enumerate((_("Name"), _("Address"), _("Start folder"), _("Computer"))):
            ttk.Label(body, text=text).grid(row=row, column=0, sticky="w", padx=(0, PAD), pady=3)
        name = ttk.Entry(body, textvariable=self.name, width=36)
        name.grid(row=0, column=1, columnspan=2, sticky="ew", pady=3)
        ttk.Entry(body, textvariable=self.address).grid(row=1, column=1, columnspan=2,
                                                        sticky="ew", pady=3)
        self.folders = ttk.Combobox(body, textvariable=self.folder)
        self.folders.grid(row=2, column=1, sticky="ew", pady=3)
        self.find_button = ttk.Button(body, text=_("Find"), command=self.find)
        self.find_button.grid(row=2, column=2, padx=(PAD, 0))
        machines = ttk.Frame(body)
        machines.grid(row=3, column=1, columnspan=2, sticky="w", pady=3)
        for machine in settings.MACHINES:
            ttk.Radiobutton(machines, text=machine, value=machine, variable=self.machine
                            ).pack(side="left", padx=(0, 2 * PAD))
        self.note = wrapping(body, text=_(
            "The start folder is the one with geoultra64.crt or geoultra128.crt, for example "
            "/USB0/GEOULTRA. Find "
            "looks for it on the Ultimate's sticks and SD card."))
        self.note.grid(row=4, columnspan=3, sticky="ew", pady=PAD)
        buttons = ttk.Frame(body)
        buttons.grid(row=5, columnspan=3, sticky="e")
        self.ok_button = ttk.Button(buttons, text=_("OK"), command=self.ok)
        self.ok_button.pack(side="left", padx=(0, PAD))
        ttk.Button(buttons, text=_("Cancel"), command=self.close).pack(side="left")
        self.bind("<Return>", lambda e: self.ok())
        self.ready(name)

    def problem(self, error):
        self.note["text"] = str(error)

    def find(self):
        if self.app.job:
            if self.searching:          # (the button says Stop)
                self.app.stop()
            return
        try:
            address = ultimate.clean_address(self.address.get())
        except CompanionError as e:
            self.problem(e)
            return

        found, looked = [], []          # (filled by the job while it runs)

        def work(job):
            def step(folder):
                if job.cancelled():
                    raise Cancelled(_("Stopped."))
                looked.append(folder)
                job.progress(len(looked), ultimate.MOST_FOLDERS)
            with self.app.stick(address) as stick:
                return ultimate.find_start_folders(stick, step, found=found)

        def progress(_done, _total):
            if self.alive():
                self.folders["values"] = list(found)
                self.problem(_("Looking in {folder}... Found so far: {n}").format(
                    folder=looked[-1], n=len(found)))

        def end(text):
            self.set_busy(False)
            self.folders["values"] = list(found)
            if found:
                self.folder.set(found[0])
            self.problem(text)

        def done(_result):
            if self.alive():
                end(ngettext("{n} folder with GeoUltra found.",
                             "{n} folders with GeoUltra found; choose one in the list.",
                             len(found)).format(n=len(found))
                    if found else _("No geoultra64.crt or geoultra128.crt found on this Ultimate."))

        def failed(error):
            if self.alive():
                end(_("Stopped. Folders with GeoUltra found: {n}").format(n=len(found))
                    if isinstance(error, Cancelled) else str(error))
        self.problem(_("Looking for GeoUltra..."))
        self.set_busy(True)
        self.app.run_job(work, done, address, failed, progress)

    def set_busy(self, busy):
        """While the search runs: Find is Stop, OK waits."""
        self.searching = busy
        self.find_button["text"] = _("Stop") if busy else _("Find")
        self.ok_button.state(["disabled" if busy else "!disabled"])

    def ok(self):
        if self.app.job:
            return
        try:
            address = ultimate.clean_address(self.address.get())
            folder = ultimate.clean_folder(self.folder.get())
        except CompanionError as e:
            self.problem(e)
            return
        for i, u in enumerate(self.app.settings.ultimates):
            if i != self.index and (u["address"], u["folder"].lower()) == (address, folder.lower()):
                self.problem(_("This folder on this Ultimate is in the list already ({name}).")
                             .format(name=u["name"]))
                return
        entry = {"name": " ".join(self.name.get().split())[:40] or address, "address": address,
                 "folder": folder, "machine": self.machine.get(),
                 "installed": self.entry["installed"]}
        self.destroy()
        self.app.keep(self.index, entry)


class SearchBox(Box):
    """The Ultimates in the PC's network."""

    def __init__(self, app, addresses=None):
        super().__init__(app, _("Search for Ultimates"))
        self.addresses = ultimate.own_addresses() if addresses is None else addresses
        self.found = []
        body = self.body
        body.columnconfigure(0, weight=1)
        body.rowconfigure(1, weight=1)
        nets = ", ".join(sorted({a.rpartition(".")[0] + ".x" for a in self.addresses}))
        self.note = wrapping(body, text=_(
            "Asks every address of this PC's local network ({networks}) whether it is an Ultimate. "
            "The search sends nothing outside this network.").format(networks=nets)
            if nets else _("This PC has no address in a local network. Add the Ultimate by its "
                           "address instead."))
        self.note.grid(row=0, columnspan=2, sticky="ew", pady=(0, PAD))
        self.list = tk.Listbox(body, height=6, width=64, exportselection=False)
        self.list.grid(row=1, columnspan=2, sticky="nsew")
        self.list.bind("<<ListboxSelect>>", lambda e: self.refresh())
        self.list.bind("<Double-1>", lambda e: self.take())
        self.bar = ttk.Progressbar(body, maximum=1000)
        self.bar.grid(row=2, columnspan=2, sticky="ew", pady=PAD)
        buttons = ttk.Frame(body)
        buttons.grid(row=3, columnspan=2, sticky="e")
        self.search_button = ttk.Button(buttons, text=_("Search"), command=self.search)
        self.add_button = ttk.Button(buttons, text=_("Add..."), command=self.take)
        close = ttk.Button(buttons, text=_("Close"), command=self.close)
        for button in (self.search_button, self.add_button, close):
            button.pack(side="left", padx=(PAD, 0))
        self.refresh()
        self.ready(self.search_button)

    def refresh(self):
        busy = self.app.job is not None
        self.search_button.state(["!disabled" if self.addresses and not busy else "disabled"])
        self.add_button.state(["!disabled" if self.list.curselection() and not busy
                               else "disabled"])

    def search(self, look=None):
        hosts = ultimate.neighbours(self.addresses)

        def progress(done, total):
            if self.alive():
                self.bar["value"] = 1000 * done // total

        def done(found):
            if not self.alive():
                return
            self.found = found
            self.list.delete(0, "end")
            for host, about in found:
                self.list.insert("end", "%s   %s   %s" % (host, about.model, about.hostname))
            self.note["text"] = (ngettext("{n} Ultimate found.", "{n} Ultimates found.",
                                          len(found)).format(n=len(found)) if found else
                                 _("No Ultimate found. Is it switched on and connected to the same "
                                   "network? Its web service must be on; otherwise add it by its "
                                   "address."))
            if found:
                self.list.selection_set(0)
            self.refresh()

        def failed(error):
            if self.alive():
                self.note["text"] = str(error)
                self.refresh()
        self.app.run_job(
            lambda job: ultimate.search(hosts, job.progress, job.cancelled,
                                        look or ultimate.probe),
            done, failed=failed, progress=progress)
        self.refresh()

    def take(self):
        chosen = self.list.curselection()
        if chosen and not self.app.job:
            host, info = self.found[chosen[0]]
            self.destroy()
            self.app.add(host, info.hostname or info.product)


def unread(disk):
    """What to say about the files of a disk image that could not be read."""
    n = len(disk.unread)
    return ngettext("{n} file on it cannot be read.", "{n} files on it cannot be read.", n).format(n=n) if n else ""


class DiskBox(Box):
    """The documents of a disk image, to make PDFs of (documents.py)."""

    def __init__(self, app, disk):
        super().__init__(app, os.path.basename(disk.path))
        self.disk, self.made = disk, ""
        self.paper = tk.StringVar(self, "a4")
        self.letters = tk.StringVar(self, "dots")
        body = self.body
        body.columnconfigure(0, weight=1)
        body.rowconfigure(1, weight=1)
        note = wrapping(body, text=_("The PDFs are saved in: {folder}. The disk image is only read.")
                        .format(folder=app.print_folder()))
        note.grid(row=0, columnspan=2, sticky="ew", pady=(0, PAD))
        self.list = ttk.Treeview(body, columns=("name", "kind", "pages"), show="headings", height=10,
                                 selectmode="extended")
        for key, title, width in (("name", _("Name"), 300), ("kind", _("Kind"), 120),
                                  ("pages", _("Pages"), 80)):
            self.list.heading(key, text=title, anchor="w")
            self.list.column(key, width=width, minwidth=60, stretch=key == "name")
        self.list.grid(row=1, column=0, sticky="nsew")
        scroll = ttk.Scrollbar(body, command=self.list.yview)
        scroll.grid(row=1, column=1, sticky="ns")
        self.list.configure(yscrollcommand=scroll.set)
        for n, d in enumerate(disk.documents):
            self.list.insert("", "end", str(n), values=(
                d.name, "geoWrite" if d.kind == documents.WRITE else "geoPaint", d.pages))
        self.list.bind("<<TreeviewSelect>>", lambda e: self.refresh())
        paper = ttk.Frame(body)
        paper.grid(row=2, columnspan=2, sticky="w", pady=(PAD, 0))
        ttk.Label(paper, text=_("Paper:")).pack(side="left")
        for value, text in (("a4", "A4"), ("letter", "Letter")):
            ttk.Radiobutton(paper, text=text, value=value, variable=self.paper).pack(
                side="left", padx=(PAD, 0))
        letters = ttk.Frame(body)
        letters.grid(row=3, columnspan=2, sticky="w", pady=(PAD, 0))
        ttk.Label(letters, text=_("Letters of geoWrite documents:")).pack(side="left")
        for value, text in (("dots", _("in dots, as in GEOS")), ("smooth", _("smooth"))):
            ttk.Radiobutton(letters, text=text, value=value, variable=self.letters).pack(
                side="left", padx=(PAD, 0))
        self.bar = ttk.Progressbar(body, maximum=1000)
        self.bar.grid(row=4, columnspan=2, sticky="ew", pady=PAD)
        self.state = wrapping(body)
        self.state.grid(row=5, columnspan=2, sticky="ew", pady=(0, PAD))
        buttons = ttk.Frame(body)
        buttons.grid(row=6, columnspan=2, sticky="e")
        self.pdf_button = ttk.Button(buttons, text=_("Make PDF"), command=self.convert)
        self.open_button = ttk.Button(buttons, text=_("Open"), command=self.open)
        close = ttk.Button(buttons, text=_("Close"), command=self.close)
        for button in (self.pdf_button, self.open_button, close):
            button.pack(side="left", padx=(PAD, 0))
        self.state["text"] = unread(disk)
        self.refresh()
        self.ready(self.list)

    def refresh(self):
        busy = self.app.job is not None
        self.pdf_button.state(["!disabled" if self.list.selection() and not busy else "disabled"])
        self.open_button.state(["!disabled" if self.made and not busy else "disabled"])

    def convert(self):
        """A PDF of each chosen document; one that fails does not stop the others."""
        chosen = [self.disk.documents[int(i)] for i in self.list.selection()]
        folder, paper = self.app.print_folder(), self.paper.get()
        smooth = self.letters.get() == "smooth"
        if not chosen or self.app.job:
            return

        def work(job):
            made, notes = [], []
            for n, document in enumerate(chosen):
                if job.cancelled():
                    break
                job.progress(n, len(chosen))
                try:
                    data, told = self.disk.pdf(document, paper, smooth=smooth)
                    made.append(prints.save(folder, documents.file_name(document), data))
                    notes += told
                except (CompanionError, OSError) as e:
                    notes.append(str(e))
            return made, notes

        def progress(done, total):
            if self.alive():
                self.bar["value"] = 1000 * done // total

        def done(result):
            made, notes = result
            text = ngettext("{n} PDF made.", "{n} PDFs made.", len(made)).format(n=len(made))
            for line in (*notes, text):
                self.app.say(line)
            if self.alive():
                self.made = made[-1] if made else self.made
                self.bar["value"] = 0
                self.state["text"] = "\n".join((*notes[:4], text))
                self.refresh()

        def failed(error):
            if self.alive():
                self.state["text"] = str(error)
                self.refresh()
        self.app.run_job(work, done, failed=failed, progress=progress)
        self.refresh()

    def open(self):
        try:
            prints.open_file(self.made)
        except (CompanionError, OSError) as e:
            self.state["text"] = str(e)


def self_test():
    """Is everything a standalone program needs in it? An error ends it
    with a code other than 0."""
    import tempfile

    from .disktab import take_drops
    with tempfile.TemporaryDirectory() as folder:
        os.environ["GEOULTRA_COMPANION_SETTINGS"] = os.path.join(folder, "settings.json")
        app = App()
        app.language.set("de")
        app.change_language()
        app.update()
        if app.start_button["text"] == "Upgrade...":
            sys.exit("the German texts are missing")
        if len(app.icons) != 4 or not all(picture(app, n) for n in ("splash", "header", "idi8b")):
            sys.exit("a picture is missing")
        if info.build() == _("unknown"):
            sys.exit("the build information is missing")
        if app.print_buttons["fetch"]["text"] == "Fetch":
            sys.exit("the German texts of the prints are missing")
        if app.pointer_tab.buttons["save"]["text"] == "Save on the Ultimate":
            sys.exit("the German texts of the pointers are missing")
        if not take_drops(app, app.disk_tab, print):
            sys.exit("files cannot be dragged in: tkinterdnd2 is missing")
        app.destroy()
    from PIL import Image
    Image.new("RGB", (8, 8)).resize((4, 4))     # (raises when Pillow is not whole)
    if psread.convert(psread.sample()).pages != 1:
        sys.exit("the PostScript converter does not work")
    documents.self_test()               # (raises when the system font is missing)
    try:
        github.newest(True)             # (raises when the certificates are missing)
    except DownloadError as e:          # (an answer, too many questions from GitHub's own build
        if getattr(e.__cause__, "code", 0) not in (403, 429):       # machines: they were good)
            raise


def main(splash=True):
    if sys.platform == "win32":
        try:                            # sharp text on screens with scaling
            import ctypes
            ctypes.windll.shcore.SetProcessDpiAwareness(1)
        except (AttributeError, OSError):
            pass
    App(splash=splash).mainloop()
