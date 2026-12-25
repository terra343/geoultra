"""The window's tab "Pointers" (docs/design/COMPANION.md): the list on the
Ultimate, the drawing, and the box for a picture or sprites being imported.
What it does with them is in pointers.py.
"""
import os
import tkinter as tk
from tkinter import filedialog, simpledialog, ttk

from . import pointers
from .errors import CompanionError
from .i18n import _
from .pointers import CLEAR, EDGE, H80, INK, W80, H, W
from .window import PAD, Box, wrapping

CELL = 12                               # of a dot in 40 columns
CELL80 = 16, 32                         # in 80 columns: half as wide as high
# the C64's colours as on GeoUltra's desktop pictures (gptool's PALETTE)
COLOURS = ("#000000", "#ffffff", "#68372b", "#70a4b2", "#6f3d86", "#588d43", "#352879", "#b8c76f",
           "#6f4f25", "#433900", "#9a6759", "#444444", "#6c6c6c", "#9ad284", "#6c5eb5", "#959595")
DEFAULT = 6                             # blue: GeoUltra's pointer when none is chosen (info.s)
PAPER, GRID, SPOT = "#e4e4e4", "#c0c0c0", "#d02020"
LARGEST = 512                           # a picture's side, while importing
SPRITE_FILES = (".spd", ".prg", ".bin", ".spr", ".raw")


def colour_names():
    return [_("black"), _("white"), _("red"), _("cyan"), _("purple"), _("green"), _("blue"),
            _("yellow"), _("orange"), _("brown"), _("light red"), _("dark grey"), _("grey"),
            _("light green"), _("light blue"), _("light grey")]


def pixels_of(master, path):
    """The picture's rows of (r, g, b, a): with Pillow what it reads, without
    it PNG and GIF by tkinter."""
    try:
        from PIL import Image
    except ImportError:
        Image = None                    # noqa: N806
    try:
        if Image:
            with Image.open(path) as im:
                if im.width * im.height > 50_000_000:
                    raise pointers.BadPicture(_("The picture is too large."))
                im = im.convert("RGBA")
                im.thumbnail((LARGEST, LARGEST))
                data = im.tobytes()
                line = im.width * 4
                return [[tuple(data[i:i + 4]) for i in range(y * line, (y + 1) * line, 4)]
                        for y in range(im.height)]
        im = tk.PhotoImage(master=master, file=path)
        if max(im.width(), im.height()) > LARGEST:
            raise pointers.BadPicture(
                _("Without Pillow (pip install pillow) a picture can have at most {n} x {n} "
                  "pixels.").format(n=LARGEST))
        return [[(*im.get(x, y), 0 if im.transparency_get(x, y) else 255)
                 for x in range(im.width())] for y in range(im.height())]
    except (OSError, ValueError, SyntaxError, tk.TclError) as e:
        raise pointers.BadPicture(_("The Companion cannot read this picture.")) from e
    except Exception as e:              # (Pillow's own: a decompression bomb)
        if isinstance(e, CompanionError):
            raise
        raise pointers.BadPicture(_("The Companion cannot read this picture.")) from e


def draw(canvas, picture, cell, ink="#000000", spot=True, grid=True):
    """The whole PICTURE on CANVAS."""
    canvas.delete("all")
    cw, ch = cell
    fill = {INK: ink, EDGE: "#ffffff", CLEAR: PAPER}
    line = GRID if grid else ""
    for y, row in enumerate(picture.rows):
        for x, dot in enumerate(row):
            canvas.create_rectangle(x * cw, y * ch, (x + 1) * cw, (y + 1) * ch, fill=fill[dot],
                                    outline=line or fill[dot])
    if spot:
        x, y = picture.hot
        canvas.create_rectangle(x * cw + 1, y * ch + 1, (x + 1) * cw - 1, (y + 1) * ch - 1,
                                outline=SPOT, width=2)


