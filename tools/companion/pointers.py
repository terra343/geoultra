"""Mouse pointers of the user's own, without a window (docs/design/COMPANION.md,
"Pointers"): the drawing with its undo, the pictures and sprites that can be
imported, and the folder POINTERS of GeoUltra on an Ultimate.

A pointer has two pictures, each with its own hot spot: 24 x 21 in one
colour for the C64 and the C128's 40 columns, and one for GeoUltra128's
80 columns (GEOS 128's 16 x 8, dots half as wide, black, white or
see-through), which may be missing. The file's form is tools/mkpointer.py's,
used as it is, so both make the same files.
"""
from dataclasses import dataclass, replace

import mkpointer

from .designs import DESIGNS, DESIGNS80
from .errors import CompanionError, Refused
from .i18n import _
from .ultimate import home_and_version

W, H, W80, H80 = mkpointer.W, mkpointer.H, mkpointer.W80, mkpointer.H80
CLEAR, INK, EDGE = ".", "#", "o"
UNDO = 200                              # steps kept
MAX_FILE = 1023                         # as GeoUltra reads them
MAX_IMPORT = 4 << 20
FOLDER = "POINTERS"


class BadPicture(CompanionError):
    """What was opened gives no pointer."""


# --- a picture ---------------------------------------------------------------

@dataclass(frozen=True)
class Picture:
    """rows: strings of CLEAR, INK and, for 80 columns, EDGE. Every change
    gives a new one."""
    rows: tuple
    hot: tuple = (0, 0)

    @property
    def width(self):
        return len(self.rows[0])

    @property
    def height(self):
        return len(self.rows)

    @property
    def empty(self):
        return not any(r.strip(CLEAR) for r in self.rows)

    def dot(self, x, y, value):
        if not (0 <= x < self.width and 0 <= y < self.height) or self.rows[y][x] == value:
            return self
        rows = list(self.rows)
        rows[y] = rows[y][:x] + value + rows[y][x + 1:]
        return replace(self, rows=tuple(rows))

    def line(self, x0, y0, x1, y1, value):
        """All dots from one to the other: the mouse skips some."""
        out, n = self, max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            out = out.dot(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), value)
        return out

    def point(self, x, y):
        inside = 0 <= x < self.width and 0 <= y < self.height
        return replace(self, hot=(x, y)) if inside else self

    def cleared(self):
        return blank(self.width, self.height)

    def inverted(self):
        """Set and clear exchanged; in 80 columns black and white."""
        swap = {INK: EDGE, EDGE: INK} if self.width == W80 else {INK: CLEAR, CLEAR: INK}
        return replace(self, rows=tuple("".join(swap.get(c, c) for c in r) for r in self.rows))

    def mirrored(self):
        return Picture(tuple(r[::-1] for r in self.rows), (self.width - 1 - self.hot[0], self.hot[1]))

    def flipped(self):
        return Picture(self.rows[::-1], (self.hot[0], self.height - 1 - self.hot[1]))

    def shifted(self, dx, dy):
        """Moved by one or more dots, the hot spot with it; what leaves is gone."""
        def at(x, y):
            return self.rows[y][x] if 0 <= x < self.width and 0 <= y < self.height else CLEAR
        rows = tuple("".join(at(x - dx, y - dy) for x in range(self.width)) for y in range(self.height))
        return Picture(rows, (min(max(self.hot[0] + dx, 0), self.width - 1),
                              min(max(self.hot[1] + dy, 0), self.height - 1)))

    def edged(self):
        """80 columns: every see-through dot beside a black one white."""
        def near(x, y):
            return any(self.rows[b][a] == INK for b in range(max(y - 1, 0), min(y + 2, self.height))
                       for a in range(max(x - 1, 0), min(x + 2, self.width)))
        return replace(self, rows=tuple(
            "".join(EDGE if c == CLEAR and near(x, y) else c for x, c in enumerate(r))
            for y, r in enumerate(self.rows)))


def blank(width=W, height=H):
    return Picture((CLEAR * width,) * height)


def picture(rows, hot=(0, 0), width=W, height=H):
    """ROWS (strings, or lists of 0 and 1), filled up to the size."""
    out = [r if isinstance(r, str) else "".join(INK if c else CLEAR for c in r) for r in rows]
    out = [r[:width].ljust(width, CLEAR) for r in out[:height]]
    return Picture(tuple(out + [CLEAR * width] * (height - len(out))), tuple(hot))


# --- a pointer ---------------------------------------------------------------

