"""A folder of the stick copied to the PC (GEOULTRA before an upgrade)."""
import os
import re
import shutil
import time

from .errors import Cancelled, CompanionError, Refused
from .i18n import _

MAX_DEPTH, MAX_FILES = 16, 20000
_RESERVED = re.compile(r"(con|prn|aux|nul|com\d|lpt\d)(\..*)?", re.I)


def pc_name(name, taken):
    """NAME from the stick as a file name every PC system takes, never a
    path; TAKEN (lower case names in the same folder) keeps two apart."""
    name = "".join("_" if c in '<>:"/\\|?*' or ord(c) < 32 or 127 <= ord(c) < 160 else c
                   for c in name)[:150].rstrip(". ") or "_"
    if _RESERVED.fullmatch(name):
        name = "_" + name
    base, dot, ending = name.rpartition(".")
    n, out = 1, name
    while out.lower() in taken:
        n += 1
        out = "%s-%d%s%s" % (base, n, dot, ending) if base else "%s-%d" % (name, n)
    taken.add(out.lower())
    return out


def _walk(stick, folder, parts, depth, out):
    """(folder on the stick, name, PC path parts, size) of every file, and
    (folder, None, parts, 0) of every folder."""
    if depth > MAX_DEPTH or len(out) > MAX_FILES:
        raise CompanionError(_("The folder has too many files or levels for a copy to the PC."))
    out.append((folder, None, parts, 0))
    taken = set()
    for entry in stick.listing(folder).values():
        here = parts + [pc_name(entry.name, taken)]
        if entry.is_folder:
            _walk(stick, folder + "/" + entry.name, here, depth + 1, out)
        else:
            out.append((folder, entry.name, here, entry.size))


def copy_folder(stick, folder, pc_folder, label, progress=lambda done, total: None,
                cancelled=lambda: False):
    """FOLDER to a new folder "GEOULTRA <label> <date time>" in PC_FOLDER;
    its path. It carries "(incomplete)" in its name until every file is
    there with the size the stick lists; removed again when that fails."""
    name = "GEOULTRA %s %s" % (pc_name(label, set()), time.strftime("%Y-%m-%d %H%M%S"))
    final, n = os.path.join(pc_folder, name), 1
    while os.path.exists(final):
        n += 1
        final = os.path.join(pc_folder, "%s-%d" % (name, n))
    target = final + " (incomplete)"
    plan = []
    _walk(stick, folder, [], 0, plan)
    total = sum(p[3] for p in plan)
    try:
        if shutil.disk_usage(pc_folder).free < total + (16 << 20):
            raise CompanionError(_("Not enough room on the PC: the folder needs {size} MB.")
                                 .format(size=(total >> 20) + 1))
        os.mkdir(target)
        done = 0
        try:
            for source, file, parts, size in plan:
                path = os.path.join(target, *parts)
                if file is None:
                    os.makedirs(path, exist_ok=True)
                    continue

                def step(n, before=done):
                    if cancelled():
                        raise Cancelled(_("Stopped. Nothing was changed on the stick."))
                    progress(before + n, total)
                with open(path, "xb") as f:
                    got = stick.read_to(source, file, f.write, size, step)
                if got != size:
                    raise Refused(_("{name} could not be copied whole to the PC.")
                                  .format(name=file))
                done += size
            os.rename(target, final)
        except BaseException:
            shutil.rmtree(target, ignore_errors=True)
            raise
    except OSError as e:
        raise CompanionError(_("The copy to the PC failed: {reason}")
                             .format(reason=e.strerror or e)) from e
    return final
