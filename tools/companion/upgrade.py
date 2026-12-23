"""The upgrade of GeoUltra on one Ultimate (docs/design/COMPANION.md,
"Step 1"), without a window.

The order, chosen so that a connection that breaks at any point leaves
either the old version, or both versions whole:

1. Is GeoUltra running? Then nothing is done; if it cannot be told, the
   user is asked.
2. What is on the stick: the old files, their version, free backup names.
3. On request the GEOULTRA folder to the PC.
4. Every new file to the stick as <name>.part, read back and compared.
   A failure up to here deletes the .part files; nothing else changed.
5. Is GeoUltra running by now?
6. The switch, only renames: the old file to its backup name, .part to
   the final name; geoultra64.crt last. Each step looks at what is there
   first, so it is simply run again after a broken connection, also by a
   later upgrade.
"""
import hashlib
import time
from dataclasses import dataclass

from . import archive, backup
from .errors import (Cancelled, CompanionError, GeosRunning, NeedPassword, NotReachable, Refused)
from .i18n import _
from .ultimate import PART, RUNNING, STOPPED, UNSURE, Rest, Stick, home_and_version

SWITCH_TRIES = 4


class Ui:
    """What the upgrade needs from its caller; this one answers for tests."""

    def say(self, text):
        """A line for the user: what is being done."""

    def progress(self, done, total):
        """How far the step is."""

    def ask(self, question):
        """True: go on."""
        return False

    def cancelled(self):
        return False


@dataclass
class Item:
    """A file to put on the stick (paths below the start folder)."""
    path: str
    data: bytes
    keep: str = ""                      # the old file's backup name; "": not kept


@dataclass
class Result:
    old_version: str                    # "" when unknown
    kept: list                          # the backup names
    pc_copy: str                        # the folder on the PC, ""
    sha256: str                         # of the new cartridge
    changed: bool


def sha256(data):
    return hashlib.sha256(data).hexdigest()


