"""The prints on an Ultimate, without a window (docs/design/COMPANION.md,
"Step 2: prints"): what GeoUltra's PDF drivers, GU PostScript, the geoLaser
pickup and the Ultimate's own printer emulation (GU Epson, GU MPS: a PNG
picture a page) write into <home>/print is copied to a folder on the PC, and
a PDF is made of GeoUltra's own PostScript (psread.py).

When is a file whole? A PDF driver and GU PostScript write for a while, so
a file is taken only when all of these hold:
- its size and time on the Ultimate are the same as SETTLE seconds before;
- it ends with "%%EOF", as every file GeoUltra writes does. A .ps of
  another program (geoLaser's pickup) may not: it is taken after it has
  stayed the same for LONG_QUIET seconds, and marked. A PNG ends with its
  last part, IEND;
- for a PDF, there is no gupdf.tmp beside it: that file holds the colours
  of a page still being added. One left over by a print that was broken
  off counts no more after STALE_TMP seconds without a change;
- the copy has the listed length, and the listing is still the same after
  it.
A PDF of several pages ends with "%%EOF" after each page too: when it grows
later, it is fetched again, and takes the place of the shorter copy (it
starts with all of it, and only when that copy was not changed on the PC).

Names from the Ultimate are untrusted (local_name); a file on the PC with
other contents is never written over. On the Ultimate only delete() changes
anything: fetched files in <home>/print, on the user's request.
"""
import hashlib
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import threading
import time
from dataclasses import dataclass, field

from . import psread, settings
from .errors import Cancelled, CompanionError, NeedPassword, NotReachable, Refused
from .i18n import _
from .ultimate import home_and_version, printable

TYPES = (".pdf", ".ps", ".png")
PNG_HEAD, PNG_END = b"\x89PNG", b"IEND\xaeB`\x82"
TEMP = "gupdf.tmp"                      # (src/kernal/enginepdf.s)
SETTLE = 4.0
LONG_QUIET = 120.0
OPEN_WAIT = 2.0                         # xdg-open and open: this long for an error
STALE_TMP = 600.0
MAX_PRINT = 64 << 20
# why a file is not fetched yet
WRITING, COLOUR, UNFINISHED = "writing", "colour", "unfinished"
_RESERVED = ({"CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$", "CLOCK$"}
             | {d + n for d in ("COM", "LPT") for n in "0123456789\u00b9\u00b2\u00b3"})


# --- names and files on the PC ----------------------------------------------

def is_print(name):
    """A name in <home>/print the Companion looks at (and may delete)."""
    return (name.lower().endswith(TYPES) and "/" not in name and "\\" not in name
            and not any(ord(c) < 32 or ord(c) == 127 for c in name))


def local_name(remote):
    """A name for the PC, safe on Windows, macOS and Linux: no path, no
    reserved character or device name; the type kept."""
    name = remote.replace("\\", "/").rsplit("/", 1)[-1]
    stem, _dot, kind = name.rpartition(".")
    kind = "." + kind.lower()
    if kind not in TYPES:
        raise Refused(_("{name} is not a print.").format(name=printable(remote)))
    stem = "".join("_" if c in '<>:"|?*' or not c.isprintable() else c for c in stem)
    stem = stem.strip(" .")[:100].rstrip(" .") or "print"
    if stem.split(".")[0].rstrip().upper() in _RESERVED:
        stem = "_" + stem
    return stem + kind


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def default_folder():
    home = pathlib.Path.home()
    documents = home / "Documents"
    return str((documents if documents.is_dir() else home) / "GeoUltra prints")


def _contents(path):
    try:
        if os.path.getsize(path) > MAX_PRINT:
            return None
        with open(path, "rb") as f:
            return f.read()
    except OSError:
        return None


def _write_beside(path, data):
    """DATA in a new temporary file beside PATH; its name."""
    handle, temp = tempfile.mkstemp(prefix=".geoultra-", suffix=".part",
                                    dir=os.path.dirname(path))
    try:
        with os.fdopen(handle, "wb") as f:
            f.write(data)
        os.chmod(temp, 0o644)           # (mkstemp's is for the owner only)
    except BaseException:
        os.unlink(temp)
        raise
    return temp


def _create(path, data):
    """DATA as the new file PATH; FileExistsError when the name is taken."""
    temp = _write_beside(path, data)
    try:
        try:
            os.link(temp, path)         # (never replaces)
        except FileExistsError:
            raise
        except OSError:                 # (no hard links on this disk)
            with open(path, "xb") as f:
                f.write(data)
    finally:
        os.unlink(temp)


