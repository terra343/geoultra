"""The file browser's view with GEOS icons, as a desktop shows them, and the
icons themselves. IconView answers to the few calls of ttk.Treeview that
disktab.py uses, so that a pane works the same with either.
"""
import tkinter as tk
import tkinter.font

CELL_W, ICON_W, ICON_H, GAP = 118, 48, 42, 6    # dots: a cell's width, an icon twice its size
MARKED, PLAIN = "#0b57a4", "#ffffff"
AT = 5                                          # an icon in a GEOS header block: 63 bytes

# our own icons for what has none: 24 x 21, # a dot
FOLDER = """
........................
........................
..########..............
.#........#.............
#..........###########..
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
#.....................#.
.#####################..
........................
........................
........................
"""
DISK = """
.######################.
#.####............####.#
#.####............####.#
#.####..........#.####.#
#.####..........#.####.#
#.####..........#.####.#
#.####............####.#
#.####################.#
#......................#
#......................#
#..##################..#
#..#................#..#
#..#.##############.#..#
#..#................#..#
#..#.##############.#..#
#..#................#..#
#..#.##############.#..#
#..#................#..#
#..#................#..#
#..#................#..#
.######################.
"""
PAPER = """
....############........
....#..........##.......
....#..........#.#......
....#..........#..#.....
....#..........#####....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....#..............#....
....################....
"""


def drawn(text):
    """The 63 bytes of one of the drawings above."""
    rows = text.split()
    return b"".join(int(row.replace("#", "1").replace(".", "0"), 2).to_bytes(3, "big") for row in rows)


OWN = {"folder": drawn(FOLDER), "disk": drawn(DISK), "paper": drawn(PAPER)}


