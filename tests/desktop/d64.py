#!/usr/bin/env python3
"""The sidebar's right-click menu (#75; src/desktop/ctxmenu.s SidePop,
side.s SideMenu) in VICE, in English or German: over each kind of line
(a drive, drive E, an Ultimate root, a favourite, a recent document) the
items that go with it and no others, their texts on the screen; then what
they do: a favourite up, down, out of the list, open; a recent document
out of the list, the list emptied after its question; a drive opened,
validated without leaving the list's folder, unmounted after its
question; a favourite in the other pane; a click beside the menu does
nothing. VICE has no Ultimate: the lists are planted in memory, its root
line too, and nothing is saved. Screens: build/harness/gush/d64-*.png.
Usage: tests/desktop/d64.py [en|de]
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "lang"))
from langvice import Lang  # noqa: E402

ACTIONS = ("OPEN OTHER DROP UP DOWN GOTO CLEAR VALIDATE UNMOUNT MOUNT FIT SIZE STICK INFO").split()  # (desktop.inc SA_*)
TEXTS = ("CTX_OPEN SM_OTHER SM_DROP SM_UP SM_DOWN SM_GOTO SM_CLEAR CTX_VALIDATE SM_UNMOUNT SM_MOUNT CTX_FIT "
         "CTX_SIZE SM_STICK CTX_INFO").split()
YES, NO, OK = (92, 112), (220, 112), (220, 112)
FAV, REC = 0x80, 0x90


def main():
    lang = sys.argv[1] if len(sys.argv) > 1 else "en"
    u = Lang(lang, "d64-" + lang, 6780 if lang == "en" else 6781)
    k, v, g, check = u.k, u.v, u.g, u.g.check
    loop = [b""]

    def byte(name, i=0):
        return v.mem_get(k[name] + i, k[name] + i)[0]

    def text(at, n=64):
        return bytes(v.mem_get(at, at + n - 1)).split(b"\0")[0].decode("latin1")

    def path():
        return text(k["path"])

    def lists():
        return [[text(v.mem_get(k["ListLo"] + w, k["ListLo"] + w)[0] +
                      (v.mem_get(k["ListHi"] + w, k["ListHi"] + w)[0] << 8) + 64 * i)
                 for i in range(byte("counts", w))] for w in (0, 1)]

    def plant(which, items):
        at = byte("ListLo", which) + (byte("ListHi", which) << 8)
        for i, t in enumerate(items):
            v.mem_set(at + 64 * i, t.encode().ljust(64, b"\0"))
        v.mem_set(k["counts"] + which, bytes([len(items)]))

    def click(x, y, s=3):
        v.mem_set(0x3A, bytes([x & 255, x >> 8, y]))
        v.mem_set(0x8505, b"\0")
        v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
        v.resume()
        time.sleep(s)
        v.ping()

    def is_open():
        """The menu waits for a click: its loop's code (overlay 7) there and
        the foreground alone drawn on (a dialog has another overlay)."""
        return v.mem_get(0x2F, 0x2F)[0] == 0x80 and bytes(v.mem_get(k["Run"], k["Run"] + 31)) == loop[0]

    def on_menu(x, y, s):
        """A click with the menu open; again when it was lost (the monitor
        stopped the kernal between reading and writing pressFlag)."""
        for _ in range(5):
            click(x, y, 1)
            if not is_open():
                break
        v.resume()
        time.sleep(s)
        v.ping()

    def shut():
        on_menu(300, 180, 1)

    def menu(code, shot=None):
        """The menu on the line with this code: its actions."""
        for i in range(byte("sideCount")):
            if byte("sideLetters", i) == code:
                v.mem_set(0x3A, bytes([30, 0, byte("sideTops", i) + 4]))
                break
        else:
            check("the line %r in the sidebar" % code, False, True)
            return []
        u.call(k["RightPress"], settle=2)
        loop[0] = bytes(v.mem_get(k["Run"], k["Run"] + 31))
        n = byte("nItems")
        got = [ACTIONS[a] for a in v.mem_get(k["sideItems"], k["sideItems"] + n - 1)]
        if shot:
            g.png("d64-%s-%s" % (lang, shot))
        x0, y0 = byte("x0"), byte("y0")
        for a in got:
            t = u.says(TEXTS[ACTIONS.index(a)])
            if not u.shown(t, x0, x0 + 113, y0, y0 + 14 * n + 2):
                check("on the screen: %r" % t, False, True)
        return got

    def choose(code, action, s=4):
        got = menu(code)
        on_menu(byte("x0") + 20, byte("y0") + 7 + 14 * got.index(action), s)

    try:
        u.start()
        favs, recs = ["/a", "/b", "/e"], ["/b/one", "/a/two"]
        plant(0, favs)
        plant(1, recs)
        u.call(k["SideRedraw"], settle=5)
        letters = [byte("sideLetters", i) for i in range(byte("sideCount"))]
        print("  the sidebar's lines:", bytes(letters))
        check("the first favourite: no move up", menu(FAV, "favourite"), ["OPEN", "OTHER", "DOWN", "DROP"])
        shut()
        check("a click beside the menu: nothing changed", lists(), [favs, recs])
        check("the last one: no move down", menu(FAV + 2), ["OPEN", "OTHER", "UP", "DROP"])
        shut()
        check("a recent document", menu(REC, "recent"), ["OPEN", "GOTO", "DROP", "CLEAR"])
        shut()
        check("drive E", menu(ord("e")), ["OPEN", "OTHER"])
        shut()
        drive = menu(ord("a"), "drive")
        check("drive A", [a for a in drive if a not in ("INFO", "UNMOUNT", "FIT", "SIZE")], ["OPEN", "OTHER", "VALIDATE"])
        print("  drive A:", drive)
        shut()

        choose(FAV, "DOWN")
        check("move down", lists()[0], ["/b", "/a", "/e"])
        check("... and that list saved, not the documents'", byte("which"), 0)
        choose(FAV + 2, "UP")
        check("move up", lists()[0], ["/b", "/e", "/a"])
        choose(FAV + 1, "DROP")
        check("a favourite removed", lists()[0], ["/b", "/a"])
        check("... and that list saved", byte("which"), 0)
        choose(FAV, "OPEN", 6)
        check("a favourite opened", path(), "/b")
        choose(ord("e"), "OPEN", 6)
        check("drive E opened", path(), "/e")
        if "INFO" in drive:                             # (VICE's drives have no path on an Ultimate)
            choose(ord("a"), "INFO", 5)
            g.png("d64-%s-info" % lang)
            check("drive A's info", u.shown(u.says("DRV_INFO", 0, 0, "A").strip(b"\x18\x1b"), 64, 256, 32, 128), True)
            click(*OK)
        choose(ord("a"), "VALIDATE", 12)
        g.png("d64-%s-validate" % lang)
        check("drive A validated: the title", u.shown(u.says("VAL_TITLE").strip(b"\x18\x1b"), 64, 256, 32, 128), True)
        click(*OK)
        check("... the list still in /e", path(), "/e")
        choose(REC + 1, "GOTO", 6)
        check("a recent document's folder", path(), "/a")
        choose(REC, "DROP")
        check("a recent document removed", lists()[1], ["/a/two"])
        choose(REC, "CLEAR", 3)
        g.png("d64-%s-clear" % lang)
        check("clear the list: its question", u.shown(u.says("SM_CLEAR_ASK").strip(b"\x18\x1b"), 64, 256, 32, 128), True)
        click(*NO)
        check("no: kept", lists()[1], ["/a/two"])
        choose(REC, "CLEAR", 3)
        click(*YES)
        check("yes: empty", lists()[1], [])

        i = letters.index(ord("e"))                     # (drive E's line as a stick's)
        v.mem_set(k["sideLetters"] + i, b"0")
        check("an Ultimate root", menu(ord("0"), "root"), ["OPEN", "OTHER", "STICK"])
        shut()
        v.mem_set(k["sideLetters"] + i, b"e")

        choose(FAV, "OTHER", 12)
        g.png("d64-%s-panes" % lang)
        check("in the other pane: two panes, the list's folder left", (byte("panes"), byte("active"), path()), (1, 0, "/a"))
        u.call(k["PaneSwitch"], settle=6)
        check("... the favourite right", (byte("active"), path()), (1, "/b"))
        u.call(k["TwoPanes"], settle=8)
        if "UNMOUNT" in drive:
            choose(ord("a"), "UNMOUNT", 4)
            g.png("d64-%s-unmount" % lang)
            click(*NO)
            check("unmount, no: still there", ord("a") in [byte("sideLetters", i) for i in range(byte("sideCount"))], True)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