def save(folder, name, data):
    """DATA in FOLDER as NAME, or name-2, name-3 ... when the name is taken by
    other contents; a file with these contents counts. The path."""
    os.makedirs(folder, exist_ok=True)
    stem, dot, kind = name.rpartition(".")
    for n in range(1, 1000):
        path = os.path.join(folder, name if n == 1 else "%s-%d%s%s" % (stem, n, dot, kind))
        if os.path.lexists(path):
            if _contents(path) == data:
                return path
            continue
        try:
            _create(path, data)
            return path
        except FileExistsError:
            continue
    raise Refused(_("There are too many files named {name} in {folder}.")
                  .format(name=name, folder=folder))


def grow(path, old_sha, data):
    """PATH replaced by DATA when it is still the copy with OLD_SHA and DATA
    starts with all of it (a PDF that got more pages). Done?"""
    old = _contents(path)
    if old is None or os.path.islink(path) or sha256(old) != old_sha or not data.startswith(old):
        return False
    os.replace(_write_beside(path, data), path)
    return True


def can_convert(record):
    """A fetched .ps that has no PDF beside it (any more)."""
    return (record["local"].lower().endswith(".ps") and os.path.isfile(record["local"])
            and not (record["pdf"] and os.path.isfile(record["pdf"])))


def ends_whole(data):
    if data.startswith(PNG_HEAD):
        return data.endswith(PNG_END)
    return data[-64:].rstrip(b"\r\n \t\x00\x04").endswith(b"%%EOF")


# --- what was fetched -------------------------------------------------------

_TEXTS = ("folder", "name", "modify", "sha256", "local", "pdf", "note")


class Records:
    """What was fetched from which Ultimate, in a file beside the settings:
    {address: {"folder/name" in lower case: record}}."""

    def __init__(self):
        file = settings.path()
        self.file = file.with_name(file.stem + "-prints.json")
        self.all = {}
        try:
            raw = json.loads(self.file.read_text(encoding="utf-8"))
            for address, records in raw["ultimates"].items():
                self.all[address] = {
                    key: r for key, r in records.items()
                    if all(isinstance(r.get(k), str) for k in _TEXTS)
                    and isinstance(r.get("size"), int) and isinstance(r.get("gone"), bool)}
        except FileNotFoundError:
            pass
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            # (only a memory of what was fetched: start anew, keep the file)
            try:
                os.replace(self.file, self.file.with_name(self.file.name + ".damaged"))
            except OSError:
                pass

    def of(self, address):
        return self.all.setdefault(address, {})

    def save(self):
        new = self.file.with_name(self.file.name + ".new")
        new.write_text(json.dumps({"format": 1, "ultimates": self.all}, indent=1,
                                  ensure_ascii=False) + "\n", encoding="utf-8")
        os.replace(new, self.file)


# --- the looks --------------------------------------------------------------

@dataclass
class Deleted:
    """What delete_many did; names, as on the Ultimate."""
    deleted: list = field(default_factory=list)
    failed: list = field(default_factory=list)      # (name, why)
    left: list = field(default_factory=list)        # not tried
    done: set = field(default_factory=set)          # the keys dealt with


@dataclass
class Look:
    new: list = field(default_factory=list)         # the records fetched now
    waiting: dict = field(default_factory=dict)     # name: WRITING, COLOUR, UNFINISHED
    messages: list = field(default_factory=list)
    present: set = field(default_factory=set)       # (key, size, modify) there now


def _key(folder, name):
    return (folder + "/" + name).lower()


def print_folders(stick):
    """The folders of GeoUltra's and GeoUltra128's prints, there or not (one
    stick can have both versions)."""
    homes = [home_and_version(stick, name)[0] for name in ("GEOULTRA", "GEOULTRA128")]
    if not any(homes):
        raise Refused(_("There is no GEOULTRA folder on this Ultimate yet."))
    return [home + "/print" for home in homes if home]


