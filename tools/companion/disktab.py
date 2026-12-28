"""The window's tab "Disk images": two panes, each a folder of the PC or the
inside of a disk image, files copied between them (docs/design/COMPANION.md, "A
file browser for disk images"). What is done to an image is in diskimage.py;
the PC's own files are only read and added to, never renamed or deleted here.
"""
import os
import time
import tkinter as tk
from tkinter import filedialog, simpledialog, ttk

from . import diskimage, geosdoc, ultimate, viewer
from .diskimage import DiskImage
from .errors import Cancelled, CompanionError, NeedPassword
from .i18n import _, ngettext
from .iconview import AT, OWN, IconView
from .iconview import image as icon_image
from .window import PAD, Box, names_list, wrapping

IMAGES = tuple("." + kind for kind in diskimage.KINDS)
CLASS_AT, AUTHOR_AT, ABOUT_AT = 0x4D, 0x61, 0xA0    # in a GEOS header block
VIEW_SIZE = 660, 340                     # of the part that shows a file, in dots
RECORDS_SHOWN = 12
MAX_REMOTE = 64 << 20                   # of a file fetched from a stick
FAR = 1 << 20                           # places: to the top or the end
DRAG = 6                                # dots the mouse moves before it is a drag


def geos_types():
    return {1: _("BASIC program"), 2: _("assembly program"), 3: _("data file"), 4: _("system file"),
            5: _("desk accessory"), 6: _("application"), 7: _("document"), 8: _("font"),
            9: _("printer driver"), 10: _("input driver"), 11: _("disk driver"), 12: _("system file"),
            13: _("temporary file"), 14: _("auto-exec program"), 15: _("input driver (C128)")}


def text_at(header, at, longest):
    """A text in a GEOS header block, up to its zero."""
    raw = bytes(header[at:at + longest]).split(b"\0")[0]
    return "".join(chr(b) if 0x20 <= b < 0x7F else "\n" if b == 13 else "" for b in raw).strip()


class PcFile:
    """A line of a pane that shows a folder of the PC."""

    def __init__(self, folder, name):
        self.name, self.path = name, os.path.join(folder, name)
        self.folder = os.path.isdir(self.path)
        self.image = not self.folder and name.lower().endswith(IMAGES)
        try:
            state = os.stat(self.path)
            self.size, self.when = state.st_size, time.strftime("%Y-%m-%d %H:%M", time.localtime(state.st_mtime))
        except (OSError, ValueError):
            self.size, self.when = 0, ""


def copied_text(n):
    return ngettext("{n} file copied.", "{n} files copied.", n).format(n=n)


def take_drops(app, widget, command):
    """COMMAND(files) for files dragged onto WIDGET from the PC's own file
    manager. That needs tkinterdnd2 (MIT, with tkdnd, https://pypi.org/project/tkinterdnd2);
    the standalone programs have it. Without it: no dragging from outside."""
    try:
        from tkinterdnd2 import COPY, DND_FILES, TkinterDnD
        TkinterDnD._require(app)
        widget.drop_target_register(DND_FILES)
        widget.dnd_bind("<<Drop>>", lambda e: (command(list(app.tk.splitlist(e.data))), COPY)[1])
    except (ImportError, RuntimeError, AttributeError, tk.TclError):
        return False
    return True


class StickFile:
    """A line of a pane that shows a folder of an Ultimate."""

    def __init__(self, entry):
        self.name, self.folder, self.size = entry.name, entry.is_folder, entry.size
        self.image = not self.folder and entry.name.lower().endswith(IMAGES)
        m = entry.modify
        self.when = "%s-%s-%s %s:%s" % (m[:4], m[4:6], m[6:8], m[8:10], m[10:12]) if m[:12].isdigit() else ""


class Place:
    """Where a pane is; kept while the window is built again."""

    def __init__(self, folder):
        self.pc = folder if folder and os.path.isdir(folder) else os.path.expanduser("~")
        self.image, self.way = None, []         # (name, header block) of the folders gone into
        # an Ultimate's stick: the Ultimate (of the settings' list), the folder, its StickFiles
        self.stick, self.remote, self.files = None, "/", []

    @property
    def folder(self):
        return self.way[-1][1] if self.way else self.image.root

    def text(self):
        if self.stick:
            return "%s: %s" % (self.stick["name"], self.remote)
        if not self.image:
            return self.pc
        return self.image.path + "".join(" > " + name for name, _at in self.way)

    def lines(self):
        """What is there, folders first. A folder that is gone (deleted or
        undone from the other side): the last one above it that is there."""
        if self.stick:
            return self.files
        if self.image:
            for n, (_name, at) in enumerate(self.way):
                if not self.image.has_folder(at):
                    del self.way[n:]
                    break
            return self.image.entries(self.folder)
        names = [n for n in os.listdir(self.pc) if not n.startswith(".")]
        return sorted((PcFile(self.pc, n) for n in names), key=lambda f: (not f.folder, f.name.lower()))