@dataclass(frozen=True)
class Pointer:
    main: Picture = blank()
    wide: Picture | None = None         # for 80 columns; None: the classic arrow
    colour: int | None = None           # None: Settings leaves it as it is

    def text(self, name):
        """The file; CompanionError when GeoUltra would not take it."""
        if self.main.empty:
            raise BadPicture(_("The pointer has no picture for 40 columns yet."))
        wide = self.wide if self.wide and not self.wide.empty else None
        return mkpointer.text_of([[c == INK for c in r] for r in self.main.rows], name, self.main.hot,
                                 self.colour, wide.rows if wide else None, wide.hot if wide else (0, 0))


def load(data):
    """A Pointer from a file's bytes."""
    text = data.decode("latin-1")
    try:
        rows, hot, colour = mkpointer.parse(text)
    except ValueError as e:
        raise BadPicture(_("This is not a pointer file GeoUltra can use.")) from e
    wide = mkpointer.parse80(text)
    return Pointer(picture(rows, hot), picture(*wide, W80, H80) if wide else None, colour)


def designs():
    """GeoUltra's four pointers, to start from."""
    out = []
    for (_name, art), (_name80, hot80, art80) in zip(DESIGNS, DESIGNS80, strict=True):
        rows = art.strip("\n").split("\n")
        hot = next((r.lower().index("h"), y) for y, r in enumerate(rows) if "h" in r.lower())
        rows = [r.replace("H", INK).replace("h", CLEAR) for r in rows]
        out.append(Pointer(picture(rows, hot), picture(art80.strip("\n").split("\n"), hot80, W80, H80)))
    return out


def good_name(name):
    return bool(mkpointer.NAME.fullmatch(name))


class Editor:
    """The pointer being drawn, with undo and redo."""

    def __init__(self):
        self.start(Pointer())

    def start(self, pointer):
        """Another pointer: nothing to undo."""
        self.now = self.kept = pointer
        self.back, self.forth = [], []

    @property
    def changed(self):
        return self.now != self.kept

    def saved(self):
        self.kept = self.now

    def put(self, pointer, join=False):
        """The next state; JOIN: part of the step before (a line being drawn)."""
        if pointer == self.now:
            return
        if not join:
            self.back = (self.back + [self.now])[-UNDO:]
        self.now, self.forth = pointer, []

    def undo(self):
        if self.back:
            self.forth.append(self.now)
            self.now = self.back.pop()

    def redo(self):
        if self.forth:
            self.back.append(self.now)
            self.now = self.forth.pop()


# --- pictures from elsewhere ---------------------------------------------------

def scaled(dark, width, height):
    """DARK (rows of 0.0-1.0: how much of the pixel is ink) at another size,
    each new dot the mean of what it covers."""
    old_w, old_h = len(dark[0]), len(dark)

    def spans(old, new):
        for i in range(new):
            a, b = i * old / new, (i + 1) * old / new
            yield [(j, min(b, j + 1) - max(a, j)) for j in range(int(a), min(int(b - 1e-9) + 1, old))]
    across, out = list(spans(old_w, width)), []
    for down in spans(old_h, height):
        out.append([sum(dark[y][x] * wx * wy for y, wy in down for x, wx in xs)
                    / (sum(w for _j, w in down) * sum(w for _j, w in xs)) for xs in across])
    return out


def fit(dark, limit=0.5, wide=False, part=None):
    """A Picture from DARK (as scaled's). Larger ones are scaled down, their
    shape kept (WIDE, 80 columns: a dot is half as wide as high); with PART
    (x, y) that part is taken instead, dot for dot."""
    width, height = (W80, H80) if wide else (W, H)
    if part is not None:
        x, y = part
        dark = [r[x:x + width] for r in dark[y:y + height]]
        if not dark or not dark[0]:
            return blank(width, height)
    else:
        w, h = len(dark[0]) * (2 if wide else 1), len(dark)
        by = min(width / w, height / h, 1)
        dark = scaled(dark, max(round(w * by), 1), max(round(h * by), 1))
    return picture([[v >= limit for v in r] for r in dark], (0, 0), width, height)


def for_80(main):
    """A first picture for 80 columns from the one for 40, with a white edge:
    to be touched up by hand."""
    used = [(x, y) for y, r in enumerate(main.rows) for x, c in enumerate(r) if c == INK]
    if not used:
        return blank(W80, H80)
    left, top = min(x for x, _y in used), min(y for _x, y in used)
    right, bottom = max(x for x, _y in used) + 1, max(y for _x, y in used) + 1
    dark = [[float(c == INK) for c in r[left:right]] for r in main.rows[top:bottom]]
    out = fit(dark, 0.4, wide=True)
    by = min(W80 / (2 * (right - left)), H80 / (bottom - top), 1)
    return out.point(min(max(int((main.hot[0] - left) * 2 * by), 0), W80 - 1),
                     min(max(int((main.hot[1] - top) * by), 0), H80 - 1)).edged()