class Prints:
    """One for the window: looks, deletes and lists, one at a time."""

    def __init__(self, clock=time.monotonic):
        self.clock, self.records, self.lock = clock, Records(), threading.Lock()
        self.seen = {}                  # (address, key): ((size, modify), since)
        self.said = set()

    def listed(self, address):
        """The records of ADDRESS, newest on the Ultimate first."""
        # (without the lock, which a running look holds: list() is one step)
        records = [dict(r, key=k) for k, r in list(self.records.of(address).items())]
        return sorted(records, key=lambda r: (r["modify"], r["name"].lower()), reverse=True)

    def _quiet(self, address, key, entry):
        """For how many seconds ENTRY has looked as now; None: first time."""
        now, mark = self.clock(), (entry.size, entry.modify)
        old = self.seen.get((address, key))
        if not old or old[0] != mark:
            self.seen[address, key] = (mark, now)
            return None
        return now - old[1]

    def look(self, stick, address, pc_folder, again=False, step=None):
        """One look into the print folders: what is new and whole is fetched.
        AGAIN: also what is no longer on the PC (True: all of it; a set: of
        these keys). STEP(done, total) of a
        copy, may raise Cancelled."""
        with self.lock:
            out = Look()
            folders = {f: stick.listing(f) if stick.is_folder(f) else {}
                       for f in print_folders(stick)}
            records = self.records.of(address)
            temps = {}                  # folder: (GeoUltra's temporary file, quiet for)
            for folder, entries in folders.items():
                temp = entries.get(TEMP)
                temps[folder] = temp, self._quiet(address, _key(folder, TEMP), temp) if temp else None
            changed = self._gone(records, folders)
            try:
                for folder, entry in sorted(
                        ((f, e) for f, entries in folders.items() for e in entries.values()),
                        key=lambda x: (x[1].modify, x[1].name.lower(), x[0])):
                    temp, temp_quiet = temps[folder]
                    if entry.is_folder or not is_print(entry.name):
                        continue
                    key = _key(folder, entry.name)
                    out.present.add((key, entry.size, entry.modify))
                    quiet = self._quiet(address, key, entry)
                    record = records.get(key)
                    if record and (record["size"], record["modify"]) == (entry.size, entry.modify):
                        if (not (again is True or again and key in again)
                                or os.path.isfile(record["local"])):
                            continue
                    if entry.size > MAX_PRINT:
                        self._once(out, key, _("{name} is too large to fetch.")
                                   .format(name=entry.name))
                        continue
                    pdf = entry.name.lower().endswith(".pdf")
                    if quiet is None or quiet < SETTLE or not entry.size:
                        out.waiting[entry.name] = WRITING
                    elif pdf and temp and (quiet < STALE_TMP or temp_quiet is None
                                           or temp_quiet < STALE_TMP):
                        out.waiting[entry.name] = COLOUR
                    else:
                        try:
                            changed |= self._fetch(stick, out, records, folder, entry, quiet,
                                                   pc_folder, step)
                        except Refused as e:    # (this file; the others still)
                            self._once(out, key, str(e))
                        except OSError as e:
                            raise CompanionError(
                                _("{name} could not be saved on this PC: {reason}").format(
                                    name=entry.name, reason=e.strerror or e)) from e
            finally:
                if changed:
                    self._save()
            return out

    def _once(self, out, key, text):
        if (key, text) not in self.said:
            self.said.add((key, text))
            out.messages.append(text)

    def _save(self):
        try:
            self.records.save()
        except OSError as e:
            raise CompanionError(_("The list of prints could not be saved: {reason}")
                                 .format(reason=e.strerror or e)) from e

    @staticmethod
    def _gone(records, folders):
        """Records of files that left the Ultimate: marked, and forgotten once
        their copy on the PC has gone too. Anything changed?"""
        here, changed = {f.lower(): entries for f, entries in folders.items()}, False
        for key, r in list(records.items()):
            gone = r["name"].lower() not in here.get(r["folder"].lower(), {})
            if gone and not os.path.isfile(r["local"]):
                del records[key]
                changed = True
            elif gone != r["gone"]:
                r["gone"], changed = gone, True
        return changed

    def _fetch(self, stick, out, records, folder, entry, quiet, pc_folder, step):
        name, key = entry.name, _key(folder, entry.name)
        data = stick.read(folder, name, MAX_PRINT,
                          (lambda n: step(n, entry.size)) if step else None)
        after = stick.listing(folder).get(name.lower())
        if (len(data) != entry.size or not after
                or (after.size, after.modify) != (entry.size, entry.modify)):
            out.waiting[name] = WRITING
            return False
        note = ""
        if not ends_whole(data):
            if name.lower().endswith((".pdf", ".png")) or quiet < LONG_QUIET:
                out.waiting[name] = UNFINISHED
                return False
            note = "no_end"
        local_as = local_name(name)
        old = records.get(key)
        if (old and local_as.endswith(".pdf")
                and grow(old["local"], old["sha256"], data)):
            local = old["local"]
        else:
            local = save(pc_folder, local_as, data)
        record = {"folder": folder, "name": name, "size": entry.size, "modify": entry.modify,
                  "sha256": sha256(data), "local": local, "pdf": "", "note": note, "gone": False}
        if local_as.endswith(".pdf"):
            record["pdf"] = local
        elif local_as.endswith(".ps"):
            self._convert(out, record, data)
        records[key] = record
        out.new.append(dict(record, key=key))
        if note:
            out.messages.append(_("{name}: the end of the file was not recognised; it may not be "
                                  "whole.").format(name=name))
        return True

    @staticmethod
    def _convert(out, record, data):
        """The PDF beside a fetched .ps, when it is GeoUltra's."""
        name = record["name"]
        try:
            result = psread.convert(data)
        except psread.NotOurs as e:
            record["note"] = "no_pdf"
            out.messages.append("%s: %s" % (name, e))
            return
        except Exception as e:          # (a fault of the converter keeps the .ps)
            record["note"] = "no_pdf"
            out.messages.append(_("{name}: the PDF could not be made ({error}).").format(
                name=name, error=type(e).__name__))
            return
        local = record["local"]
        record["pdf"] = save(os.path.dirname(local),
                             os.path.basename(local)[:-len(".ps")] + ".pdf", result.pdf)
        for asked, used in result.substituted:
            out.messages.append(_("{name}: the PDF has {used} in place of {asked}; lines and "
                                  "words are where they were, the letters look different.")
                                .format(name=name, used=used, asked=asked))

    def convert(self, address, keys, step=lambda done, total: None,
                cancelled=lambda: False):
        """PDFs for the fetched .ps files of KEYS that have none. How many
        were made, and the messages."""
        out, made = Look(), 0
        with self.lock:
            records = self.records.of(address)
            try:
                for n, key in enumerate(keys):
                    if cancelled():
                        raise Cancelled(_("Stopped."))
                    step(n, len(keys))
                    record = records.get(key)
                    if not record or not can_convert(record):
                        continue
                    data = _contents(record["local"])
                    if data is None:
                        out.messages.append(_("{name}: the copy on this PC cannot be read.")
                                            .format(name=record["name"]))
                        continue
                    record["note"] = ""
                    try:
                        self._convert(out, record, data)
                    except (CompanionError, OSError) as e:
                        out.messages.append("%s: %s" % (record["name"], e))
                        continue
                    made += bool(record["pdf"])
            finally:
                self._save()
        return made, out.messages

    def delete_many(self, open_stick, address, keys, report, step=lambda done, total: None,
                    cancelled=lambda: False):
        """delete() for each of KEYS, each over a connection of its own, so
        that one that fails does not stop the others; what happened goes into
        REPORT (a Deleted). When the Ultimate does not answer any more, or on
        Stop, the rest is left alone. NeedPassword is passed on: called again
        with the same REPORT, it goes on where it was."""
        todo = [k for k in keys if k not in report.done]
        for n, key in enumerate(todo):
            record = self.records.of(address).get(key)
            name = record["name"] if record else key.rpartition("/")[2]
            unreachable = False
            if not cancelled():
                step(len(report.done), len(keys))
                try:
                    with open_stick() as stick:
                        self.delete(stick, address, key)
                    report.deleted.append(name)
                except NeedPassword:
                    raise
                except CompanionError as e:
                    report.failed.append((name, str(e)))
                    unreachable = isinstance(e, NotReachable)
                report.done.add(key)
            if cancelled() or unreachable:
                for rest in todo[n:]:
                    if rest not in report.done:
                        r = self.records.of(address).get(rest)
                        report.left.append(r["name"] if r else rest.rpartition("/")[2])
                        report.done.add(rest)
                return

    def delete(self, stick, address, key):
        """The fetched file KEY removed from the Ultimate. The copy on the PC
        stays; without one the file is not removed."""
        with self.lock:
            record = self.records.of(address).get(key)
            folder = next((f for f in print_folders(stick)
                           if record and record["folder"].lower() == f.lower()), None)
            if not folder:
                raise Refused(_("This file is not in the print folder of this Ultimate."))
            entry = stick.listing(folder).get(record["name"].lower())
            if entry:
                if entry.is_folder or (entry.size, entry.modify) != (record["size"],
                                                                     record["modify"]):
                    raise Refused(_("{name} has changed on the Ultimate since it was fetched. "
                                    "Fetch it first.").format(name=record["name"]))
                if not any(p and os.path.isfile(p) for p in (record["local"], record["pdf"])):
                    raise Refused(_("There is no copy of {name} on this PC any more. "
                                    "Fetch it first.").format(name=record["name"]))
                stick.delete_print(folder, entry.name)
            record["gone"] = True
            if not os.path.isfile(record["local"]):
                del self.records.of(address)[key]
            self._save()