class Pane(ttk.Frame):
    def __init__(self, parent, tab, number):
        super().__init__(parent)
        self.tab, self.app, self.number = tab, tab.app, number
        self.lines, self.pressed, self.dragged, self.menu = {}, None, None, None
        self.sorted = None                      # (column, backwards): the view only, not the image
        self.columnconfigure(0, weight=1)
        self.rowconfigure(2, weight=1)
        top = ttk.Frame(self)
        top.grid(row=0, column=0, columnspan=2, sticky="ew")
        self.buttons = {}
        for key, text, command in (("up", _("Up"), self.up), ("pc", _("PC folder..."), self.choose_folder),
                                   ("image", _("Open image..."), self.choose_image),
                                   ("stick", _("Ultimate"), self.show_stick)):
            self.buttons[key] = ttk.Button(top, text=text, command=command)
            self.buttons[key].pack(side="left", padx=(0, PAD // 2))
        self.where = wrapping(self)
        self.where.grid(row=1, column=0, columnspan=2, sticky="ew", pady=(PAD // 2, PAD // 2))
        columns = (("kind", _("Kind"), 110), ("size", _("Size"), 60),
                   ("date", _("Date"), 120))
        self.titles = {"#0": _("Name"), **{c[0]: c[1] for c in columns}}
        self.icons, self.images = tab.app.disk_icons, {}
        rows = self.rows = ttk.Treeview(self, columns=[c[0] for c in columns], height=8, selectmode="extended",
                                        style="Files.Treeview")
        rows.heading("#0", text=_("Name"), anchor="w", command=lambda: self.sort_by("#0"))
        rows.column("#0", width=200, minwidth=90, stretch=True)
        for key, title, width in columns:
            rows.heading(key, text=title, anchor="w")
            rows.heading(key, command=lambda key=key: self.sort_by(key))
            rows.column(key, width=width, minwidth=50, stretch=key == "kind")
        self.large = IconView(self)
        self.scroll = ttk.Scrollbar(self)
        self.scroll.grid(row=2, column=1, sticky="ns")
        self.state_line = wrapping(self)
        self.state_line.grid(row=3, column=0, columnspan=2, sticky="ew", pady=(PAD // 2, 0))
        for view in (self.rows, self.large):
            self.keys(view)
        self.choose_view()

    def choose_view(self):
        """The rows or the large icons, as the switch says."""
        self.list = self.large if self.icons.get() else self.rows
        (self.rows if self.icons.get() else self.large).grid_forget()
        self.list.grid(row=2, column=0, sticky="nsew")
        self.scroll["command"] = self.list.yview
        self.list.configure(yscrollcommand=self.scroll.set)

    def keys(self, view):
        tab = self.tab
        view.bind("<<TreeviewSelect>>", lambda e: self.tab.enable())
        view.bind("<FocusIn>", lambda e: self.tab.activate(self.number))
        for key, command in (("<Return>", self.open), ("<BackSpace>", self.up),
                             ("<F2>", tab.rename), ("<F5>", tab.copy), ("<Delete>", tab.delete),
                             ("<Control-z>", tab.undo)):
            view.bind(key, lambda e, command=command: command())
        for key, by in (("Up", -1), ("Left", -1), ("Down", 1), ("Right", 1)):
            view.bind("<Alt-%s>" % key, lambda e, by=by: self.tab.move(by) or "break")
        # (before the list's own answer to a press, or it would drop the others that are chosen)
        view.bindtags(("press%s" % view, *view.bindtags()))
        view.bind_class("press%s" % view, "<ButtonPress-1>", self.press)
        # (here too, and not in the list's own bindings: a press on what is chosen never gets there)
        view.bind_class("press%s" % view, "<Double-ButtonPress-1>", self.double)
        for event in ("<Button-2>", "<Control-Button-1>") if self.tk.call("tk", "windowingsystem") == "aqua" else (
                "<Button-3>", ):
            view.bind(event, self.show_menu)
        view.bind("<B1-Motion>", self.drag)
        view.bind("<ButtonRelease-1>", self.release)
        # (after the drop has ended: a question would hold up the other program)
        take_drops(self.app, view, lambda files: self.after(10, lambda: self.tab.dropped(self, files)))

    def picture(self, f):
        """The icon of a line, in the size of the view; kept, as tkinter does not."""
        image = self.place.image
        if f.folder:
            dots = OWN["folder"]
        elif not image:
            dots = OWN["disk" if f.image else "paper"]
        else:
            dots = image.icon(f) or OWN["paper"]
        key = dots, self.list is self.large
        if key not in self.images:
            self.images[key] = icon_image(self, dots, 2 if key[1] else 1)
        return self.images[key]

    @property
    def place(self):
        return self.app.disk_places[self.number]

    def sort_by(self, key):
        """A click on a column's title: up, down, then as the place has them."""
        self.sorted = (key, False) if not self.sorted or self.sorted[0] != key else \
            (key, True) if not self.sorted[1] else None
        self.fill()
        self.tab.enable()

    def in_order(self, lines):
        """LINES as (file, kind, size, date), sorted as chosen, folders first."""
        for key in ("#0", "kind", "size", "date"):
            arrow = "" if not self.sorted or self.sorted[0] != key else " \u25bc" if self.sorted[1] else " \u25b2"
            self.rows.heading(key, text=self.titles[key] + arrow)
        if not self.sorted:
            return lines
        column, backwards = self.sorted
        by = {"#0": lambda e: e[0].name.lower(), "kind": lambda e: (e[1].lower(), e[0].name.lower()),
              "size": lambda e: getattr(e[0], "blocks", None) or getattr(e[0], "size", 0), "date": lambda e: e[3]}
        lines = sorted(lines, key=by[column], reverse=backwards)
        return sorted(lines, key=lambda e: not e[0].folder)

    def chosen(self):
        return [self.lines[i] for i in self.list.selection() if i in self.lines]

    # --- the list ---

    def fill(self, keep=True):
        names = {f.name for f in self.chosen()} if keep else set()
        self.list.delete(*self.list.get_children())
        self.lines, place = {}, self.place
        if len(self.images) > 500:
            self.images.clear()
        try:
            lines = place.lines()
            problem = ""
        except (CompanionError, OSError) as e:
            lines, problem = [], str(e)
        types, shown = geos_types(), []
        for f in lines:
            if place.image and not place.stick:
                kind = _("folder") if f.folder else types.get(f.geos) or f.cbm
                size = "" if f.folder else ngettext("{n} block", "{n} blocks", f.blocks).format(n=f.blocks)
                date = "%04d-%02d-%02d %02d:%02d" % f.date if f.date else ""
            else:
                kind = _("folder") if f.folder else _("disk image") if f.image else _("file")
                size, date = "" if f.folder else "%d KB" % -(-f.size // 1024), f.when
            shown.append((f, kind, size, date))
        for n, (f, kind, size, date) in enumerate(self.in_order(shown)):
            self.lines[str(n)] = f
            self.list.insert("", "end", str(n), text=" " + f.name, image=self.picture(f), values=(kind, size, date))
        marked = [i for i, f in self.lines.items() if f.name in names]
        self.list.selection_set(marked)
        if marked:
            self.list.focus(marked[0])
            if self.list is self.rows:
                self.rows.see(marked[0])
        if lines and not self.list.focus():
            self.list.focus("0")
        self.where["text"] = place.text()
        if problem:
            self.state_line["text"] = problem
        elif place.image:
            text = _("{title}: {n} blocks free").format(title=place.image.title, n=place.image.free_blocks)
            if place.image.fault:
                text += ". " + _("Can only be read: {why}").format(why=place.image.fault)
            self.state_line["text"] = text
        else:
            self.state_line["text"] = ""

    def go(self, focus=True):
        """To another place: the list from its top."""
        self.app.settings.disk_folders[self.number] = self.place.pc
        self.fill(keep=False)
        self.tab.enable()
        if focus:
            self.list.focus_set()

    def open(self):
        lines = self.chosen()
        if self.app.job or len(lines) != 1:
            return
        f, place = lines[0], self.place
        if place.stick:
            if f.folder:
                self.to_stick(place.stick, place.remote.rstrip("/") + "/" + f.name)
            elif f.image:
                self.app.show_info(_("Copy the disk image to the PC first, change it there, and copy it back."))
        elif place.image:
            if f.folder:
                place.way.append((f.name, place.image.inside(f)))
                self.go()
            else:
                self.tab.about()
        elif f.folder:
            place.pc = f.path
            self.go()
        elif f.image:
            self.open_image(f.path)

    def up(self):
        place = self.place
        if self.app.job:
            return
        if place.stick and place.remote != "/":
            self.to_stick(place.stick, place.remote.rpartition("/")[0] or "/")
            return
        if place.stick:
            place.stick = None
        elif place.way:
            place.way.pop()
        elif place.image:
            place.image = None
        else:
            place.pc = os.path.dirname(place.pc)
        self.go()

    def choose_folder(self):
        folder = filedialog.askdirectory(parent=self.app, mustexist=True, initialdir=self.place.pc)
        if folder:
            self.place.pc, self.place.image, self.place.way = os.path.normpath(folder), None, []
            self.place.stick = None
            self.go()

    def choose_image(self):
        file = filedialog.askopenfilename(
            parent=self.app, title=_("Open a disk image"), initialdir=self.place.pc,
            filetypes=[(_("Disk images"), " ".join("*%s *%s" % (e, e.upper()) for e in IMAGES)),
                       (_("All files"), "*")])
        if file:
            self.open_image(os.path.normpath(file))

    def open_image(self, path):
        def done(image):
            self.place.image, self.place.way, self.place.stick = image, [], None
            self.place.pc = os.path.dirname(image.path)
            self.go()
        # (the same image in both panes: one object, so that both see each change)
        other = self.tab.other(self).place.image
        if other and os.path.exists(path) and os.path.samefile(other.path, path):
            done(other)
        else:
            self.app.run_job(lambda job: DiskImage(path), done)

    def show_stick(self):
        """The chosen Ultimate's storage, where this pane last was on it."""
        u, place = self.app.chosen(), self.place
        if not u:
            self.app.show_info(_("Add an Ultimate first: by its address, or with Search."))
            return
        same = place.stick and place.stick["address"] == u["address"]
        self.to_stick(u, place.remote if same else "/")

    def to_stick(self, u, folder, focus=True):
        """The listing of FOLDER, fetched, then shown."""
        address = u["address"]

        def work(_job):
            with self.app.stick(address) as stick:
                return stick.listing(folder)

        def done(listing):
            place = self.place
            place.stick, place.remote, place.image, place.way = u, folder, None, []
            place.files = sorted(map(StickFile, listing.values()), key=lambda f: (not f.folder, f.name.lower()))
            self.go(focus)
        self.app.run_job(work, done, address)

    # --- dragging to the other pane ---

    def row_at(self, event):
        view = self.list
        return view.at(event.x, event.y) if view is self.large else view.identify_row(event.y)

    def press(self, event):
        row = self.row_at(event)
        self.pressed = (event.x, event.y, row, False) if row else None
        if row in self.list.selection() and not event.state & 5:        # (shift, ctrl)
            self.list.focus_set()               # (several chosen: they stay so for a drag)
            self.list.focus(row)
            return "break"
        return None

    def double(self, event):
        """Opens the file or folder. Its press ends here: no drag, no release."""
        row, self.pressed = self.row_at(event), None
        if row:
            self.tab.activate(self.number)
            self.list.selection_set(row)
            self.after_idle(self.open)          # (a box must not come up within the click)
        return "break" if row else None         # (not on the titles: a quick second click sorts too)

    def show_menu(self, event):
        """The right button: what can be done with the file under it."""
        self.tab.activate(self.number)
        self.list.focus_set()
        row = self.row_at(event)
        if row not in self.list.selection():
            self.list.selection_set(row or ())
        self.tab.enable()
        if self.menu:
            self.menu.destroy()
        self.menu = self.tab.file_menu(self)
        try:
            self.menu.tk_popup(event.x_root, event.y_root)
        finally:
            self.menu.grab_release()
        return "break"

    def drag(self, event):
        if not self.pressed:
            return
        x, y, row, moving = self.pressed
        if not moving and abs(event.x - x) + abs(event.y - y) > DRAG:
            self.pressed = x, y, row, True
            self.list["cursor"] = "hand2"
            self.dragged = self.drag_picture(row)
        if self.dragged:                        # (beside the pointer: under it is where it will be dropped)
            self.dragged.place(x=event.x_root - self.app.winfo_rootx() + 14,
                               y=event.y_root - self.app.winfo_rooty() + 10)

    def drag_picture(self, row):
        """The icon that goes along with the pointer, with the name or how many."""
        n, f = len(self.list.selection()), self.lines[row]
        text = ngettext("{n} file", "{n} files", n).format(n=n) if n > 1 else f.name
        label = tk.Label(self.app, image=self.picture(f), text=" " + text, compound="left", background="#ffffff",
                         foreground="#000000", borderwidth=1, relief="solid", padx=4, pady=2)
        label.lift()
        return label

    def release(self, event):
        pressed, self.pressed = self.pressed, None
        self.list["cursor"] = ""
        if self.dragged:
            self.dragged.destroy()
            self.dragged = None
        if not pressed:
            return
        if not pressed[3]:
            if not event.state & 5 and len(self.list.selection()) > 1:
                self.list.selection_set(pressed[2])
            return
        if self.winfo_containing(event.x_root, event.y_root) is self.tab.other(self).list:
            self.tab.activate(self.number)
            self.tab.copy()


class DiskTab(ttk.Frame):
    def __init__(self, parent, app):
        super().__init__(parent, padding=PAD)
        self.app, self.active = app, 0
        self.columnconfigure((0, 1), weight=1, uniform="pane")
        self.rowconfigure(0, weight=1)
        self.panes = [Pane(self, self, n) for n in (0, 1)]
        for n, pane in enumerate(self.panes):
            pane.grid(row=0, column=n, sticky="nsew", padx=(0, PAD) if n == 0 else (PAD, 0))
        row = ttk.Frame(self)
        row.grid(row=1, column=0, columnspan=2, sticky="w", pady=(PAD, 0))
        self.buttons = {}
        for n, (key, text, command) in enumerate((
                ("copy", _("Copy to the other side"), self.copy), ("about", _("Show the file..."), self.about),
                ("rename", _("Rename..."), self.rename), ("delete", _("Delete..."), self.delete),
                ("undo", _("Undo"), self.undo), ("folder", _("New folder..."), self.new_folder),
                ("new", _("New disk image..."), self.new_image))):
            self.buttons[key] = ttk.Button(row, text=text, command=command)
            self.buttons[key].grid(row=n // 4, column=n % 4, sticky="ew", padx=(0, PAD), pady=(0, PAD // 2))
        ttk.Checkbutton(row, text=_("Large icons"), variable=app.disk_icons, command=self.change_view).grid(
            row=1, column=4, sticky="w")
        self.buttons["save"] = ttk.Button(row, text=_("Save as..."), command=self.save_as)
        self.buttons["save"].grid(row=0, column=4, sticky="ew", padx=(0, PAD), pady=(0, PAD // 2))
        self.buttons["order"] = ttk.Menubutton(row, text=_("Order"))
        self.buttons["order"].grid(row=1, column=3, sticky="ew", padx=(0, PAD), pady=(0, PAD // 2))
        menu = self.order_menu = tk.Menu(self.buttons["order"], tearoff=False)
        for text, key, by in ((_("One place up"), "Alt+\u2191", -1), (_("One place down"), "Alt+\u2193", 1),
                              (_("To the top"), "", -FAR), (_("To the end"), "", FAR)):
            menu.add_command(label=text, accelerator=key, command=lambda by=by: self.move(by))
        menu.add_separator()
        menu.add_command(label=_("All by name"), command=self.by_name)
        menu.add_command(label=_("All by kind"), command=self.by_kind)
        self.buttons["order"]["menu"] = menu
        for pane in self.panes:
            pane.fill()

    def change_view(self):
        self.app.settings.disk_icons = self.app.disk_icons.get()
        for pane in self.panes:
            names = {f.name for f in pane.chosen()}
            pane.choose_view()
            pane.fill()
            pane.list.selection_set([i for i, f in pane.lines.items() if f.name in names])
        self.enable()

    @property
    def pane(self):
        return self.panes[self.active]

    def other(self, pane=None):
        return self.panes[1 - (pane or self.pane).number]

    def activate(self, number):
        if number != self.active:
            self.active = number
            self.enable()

    def refresh(self):
        """After any change in the window; the lists only when no job runs."""
        self.enable()

    def shown(self):
        for pane in self.panes:
            pane.fill()
        self.enable()

    def enable(self):
        """Which buttons work; the active pane's place is bold."""
        if len(getattr(self, "buttons", ())) < 9:
            return                              # (still being built)
        busy, pane = self.app.job is not None, self.pane
        image, chosen = pane.place.image, pane.chosen()
        writable = bool(image and not image.fault)
        on = {"copy": bool(chosen) and self.copies(chosen),
              "about": image and len(chosen) == 1 and not chosen[0].folder,
              "save": image and len(chosen) == 1 and not chosen[0].folder,
              "rename": writable and len(chosen) == 1, "delete": writable and chosen,
              "undo": writable and image.before, "folder": writable and image.kind == "dnp", "new": True,
              "order": writable and pane.lines}
        for n in range(4):                      # (the four that move what is chosen)
            self.order_menu.entryconfigure(n, state="normal" if chosen else "disabled")
        for key, button in self.buttons.items():
            button.state(["!disabled" if on[key] and not busy else "disabled"])
        for p in self.panes:
            for button in p.buttons.values():
                button.state(["disabled" if busy else "!disabled"])
            p.where["font"] = "TkHeadingFont" if p is pane else "TkDefaultFont"

    def copies(self, chosen):
        """Can CHOSEN go to the other side? Whole images only to a stick."""
        here, there = self.pane.place, self.other().place
        if here.stick:
            return not (there.stick or there.image or any(f.folder for f in chosen))
        if there.stick:
            return not here.image and there.remote != "/" and all(f.image for f in chosen)
        return not there.image.fault if there.image else bool(here.image)

    def can(self, key):
        return self.buttons[key].instate(["!disabled"])

    # --- what the buttons do ---

    def work(self, work, text=None):
        """WORK(step, clash) in the background; TEXT(its result) is said."""
        def job_work(job):
            answers = []

            def step():
                if job.cancelled():
                    raise Cancelled(_("Stopped. Nothing on the disk image was changed."))

            def clash(name):
                if not answers:
                    answers.append("replace" if job.ask(
                        _("{name} is there already. Replace it, and all others that are there "
                          "already? No keeps those that are there.").format(name=name)) else "skip")
                return answers[0]
            return work(step, clash)

        def done(result):
            self.shown()
            if text:
                self.app.say(text(result))

        def failed(error):
            self.shown()
            if not isinstance(error, Cancelled):
                self.app.show_error(str(error))
        self.app.run_job(job_work, done, failed=failed)

    def copy(self):
        self.enable()
        if not self.can("copy"):
            return
        here, there = self.pane.place, self.other().place
        chosen, image, target = self.pane.chosen(), here.image, there.image
        if here.stick:
            self.from_stick(chosen)
            return
        if there.stick:
            self.send([f.path for f in chosen], there, self.other())
            return
        if not image:
            self.bring([f.path for f in chosen], there)
            return
        if target is image and there.folder == here.folder:
            self.app.show_info(_("Both sides show the same folder."))
            return
        folder = there.folder if target else there.pc

        def work(step, clash):
            if target:
                return target.add(image.items(chosen, step), folder, clash, step)
            return len(image.extract(chosen, folder, clash, step))
        self.work(work, copied_text)

    def bring(self, files, place):
        """FILES of the PC into the image PLACE shows."""
        convert, notes = None, []
        n = len(geosdoc.convertible(files))
        if n and self.app.ask(ngettext(
                "{n} file can become a GEOS document (Word and Markdown for geoWrite, pictures for "
                "geoPaint). Convert it? No copies it as it is.",
                "{n} files can become GEOS documents (Word and Markdown for geoWrite, pictures for "
                "geoPaint). Convert them? No copies them as they are.", n).format(n=n)):
            def convert(path):
                return geosdoc.make(path, notes.append)

        def said(n):
            for note in notes:
                self.app.say(note)
            return copied_text(n)
        image, folder = place.image, place.folder
        self.work(lambda step, clash: image.add(diskimage.from_pc(files, step, convert), folder, clash, step), said)

    def dropped(self, pane, files):
        """FILES dragged here from the PC's own file manager."""
        place, files = pane.place, [os.path.normpath(f) for f in files if os.path.exists(f)]
        if not files or self.app.job:
            return
        images = [f for f in files if f.lower().endswith(IMAGES) and os.path.isfile(f)]
        self.activate(pane.number)
        if place.stick:
            if len(images) < len(files) or place.remote == "/":
                self.app.show_info(_("Only disk images can be copied to the Ultimate, into a folder of it."))
            else:
                self.send(files, place, pane)
        elif place.image and not place.image.fault:
            self.bring(files, place)
        elif place.image:
            self.app.show_error(place.image.fault)
        elif images:                            # (a pane with a PC folder: shown there)
            pane.open_image(images[0])
        else:
            place.pc = files[0] if os.path.isdir(files[0]) else os.path.dirname(files[0])
            pane.go()

    def from_stick(self, chosen):
        """Files of the Ultimate to the PC."""
        here, folder = self.pane.place, self.other().place.pc
        address, remote, total = here.stick["address"], here.remote, sum(f.size for f in chosen)
        old = [f.name for f in chosen if os.path.lexists(os.path.join(folder, f.name))]
        if old and not self.app.ask(_("Replace these files on the PC?") + "\n\n" + names_list(old)):
            chosen = [f for f in chosen if f.name not in old]
        if not chosen:
            return

        def work(job):
            before = 0
            with self.app.stick(address) as stick:
                for f in chosen:
                    def step(n, before=before):
                        if job.cancelled():
                            raise Cancelled(_("Stopped."))
                        job.progress(before + n, total)
                    data = stick.read(remote, f.name, MAX_REMOTE, step)
                    if len(data) != f.size:
                        raise CompanionError(_("{name} did not arrive whole.").format(name=f.name))
                    try:
                        path = os.path.join(folder, os.path.basename(f.name))
                        diskimage.replace(path, path + ".part", data)
                    except OSError as e:
                        raise CompanionError(str(e)) from e
                    before += f.size
            return len(chosen)
        self.copied(work, address)

    def send(self, paths, there, pane):
        """Disk images of the PC to the Ultimate, each checked there. One that is
        there already is replaced only while GeoUltra does not run: it could have
        it open and write old blocks into the new one."""
        u, remote = there.stick, there.remote
        address, total = u["address"], 2 * sum(os.path.getsize(p) for p in paths) or 1

        def work(job):
            before = 0
            with self.app.stick(address) as stick:
                names = stick.listing(remote)
                old = [n for n in map(os.path.basename, paths) if n.lower() in names]
                if old and not self.may_replace(job, u, old):
                    raise Cancelled(_("Nothing was copied."))
                for path in paths:
                    def step(n, before=before):
                        if job.cancelled():
                            raise Cancelled(_("Stopped."))
                        job.progress(before + n, total)
                    try:
                        with open(path, "rb") as file:
                            data = file.read(MAX_REMOTE + 1)
                    except OSError as e:
                        raise CompanionError(str(e)) from e
                    DiskImage(path)                     # (it must be one)
                    name = os.path.basename(path)
                    stick.write_image(remote, name, data, name in old, step)
                    before += 2 * len(data)
            return len(paths)
        self.copied(work, address, pane)

    def may_replace(self, job, u, names):
        """Asked in the background job. A C128's memory is not read: at 2 MHz
        that can change it."""
        state = None
        if u["machine"] != "C128":
            try:
                state = self.app.rest(u["address"]).geos_state()
            except NeedPassword:
                raise
            except CompanionError:
                pass                            # (then the question says so)
        if state == ultimate.RUNNING:
            raise CompanionError(_(
                "GeoUltra (or GEOS) is running on {name} and may have the disk image open. Nothing was "
                "copied. Leave GeoUltra and switch the computer off and on first, or copy it under "
                "another name.").format(name=u["name"]))
        question = _("Replace these disk images on {name}?").format(name=u["name"]) + "\n\n" + names_list(names)
        if state != ultimate.STOPPED:
            question += "\n\n" + _("Only when GeoUltra is not running there: it could damage them.")
        return job.ask(question)

    def copied(self, work, address, target=None):
        """WORK for whole files, then the lists anew (TARGET: a stick's pane)."""
        def end():
            if target:
                target.to_stick(target.place.stick, target.place.remote, focus=False)
            else:
                self.shown()

        def done(n):
            self.app.say(copied_text(n))
            end()

        def failed(error):
            if not isinstance(error, Cancelled):
                self.app.show_error(str(error))
            self.shown()
        self.app.run_job(work, done, address, failed)

    def delete(self):
        self.enable()
        if not self.can("delete"):
            return
        image, chosen = self.pane.place.image, self.pane.chosen()
        question = ngettext("Delete {n} entry from the disk image?", "Delete {n} entries from the disk image?",
                            len(chosen)).format(n=len(chosen)) + "\n\n" + names_list([f.name for f in chosen])
        if any(f.folder for f in chosen):
            question += "\n\n" + _("A folder is deleted with everything in it.")
        if self.app.ask(question):
            self.work(lambda step, clash: image.delete(chosen, step))

    def ask_name(self, title, text, old=""):
        """A question for a name (a method, so that a test can answer it)."""
        with self.app.over_front() as parent:
            return simpledialog.askstring(title, text, initialvalue=old, parent=parent)

    def rename(self):
        self.enable()
        if not self.can("rename"):
            return
        place, (f,) = self.pane.place, self.pane.chosen()
        name = self.ask_name(_("Rename"), _("New name (1 to 16 characters):"), f.name)
        if name:
            self.work(lambda step, clash: place.image.rename(f, name, place.folder))

    def new_folder(self):
        place = self.pane.place
        name = self.ask_name(_("New folder"), _("Name of the folder (1 to 16 characters):"))
        if name:
            self.work(lambda step, clash: place.image.make_folder(name, place.folder))

    def move(self, by):
        """The chosen files BY places on in their folder."""
        self.enable()
        place, chosen = self.pane.place, self.pane.chosen()
        if self.can("order") and chosen:
            self.unsorted()
            self.work(lambda step, clash: place.image.move(chosen, by, place.folder))

    def unsorted(self):
        """The image's own order is about to change: shown as it is there."""
        for pane in self.panes:
            if pane.place.image is self.pane.place.image:
                pane.sorted = None

    def sort(self, key):
        self.enable()
        place = self.pane.place
        if self.can("order"):
            self.unsorted()
            self.work(lambda step, clash: place.image.order(lambda entries: sorted(entries, key=key), place.folder))

    def by_name(self):
        self.sort(lambda e: (not e.folder, e.name.lower()))

    def by_kind(self):
        """Folders, then as GEOS numbers its file types, by name in each."""
        self.sort(lambda e: (not e.folder, e.geos or 256, e.name.lower()))

    def undo(self):
        self.enable()
        if self.can("undo"):
            image = self.pane.place.image
            self.work(lambda step, clash: image.undo(), lambda _r: _("The last change was undone."))

    def new_image(self):
        NewBox(self)

    def file_menu(self, pane):
        """The right button's menu: the same commands as the buttons'."""
        menu, chosen = tk.Menu(self, tearoff=False), pane.chosen()
        inside = len(chosen) == 1 and (chosen[0].folder or not pane.place.image and chosen[0].image)
        for text, key, command, on in (
                (_("Open"), "Return", pane.open, inside),
                (_("Show the file..."), "", self.about, self.can("about")),
                (_("Save as..."), "", self.save_as, self.can("save")),
                (_("Copy to the other side"), "F5", self.copy, self.can("copy")),
                (_("Rename..."), "F2", self.rename, self.can("rename")),
                (_("Delete..."), "Del", self.delete, self.can("delete"))):
            menu.add_command(label=text, accelerator=key, command=command, state="normal" if on else "disabled")
        return menu

    def about(self):
        """The box with what is in the chosen file, or None."""
        self.enable()
        if not self.can("about"):
            return None
        f = self.pane.chosen()[0]
        if f.copies:
            return AboutBox(self, f)
        self.app.show_info(_("{name} is a {kind} file; the Companion cannot read those.")
                           .format(name=f.name, kind=f.cbm))
        return None

    def save_as(self):
        """The file's box, and at once its question where to save (a kind that
        cannot be shown: the box says so)."""
        box = self.about()
        if box and box.view:
            box.save()


class NewBox(Box):
    """A new, empty disk image."""

    def __init__(self, tab):
        super().__init__(tab.app, _("New disk image"))
        self.tab, body = tab, self.body
        self.pane = tab.pane
        self.kind = tk.StringVar(self, "d81")
        self.name, self.size = tk.StringVar(self, _("My disk")), tk.IntVar(self, 8)
        self.name.trace_add("write", lambda *a: self.refresh())
        body.columnconfigure(1, weight=1)
        ttk.Label(body, text=_("Name (1 to 16 characters):")).grid(row=0, column=0, sticky="w")
        entry = ttk.Entry(body, textvariable=self.name, width=24)
        entry.grid(row=0, column=1, sticky="ew", padx=(PAD, 0))
        for row, (kind, text) in enumerate((("d64", _("D64: 165 KB, one side of a 1541 disk")),
                                            ("d71", _("D71: 330 KB, a 1571 disk")),
                                            ("d81", _("D81: 790 KB, a 1581 disk")),
                                            ("dnp", _("DNP: up to 16 MB, with folders"))), 1):
            ttk.Radiobutton(body, text=text, value=kind, variable=self.kind, command=self.refresh).grid(
                row=row, column=0, columnspan=2, sticky="w", pady=(PAD // 2, 0))
        size = ttk.Frame(body)
        size.grid(row=5, column=0, columnspan=2, sticky="w", pady=(PAD // 2, 0), padx=(3 * PAD, 0))
        ttk.Label(size, text=_("Size of the DNP in units of 64 KB (2 to 255):")).pack(side="left")
        self.spin = ttk.Spinbox(size, from_=2, to=255, textvariable=self.size, width=5)
        self.spin.pack(side="left", padx=(PAD, 0))
        self.state = wrapping(body)
        self.state.grid(row=6, column=0, columnspan=2, sticky="ew", pady=(PAD, 0))
        buttons = ttk.Frame(body)
        buttons.grid(row=7, column=0, columnspan=2, sticky="e", pady=(PAD, 0))
        ttk.Button(buttons, text=_("Make it"), command=self.ok).pack(side="left")
        ttk.Button(buttons, text=_("Cancel"), command=self.close).pack(side="left", padx=(PAD, 0))
        self.bind("<Return>", lambda e: self.ok())
        self.refresh()
        self.ready(entry)

    def path(self):
        base = "".join("_" if c in '\\/:*?"<>|' else c for c in self.name.get()).strip(" .")
        return os.path.join(self.pane.place.pc, (base or "disk") + "." + self.kind.get())

    def refresh(self):
        self.spin.state(["!disabled" if self.kind.get() == "dnp" else "disabled"])
        self.state["text"] = _("Will be saved as: {file}").format(file=self.path())

    def ok(self):
        try:
            tracks = None
            if self.kind.get() == "dnp":
                try:
                    tracks = self.size.get()
                except tk.TclError:
                    tracks = 0
                if not 2 <= tracks <= 255:
                    raise CompanionError(_("The size of a DNP is 2 to 255 units."))
            image = diskimage.create(self.path(), self.name.get(), tracks)
        except CompanionError as e:
            self.state["text"] = str(e)
            return
        self.pane.place.image, self.pane.place.way, self.pane.place.stick = image, [], None
        self.destroy()
        self.tab.shown()
        self.pane.list.focus_set()
        self.app.say(_("{file} was made.").format(file=os.path.basename(image.path)))


def details(entry, file):
    """(title, text) lines: what a file's directory entry and its GEOS header
    block say."""
    header, lines = file.header if entry.geos else None, []
    lines.append((_("Kind:"), geos_types().get(entry.geos) or entry.cbm))
    if file.records is None:
        size = len(file.data)
    else:
        size = sum(len(r) for r in file.records if r is not None)
    lines.append((_("Size:"), _("{bytes} bytes, {blocks} blocks").format(bytes=size, blocks=entry.blocks)))
    if header:
        lines.append((_("Class:"), text_at(header, CLASS_AT, 20)))
        if entry.geos in (5, 6, 14):            # (only programs have an author there)
            lines.append((_("Author:"), text_at(header, AUTHOR_AT, 20)))
    if entry.date:
        lines.append((_("Date:"), "%04d-%02d-%02d %02d:%02d" % entry.date))
    if file.records is not None:
        sizes = ["%d: %d" % (n, len(r)) for n, r in enumerate(file.records) if r is not None]
        text = ", ".join(sizes[:RECORDS_SHOWN]) + (", ..." if len(sizes) > RECORDS_SHOWN else "")
        lines.append((_("Records:"), "%d (%s)" % (len(sizes), text)))
    if header and text_at(header, ABOUT_AT, 96):
        lines.append((_("Description:"), text_at(header, ABOUT_AT, 96)))
    return lines


class AboutBox(Box):
    """A file's details and, where the Companion can read it, what is in it
    (viewer.py), with the files before and after it in the same list."""

    def __init__(self, tab, entry):
        super().__init__(tab.app, entry.name)
        self.tab, self.image = tab, tab.pane.place.image
        self.entries = [f for f in tab.pane.lines.values() if not f.folder and f.copies]
        self.at = self.entries.index(entry)
        body = self.body
        body.columnconfigure(0, weight=1)
        body.rowconfigure(1, weight=1)
        self.top = ttk.Frame(body)
        self.top.grid(row=0, column=0, sticky="ew")
        self.shown = ttk.Frame(body, width=VIEW_SIZE[0], height=VIEW_SIZE[1])
        self.shown.grid(row=1, column=0, sticky="nsew", pady=(PAD, 0))
        self.shown.grid_propagate(False)        # (the box keeps its size from file to file)
        self.shown.columnconfigure(0, weight=1)
        self.shown.rowconfigure(0, weight=1)
        row = ttk.Frame(body)
        row.grid(row=2, column=0, sticky="ew", pady=(PAD, 0))
        row.columnconfigure(4, weight=1)
        self.buttons = {}
        for column, key, text, command in ((0, "before", _("Previous file"), lambda: self.step(-1)),
                                           (1, "after", _("Next file"), lambda: self.step(1)),
                                           (2, "save", _("Save as..."), self.save), (5, "close", _("Close"), self.close)):
            self.buttons[key] = ttk.Button(row, text=text, command=command)
            self.buttons[key].grid(row=0, column=column, sticky="e", padx=(0, PAD) if column < 5 else 0)
        self.pictures = ttk.Frame(body)
        self.pictures.grid(row=3, column=0, sticky="w", pady=(PAD // 2, 0))
        self.turn = [ttk.Button(self.pictures, text=text, command=lambda by=by: self.leaf(by))
                     for text, by in ((_("Previous picture"), -1), (_("Next picture"), 1))]
        self.which = ttk.Label(self.pictures)
        for column, widget in enumerate((*self.turn, self.which)):
            widget.grid(row=0, column=column, padx=(0, PAD))
        self.bind("<Prior>", lambda e: self.step(-1))
        self.bind("<Next>", lambda e: self.step(1))
        self.fill()
        self.ready(self.buttons["close"])

    def step(self, by):
        if 0 <= self.at + by < len(self.entries):
            self.at += by
            self.fill()

    def fill(self):
        """The box for the file at self.at."""
        entry = self.entry = self.entries[self.at]
        self.title(entry.name)
        for widget in (*self.top.winfo_children(), *self.shown.winfo_children()):
            widget.destroy()
        self.view, self.number, problem = None, 0, ""
        try:
            self.file = self.image.read(entry)
            self.lines = details(entry, self.file)
            self.view = viewer.view(self.file)
        except CompanionError as e:
            problem = str(e)
            self.file = getattr(self, "file", None)
            self.lines = [(_("Kind:"), geos_types().get(entry.geos) or entry.cbm)]
        header = self.file.header if self.file and entry.geos and not problem else None
        self.top.columnconfigure(2, weight=1)
        if header:
            self.icon = icon_image(self, header[AT:AT + 63], 2)
            tk.Label(self.top, image=self.icon, borderwidth=0).grid(row=0, column=0, rowspan=3, sticky="nw", padx=(0, PAD))
        ttk.Label(self.top, text=entry.name, font="TkHeadingFont").grid(row=0, column=1, columnspan=2, sticky="w")
        for row, (title, text) in enumerate(self.lines, 1):
            ttk.Label(self.top, text=title).grid(row=row, column=1, sticky="nw", padx=(0, PAD))
            wrapping(self.top, text=text).grid(row=row, column=2, sticky="ew")
        for key, by in (("before", -1), ("after", 1)):
            self.buttons[key].state(["!disabled" if 0 <= self.at + by < len(self.entries) else "disabled"])
        self.buttons["save"].state(["!disabled" if self.view else "disabled"])
        if self.view and self.view.text is not None:
            self.show_text(self.view.text)
        elif self.view:
            self.canvas = scrolled(self.shown, tk.Canvas(self.shown, background="#ffffff", highlightthickness=0))
            self.leaf(0)
        else:
            wrapping(self.shown, text=problem or _("The Companion cannot show what is in this kind of file.")
                     ).grid(row=0, column=0, sticky="new")
        if self.view and len(self.view.pictures) > 1:
            self.pictures.grid()
        else:
            self.pictures.grid_remove()

    def show_text(self, text):
        box = scrolled(self.shown, tk.Text(self.shown, wrap="word", font="TkFixedFont", relief="flat",
                                           padx=PAD, pady=PAD), sideways=False)
        box.insert("1.0", text)
        box.configure(state="disabled")

    def leaf(self, by):
        """To another picture of the file."""
        pictures = self.view.pictures
        self.number = min(max(self.number + by, 0), len(pictures) - 1)
        p = pictures[self.number]
        # (kept in the box: tkinter does not keep it; small ones twice as large)
        self.photo = tk.PhotoImage(master=self, data=p.ppm(), format="PPM")
        if 2 * p.width <= VIEW_SIZE[0] and 2 * p.height <= VIEW_SIZE[1]:
            self.photo = self.photo.zoom(2)
        self.canvas.delete("all")
        self.canvas.create_image(0, 0, image=self.photo, anchor="nw")
        self.canvas.configure(scrollregion=(0, 0, self.photo.width(), self.photo.height()))
        self.which["text"] = _("{n} of {all}").format(n=self.number + 1, all=len(pictures)) + (
            ": " + p.name if p.name else "")
        for button, on in zip(self.turn, (self.number > 0, self.number < len(pictures) - 1), strict=True):
            button.state(["!disabled" if on else "disabled"])

    def save(self):
        """The file for other programs, in a format that fits it."""
        names = {"pdf": _("PDF"), "docx": _("Word document"), "md": _("Markdown text"), "txt": _("Text"),
                 "png": _("Picture (PNG)")}
        path = self.ask_file([(names[k], "*." + k) for k in self.view.formats])
        if not path:
            return
        kind = os.path.splitext(path)[1].lower()[1:]
        asked = [path]                          # (the box to choose the file asked about that one)
        if kind not in self.view.formats:
            kind = self.view.formats[0]
            path += "." + kind
        also = [path] + ([viewer.pictures_folder(path)] if kind == "md" else [])
        old = [os.path.basename(p) for p in also if p not in asked and os.path.lexists(p)]
        if old and not self.app.ask(_("Replace these files on the PC?") + "\n\n" + names_list(old)):
            return
        picture = self.view.pictures[self.number] if self.view.pictures else None
        try:
            notes = viewer.save(self.image, self.file, kind, path, picture)
        except CompanionError as e:
            self.app.show_error(str(e))
            return
        for note in notes:
            self.app.say(note)
        self.app.say(_("Saved: {file}").format(file=path))
        self.tab.shown()

    def ask_file(self, types):
        """Where to save (a method, so that a test can answer it)."""
        base = os.path.splitext(diskimage.pc_name(self.entry))[0]
        return filedialog.asksaveasfilename(parent=self, initialdir=self.tab.other().place.pc,
                                            initialfile=base + types[0][1][1:],
                                            defaultextension=types[0][1][1:], filetypes=types)


def scrolled(parent, widget, sideways=True):
    """WIDGET in its parent's only cell, with scroll bars."""
    widget.grid(row=0, column=0, sticky="nsew")
    down = ttk.Scrollbar(parent, command=widget.yview)
    down.grid(row=0, column=1, sticky="ns")
    widget.configure(yscrollcommand=down.set)
    if sideways:
        across = ttk.Scrollbar(parent, orient="horizontal", command=widget.xview)
        across.grid(row=1, column=0, sticky="ew")
        widget.configure(xscrollcommand=across.set)
    return widget
