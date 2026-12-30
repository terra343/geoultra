"""The Companion's settings: a small JSON file in the user's home folder.

    {"format": 1, "language": "", "betas": true, "pc_folder": "...",
     "print_folder": "...", "open_new": false, "print_new": false, "web": false,
     "tab": "upgrade", "disk_folders": ["...", "..."], "chosen": ["<address>", "<folder>"],
     "ultimates": [{"name": "...", "address": "...", "folder": "/USB0/...",
                    "machine": "C64", "installed": {"version", "sha256"}}]}

Passwords are never written here: the window asks for one when the
Ultimate wants it and keeps it until the program ends.
"""
import json
import os
import pathlib

FORMAT = 1
MACHINES = ("C64", "C128")
TABS = ("ultimates", "upgrade", "prints", "pointers", "disks")      # of the window


def path():
    return pathlib.Path(os.environ.get("GEOULTRA_COMPANION_SETTINGS")
                        or pathlib.Path.home() / ".geoultra-companion.json")


def _text(value, default=""):
    return value if isinstance(value, str) else default


def _ultimate(raw):
    """One entry of the list with every key there, or None."""
    if not isinstance(raw, dict) or not _text(raw.get("address")):
        return None
    installed = raw.get("installed")
    if not (isinstance(installed, dict) and _text(installed.get("version"))
            and _text(installed.get("sha256"))):
        installed = None
    machine = raw.get("machine")
    return {"name": _text(raw.get("name")) or raw["address"], "address": raw["address"],
            "folder": _text(raw.get("folder")),
            "machine": machine if machine in MACHINES else "C64", "installed": installed}


class Settings:
    def __init__(self):
        self.language = ""              # "": the PC's
        self.betas = True               # (until GeoUltra 1.0: there are only betas)
        self.pc_folder = ""
        self.print_folder = ""          # "": prints.default_folder()
        self.open_new = self.print_new = False  # what a new print gets
        self.web = False                # the gateway for GUlliver is switched on
        self.tab = "ultimates"          # the window's last one
        self.disk_folders = ["", ""]    # the PC folders of the file browser's panes
        self.disk_icons = False         # ... with large icons
        self.chosen = []                # the last chosen Ultimate: [address, folder]
        self.ultimates = []
        self.damaged = None             # where a file that could not be read went

    @classmethod
    def load(cls):
        """The settings; defaults when there is no file. A file that cannot
        be read is renamed (never written over), its new name in .damaged."""
        self = cls()
        file = path()
        try:
            raw = json.loads(file.read_text(encoding="utf-8"))
            if not isinstance(raw, dict):
                raise ValueError("not an object")
        except FileNotFoundError:
            return self
        except ValueError:
            bad = file.with_name(file.name + ".damaged")
            os.replace(file, bad)
            self.damaged = str(bad)
            return self
        self.language = _text(raw.get("language"))
        self.betas = raw.get("betas") is not False
        self.pc_folder = _text(raw.get("pc_folder"))
        self.print_folder = _text(raw.get("print_folder"))
        self.open_new = raw.get("open_new") is True
        self.print_new = raw.get("print_new") is True
        self.web = raw.get("web") is True
        if raw.get("tab") in TABS:
            self.tab = raw["tab"]
        folders = raw.get("disk_folders")
        if isinstance(folders, list) and len(folders) == 2:
            self.disk_folders = [_text(f) for f in folders]
        self.disk_icons = raw.get("disk_icons") is True
        chosen = raw.get("chosen")
        if isinstance(chosen, list) and len(chosen) == 2:
            self.chosen = [_text(c) for c in chosen]
        entries = raw.get("ultimates")
        for entry in entries if isinstance(entries, list) else []:
            entry = _ultimate(entry)
            if entry:
                self.ultimates.append(entry)
        return self

    def save(self):
        """Written beside the old file and renamed, so a crash leaves one of
        the two whole."""
        file = path()
        new = file.with_name(file.name + ".new")
        data = {"format": FORMAT, "language": self.language, "betas": self.betas,
                "pc_folder": self.pc_folder, "print_folder": self.print_folder,
                "open_new": self.open_new, "print_new": self.print_new, "web": self.web,
                "tab": self.tab, "disk_folders": self.disk_folders,
                "disk_icons": self.disk_icons, "chosen": self.chosen,
                "ultimates": self.ultimates}
        new.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        os.replace(new, file)