def fetch(prints, stick, address, pc_folder, again=True, step=None, pause=time.sleep,
          cancelled=lambda: False):
    """The button: two looks SETTLE apart, so that what is whole is fetched
    at once. The Look, its new records and messages of both."""
    first = prints.look(stick, address, pc_folder, again, step)
    if WRITING not in first.waiting.values():
        return first
    waited = 0.0
    while waited < SETTLE + 0.5:
        if cancelled():
            raise Cancelled(_("Stopped."))
        pause(0.25)
        waited += 0.25
    second = prints.look(stick, address, pc_folder, again, step)
    second.new = first.new + second.new
    second.messages = first.messages + second.messages
    return second


# --- opening and printing ---------------------------------------------------

def shown_file(record):
    """The file Open and Print use: the PDF, else the .ps or .png; checked to be
    what its name says."""
    path = next((p for p in (record["pdf"], record["local"]) if p and os.path.isfile(p)), "")
    if not path:
        raise Refused(_("The copy of {name} is no longer on this PC. Fetch brings it again, as "
                        "long as it is on the Ultimate.").format(name=record["name"]))
    with open(path, "rb") as f:
        head = f.read(4)
    if not (path.lower().endswith(".pdf") and head == b"%PDF"
            or path.lower().endswith(".png") and head == PNG_HEAD
            or path.lower().endswith(".ps") and head[:2] in (b"%!", b"\x04%")):
        raise Refused(_("{name} is not what its name says; the Companion does not open it.")
                      .format(name=os.path.basename(path)))
    return os.path.abspath(path)


