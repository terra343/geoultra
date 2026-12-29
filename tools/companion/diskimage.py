"""A disk image (D64, D71, D81, DNP) on the PC as the file browser needs it:
its folders and files, and changes to them (docs/design/COMPANION.md, "A file
browser for disk images").

The blocks, the block map and the directory are tools/geosdisk.py's work. This
module adds what a window needs:
- An image is checked before anything is written to it: every block in use must
  belong to one file only and be marked as in use. One that is not sound can
  be read, not changed.
- A change is made on a copy in memory, checked, and written only when all of
  it worked: a file beside the image first, then renamed over it. The first
  change keeps the image as it was when opened (backup_name).
- A file is told by its place in the directory, not by its name (two files can
  have the same one), and only while that entry is still what was shown.
No texts of the window here but the errors (errors.py). Own code.
"""
import copy
import datetime
import hashlib
import os
from contextlib import contextmanager
from dataclasses import dataclass

import cbmarc
import geosdisk
import gwtool
from mkappsdnp import GeoFile

from .errors import Cancelled, CompanionError
from .i18n import _

KINDS = ("d64", "d71", "d81", "dnp")
MAX_IMAGE = 17 << 20                    # (a DNP has at most 255 tracks of 64 KB)
MAX_FILE = 16 << 20                     # of the PC, to add
NAME_MAX, RECORDS = 16, 127
UNDO_STEPS, UNDO_BYTES = 20, 64 << 20  # kept to undo
DIR, REL, PARTITION = 6, 4, 5           # CBM file types (PARTITION: a 1581's)
SUFFIX = {".prg": 2, ".seq": 1, ".usr": 3, ".txt": 1}
ERROR_BYTES = {175531: 683, 351062: 1366, 822400: 3200}


class ImageError(CompanionError):
    """The image cannot be read or changed; str() says why."""


@dataclass(frozen=True)
class Entry:
    """A file or folder as its directory has it."""
    name: str
    raw: bytes                          # the 30 bytes of the entry
    block: tuple                        # where it is: (track, sector) ...
    offset: int                         # ... and the place in that block

    @property
    def folder(self):
        return self.raw[0] & 7 == DIR

    @property
    def cbm(self):
        return "PART" if self.raw[0] & 7 == PARTITION else geosdisk.TYPES.get(self.raw[0] & 7, "?")

    @property
    def geos(self):
        """The GEOS file type's number, 0 for a file that is none."""
        return self.raw[0x16] if self.raw[0] & 7 in (1, 2, 3) else 0

    @property
    def blocks(self):
        return self.raw[0x1C] | self.raw[0x1D] << 8

    @property
    def date(self):
        """(year, month, day, hour, minute) or None."""
        y, m, d, h, n = self.raw[0x17:0x1C]
        if not (1 <= m <= 12 and 1 <= d <= 31 and h < 24 and n < 60 and y < 100):
            return None
        return (1900 if y >= 80 else 2000) + y, m, d, h, n

    @property
    def copies(self):
        """Can it be read as a file (a REL file and a partition cannot)?"""
        return self.raw[0] & 7 in (1, 2, 3)


def shown_name(raw):
    """The name in a directory entry: GEOS names are ASCII, others PETSCII,
    whose letters come in capitals here, as a new disk's file names do."""
    name = raw[3:19].split(b"\xa0")[0]
    if raw[0] & 7 in (1, 2, 3) and not raw[0x16]:
        return "".join(chr(b - 0x80) if 0xC1 <= b <= 0xDA else chr(b) if 0x20 <= b < 0x7F else "?"
                       for b in name)
    return "".join(chr(b) if 0x20 <= b < 0x7F else "?" for b in name)


def disk_name(text, geos=True):
    """TEXT as a name on an image, or ImageError. Files that are not GEOS's
    get capitals: LOAD finds only those."""
    text = text.strip()
    if not geos:
        text = text.upper()
    if not 1 <= len(text) <= NAME_MAX or any(not " " <= c <= "~" for c in text):
        raise ImageError(_("A name on a disk image has 1 to 16 letters, digits and signs, "
                           "without accents or umlauts."))
    return text


