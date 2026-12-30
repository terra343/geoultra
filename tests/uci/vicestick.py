#!/usr/bin/env python3
"""VICE with an emulated Ultimate (the vice-uci build: x64sc and x128 with
the Ultimate Command Interface, a folder on the PC as the Ultimate's file
system). For tests that needed the U64 or the C128 before. What it cannot
show: slow sticks, the firmware's own faults, DMA trouble, .cfg and palette
commands (docs/design/C128.md, "Tests with an emulated Ultimate").

VICE_UCI_BIN (.env): the folder with its x64sc and x128, default
~/.local/opt/vice-uci/bin; VICE_UCI_DIR its repository, for the daily look
for a newer version."""
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, d) for d in ("tools", "tools/dev/harness", "tests/desktop80")]
import localcfg                                             # noqa: E402

BIN = localcfg.get("VICE_UCI_BIN", os.path.expanduser("~/.local/opt/vice-uci/bin"))


def stick(name, usb=("Usb0",)):
    """A new, empty file system for one test; its folder."""
    root = os.path.join(ROOT, "build", "uci", name)
    if os.path.exists(root):
        shutil.rmtree(root, ignore_errors=True)
        try:
            os.makedirs(os.path.join(root, "Flash"))
        except OSError:             # (make regression's layer over build/ cannot
            root += "-%d" % os.getpid()     # make a folder again that lies below it)
    for d in ("Flash", "Temp", *usb):
        os.makedirs(os.path.join(root, d), exist_ok=True)
    return root


def version():
    """The version being built, for a SETTINGS.INI's version= (an older one: the
    desktop first shows its note on the new version)."""
    with open(os.path.join(ROOT, "Makefile")) as f:
        text = f.read()
    return ".".join(re.search(r"^VERSION_%s\s*[?:]?=\s*(\d+)" % part, text, re.M).group(1)
                    for part in ("MAJOR", "MINOR", "PATCH"))


def options(root, log=2):
    # Port64's VICE from Fix20 RC3 on answers as firmware 3.15a only when asked
    # (before, vice-uci's own changes did so always)
    with open(os.path.join(BIN, "x64sc"), "rb") as f:
        as315a = ["-ucidos315a"] if b"-ucidos315a" in f.read() else []
    return ["-uci", "-uciroot", root, "-uciallowwrites", "-uciloglevel", str(log)] + as315a


def use128():
    """start128's x128 is the one with the Ultimate from here on."""
    localcfg.X128_HEADLESS = os.path.join(BIN, "x128")
    if not os.path.exists(localcfg.X128_HEADLESS):
        raise SystemExit("no x128 with an Ultimate in %s (vice-uci's build-headless.sh)" % BIN)


def look():
    """Once a day: is there a newer Port64 VICE? Only a line of text."""
    repo = localcfg.get("VICE_UCI_DIR", os.path.join(os.path.dirname(ROOT), "vice-uci"))
    script = os.path.join(repo, "check-update.sh")
    if os.path.exists(script):
        subprocess.run([script, "--daily"], check=False)


if __name__ == "__main__":
    look()