def _command(command, platform_run):
    try:
        result = platform_run(command, capture_output=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired) as e:
        raise CompanionError(_("{program} could not be run: {reason}").format(
            program=command[0], reason=getattr(e, "strerror", None) or type(e).__name__)) from e
    if result.returncode:
        raise CompanionError(_("{program} could not be run: {reason}").format(
            program=command[0],
            reason=printable(result.stderr.decode("utf-8", "replace"), 200)
            or result.returncode))


def _open(command, start, wait=OPEN_WAIT):
    """COMMAND started; its message when it ends with an error within WAIT
    seconds. Still running then: xdg-open may stay until the viewer is
    closed, so nothing waits for it, and what it says goes to a file (the
    viewer would keep a pipe open)."""
    with tempfile.TemporaryFile() as said:
        try:
            code = start(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=said, start_new_session=True).wait(wait)
        except subprocess.TimeoutExpired:
            return
        except OSError as e:
            raise CompanionError(_("{program} could not be run: {reason}").format(
                program=command[0], reason=e.strerror or type(e).__name__)) from e
        if code:
            said.seek(0)
            raise CompanionError(_("{program} could not be run: {reason}").format(
                program=command[0],
                reason=printable(said.read().decode("utf-8", "replace"), 200) or code))


def open_file(path, platform=None, start=None):
    """PATH in the PC's program for it."""
    platform = platform or sys.platform
    if platform == "win32":
        _windows(start, path, "open")
    else:
        _open(["open" if platform == "darwin" else "xdg-open", path], start or subprocess.Popen)


def print_file(path, platform=None, run=subprocess.run, start=None):
    """PATH to the PC's default printer."""
    platform = platform or sys.platform
    if platform == "win32":
        _windows(start, path, "print")
    else:
        _command(["lp", "--", path], run)


def _windows(start, path, verb):
    try:
        (start or os.startfile)(path, verb)
    except OSError as e:
        raise CompanionError(_("Windows could not do that with {name}: {reason}").format(
            name=os.path.basename(path), reason=e.strerror or e)) from e
