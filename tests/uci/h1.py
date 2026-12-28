#!/usr/bin/env python3
"""GeoUltra128 hibernates and comes back, in x128 with an emulated Ultimate
(vicestick.py): the home folder made at the first start; a session with two
tasks, each with its own memory in both RAM blocks and its own picture;
"hibernate now" from the task list; a new x128 (nothing left in its memory) goes on with the session;
"reboot" from the task list keeps it, "reboot fresh"
drops it, after a question.
Usage: tests/uci/h1.py 40|80 [--ntsc] [folder for pictures]
"""
import os
import sys

import vicestick
from vicestick import options, stick

import t1  # noqa: E402  (tests/desktop80)
from t1 import APP, DOWN, HOME, RETURN, UP, start128  # noqa: E402

PORT = int(os.environ.get("C128_PORT", "6877"))
VIDEO = []                              # x128's options for the video standard (--ntsc)


def start(root, columns):
    return start128.system128(options=["-VDC64KB", *VIDEO, *options(root)], port=PORT, columns=columns, rom=True)


def desktop(d, seconds=60):
    """Until the desktop runs its clock."""
    for _ in range(seconds):
        d.on(1)
        if int.from_bytes(bytes(d.v.mem_get(0x849B, 0x849C, APP)), "little") == d.lbl["ClockTick"]:
            return True
    return False


def main():
    columns = int(sys.argv.pop(1))
    t = "%d: " % columns
    if "--ntsc" in sys.argv:
        sys.argv.remove("--ntsc")
        VIDEO.append("-ntsc")
        t1.TOP = sys.modules["w1"].TOP = 19     # (the VDC's picture is higher up there: 39 in PAL)
        t = "NTSC, " + t
    root = stick("h1-%d%s" % (columns, "-ntsc" if VIDEO else ""))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    vicestick.use128()
    with start(root, columns) as v:
        d = t1.Tasks(v, columns)
        check = d.check
        yes = (95, 111) if columns == 40 else (191, 111)
        for _ in range(20):                     # until its question is there: Yes
            d.on(2)
            d.click(*yes)
            if os.path.isdir(home):
                break
        for _ in range(60):                     # (then it starts again)
            d.on(1)
            if os.path.isdir(os.path.join(home, "THEMES")):
                break
        check(t + "the folder made", os.path.isdir(home), True)
        check(t + "the desktop", desktop(d), True)
        d.on(3)
        d.key(HOME)
        d.mark(1)
        pic0 = d.picture()
        d.popup()
        d.press(DOWN)
        d.press(RETURN, s=8)
        check(t + "a second task", d.kbyte("taskCur"), 1)
        d.key(HOME)
        d.key(DOWN)
        d.mark(90)
        pic1 = d.picture()
        d.popup()                               # (the task list; the desktop's menu
        for _ in range(3):                      # calls the same function): the second
            d.press(DOWN)                       # task, new, close, hibernate now
        d.press(RETURN, s=5)
        size = -1
        for _ in range(60):
            d.on(1)
            files = {f: os.path.getsize(os.path.join(home, f)) for f in os.listdir(home) if f.startswith("HIB")}
            if files and files == size:
                break
            size = files
        (d.save("h1-off") if d.wide else None)
        check(t + "HIBERNAT.BIN written", "HIBERNAT.BIN" in files, True)
        d.save("h1-saved") if d.wide else None
        idle = d.kernal["hibIdle"]              # the automatic save would be due now: not while
        v.mem_set(d.kernal["hibState"], b"\x80", APP)      # a box keeps the picture under it (it
        v.mem_set(idle, b"\xf0\x05", APP)      # took that one's place in the REU: the box stayed)
        d.on(3)
        check(t + "no automatic save under the box", d.kbyte("hibState"), 0x80)
        d.press(RETURN, s=3)                    # "You can switch off now": OK
        check(t + "after its box: the screen as before", d.same(pic1, d.picture()), None)
        check(t + "automatic saves on again", d.kbyte("hibLimit"), 6)
    with start(root, columns) as v:
        d.v = v
        check(t + "started again: the desktop", desktop(d), True)
        d.on(5)
        (d.save("h1-back") if d.wide else None)
        if columns == 40:
            check(t + "the 80-column screen says where the picture is", d.note() >= 3, True)
        check(t + "the second task goes on: its memory", (d.kbyte("taskCur"), d.marks(90)), (1, None))
        d.key(HOME)
        d.key(DOWN)
        check(t + "its picture", d.same(pic1, d.picture()), None)
        d.popup()
        d.press(UP)
        d.press(RETURN, s=5)
        check(t + "the first task: its memory", (d.kbyte("taskCur"), d.marks(1)), (0, None))
        check(t + "its picture", d.same(pic0, d.again()), None)
        d.popup()                               # reboot: the last but one
        for _ in range(5):
            d.press(DOWN)
        d.press(RETURN, s=1)
        d.on(8)
        check(t + "reboot: the desktop", desktop(d), True)
        d.on(5)
        check(t + "the first task again", (d.kbyte("taskCur"), d.marks(1)), (0, None))
        for answer in ("No", "Yes"):            # reboot fresh: asked first
            d.popup()
            for _ in range(6):
                d.press(DOWN)
            d.save("h1-list") if d.wide else None
            d.press(RETURN, s=4)
            d.save("h1-fresh") if d.wide else None
            x = 95 if answer == "Yes" else 215
            d.click(x if columns == 40 else 2 * x, 111)
            d.on(4)
            if answer == "No":
                check(t + "reboot fresh, No: both tasks still there", d.items()[:2], [0, 1])
        d.on(8)
        check(t + "reboot fresh, Yes: the desktop", desktop(d), True)
        d.on(3)
        d.popup()
        check(t + "one task, no session file", (d.items()[:2], os.path.exists(os.path.join(home, "HIBERNAT.BIN"))),
              ([0, 0x80], False))
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