def image(master, dots, times=1):
    """A PhotoImage of an icon's 63 bytes, black on white."""
    rgb = b"".join(b"\0\0\0" if dots[n // 8] & 0x80 >> n % 8 else b"\xff\xff\xff" for n in range(24 * 21))
    photo = tk.PhotoImage(master=master, data=b"P6 24 21 255\n" + rgb, format="PPM")
    return photo.zoom(times) if times > 1 else photo


class IconView(tk.Canvas):
    def __init__(self, parent):
        super().__init__(parent, background=PLAIN, highlightthickness=1, takefocus=1, width=200, height=120)
        self.font = tkinter.font.nametofont("TkDefaultFont")
        self.cell_h = ICON_H + 2 * self.font.metrics("linespace") + 3 * GAP
        self.rows, self.marked, self.cursor, self.across = {}, [], "", 1   # rows: id -> (image, name)
        self.bind("<Configure>", lambda e: self.draw())
        self.bind("<Button-4>", lambda e: self.yview_scroll(-1, "units"))
        self.bind("<Button-5>", lambda e: self.yview_scroll(1, "units"))
        self.bind("<MouseWheel>", lambda e: self.yview_scroll(-1 if e.delta > 0 else 1, "units"))
        self.bind("<ButtonPress-1>", self.click)
        for key, by in (("Left", -1), ("Right", 1), ("Up", 0), ("Down", 0)):
            for shift in ("", "Shift-"):
                self.bind("<%s%s>" % (shift, key), lambda e, key=key, by=by, shift=shift: self.move(key, by, shift))
        self.bind("<Control-a>", lambda e: self.selection_set(list(self.rows)))

    # --- as ttk.Treeview ---

    def get_children(self):
        return tuple(self.rows)

    def delete(self, *rows):
        if rows and rows[0] == "all":
            return super().delete("all")
        for row in rows:
            self.rows.pop(row, None)
        self.marked = [m for m in self.marked if m in self.rows]
        if self.cursor not in self.rows:
            self.cursor = ""
        return self.later()

    def insert(self, _parent, _where, row, values=(), image=None, text=""):
        self.rows[row] = image, text.strip()
        self.later()

    def selection(self):
        return tuple(self.marked)

    def selection_set(self, rows):
        rows = [rows] if isinstance(rows, str) else list(rows)
        self.marked = [row for row in rows if row in self.rows]
        self.later()
        self.event_generate("<<TreeviewSelect>>")

    def focus(self, row=None):
        if row is None:
            return self.cursor
        self.cursor = row
        return self.later()

    # --- its own ---

    def at(self, x, y):
        x, y = self.canvasx(x), self.canvasy(y)
        column, rows = int(x // CELL_W), list(self.rows)
        n = int(y // self.cell_h) * self.across + column
        return rows[n] if 0 <= column < self.across and 0 <= n < len(rows) else ""

    def later(self):
        """One drawing for many changes."""
        if not getattr(self, "waiting", None):
            self.waiting = self.after_idle(self.draw)

    def draw(self):
        self.waiting = None
        super().delete("all")
        self.across = max(1, self.winfo_width() // CELL_W)
        for n, (row, (picture, name)) in enumerate(self.rows.items()):
            x, y = n % self.across * CELL_W, n // self.across * self.cell_h
            on = row in self.marked
            middle = x + CELL_W // 2
            if picture:
                self.create_image(middle, y + GAP, image=picture, anchor="n")
            lines = self.lines_of(name)
            if on:
                self.create_rectangle(x + 2, y + ICON_H + 2 * GAP - 2, x + CELL_W - 2,
                                      y + ICON_H + 2 * GAP + lines.count("\n") * self.font.metrics("linespace")
                                      + self.font.metrics("linespace") + 1, fill=MARKED, outline="")
                self.create_rectangle(middle - ICON_W // 2 - 2, y + GAP - 2, middle + ICON_W // 2 + 1,
                                      y + GAP + ICON_H + 1, outline=MARKED, width=2)
            self.create_text(middle, y + ICON_H + 2 * GAP, text=lines, anchor="n", justify="center",
                             font=self.font, fill=PLAIN if on else "#000000")
            if row == self.cursor and self.focus_displayof() is self:
                self.create_rectangle(x + 1, y + 1, x + CELL_W - 2, y + self.cell_h - 2, dash=(2, 2), outline="#606060")
        depth = -(-len(self.rows) // self.across) * self.cell_h
        self.configure(scrollregion=(0, 0, self.across * CELL_W, max(depth, 1)), yscrollincrement=self.cell_h // 2)

    def lines_of(self, name):
        """NAME in two lines at most, the rest as dots."""
        room, lines = CELL_W - 8, [""]
        for c in name:
            if self.font.measure(lines[-1] + c) > room:
                if len(lines) == 2:
                    return "\n".join(lines)[:-2] + "..."
                lines.append("")
            lines[-1] += c
        return "\n".join(lines)

    def click(self, event):
        self.focus_set()
        row, rows = self.at(event.x, event.y), list(self.rows)
        if not row:
            self.selection_set([])
        elif event.state & 1 and self.cursor in rows:           # shift: from the last one on
            a, b = sorted((rows.index(self.cursor), rows.index(row)))
            self.selection_set(rows[a:b + 1])
            return
        elif event.state & 4:                                   # ctrl: this one on or off
            self.selection_set([m for m in self.marked if m != row] + ([] if row in self.marked else [row]))
        else:
            self.selection_set(row)
        self.cursor = row or self.cursor

    def move(self, key, by, shift):
        rows = list(self.rows)
        if not rows:
            return "break"
        by = by or (self.across if key == "Down" else -self.across)
        n = rows.index(self.cursor) + by if self.cursor in rows else 0
        if 0 <= n < len(rows):
            self.cursor = rows[n]
            self.selection_set(list(dict.fromkeys([*self.marked, rows[n]])) if shift else rows[n])
            top, depth = n // self.across * self.cell_h, max(1, -(-len(rows) // self.across) * self.cell_h)
            if top < self.canvasy(0):
                self.yview_moveto(top / depth)
            elif top + self.cell_h > self.canvasy(self.winfo_height()):
                self.yview_moveto((top + self.cell_h - self.winfo_height()) / depth)
        return "break"