def darkness(pixels):
    """PIXELS, rows of (r, g, b, a) 0-255, as fit wants them. As mkpointer's
    rows_of: with transparency, what is not transparent."""
    if any(p[3] < 128 for r in pixels for p in r):
        return [[p[3] / 255 for p in r] for r in pixels]
    return [[1 - (p[0] * 299 + p[1] * 587 + p[2] * 114) / 255000 for p in r] for r in pixels]


@dataclass(frozen=True)
class Sprite:
    picture: Picture
    colour: int | None
    multicolour: bool = False


def _sprite(data, colour=None, multicolour=False):
    rows = ["".join(format(b, "08b") for b in data[i:i + 3]) for i in range(0, 63, 3)]
    return Sprite(picture([[c == "1" for c in r] for r in rows]), colour, multicolour)


def sprites(data, name=""):
    """The sprites in a file: SpritePad's (.spd, format 1, 3 and 5) or raw
    ones, 63 or 64 bytes each, in a .prg after the load address.

    SpritePad's header after Oscar64's reading of it (drmortalwombat,
    oscar64/Preprocessor.cpp, SPDHeader1/3/5, https://github.com/drmortalwombat/oscar64);
    own code, and the 64th byte (bit 7 multicolour, bits 0-3 the colour) from
    files."""
    if data[:3] == b"SPD" and len(data) > 9:
        version = data[3]
        if version == 1:
            at, count = 9, data[4] + 1
        elif version in (3, 4, 5):
            at, count = 20 if version == 5 else 16, data[5] | data[6] << 8
        else:
            raise BadPicture(_("This SpritePad file has a format the Companion does not know."))
        found = [data[at + i * 64:at + i * 64 + 64] for i in range(count)]
        found = [s for s in found if len(s) == 64]
        if not found:
            raise BadPicture(_("There is no sprite in this file."))
        return [_sprite(s, s[63] & 15, s[63] >= 128) for s in found]
    if name.lower().endswith(".prg"):
        data = data[2:]
    if len(data) == 63 or data and len(data) % 64 in (0, 63):
        # (raw data does not say whether it is multicolour)
        return [_sprite(data[i:i + 63]) for i in range(0, len(data), 64)]
    raise BadPicture(_("There is no sprite in this file: its length does not fit sprites of "
                       "63 or 64 bytes."))


# --- the folder on the Ultimate --------------------------------------------------

def folders(stick):
    """The folders POINTERS, there or not, of GeoUltra and GeoUltra128: a
    pointer file serves both, so every change is made in each."""
    homes = [home_and_version(stick, name)[0] for name in ("GEOULTRA", "GEOULTRA128")]
    if not any(homes):
        raise Refused(_("There is no GEOULTRA folder on this Ultimate yet."))
    return [home + "/" + FOLDER for home in homes if home]


def _files(stick, folder):
    """{pointer's name in lower case: file name}; {} without the folder."""
    if not stick.is_folder(folder):
        return {}
    return {low[:-4]: e.name for low, e in stick.listing(folder).items()
            if not e.is_folder and low.endswith(".ini") and good_name(e.name[:-4])}


def names(stick):
    """The pointers' names, sorted."""
    found = {}
    for folder in reversed(folders(stick)):
        found.update({low: name[:-4] for low, name in _files(stick, folder).items()})
    return [found[low] for low in sorted(found)]


def _places(stick, name):
    """[(folder, file name)] of a pointer; Refused when there is none."""
    out = [(f, files[name.lower()]) for f in folders(stick)
           if name.lower() in (files := _files(stick, f))]
    if not out:
        raise Refused(_("The pointer {name} is no longer on the Ultimate.").format(name=name))
    return out


def read(stick, name):
    folder, file = _places(stick, name)[0]
    return load(stick.read(folder, file, MAX_FILE + 1))


def exists(stick, name):
    return any(name.lower() in _files(stick, f) for f in folders(stick))


def save(stick, name, pointer):
    """The pointer as NAME, in the place of one with that name; the folders
    are made when missing."""
    text = pointer.text(name).encode("latin-1")
    for folder in folders(stick):
        stick.make_pointer_folder(folder)
        stick.write_pointer(folder, name + ".ini", text, _files(stick, folder).get(name.lower()))


def rename(stick, old, new):
    if old.lower() != new.lower() and exists(stick, new):
        raise Refused(_("There is a pointer {name} already.").format(name=new))
    for folder, file in _places(stick, old):
        stick.rename_pointer(folder, file, new + ".ini")


def delete(stick, name):
    for folder, file in _places(stick, name):
        stick.delete_pointer(folder, file)