def cut_name(text, geos=False):
    """A PC file's name made to fit (disk_name)."""
    text = "".join(c if " " <= c <= "~" else "_" for c in text)[:NAME_MAX].strip() or "FILE"
    return text if geos else text.upper()


def pc_name(entry):
    """The name a file of the image gets on the PC."""
    name = "".join("_" if c in '\\/:*?"<>|' else c for c in entry.name).strip(" .") or "file"
    if name.split(".")[0].upper() in RESERVED:
        name = "_" + name
    if entry.folder:
        return name
    return name + (".cvt" if entry.geos else "." + entry.cbm.lower())


RESERVED = {"CON", "PRN", "AUX", "NUL", *("COM%d" % n for n in range(1, 10)),
            *("LPT%d" % n for n in range(1, 10))}       # (Windows)


def backup_name(path):
    base, ext = os.path.splitext(path)
    return base + ".backup" + ext


class _Disk(geosdisk.Disk):
    """geosdisk's Disk with a folder given by its header block (a name may
    have a "/" in it), and blocks outside the image refused."""

    def folder(self, path):
        if isinstance(path, tuple):
            return path, tuple(self.get(path)[0:2])
        return super().folder(path)

    def valid(self, ts):
        return 1 <= ts[0] <= self.tracks and 0 <= ts[1] < self.spt(ts[0])

    def get(self, ts):
        if not self.valid(ts):
            raise ImageError(_("The disk image is damaged: a file goes on outside of it."))
        return super().get(ts)

    def follow(self, ts):
        """The blocks of a chain."""
        out, seen = [], set()
        while ts[0]:
            ts = tuple(ts)
            if ts in seen:
                raise ImageError(_("The disk image is damaged: a file runs in a circle."))
            seen.add(ts)
            b = self.get(ts)
            out.append(ts)
            ts = (b[0], b[1])
        return out

    def content(self, ts):
        out = []
        for at in self.follow(ts):
            b = self.get(at)
            out.append(bytes(b[2:256] if b[0] else b[2:b[1] + 1]))
        return b"".join(out)

    def root(self):
        return self.header_ts()

    def entries(self, folder):
        """The entries of a folder (its header block; the root's border block too)."""
        where = None if folder == self.root() else self.folder(folder)
        return [Entry(shown_name(e), e, ts, o) for ts, o, e in self.slots(where) if e[0] & 7]

    def blocks_of(self, raw):
        """Every block of a file; a folder's: its header and directory."""
        kind, first = raw[0] & 7, (raw[1], raw[2])
        if kind == PARTITION:
            at = (first[0] - 1) * 40 + first[1]
            return [(1 + n // 40, n % 40) for n in range(at, at + (raw[0x1C] | raw[0x1D] << 8))]
        if kind == DIR:
            return self.follow(first)
        side = (raw[0x13], raw[0x14])
        if kind == REL:
            return self.follow(first) + self.follow(side)
        out = []
        if raw[0x16] and side[0]:
            out.append(side)
            self.get(side)
        if raw[0x16] and raw[0x15] == 1:
            out.append(first)
            index = self.get(first)
            for r in range(2, 2 + 2 * RECORDS, 2):
                if index[r]:
                    out += self.follow((index[r], index[r + 1]))
            return out
        return out + self.follow(first)

    def file(self, entry):
        """The GeoFile of an entry."""
        raw = entry.raw
        header = bytes(self.get((raw[0x13], raw[0x14]))) if raw[0x16] and raw[0x13] else None
        first = (raw[1], raw[2])
        if not (raw[0x16] and raw[0x15] == 1):
            return GeoFile(raw, header, self.content(first), None)
        index, records = self.get(first), []
        for r in range(2, 2 + 2 * RECORDS, 2):
            t, s = index[r], index[r + 1]
            if t:
                records.append(self.content((t, s)))
            elif s == 0xFF:
                records.append(None)
            else:
                break                   # (GEOS counts no records past this)
        return GeoFile(raw, header, None, records)

    def fault(self):
        """What is wrong with the image, "" when it is sound: then it can be
        changed without harm to its files."""
        owner = {}

        def take(blocks, name):
            for ts in blocks:
                if not self.valid(ts):
                    raise ImageError(_("The disk image is damaged: a file goes on outside of it."))
                if ts in owner:
                    raise ImageError(_("The disk image is damaged: {one} and {other} share blocks.")
                                     .format(one=owner[ts] or _("the directory"), other=name))
                if self.free[ts]:
                    raise ImageError(_("{name} lies in blocks that the disk image has marked as free. "
                                       "Validate it in GEOS first.").format(name=name))
                owner[ts] = name

        def walk(folder, depth):
            for e in self.entries(folder):
                if not e.raw[0] & 0x80:         # (not closed: its blocks may not be marked)
                    raise ImageError(_("{name} was never closed. Validate the disk image in GEOS first.")
                                     .format(name=e.name))
                take(self.blocks_of(e.raw), e.name)
                if e.folder:
                    if self.kind != "dnp" or depth > 30:
                        raise ImageError(_("The disk image is damaged: a folder where none can be."))
                    walk((e.raw[1], e.raw[2]), depth + 1)
        try:
            header = self.root()
            if self.kind == "dnp":
                b = self.get(header)
                if b[2] != 0x48 or not 1 <= self.tracks <= 255:         # "H"
                    raise ImageError(_("This is no disk image the Companion knows."))
                take([(1, s) for s in range(1, 34)], "")
                take(self.follow((b[0], b[1])), "")
            else:
                fixed = {"d81": [(40, 0), (40, 1), (40, 2)]}.get(self.kind, [(18, 0)])
                take(fixed + self.follow(self.dir0), "")
            if self.border():
                take([self.border()], "")
            walk(header, 0)
        except ImageError as e:
            return str(e)
        return ""


class DiskImage:
    """An open image. FOLDER everywhere: a header block, `root` for the top."""

    def __init__(self, path):
        self.path = os.path.abspath(path)
        self.kept = ""                          # the backup made since it was opened
        self.before = []                        # the disks before the last changes
        self.load()

    # --- reading -----------------------------------------------------------

    def load(self):
        name = os.path.basename(self.path)
        bad = ImageError(_("{file} is no disk image (D64, D71, D81 or DNP).").format(file=name))
        try:
            if not 0 < os.path.getsize(self.path) <= MAX_IMAGE:
                raise bad
            with open(self.path, "rb") as f:
                data = f.read()
        except OSError as e:
            raise ImageError(str(e)) from e
        try:
            disk = _Disk(self.path, *self.kind_of(data))
        except (SystemExit, IndexError, ValueError) as e:
            raise bad from e
        # (the error bytes some D64 have behind the blocks: kept as they are)
        self.tail = data[-ERROR_BYTES[len(data)]:] if len(data) in ERROR_BYTES else b""
        self.disk, self.stamp = disk, hashlib.sha256(data).digest()
        self.fault = disk.fault()

    @staticmethod
    def kind_of(data):
        n = len(data) - ERROR_BYTES.get(len(data), 0)
        for kind, size in geosdisk.Disk.SIZES.items():
            if n == size:
                return kind, data[:n]
        if n % 65536 or n < 2 * 65536:
            raise ValueError(n)
        return "dnp", data

    @property
    def kind(self):
        return self.disk.kind

    @property
    def root(self):
        return self.disk.root()

    @property
    def title(self):
        """The disk's own name."""
        h = self.disk.get(self.root)
        at = 0x90 if self.kind in ("d64", "d71") else 4
        name = bytes(h[at:at + 16]).split(b"\xa0")[0]
        # (GEOS's own are ASCII; formatted elsewhere: PETSCII, also with shifted letters)
        return "".join(chr(b - 0x80) if 0xC1 <= b <= 0xDA else chr(b) if 0x20 <= b < 0x7F else "?"
                       for b in name)

    @property
    def free_blocks(self):
        return self.disk.blocks_free()

    @property
    def tracks(self):
        return self.disk.tracks

    def entries(self, folder=None):
        return self.disk.entries(folder or self.root)

    def has_folder(self, folder):
        """Is FOLDER, a header block, the top or a folder in it at any depth?"""
        def below(at):
            return any(self.inside(e) == folder or below(self.inside(e)) for e in self.entries(at) if e.folder)
        return folder is None or folder == self.root or below(self.root)

    def inside(self, entry):
        """The folder an entry stands for."""
        return entry.raw[1], entry.raw[2]

    def read(self, entry):
        """A file of it as a GeoFile."""
        self.same(self.disk, entry)
        if not entry.copies:
            raise ImageError(_("{name} is a {kind} file; the Companion cannot copy those.")
                             .format(name=entry.name, kind=entry.cbm))
        return self.disk.file(entry)

    def icon(self, entry):
        """The 63 bytes of a GEOS file's icon, or None."""
        at = entry.raw[0x13], entry.raw[0x14]
        return bytes(self.disk.get(at)[5:68]) if entry.geos and at[0] and self.disk.valid(at) else None

    @staticmethod
    def same(disk, entry):
        if bytes(disk.get(entry.block)[entry.offset:entry.offset + 30]) != entry.raw:
            raise ImageError(_("{name} is not there any more.").format(name=entry.name))

    # --- changing ----------------------------------------------------------

    @contextmanager
    def change(self, folder=None):
        """The disk to change; written at the end when nothing went wrong.
        FOLDER, where the change is: it must still be there (it can have been
        deleted or undone from the other side of the window)."""
        if self.fault:
            raise ImageError(self.fault)
        self.unchanged()
        if not self.has_folder(folder):
            raise ImageError(_("The folder is not there any more."))
        disk = copy.copy(self.disk)
        disk.data, disk.free = bytearray(self.disk.data), dict(self.disk.free)
        try:
            yield disk
            disk.write_bam()
        except SystemExit as e:                 # (geosdisk.die: no block or no entry left)
            raise ImageError(_("There is not enough room on the disk image. Nothing was changed.")) from e
        fault = disk.fault()
        if fault:                               # (never written: a fault of this program)
            raise ImageError(_("The change was not made: {why}").format(why=fault))
        self.write(disk)

    def unchanged(self):
        """The file must be what was read: another program may have written it."""
        try:
            with open(self.path, "rb") as f:
                same = hashlib.sha256(f.read()).digest() == self.stamp
        except OSError as e:
            raise ImageError(str(e)) from e
        if not same:
            raise ImageError(_("{file} was changed by another program. Open it again.")
                             .format(file=os.path.basename(self.path)))

    def write(self, disk):
        data = bytes(disk.data) + self.tail
        part = self.path + ".part"
        try:
            if not self.kept:
                keep = backup_name(self.path)
                replace(keep, self.path + ".keep", bytes(self.disk.data) + self.tail)
                self.kept = keep
            replace(self.path, part, data)
        except OSError as e:
            raise ImageError(str(e)) from e
        self.before.append(self.disk)
        room = max(1, UNDO_BYTES // len(data))
        del self.before[:-min(UNDO_STEPS, room)]
        self.disk, self.stamp = disk, hashlib.sha256(data).digest()

    def undo(self):
        """The image as it was before the last change."""
        if not self.before:
            return
        self.unchanged()
        disk = self.before.pop()
        kept = list(self.before)
        try:
            self.write(disk)
        except ImageError:
            self.before = [*kept, disk]
            raise
        self.before = kept

    def add(self, items, folder=None, clash=None, step=None):
        """ITEMS into a folder: GeoFile, or (name, [items]) for a folder with
        its files. CLASH(name) says what to do with a name that is there:
        "replace", "skip", or a new name. Returns how many files were added.
        A file keeps its name's bytes, and only the same bytes are the same
        name: shown_name shows different ones alike ("?"). Two of ITEMS with
        one name both arrive, the second under another name."""
        count, added = [0], set()

        def put(disk, where, items):
            for item in items:
                if step:
                    step()
                if isinstance(item, tuple):
                    name = disk_name(item[0])
                    if disk.kind != "dnp":
                        raise ImageError(_("Only a DNP has folders."))
                    hit = find(disk, where, name)
                    if hit and not hit.folder:
                        raise ImageError(_("{name} is there already, and is no folder.").format(name=name))
                    if not hit:
                        make_folder(disk, where, name)
                        hit = find(disk, where, name)
                    put(disk, (hit.raw[1], hit.raw[2]), item[1])
                    continue
                name = raw_name(item.entry)
                if (where, name) in added:
                    name = other_name(disk, where, name)
                hit = find_raw(disk, where, name)
                while hit:
                    what = clash(shown_name(item.entry)) if clash else "skip"
                    if what == "skip":
                        break
                    if what == "replace":
                        if hit.folder:
                            raise ImageError(_("{name} is there already, and is a folder.").format(name=name))
                        erase(disk, hit)
                        break
                    name = disk_name(what, bool(item.entry[0x16])).encode("ascii")
                    hit = find_raw(disk, where, name)
                if hit and what == "skip":
                    continue
                added.add((where, name))
                item = GeoFile(renamed(item.entry, name), item.header, item.data, item.records)
                disk.add(item, where if where != disk.root() else "")
                count[0] += 1
        with self.change(folder) as disk:
            put(disk, folder or self.root, items)
        return count[0]

    def delete(self, entries, step=None):
        """Files, and folders with all that is in them."""
        with self.change() as disk:
            for e in entries:
                if step:
                    step()
                self.same(disk, e)
                erase(disk, e)

    def rename(self, entry, name, folder=None):
        name = disk_name(name, bool(entry.geos) or entry.folder)
        if name == entry.name:
            return
        with self.change(folder) as disk:
            self.same(disk, entry)
            if find(disk, folder or self.root, name):
                raise ImageError(_("{name} is there already.").format(name=name))
            put_entry(disk, entry, renamed(entry.raw, name))
            if entry.folder:                    # (its header has the name too)
                h = disk.get(self.inside(entry))
                h[4:20] = geosdisk.pad(name)
                disk.put(self.inside(entry), h)

    def rename_disk(self, name):
        """The disk's own name."""
        name = disk_name(name)
        with self.change() as disk:
            h = disk.get(self.root)
            at = 0x90 if self.kind in ("d64", "d71") else 4
            h[at:at + 16] = geosdisk.pad(name)
            disk.put(self.root, h)

    def order(self, sort, folder=None, chosen=()):
        """Another order of a folder's files, as GEOS and the desktop's "as on
        the disk" show them. SORT(its entries) gives them in the new order; the
        CHOSEN ones must be of the directory itself, not of GEOS's border."""
        folder = folder or self.root
        with self.change(folder) as disk:
            border = disk.border() if folder == self.root else None
            for e in chosen:
                self.same(disk, e)
                if e.block == border:
                    raise ImageError(_("{name} lies on the border of GEOS's desktop; put it on the disk there first.")
                                     .format(name=e.name))
            old = [e for e in disk.entries(folder) if e.block != border]
            for place, e in zip(old, sort(list(old)), strict=True):
                put_entry(disk, place, e.raw)           # (the free entries stay where they are)
                if e.folder:                            # (its header says where its entry is)
                    at = e.raw[1], e.raw[2]
                    h = disk.get(at)
                    h[0x24:0x27] = bytes((*place.block, place.offset))
                    disk.put(at, h)

    def move(self, chosen, by, folder=None):
        """The chosen files BY places on (back: below 0), as one row."""
        raws = [e.raw for e in chosen]

        def moved(entries):
            row = [e for e in entries if e.raw in raws]
            rest = [e for e in entries if e.raw not in raws]
            first = next(n for n, e in enumerate(entries) if e.raw in raws)
            at = min(max(first + by, 0), len(rest))
            return rest[:at] + row + rest[at:]
        self.order(moved, folder, chosen)

    def make_folder(self, name, folder=None):
        if self.kind != "dnp":
            raise ImageError(_("Only a DNP has folders."))
        name = disk_name(name)
        with self.change(folder) as disk:
            if find(disk, folder or self.root, name):
                raise ImageError(_("{name} is there already.").format(name=name))
            make_folder(disk, folder or self.root, name)

    # --- to the PC and to another image --------------------------------------

    def items(self, entries, step=None):
        """ENTRIES as add() takes them, folders with what is in them."""
        out = []
        for e in entries:
            if step:
                step()
            out.append((e.name, self.items(self.entries(self.inside(e)), step)) if e.folder else self.read(e))
        return out

    def extract(self, entries, target, clash=None, step=None, written=None):
        """ENTRIES into the PC's folder TARGET. Returns the files written. Two
        that get the same name on the PC ("a/b", "a_b") both arrive: one
        WRITTEN here is never replaced."""
        made, written = [], set() if written is None else written
        for e in entries:
            if step:
                step()
            path = os.path.join(target, pc_name(e))
            try:
                if e.folder:
                    os.makedirs(path, exist_ok=True)
                    made += self.extract(self.entries(self.inside(e)), path, clash, step, written)
                    continue
                gf = self.read(e)
                if os.path.normcase(path).lower() in written:
                    path = free_path(path)
                elif os.path.lexists(path):
                    what = clash(os.path.basename(path)) if clash else "skip"
                    if what == "skip":
                        continue
                    if what != "replace":
                        path = free_path(os.path.join(target, os.path.basename(what)))
                part = path + ".part"
                if e.geos:
                    if gf.header is None:
                        raise ImageError(_("{name} has no GEOS header block; it cannot be copied.")
                                         .format(name=e.name))
                    gwtool.write_cvt(gf, part)
                else:
                    with open(part, "wb") as f:
                        f.write(gf.data)
                os.replace(part, path)
            except OSError as err:
                raise ImageError(str(err)) from err
            made.append(path)
            written.add(os.path.normcase(path).lower())
        return made


# --- on a disk being changed ---------------------------------------------------

def find(disk, folder, name):
    for e in disk.entries(folder):
        if e.name == name:
            return e
    return None


def raw_name(raw):
    """The bytes of the name in a directory entry."""
    return bytes(raw[3:19]).split(b"\xa0")[0]


def find_raw(disk, folder, name):
    return next((e for e in disk.entries(folder) if raw_name(e.raw) == name), None)


def other_name(disk, folder, name):
    """NAME (bytes) with a number behind it that no file of FOLDER has."""
    n = 2
    while True:
        end = b" %d" % n
        new = name[:NAME_MAX - len(end)] + end
        if not find_raw(disk, folder, new):
            return new
        n += 1


def renamed(raw, name):
    """The entry RAW with another NAME, text or the bytes of one."""
    name = name if isinstance(name, bytes) else name.encode("latin1")
    return bytes(raw[:3]) + name[:NAME_MAX].ljust(NAME_MAX, b"\xa0") + bytes(raw[19:30])


def put_entry(disk, entry, raw):
    b = disk.get(entry.block)
    b[entry.offset:entry.offset + len(raw)] = raw
    disk.put(entry.block, b)


def erase(disk, entry):
    if entry.raw[0] & 7 == PARTITION:
        raise ImageError(_("{name} is a partition; the Companion does not delete those.").format(name=entry.name))
    if entry.folder:
        for e in disk.entries((entry.raw[1], entry.raw[2])):
            erase(disk, e)
    for ts in disk.blocks_of(entry.raw):
        disk.release(ts)
    put_entry(disk, entry, b"\0")


def make_folder(disk, parent, name):
    """As geosdisk.Disk.mkdir, with the parent given by its header block."""
    at, off = disk.free_slot(parent if parent != disk.root() else "")
    header, first = disk.alloc(), disk.alloc()
    disk.put(header, disk.folder_header(name, header, first, parent, at, off))
    disk.put(first, b"\x00\xff")
    now = datetime.datetime.now()
    b = disk.get(at)
    b[off:off + 30] = disk.folder_entry(name, header, (now.year % 100, now.month, now.day, now.hour, now.minute))
    disk.put(at, b)


# --- the PC's side ---------------------------------------------------------------

def replace(path, part, data):
    """DATA as the file PATH, whole or not at all."""
    try:
        with open(part, "wb") as f:
            f.write(data)
            f.flush()
            os.fsync(f.fileno())
        os.replace(part, path)
    except OSError:
        if os.path.exists(part):
            os.unlink(part)
        raise


def free_path(path):
    base, ext = os.path.splitext(path)
    n = 2
    while os.path.lexists(path):
        path = "%s (%d)%s" % (base, n, ext)
        n += 1
    return path


def create(path, name, tracks=None):
    """A new, empty GEOS disk image; its kind by the ending of PATH."""
    kind = os.path.splitext(path)[1].lower()[1:]
    if kind not in KINDS:
        raise ImageError(_("Give the disk image a name that ends in .d64, .d71, .d81 or .dnp."))
    if os.path.lexists(path):
        raise ImageError(_("{name} is there already.").format(name=os.path.basename(path)))
    disk = geosdisk.Disk.new(path, disk_name(name), "GU", tracks)
    try:
        replace(path, path + ".part", bytes(disk.data))
    except OSError as e:
        raise ImageError(str(e)) from e
    return DiskImage(path)


def from_pc(paths, step=None, convert=None):
    """Files and folders of the PC as DiskImage.add takes them: a CVT becomes
    its GEOS file, a Lynx archive its files, all others plain files. CONVERT(path)
    may give a GeoFile in place of a plain file, or None."""
    out = []
    for path in paths:
        if step:
            step()
        base = os.path.basename(path.rstrip("/\\"))
        try:
            if os.path.isdir(path):
                if os.path.islink(path):
                    continue                    # (it could lead back here)
                inner = sorted(os.path.join(path, n) for n in os.listdir(path))
                out.append((cut_name(base, True), from_pc(inner, step, convert)))
                continue
            made = convert(path) if convert else None
            if made:
                out.append(made)
                continue
            if os.path.getsize(path) > MAX_FILE:
                raise ImageError(_("{file} is too large for a disk image.").format(file=base))
            with open(path, "rb") as f:
                data = f.read()
        except OSError as e:
            raise ImageError(str(e)) from e
        try:
            if b"formatted GEOS file" in data[30:60]:
                out.append(checked(geosdisk.read_cvt(base, data)))
            elif cbmarc.is_lynx(data) and data[:2] == b"\x01\x08":
                for n, k, d in cbmarc.lynx_read(data):
                    gf = geosdisk.from_bytes(cut_name(cbmarc.petscii_name(n)), d, k)
                    if not gf.entry[0x16] and good_name(bytes(n)):          # (its own bytes)
                        gf = GeoFile(renamed(gf.entry, bytes(n)), gf.header, gf.data, gf.records)
                    out.append(checked(gf))
            else:
                stem, ext = os.path.splitext(base)
                kind = SUFFIX.get(ext.lower())
                gf = geosdisk.plain(cut_name(stem if kind else base), data)
                out.append(GeoFile(bytes([0x80 | (kind or 2)]) + gf.entry[1:], None, data, None))
        except (CompanionError, Cancelled):
            raise
        except (SystemExit, Exception) as e:
            raise ImageError(_("{file} is damaged and cannot be added.").format(file=base)) from e
    return out


def good_name(name):
    """Can the bytes NAME stay as they are (letters, PETSCII ones too)?"""
    return 1 <= len(name) <= NAME_MAX and all(b >= 0x20 and b != 0xA0 for b in name)


def checked(gf):
    """A file from outside: its entry must be one a directory can have."""
    if len(gf.entry) != 30 or gf.entry[0] & 7 not in (1, 2, 3):
        raise ValueError("entry")
    if gf.entry[0x16] and (gf.header is None or len(gf.header) != 256):
        raise ValueError("header")
    if gf.records is not None and not (gf.entry[0x16] and len(gf.records) <= RECORDS):
        raise ValueError("records")
    name = raw_name(gf.entry)
    return GeoFile(renamed(gf.entry, name if good_name(name) else cut_name(shown_name(gf.entry), bool(gf.entry[0x16]))),
                   gf.header, gf.data, gf.records)