class PointerTab(ttk.Frame):
    def __init__(self, parent, app):
        super().__init__(parent, padding=PAD)
        self.app, self.editor = app, app.pointer_editor
        self.last = None                # the dot the mouse was on
        self.columnconfigure(0, weight=1)
        self.rowconfigure(1, weight=1)
        self.about = wrapping(self)
        self.about.grid(row=0, column=0, columnspan=3, sticky="ew", pady=(0, PAD))
        self.build_files().grid(row=1, column=0, sticky="nsew", padx=(0, 2 * PAD))
        self.build_drawing().grid(row=1, column=1, sticky="n", padx=(0, 2 * PAD))
        self.build_tools().grid(row=1, column=2, sticky="n")
        self.show()

    # --- what is in the tab ---

    def build_files(self):
        box = ttk.Frame(self)
        box.columnconfigure((0, 1), weight=1)
        box.rowconfigure(1, weight=1)
        ttk.Label(box, text=_("On the Ultimate:")).grid(row=0, columnspan=2, sticky="w")
        self.list = tk.Listbox(box, height=6, width=22, exportselection=False)
        self.list.grid(row=1, columnspan=2, sticky="nsew")
        for name in self.app.pointer_names:
            self.list.insert("end", name)
        self.list.bind("<<ListboxSelect>>", lambda e: self.app.refresh())
        self.list.bind("<Double-1>", lambda e: self.open())
        ttk.Label(box, text=_("Name:")).grid(row=5, columnspan=2, sticky="w", pady=(PAD, 0))
        self.name = ttk.Entry(box, textvariable=self.app.pointer_name, width=18)
        self.name.grid(row=6, columnspan=2, sticky="ew", pady=(0, PAD // 2))
        self.buttons = {}
        for row, column, key, text, command in (
                (2, 0, "list", _("Show the list"), self.fetch_list),
                (2, 1, "open", _("Open"), self.open),
                (3, 0, "rename", _("Rename..."), self.rename),
                (3, 1, "delete", _("Delete..."), self.delete),
                (7, 0, "save", _("Save on the Ultimate"), self.save),
                (8, 0, "open_pc", _("Open file..."), self.open_file),
                (8, 1, "save_pc", _("Save file..."), self.save_file)):
            self.buttons[key] = ttk.Button(box, text=text, command=command)
            self.buttons[key].grid(row=row, column=column, columnspan=2 if key == "save" else 1,
                                   sticky="ew", pady=(PAD // 2, 0),
                                   padx=(0, PAD // 2) if not column and key != "save" else 0)
        return box

    def build_drawing(self):
        box = ttk.Frame(self)
        for i, (value, text) in enumerate(((False, _("40 columns")), (True, _("80 columns")))):
            ttk.Radiobutton(box, text=text, value=value, variable=self.app.pointer_wide,
                            command=self.show).grid(row=0, column=i, sticky="w", padx=(0, PAD))
        self.canvas = tk.Canvas(box, width=W * CELL, height=H * CELL + 4, background=PAPER,
                                highlightthickness=1, highlightbackground=GRID, takefocus=1)
        self.canvas.grid(row=1, column=0, columnspan=2, pady=(PAD // 2, PAD))
        for button in (1, 2, 3):
            self.canvas.bind("<ButtonPress-%d>" % button, self.press)
            self.canvas.bind("<B%d-Motion>" % button, self.moved)
        for key in ("Control", "Command"):
            try:
                self.canvas.bind("<%s-z>" % key, lambda e: self.undo())
                self.canvas.bind("<%s-y>" % key, lambda e: self.redo())
            except tk.TclError:
                pass                    # (Command: macOS only)
        for key, step in (("Left", (-1, 0)), ("Right", (1, 0)), ("Up", (0, -1)), ("Down", (0, 1))):
            self.canvas.bind("<%s>" % key, lambda e, s=step: self.change("shifted", *s))
        ttk.Label(box, text=_("As large as on the screen:")).grid(row=2, columnspan=2, sticky="w")
        self.preview = tk.Canvas(box, width=160, height=52, highlightthickness=0)
        self.preview.grid(row=3, column=0, columnspan=2, sticky="w")
        return box

    def build_tools(self):
        box = ttk.Frame(self)
        box.columnconfigure((0, 1), weight=1)
        self.tool = self.app.pointer_tool       # (not this tab's: Box.destroy says why)
        self.tool_buttons = {}
        for i, (value, text) in enumerate((
                (INK, _("Draw")), (CLEAR, _("Erase")), (EDGE, _("White")), ("hot", _("Hot spot")))):
            button = ttk.Radiobutton(box, text=text, value=value, variable=self.tool)
            button.grid(row=i // 2, column=i % 2, sticky="w")
            self.tool_buttons[value] = button
        self.tools = {}
        for row, column, key, text, command in (
                (2, 0, "undo", _("Undo"), self.undo),
                (2, 1, "redo", _("Redo"), self.redo),
                (3, 0, "mirrored", _("Mirror"), lambda: self.change("mirrored")),
                (3, 1, "flipped", _("Turn over"), lambda: self.change("flipped")),
                (4, 0, "inverted", _("Invert"), lambda: self.change("inverted")),
                (4, 1, "cleared", _("Clear"), lambda: self.change("cleared")),
                (6, 0, "edge", _("White edge"), lambda: self.change("edged")),
                (6, 1, "make80", _("From 40 columns"), self.make_80),
                (9, 0, "import", _("Import..."), self.import_file)):
            self.tools[key] = ttk.Button(box, text=text, command=command)
            self.tools[key].grid(row=row, column=column, sticky="ew", pady=(PAD // 2, 0),
                                 padx=(0, PAD // 2) if not column else 0)
        moves = ttk.Frame(box)
        moves.grid(row=5, column=0, columnspan=2, sticky="w", pady=(PAD // 2, 0))
        ttk.Label(moves, text=_("Move:")).pack(side="left", padx=(0, PAD // 2))
        self.moves = [ttk.Button(moves, text=arrow, width=3,
                                 command=lambda s=step: self.change("shifted", *s))
                      for arrow, step in (("\u2190", (-1, 0)), ("\u2192", (1, 0)),
                                          ("\u2191", (0, -1)), ("\u2193", (0, 1)))]
        for button in self.moves:
            button.pack(side="left")
        ttk.Label(box, text=_("Colour in 40 columns:")).grid(row=7, column=0, columnspan=2, sticky="w",
                                                             pady=(PAD, 0))
        self.colour = ttk.Combobox(box, state="readonly", values=[_("as in Settings"), *colour_names()],
                                   width=18)
        self.colour.grid(row=8, column=0, columnspan=2, sticky="ew")
        self.colour.bind("<<ComboboxSelected>>", lambda e: self.chose_colour())
        self.new = ttk.Menubutton(box, text=_("New"))
        menu = tk.Menu(self.new, tearoff=False)
        for i, text in enumerate((_("Empty"), _("Classic arrow"), _("Large arrow"), _("Hand"),
                                  _("Crosshair"))):
            menu.add_command(label=text, command=lambda n=i: self.start(n))
        self.new["menu"] = self.new_menu = menu
        self.new.grid(row=9, column=1, sticky="ew", pady=(PAD // 2, 0))
        return box

    # --- shown ---

    @property
    def wide(self):
        return self.app.pointer_wide.get()

    @property
    def picture(self):
        """The one being drawn."""
        now = self.editor.now
        return (now.wide or pointers.blank(W80, H80)) if self.wide else now.main

    def cell(self):
        return CELL80 if self.wide else (CELL, CELL)

    def show(self):
        """The drawing and its buttons after any change."""
        now = self.editor.now
        ink = "#000000" if self.wide else COLOURS[DEFAULT if now.colour is None else now.colour]
        draw(self.canvas, self.picture, self.cell(), ink)
        self.draw_preview(ink)
        self.colour.current(0 if now.colour is None else now.colour + 1)
        if self.tool.get() == EDGE and not self.wide:
            self.tool.set(INK)
        self.refresh()

    def draw_preview(self, ink):
        """On light and on black ground, two PC pixels a dot (in 80 columns one
        wide, two high): about what a screen shows."""
        c, picture = self.preview, self.picture
        c.delete("all")
        cw, ch = (1, 2) if self.wide else (2, 2)
        fill = {INK: ink, EDGE: "#ffffff"}
        for left, ground in ((0, "#b2b2b2"), (80, "#000000")):
            c.create_rectangle(left, 0, left + 79, 51, fill=ground, outline=ground)
            for y, row in enumerate(picture.rows):
                for x, dot in enumerate(row):
                    if dot != CLEAR:
                        at = left + 14 + x * cw, 5 + y * ch
                        c.create_rectangle(*at, at[0] + cw, at[1] + ch, fill=fill[dot], width=0)

    def chosen(self):
        at = self.list.curselection()
        return self.list.get(at[0]) if at else None

    def refresh(self):
        busy, u, now = self.app.job is not None, self.app.chosen(), self.editor.now

        def enable(widget, on):
            widget.state(["!disabled" if on and not busy else "disabled"])
        for key, on in (("list", u), ("open", u and self.chosen()), ("rename", u and self.chosen()),
                        ("delete", u and self.chosen()), ("save", u), ("open_pc", True), ("save_pc", True)):
            enable(self.buttons[key], on)
        empty = self.picture.empty
        for key, on in (("undo", self.editor.back), ("redo", self.editor.forth), ("edge", self.wide and not empty),
                        ("make80", self.wide and not now.main.empty), ("import", True),
                        ("mirrored", not empty), ("flipped", not empty), ("cleared", not empty),
                        ("inverted", True)):
            enable(self.tools[key], on)
        for button in self.moves:
            enable(button, not empty)
        enable(self.tool_buttons[EDGE], self.wide)
        enable(self.new, True)
        if not self.wide:
            text = _("Draw with the left mouse button, erase with the right one. The red frame is the hot "
                     "spot: the dot that points.")
        elif now.wide is None or now.wide.empty:
            text = _("GeoUltra128's 80 columns show 16 x 8 dots, half as wide. Without a picture here "
                     "they show the classic arrow.")
        else:
            text = _("GeoUltra128's 80 columns show 16 x 8 dots, half as wide: black, white, or what is "
                     "behind. A white edge keeps the pointer visible on black.")
        self.about["text"] = text

    # --- drawing ---

    def put(self, picture, join=False):
        now = self.editor.now
        self.editor.put(pointers.replace(now, **{"wide" if self.wide else "main": picture}), join)
        self.show()

    def at(self, event):
        cw, ch = self.cell()
        return event.x // cw, event.y // ch

    def press(self, event):
        self.canvas.focus_set()
        self.last = self.at(event)
        self.stroke(event, self.last, join=False)

    def moved(self, event):
        if self.last:
            here = self.at(event)
            if here != self.last:
                self.stroke(event, here, join=True)

    def stroke(self, event, here, join):
        tool = self.tool.get()
        # (the button of a drag is only in its state bits)
        right = event.num in (2, 3) if not join else bool(event.state & 0x600)
        before = self.editor.now
        if tool == "hot" and not right:
            self.put(self.picture.point(*here), join and self.stroking)
        else:
            self.put(self.picture.line(*self.last, *here, CLEAR if right else tool),
                     join and self.stroking)
        # (the first change of this stroke is the one step that undo takes back)
        self.stroking = (join and self.stroking) or self.editor.now != before
        self.last = here

    stroking = False

    def change(self, what, *args):
        if not self.app.job:
            self.put(getattr(self.picture, what)(*args))

    def make_80(self):
        self.put(pointers.for_80(self.editor.now.main))

    def undo(self):
        self.editor.undo()
        self.show()

    def redo(self):
        self.editor.redo()
        self.show()

    def chose_colour(self):
        at = self.colour.current()
        self.editor.put(pointers.replace(self.editor.now, colour=at - 1 if at else None))
        self.show()

    # --- a new one, files on the PC ---

    def may_leave(self):
        """Is the drawing saved, or may it go?"""
        return not self.editor.changed or self.app.ask(
            _("The pointer you are drawing is not saved. Go on without it?"))

    def begin(self, pointer, name):
        self.editor.start(pointer)
        self.app.pointer_name.set(name)
        self.show()

    def start(self, n):
        if not self.app.job and self.may_leave():
            self.begin(pointers.designs()[n - 1] if n else pointers.Pointer(), "")

    def wanted_name(self):
        """The name to save as; None, after a message, when it cannot be one."""
        name = self.app.pointer_name.get().strip()
        if pointers.good_name(name):
            return name
        self.app.show_error(_("Give the pointer a name first: at most 15 letters, digits, spaces, - or _, "
                              "starting with a letter."))
        self.name.focus_set()
        return None

    def open_file(self):
        path = filedialog.askopenfilename(parent=self, title=_("Open file..."), filetypes=[
            (_("Pointer files"), "*.ini"), (_("All files"), "*")])
        if path and self.may_leave():
            self.load_file(path)

    def load_file(self, path):
        try:
            with open(path, "rb") as f:
                pointer = pointers.load(f.read(pointers.MAX_FILE + 1))
        except (OSError, CompanionError) as e:
            self.app.show_error(getattr(e, "strerror", None) or str(e))
            return
        name = os.path.splitext(os.path.basename(path))[0]
        self.begin(pointer, name if pointers.good_name(name) else "")

    def save_file(self):
        name = self.wanted_name()
        if not name:
            return
        path = filedialog.asksaveasfilename(parent=self, title=_("Save file..."), initialfile=name + ".ini",
                                            defaultextension=".ini",
                                            filetypes=[(_("Pointer files"), "*.ini")])
        if path:
            self.store_file(path, name)

    def store_file(self, path, name):
        try:
            text = self.editor.now.text(name)
            with open(path, "w", encoding="latin-1", newline="") as f:
                f.write(text)
        except (OSError, CompanionError) as e:
            self.app.show_error(getattr(e, "strerror", None) or str(e))
            return
        self.editor.saved()
        self.app.say(_("Pointer saved: {file}").format(file=path))

    def import_file(self):
        path = filedialog.askopenfilename(parent=self, title=_("Import..."), filetypes=[
            (_("Pictures and sprites"), "*.png *.gif *.bmp *.jpg *.jpeg *.webp *.spd *.prg *.bin *.spr *.raw"),
            (_("All files"), "*")])
        if path:
            self.load_import(path)

    def load_import(self, path):
        """The box for PATH, or a message; for a test the box is returned."""
        try:
            if os.path.splitext(path)[1].lower() in SPRITE_FILES:
                if os.path.getsize(path) > pointers.MAX_IMPORT:
                    raise pointers.BadPicture(_("There is no sprite in this file."))
                with open(path, "rb") as f:
                    return SpriteBox(self, pointers.sprites(f.read(), path))
            return PictureBox(self, pointers.darkness(pixels_of(self, path)))
        except (OSError, CompanionError) as e:
            self.app.show_error(getattr(e, "strerror", None) or str(e))
            return None

    # --- the Ultimate ---

    def job(self, work, done):
        """WORK(stick) on the chosen Ultimate, then the list again and
        DONE(what it gave)."""
        u = self.app.chosen()
        if not u or self.app.job:
            return
        address = u["address"]

        def both(_job):
            with self.app.stick(address) as stick:
                return work(stick), pointers.names(stick)

        def end(result):
            self.app.pointer_tab.fill(result[1])
            done(result[0])
        self.app.run_job(both, end, address)

    def fill(self, names):
        """The list; the pointer chosen before stays so."""
        chosen = self.chosen()
        self.app.pointer_names = names
        self.list.delete(0, "end")
        for i, name in enumerate(names):
            self.list.insert("end", name)
            if name == chosen:
                self.list.selection_set(i)
        self.app.refresh()

    def fetch_list(self):
        def done(_nothing):
            if not self.app.pointer_names:
                self.app.say(_("There are no pointers of your own on this Ultimate yet."))
        self.job(lambda stick: None, done)

    def open(self):
        name = self.chosen()
        if not name or self.app.job or not self.may_leave():
            return
        self.job(lambda stick: pointers.read(stick, name),
                 lambda pointer: self.app.pointer_tab.begin(pointer, name))

    def save(self):
        name, u, now = self.wanted_name(), self.app.chosen(), self.editor.now
        if not name or not u:
            return
        try:
            now.text(name)
        except CompanionError as e:
            self.app.show_error(str(e))
            return

        def store():
            def done(_nothing):
                if self.editor.now == now:
                    self.editor.saved()
                self.app.say(_("Pointer {name} saved on {ultimate}. Choose it in GeoUltra in Settings > "
                               "Look > Pointer, with - and + after \"Own\".")
                             .format(name=name, ultimate=u["name"]))
            self.job(lambda stick: pointers.save(stick, name, now), done)

        def looked(there):
            if not there or self.app.ask(_("There is a pointer {name} on the Ultimate already. Replace it?")
                                         .format(name=name)):
                store()
        self.job(lambda stick: pointers.exists(stick, name), looked)

    def rename(self):
        old = self.chosen()
        if not old or self.app.job:
            return
        new = simpledialog.askstring(_("Rename..."), _("New name for {name}:").format(name=old),
                                     parent=self, initialvalue=old)
        new = (new or "").strip()
        if not new or new == old:
            return
        if not pointers.good_name(new):
            self.app.show_error(_("A pointer's name has at most 15 letters, digits, spaces, - or _, and "
                                  "starts with a letter."))
            return
        self.job(lambda stick: pointers.rename(stick, old, new),
                 lambda _n: self.app.say(_("{name} is now called {new}.").format(name=old, new=new)))

    def delete(self):
        name, u = self.chosen(), self.app.chosen()
        if not name or self.app.job:
            return
        if self.app.ask(_("Delete the pointer {name} from {ultimate}?").format(name=name, ultimate=u["name"])):
            self.job(lambda stick: pointers.delete(stick, name),
                     lambda _n: self.app.say(_("Pointer {name} deleted.").format(name=name)))


class ImportBox(Box):
    """What a file gives, before it takes the drawing's place."""

    def __init__(self, tab, title):
        super().__init__(tab.app, title)
        self.tab = tab
        self.body.columnconfigure(0, weight=1)
        self.canvas = tk.Canvas(self.body, width=W * CELL, height=H * CELL + 4, background=PAPER,
                                highlightthickness=1, highlightbackground=GRID)
        self.canvas.grid(row=0, column=0, pady=(0, PAD))
        self.controls = ttk.Frame(self.body)
        self.controls.grid(row=1, column=0, sticky="ew")
        self.note = wrapping(self.body)
        self.note.grid(row=2, column=0, sticky="ew", pady=PAD)
        buttons = ttk.Frame(self.body)
        buttons.grid(row=3, column=0, sticky="e")
        self.take_button = ttk.Button(buttons, text=_("Import"), command=self.take)
        close = ttk.Button(buttons, text=_("Cancel"), command=self.close)
        for button in (self.take_button, close):
            button.pack(side="left", padx=(PAD, 0))


class PictureBox(ImportBox):
    """A picture: how dark a dot must be, and all of it or a part."""

    def __init__(self, tab, dark):
        super().__init__(tab, _("Import a picture"))
        self.dark, self.wide = dark, tab.wide
        width, height = (W80, H80) if self.wide else (W, H)
        large = len(dark[0]) > width or len(dark) > height
        self.limit = tk.DoubleVar(self, 50)
        self.whole = tk.BooleanVar(self, True)
        self.x, self.y = tk.IntVar(self, 0), tk.IntVar(self, 0)
        self.controls.columnconfigure(1, weight=1)
        ttk.Label(self.controls, text=_("Dark from:")).grid(row=0, column=0, sticky="w")
        ttk.Scale(self.controls, from_=2, to=98, variable=self.limit,
                  command=lambda _v: self.show()).grid(row=0, column=1, sticky="ew", padx=(PAD, 0))
        self.places = []
        if large:
            for row, value, text in ((1, True, _("The whole picture, made smaller")),
                                     (2, False, _("A part of it, from this pixel:"))):
                ttk.Radiobutton(self.controls, text=text, value=value, variable=self.whole,
                                command=self.show).grid(row=row, column=0, columnspan=2, sticky="w")
            place = ttk.Frame(self.controls)
            place.grid(row=3, column=0, columnspan=2, sticky="w", padx=(3 * PAD, 0))
            for text, variable, most in (("x", self.x, len(dark[0]) - 1), ("y", self.y, len(dark) - 1)):
                ttk.Label(place, text=text).pack(side="left")
                spin = ttk.Spinbox(place, from_=0, to=most, width=6, textvariable=variable, command=self.show)
                spin.bind("<KeyRelease>", lambda e: self.show())
                spin.pack(side="left", padx=(PAD // 2, PAD))
                self.places.append(spin)
        self.note["text"] = (_("This becomes the picture for 80 columns.") if self.wide else
                             _("This becomes the picture for 40 columns."))
        self.show()
        self.ready(self.take_button)

    def show(self):
        def number(variable):
            try:
                return max(variable.get(), 0)
            except tk.TclError:         # (the field is empty while typing)
                return 0
        part = None if self.whole.get() else (number(self.x), number(self.y))
        self.result = pointers.fit(self.dark, self.limit.get() / 100, self.wide, part)
        draw(self.canvas, self.result, CELL80 if self.wide else (CELL, CELL),
             "#000000" if self.wide else COLOURS[DEFAULT], spot=False)
        self.take_button.state(["disabled" if self.result.empty else "!disabled"])

    def take(self):
        if not self.result.empty:
            self.destroy()
            self.tab.app.pointer_wide.set(self.wide)
            self.tab.put(self.result)


class SpriteBox(ImportBox):
    """One of a file's sprites, for 40 columns."""

    def __init__(self, tab, sprites):
        super().__init__(tab, _("Import a sprite"))
        self.sprites = sprites
        self.number = tk.IntVar(self, 1)
        ttk.Label(self.controls, text=_("Sprite:")).pack(side="left")
        spin = ttk.Spinbox(self.controls, from_=1, to=len(sprites), width=6, textvariable=self.number,
                           command=self.show)
        spin.bind("<KeyRelease>", lambda e: self.show())
        spin.pack(side="left", padx=PAD)
        ttk.Label(self.controls, text=_("of {n}").format(n=len(sprites))).pack(side="left")
        self.show()
        self.ready(spin)

    def show(self):
        try:
            n = self.number.get()
        except tk.TclError:
            n = 0
        self.sprite = self.sprites[n - 1] if 1 <= n <= len(self.sprites) else None
        good = bool(self.sprite) and not self.sprite.multicolour and not self.sprite.picture.empty
        draw(self.canvas, self.sprite.picture if self.sprite else pointers.blank(), (CELL, CELL),
             COLOURS[DEFAULT], spot=False)
        self.take_button.state(["!disabled" if good else "disabled"])
        if self.sprite and self.sprite.multicolour:
            text = _("This is a multicolour sprite. A pointer has one colour, so it cannot be used.")
        elif self.sprite and self.sprite.picture.empty:
            text = _("This sprite is empty.")
        else:
            text = _("This becomes the picture for 40 columns.")
        self.note["text"] = text

    def take(self):
        if self.sprite and not self.sprite.multicolour:
            self.destroy()
            self.tab.app.pointer_wide.set(False)
            self.tab.put(self.sprite.picture)
