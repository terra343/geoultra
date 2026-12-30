#!/usr/bin/env python3
"""Routines and data that nothing uses, for the code sweeps (the skill
geoultra-dead-code). Read from the object files of the last build (od65's
imports and exports: names that macros make are right there) and the sources:

  exports   exported, imported by no module, and used nowhere in its own file
  labels    not exported and used nowhere in its own file

ld65 links whole modules and never says that a name is unused, so such code
stays in the image. A finding is a candidate: look at the skill's list of what
only seems dead before removing anything.
Usage: make deadcode, or tools/dev/deadcode.py [part of a path ...]
"""
import collections
import glob
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TESTS = ("tests/**/*.py", "tests/**/*.s", "tools/**/*.py", "src/**/*.txt", "src/**/*.cfg", "Makefile")


def names(objects, what):
    out = subprocess.run(["od65", "--dump-" + what, *objects], capture_output=True, text=True, check=True).stdout
    return set(re.findall(r'Name:\s+"([^"]+)"', out))


def words(pattern_list, comments=True):
    found = set()
    for pattern in pattern_list:
        for path in glob.glob(pattern, recursive=True):
            if os.path.isfile(path):
                text = open(path, encoding="latin1").read()
                found |= set(re.findall(r"\w+", text if comments else re.sub(r";[^\n]*", "", text)))
    return found


def main():
    os.chdir(ROOT)
    objects = glob.glob("build/**/*.o", recursive=True)
    if not objects:
        sys.exit("deadcode: no object files: make all first")
    exported, imported = names(objects, "exports"), names(objects, "imports")
    outside = words(TESTS)
    shared = words(("src/**/*.inc", "tests/**/*.inc"), comments=False)      # (an include uses its includer's names)
    total = 0
    for path in sorted(glob.glob("src/**/*.s", recursive=True)):
        if sys.argv[1:] and not any(part in path for part in sys.argv[1:]):
            continue
        text = re.sub(r";[^\n]*", "", open(path, encoding="latin1").read())
        code = re.sub(r"^\s*\.(export|exportzp|global|globalzp|import|importzp)\b[^\n]*", "", text, flags=re.M | re.I)
        used = collections.Counter(re.findall(r"[A-Za-z_]\w*", code))
        for match in re.finditer(r"^([A-Za-z_]\w*):", code, re.M):
            name = match.group(1)
            if used[name] > 1 or name in imported or name in shared:
                continue
            bare = re.sub(r"^(Ov|B0|Lo|Vdc)_?", "", name)       # (made by a macro in this file)
            if bare != name and used[bare]:
                continue
            line = text[:text.index("\n" + match.group(0)) + 1].count("\n") + 1 if "\n" + match.group(0) in text else 1
            kind = "export" if name in exported else "label"
            print("%-7s %s:%d %s%s" % (kind, path, line, name, " (named in tests or tools)" if name in outside else ""))
            total += 1
    print("%d candidates" % total)


if __name__ == "__main__":
    main()
