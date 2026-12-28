"""What this Companion is: version, build, and the lines of Help > Info,
made for a bug report. Nothing personal goes in: no names, no paths, no
Ultimates.
"""
import functools
import json
import os
import platform
import re
import shutil
import subprocess
import sys

from . import VERSION
from .i18n import _, root

BUILD_FILE = "buildinfo.json"           # beside this file, by tools/dev/companionbuild.py
FIRST_YEAR = "2026"
PROJECT = "https://github.com/xahmol/geoultra"


def own_libraries_only(environ=os.environ):
    """The standalone program for Linux sets LD_LIBRARY_PATH to its own
    libraries (PyInstaller); the programs it starts (xdg-open and the viewer,
    lp, the browser) must not get those: a print did not open on Kubuntu
    (64_Friti, 2026-12-27). This program itself has read it already."""
    if getattr(sys, "frozen", False) and sys.platform.startswith("linux"):
        before = environ.pop("LD_LIBRARY_PATH_ORIG", None)
        environ.pop("LD_LIBRARY_PATH", None)
        if before:
            environ["LD_LIBRARY_PATH"] = before


def _checked(date, commit):
    """(date, commit) when they look like that, else None."""
    if (isinstance(date, str) and re.fullmatch(r"\d{4}-\d\d-\d\d", date)
            and isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{7,40}", commit)):
        return date, commit[:12]
    return None


def from_file(path):
    """(date, commit) of a standalone build, None without a good file."""
    try:
        with open(path, encoding="utf-8") as f:
            raw = json.load(f)
        return _checked(raw["date"], raw["commit"])
    except (OSError, ValueError, KeyError, TypeError):
        return None


def from_git(folder, git=None):
    """(date, commit) of the checkout in FOLDER; None when it is none, there
    is no git, or git does not answer at once. Git is not even started
    without a .git there: macOS would offer to install it."""
    git = git or shutil.which("git")
    if not git or not os.path.exists(os.path.join(folder, ".git")):
        return None
    try:
        out = subprocess.run(
            [git, "--no-pager", "-c", "log.showSignature=false", "log", "-1",
             "--format=%cs %H"], cwd=folder, timeout=2, text=True, check=True,
            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            env={**os.environ, "GIT_OPTIONAL_LOCKS": "0", "GIT_TERMINAL_PROMPT": "0"},
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)).stdout.split()
    except (OSError, subprocess.SubprocessError, ValueError):
        return None
    return _checked(*out) if len(out) == 2 else None


@functools.lru_cache(maxsize=None)
def _build():
    """("standalone" or "source", (date, commit) or None), found once."""
    if getattr(sys, "frozen", False):
        return "standalone", from_file(os.path.join(root(), "tools", "companion", BUILD_FILE))
    # (a build file left in the source tree says nothing about the source)
    return "source", from_git(root())


def build():
    """The build as a text."""
    kind, found = _build()
    if kind == "standalone":
        text = _("{date}, commit {commit}") if found else _("unknown")
    else:
        text = _("from source, commit {commit} of {date}") if found else _("from source")
    return text.format(date=found[0], commit=found[1]) if found else text


def rights():
    """Whose it is, with the years up to the build's: 2026, 2026-2027 ..."""
    _kind, found = _build()
    year = found[0][:4] if found else FIRST_YEAR
    return "%s Xander Mol" % (FIRST_YEAR if year <= FIRST_YEAR else FIRST_YEAR + "-" + year)


def system():
    """The operating system; not platform.platform() and the like, which
    can carry names given by the user."""
    name = platform.system()
    if name == "Linux":
        try:
            name = platform.freedesktop_os_release()["PRETTY_NAME"][:60]
        except (OSError, KeyError):
            pass
    elif name == "Darwin":
        name = "macOS " + platform.mac_ver()[0]
    elif name == "Windows":
        name = "Windows %s (%s)" % (platform.release(), platform.version())
    return "%s, %s" % (name, platform.machine())


def lines(tk_version):
    """[(what, value)] for the info window."""
    return [(_("Version"), VERSION), (_("Build"), build()),
            ("Python", platform.python_version()), ("Tk", str(tk_version)),
            (_("Operating system"), system()),
            (_("Copyright"), rights()),
            (_("Licence"), _("GNU General Public License, version 3")),
            (_("Written with"), _("AI (Claude by Anthropic)")),
            (_("Project"), PROJECT)]


def text(tk_version):
    """The same for the clipboard."""
    return "GeoUltra Companion\n" + "".join("%s: %s\n" % line for line in lines(tk_version))