class Upgrade:
    """ULTIMATE: an entry of the settings' list; RELEASE: archive.load's."""

    def __init__(self, ultimate, release, ui, password="", manuals=False, samples=False,
                 pc_folder="", ports=None, wait=3.0):
        self.ultimate, self.release, self.ui = ultimate, release, ui
        self.manuals, self.samples, self.pc_folder = manuals, samples, pc_folder
        self.folder, self.wait = ultimate["folder"], wait
        host, ports = ultimate["address"], ports or {}
        self.rest = Rest(host, password=password, **({"port": ports["http"]} if ports else {}))
        self.connect = lambda: Stick(host, self.folder, password=password,
                                     **({"port": ports["ftp"]} if ports else {}))
        self.items = []
        self.old_version = self.home = ""
        self.unfinished = False         # an earlier upgrade broke off: no cartridge there
        self.sure = False               # the first check said GeoUltra does not run

    def run(self):
        if self.ultimate["machine"] != "C64":
            raise CompanionError(_("The Companion cannot upgrade GeoUltra on a C128 yet."))
        self.check_running()
        pc_copy = ""
        with self.connect() as stick:
            self.ui.say(_("Reading what is on the stick"))
            self.inspect(stick)
            if self.pc_folder:
                pc_copy = self.copy_home(stick)
        if self.items:
            try:
                self.send()
                self.check_running(again=True)
            except BaseException:
                self.clean_up()
                raise
            self.switch()
        return Result(self.old_version, [i.keep for i in self.items if i.keep], pc_copy,
                      sha256(self.release.files[archive.CRT]), bool(self.items))

    # 1 and 5

    def check_running(self, again=False):
        try:
            state = self.rest.geos_state()
        except NeedPassword:
            raise
        except CompanionError:
            if again and self.sure:
                raise                   # (it answered before the upload: the connection broke)
            state = None
        if state == RUNNING:
            raise GeosRunning(
                _("GeoUltra (or GEOS) is running on {name}. A disk image it has mounted could be "
                  "damaged by files that change underneath it, so nothing was changed. Save the "
                  "documents, leave GeoUltra, switch the computer off and on without starting "
                  "GeoUltra, then start the upgrade again.").format(name=self.ultimate["name"]))
        if again or state == STOPPED:
            self.sure = self.sure or state == STOPPED
            return
        if state == UNSURE:
            question = _("GeoUltra is still in the memory of {name}, but its screen is not shown. "
                         "Perhaps it was left, or the Ultimate's menu is open over it.")
        else:
            question = _("It could not be checked whether GeoUltra is running on {name}: the "
                         "Ultimate did not answer the question.")
        question += "\n\n" + _("If GeoUltra is running, an upgrade can damage mounted disk images. "
                               "Go on only when it is certain that GeoUltra is not running.")
        if not self.ui.ask(question.format(name=self.ultimate["name"])):
            raise Cancelled(_("Stopped. Nothing was changed on the stick."))

    # 2

    def inspect(self, stick):
        """Fills self.items: what to send and where the old files go."""
        files = self.release.files
        crt, cfg = archive.CRT, archive.CFG
        try:
            here = stick.listing(self.folder)
        except Refused as e:
            raise CompanionError(_("There is no folder {folder} on {name}. Is the stick in the "
                                   "Ultimate?").format(folder=self.folder,
                                                       name=self.ultimate["name"])) from e
        if crt not in here and crt + PART not in here:
            raise CompanionError(
                _("There is no geoultra64.crt in {folder} on {name}. The Companion upgrades an "
                  "installed GeoUltra; the user manual describes the first installation.")
                .format(folder=self.folder, name=self.ultimate["name"]))
        self.unfinished = crt not in here
        self.home, started = home_and_version(stick)

        def old(name):
            return (stick.read(self.folder, name, 32 << 20, self.step)
                    if name in here else None)
        old_crt, old_cfg = old(crt), old(cfg)
        installed = self.ultimate.get("installed")
        # the cartridge's own version; SETTINGS.INI only says which one last ran
        self.old_version = archive.crt_version(old_crt or b"") or started
        if old_crt and installed and installed["sha256"] == sha256(old_crt):
            self.old_version = installed["version"]     # (knows the "-beta5" too)
        label = self.old_version.lower() or "old"
        if old_crt != files[crt] or old_cfg != files[cfg]:
            stem = self.free_stem(stick, here, "geoultra64-" + label,
                                  {".crt": old_crt, ".cfg": old_cfg})
            # An upgrade that broke off between its last two renames: the
            # .cfg is the new one already, only the cartridge is missing.
            keep = old_crt is not None
            self.items = [Item(cfg, files[cfg], stem + ".cfg" if keep and old_cfg else ""),
                          Item(crt, files[crt], stem + ".crt" if keep else "")]
        extra = []
        if self.manuals:
            extra += [Item(n, files[n]) for n in archive.MANUALS if n in files]
        if self.samples:
            extra += self.sample_items(stick, label)
        self.items = extra + self.items

    def step(self, _done=0):
        if self.ui.cancelled():
            raise Cancelled(_("Stopped. Nothing was changed on the stick."))

    def free_stem(self, stick, here, base, old, folder=None):
        """The first of BASE, BASE-2, ... whose files (OLD: ending -> bytes
        or None) do not exist yet, or exist with just these contents."""
        for n in range(1, 100):
            stem = base if n == 1 else "%s-%d" % (base, n)
            names = {stem + ending: data for ending, data in old.items()}
            there = [n for n in names if n in here]
            if not there:
                return stem
            if all((name in here) == (data is not None) for name, data in names.items()) and all(
                    here[name].size == len(data)
                    and stick.read(folder or self.folder, name, len(data), self.step) == data
                    for name, data in names.items() if data is not None):
                return stem
        raise CompanionError(_("There are too many backups named {name} in {folder}. "
                               "Delete some first.").format(name=base, folder=self.folder))

    def sample_items(self, stick, label):
        """The samples; a sample disk the user changed is kept."""
        out = []
        for path in archive.SAMPLES:
            if path not in self.release.files:
                continue
            data, keep = self.release.files[path], ""
            sub, _sep, name = path.rpartition("/")
            folder = self.folder + "/" + sub
            if name.endswith(".d81"):
                here = stick.listing(folder) if stick.is_folder(folder) else {}
                if name in here:
                    old = stick.read(folder, name, 64 << 20, self.step)
                    if old == data:
                        continue
                    keep = "%s/%s.d81" % (sub, self.free_stem(
                        stick, here, name[:-4] + "-" + label, {".d81": old}, folder))
            out.append(Item(path, data, keep))
        return out

    # 3

    def copy_home(self, stick):
        if not self.home:
            raise CompanionError(_("There is no GEOULTRA folder on {name}, so it cannot be "
                                   "copied to the PC.").format(name=self.ultimate["name"]))
        self.ui.say(_("Copying {folder} to the PC").format(folder=self.home))
        return backup.copy_folder(stick, self.home, self.pc_folder, self.ultimate["name"],
                                  self.ui.progress, self.ui.cancelled)

    # 4

    def send(self):
        total, before = sum(2 * len(i.data) for i in self.items), 0
        with self.connect() as stick:
            for item in self.items:
                self.ui.say(_("Copying {name} to the stick and reading it back")
                            .format(name=item.path))
                if "/" in item.path:
                    stick.make_folder("samples")
                    if item.path.startswith("samples/de/"):
                        stick.make_folder("samples/de")

                def step(n, before=before):
                    self.step()
                    self.ui.progress(before + n, total)
                stick.write(item.path + PART, item.data, step)
                before += 2 * len(item.data)

    def clean_up(self):
        """The .part files deleted, as far as the Ultimate still answers. The
        cartridge's stays when there is no other: it is the sign that an
        upgrade broke off here, which the next one finishes."""
        try:
            with self.connect() as stick:
                for item in self.items:
                    if self.unfinished and item.path == archive.CRT:
                        continue
                    try:
                        stick.delete(item.path + PART)
                    except Refused:
                        pass            # (not sent yet)
        except CompanionError:
            pass                        # (left; the next upgrade writes over it)

    # 6

    def switch(self):
        self.ui.say(_("Putting the new files in place of the old ones"))
        for attempt in range(SWITCH_TRIES):
            if attempt:
                self.ui.say(_("That did not work; trying again"))
                time.sleep(self.wait)
            try:
                with self.connect() as stick:
                    for item in self.items:
                        self.switch_one(stick, item)
                return
            except CompanionError as e:
                error = e
        kept = next((i.keep for i in self.items if i.path == archive.CRT and i.keep), "")
        text = _("The last step, renaming the files in {folder}, did not finish. Both versions are "
                 "whole on the stick: start the upgrade again when the Ultimate answers, it then "
                 "finishes the work. Or rename the files in the Ultimate's file browser: the new "
                 "version ends in .part.").format(folder=self.folder)
        if kept:
            text += " " + _("The old version is geoultra64.crt or {kept}.").format(kept=kept)
        raise (NotReachable if isinstance(error, NotReachable) else Refused)(
            "%s\n\n%s" % (text, error)) from error

    def switch_one(self, stick, item):
        sub, _sep, name = item.path.rpartition("/")
        here = stick.listing(self.folder + ("/" + sub if sub else ""))
        keep = item.keep.rpartition("/")[2]
        there = here.get(name.lower())          # (the listing's keys are lower case)
        if (name + PART).lower() not in here:
            if there and there.size == len(item.data):
                return                  # (done before the connection broke)
            raise Refused(_("{name} is missing on the stick.").format(name=name + PART))
        if there:
            if keep and keep.lower() not in here:
                stick.rename(item.path, item.keep)
            else:                       # (no backup wanted, or the same file has that name)
                stick.delete(item.path)
        try:
            stick.rename(item.path + PART, item.path)
        except Refused:
            if there and keep:
                stick.rename(item.keep, item.path)      # (the old version back)
            raise
