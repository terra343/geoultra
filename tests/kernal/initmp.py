#!/usr/bin/env python3
"""SETTINGS.INI and MOUNTS.INI at the cold start after a save that was cut
short (issue #94; src/kernal/mount.s ReadText, module 172), in VICE.

VICE has no Ultimate, so this script plays it: stopped at MountAll, it
calls ReadSettings, ReadList and HomeSwitch themselves and answers their
two ways out with checkpoints, on a home folder kept here: ReadOnce (a
file into TEXT, or the firmware's "FILE DOESN'T EXIST" with C set) and Simple (a command; a
rename onto a name in use is refused, as the firmware does):
1. SETTINGS.INI there, an incomplete SETTINGS.TMP too: the .INI read,
   nothing renamed; the same when the .INI gives another error than
   "not there";
2. only SETTINGS.TMP: read (its pointer= taken), renamed;
3. only MOUNTS.TMP, whole: read, renamed;
4. only a MOUNTS.TMP cut in a line, or an empty one, or nothing: nothing
   read, nothing renamed;
5. home= to another device whose SETTINGS.INI is a .TMP only: read there,
   and the way back to the first device still known.
The real thing on the U64: tests/kernal/initmpu64.py.
Usage: tests/kernal/initmp.py
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

TEXT, STUB = 0x4000, 0x4D80                 # (mount.s; the stub in its TABLE, not used here)
INIT = range(0x4E80, 0x6000)
RENAME, CD = 0x0A, 0x11
CMD_RESET = 0xCC                            # (VICE's binary monitor)
SETTINGS = b"[geoultra]\r\nformat=1\r\n[system]\r\npointer=%d\r\n"
MOUNTS = b"[geoultra]\r\nformat=1\r\n[drives]\r\nA=/USB0/Geos/work.dnp,tracks=16\r\n"


def main():
    k = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        a = int(p[1], 16)
        if a in INIT:                       # (modules have labels of the same names)
            k.setdefault(p[2].lstrip("."), a)
    g = Gush("initmp", 6685)
    check, v = g.check, g.v
    fs, status, log = {}, {}, []            # the folder; other errors; the renames asked for
    missing = [b"FILE DOESN'T EXIST"]       # (a missing file: file_system.cc; "82" from dos.cc)

    def cstring(a):
        return bytes(v.mem_get(a, a + 63)).split(b"\0")[0].decode("latin1")

    def ret(carry=None, zero=None):
        """The routine VICE stopped in returns, with these flags."""
        r = v.regs_get()
        sp = r["SP"]
        back = v.mem_get(0x101 + sp, 0x102 + sp)
        fl = r["FL"]
        for bit, val in ((1, carry), (2, zero)):
            if val is not None:
                fl = fl | bit if val else fl & ~bit
        v.regs_set({"PC": (back[0] | back[1] << 8) + 1, "SP": sp + 2, "FL": fl})

    def answer(pc):
        if pc == k["ReadOnce"]:
            name = cstring(k["path"])
            if name in fs and name not in status:
                v.mem_set(TEXT, fs[name] or b"\0")
                end = TEXT + len(fs[name])
                v.mem_set(k["textEnd"], bytes([end & 0xFF, end >> 8]))
                ret(carry=False)
            else:
                v.mem_set(k["statBuf"], status.get(name, missing[0]) + b"\0")
                ret(carry=True)
            return
        cmd = bytes(v.mem_get(k["cmdBuf"], k["cmdBuf"] + v.mem_get(k["cmdLen"], k["cmdLen"])[0] - 1))
        good = True
        if cmd[1] == RENAME:
            old, new = cmd[2:].decode("latin1").split("\0")
            log.append((old, new))
            good = old in fs and new not in fs
            if good:
                fs[new] = fs.pop(old)
        elif cmd[1] != CD:
            check("a command this test knows", hex(cmd[1]), "a rename or CD")
        v.mem_set(k["statBuf"], b"00,OK\0" if good else b"FILE EXISTS\0")
        ret(zero=good)

    def call(name):
        """Routine NAME; its carry."""
        a, end = k[name], STUB + 3
        v.mem_set(STUB, bytes([0x20, a & 0xFF, a >> 8, 0x4C, end & 0xFF, end >> 8]))
        v.regs_set({"PC": STUB})
        while True:
            v.resume()
            v.wait_event(RESP_CHECKPOINT, 30)
            r = v.regs_get()
            if r["PC"] == end:
                return r["FL"] & 1
            answer(r["PC"])

    def folder(**files):
        fs.clear()
        status.clear()
        log.clear()
        fs.update({n.replace("_", "."): d for n, d in files.items()})
        v.mem_set(k["ptrDesign"], b"\0")
        v.mem_set(TEXT, bytes(256))

    def pointer():
        return v.mem_get(k["ptrDesign"], k["ptrDesign"])[0]

    def text():
        end = v.mem_get(k["textEnd"], k["textEnd"] + 1)
        return bytes(v.mem_get(TEXT, (end[0] | end[1] << 8) - 1))

    try:
        cid = v.checkpoint(k["MountAll"], temporary=False)
        v.request(CMD_RESET, b"\x00")        # (the first start may be past it already)
        v.resume()
        v.wait_event(RESP_CHECKPOINT, 60)
        v.delete_checkpoint(cid)
        for a in (k["ReadOnce"], k["Simple"], STUB + 3):
            v.checkpoint(a, temporary=False)

        folder(SETTINGS_INI=SETTINGS % 1, SETTINGS_TMP=b"[system]\r\npoin")
        call("ReadSettings")
        check("both there: the .INI read, no rename", (pointer(), log, sorted(fs)),
              (1, [], ["SETTINGS.INI", "SETTINGS.TMP"]))
        folder(SETTINGS_INI=SETTINGS % 1, SETTINGS_TMP=SETTINGS % 2)
        status["SETTINGS.INI"] = b"70,DISK ERROR"
        call("ReadSettings")
        check("the .INI gives another error: nothing read, no rename", (pointer(), log), (0, []))
        folder(SETTINGS_TMP=SETTINGS % 2)
        call("ReadSettings")
        check("SETTINGS.TMP alone: read, renamed", (pointer(), log, list(fs)),
              (2, [("SETTINGS.TMP", "SETTINGS.INI")], ["SETTINGS.INI"]))
        missing[0] = b"82,FILE NOT FOUND"
        folder(SETTINGS_TMP=SETTINGS % 2)
        call("ReadSettings")
        check("the same with the answer 82", (pointer(), log), (2, [("SETTINGS.TMP", "SETTINGS.INI")]))
        missing[0] = b"FILE DOESN'T EXIST"
        folder(MOUNTS_INI=MOUNTS, MOUNTS_TMP=MOUNTS[:-9])
        c = call("ReadList")
        check("MOUNTS.INI and .TMP: the .INI read, no rename", (c, text() == MOUNTS, log), (0, True, []))
        folder(MOUNTS_TMP=MOUNTS)
        c = call("ReadList")
        check("MOUNTS.TMP alone: read, renamed", (c, text() == MOUNTS, log, list(fs)),
              (0, True, [("MOUNTS.TMP", "MOUNTS.INI")], ["MOUNTS.INI"]))
        folder(MOUNTS_TMP=MOUNTS[:-3])
        check("a MOUNTS.TMP cut in a line (\",tracks=1\"): not taken", (call("ReadList"), log, list(fs)),
              (1, [], ["MOUNTS.TMP"]))
        folder(MOUNTS_TMP=b"")
        check("an empty one: not taken", (call("ReadList"), log), (1, []))
        folder()
        check("no list at all", (call("ReadList"), log), (1, []))

        # 5. found on device 1, home=usb2 there; usb2's own (a .TMP) says usb1
        folder(SETTINGS_TMP=b"[system]\r\nhome=usb1\r\n")
        call("DevFirst")                                # (FindHome's table of devices)
        v.mem_set(k["drive"], b"\x01")
        v.mem_set(k["homeWant"], b"\x02")
        call("HomeSwitch")
        check("home=, the other device's settings a .TMP: read, and back to device 1",
              (v.mem_get(k["drive"], k["drive"])[0], log), (1, [("SETTINGS.TMP", "SETTINGS.INI")]))
    finally:
        g.stop()
    print("initmp: all passed" if g.ok else "initmp: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
