#!/usr/bin/env python3
"""GeoUltra Settings' texts by number (docs/design/LOCALISATION.md) in
VICE, in English and in German: every page and the dialogues VICE can
reach, opened by clicks on the words themselves (their places differ per
language). For each screen its texts are found dot for dot as this test
draws them from the font (tools/gwps.py Font), notes also where they are
broken into lines, with a clear dot column on both sides: none is cut off
at an edge, none lies over another or over a frame. In the end every text
of Settings (lang/texts.txt 300-499, 1000-1199) must have been seen, but
for those in UNSEEN. The choices made on the way must give the same
SETTINGS.INI and theme text in each language (WANT_INI, WANT_THEME):
a translated word never gets into them.
The Theme page's little desktop has its lines 8 dots apart, on its
frame: there only the first 8 rows of a text are compared, its sides not.
Screens: build/harness/gush/set-<language>-<screen>.png.
Usage: tests/lang/settings.py [en|de]
"""
import os
import re
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for part in (("tests", "settings"), ("tests", "gush"), ("tools", "dev"), ("tools",)):
    sys.path.insert(0, os.path.join(ROOT, *part))
from gushvice import Gush, KEY_STUB  # noqa: E402
import gwps  # noqa: E402
import letters  # noqa: E402  (tools/fonts, by mktexts)
import mkfont  # noqa: E402
import mktexts  # noqa: E402
import packs  # noqa: E402
import pages  # noqa: E402

ENTER_DESKTOP = 0xC22C
DATA_FILE_NAME = 0x8442
PORT = {"en": 6745, "de": 6746}
BLOCKS = (range(300, 500), range(1000, 1200))
# Texts VICE cannot show: no Ultimate (its errors, a mounted image), no
# second theme file, no empty drive to mount on.
UNSEEN = {"LANG_FRESH_BAD", "DRV_MOUNT", "DRV_MORE", "DRV_E_ROOM", "DRV_E_SIZE", "DRV_E_EXISTS", "DRV_E_ULTIMATE", "DRV_E_MOUNTED",
          "SPG_DEF_DONE", "SER_NO_BOOT", "SER_NO_BOOT2", "SET_THEMES_MAX", "SET_THEMES_DEL"}
# The dialogues' buttons: the one at the left (YES, or an OK alone at the
# left), the one at the right (NO, CANCEL, or an OK there), and the drive
# question's CANCEL under the text (psys.s PickDlg).
LEFT, RIGHT, PICK_CANCEL = (92, 112), (220, 112), (220, 78)
LINE_Y = 176                            # (settings.inc BUTTON_LINE)
PREVIEW = "THM_PREV_"                   # the Theme page's little desktop
PART_UP, TYPE_UP = (243, 50), (243, 99) # ptheme.s: [+] of the part, of the icon type
# What the choices below write, taken from the build before the texts moved
# to the tables (c7ea9e5), where this test's English run gave these bytes.
WANT_INI = (
    b'[desktop]\r\nview=icons\r\ntoolbar=8\r\nclock=off\r\npanes=2\r\nsort=size\r\ncopy=skip\r\n'
    b'delete=now\r\niconcolours=on\r\nprinter=GU Commodore MPS\r\n[system]\r\npointer=3\r\n'
    b'pointercolour=6\r\nturbo=14\r\nhibernate=300\r\nhome=usb1\r\nlanguage=de\r\ncharset=de\r\n'
    b'dates=iso\r\ndecimal=comma\r\nhours=12\r\ntasks=5\r\nreumax=4096\r\nreu=5\r\nspool=512\r\ndiskfonts=hide\r\nbackup=all\r\n'
    b'y2k=off\r\nprotection=bypass\r\nboxrows=5\r\nboxsort=off\r\nserial=12AB\r\n[time]\r\n'
    b'ntp=pool.ntp.org\r\nsummer=eu\r\n[print]\r\nfastbus=on\r\npaper=letter\r\npslook=c64\r\n'
    b'[serials]\r\ngeoWrite=4321\r\ngeoCalc=58B5\r\n'
)
WANT_THEME = (
    b'[theme]\r\nmenubar=clock, dark grey on light grey\r\nsidebar=narrow, dark grey on light grey\r\n'
    b'headings=plain, dark grey on light grey\r\ntitlebar=none, dark grey on light grey\r\nrows=8\r\n'
    b'columns=detailed\r\nicons=off, dark grey\r\nselection=frame, dark grey on light grey\r\n'
    b'cursor=underline, dark grey\r\nscrollbar=thin\r\nstatus=off, dark grey on light grey\r\n'
    b'icons-bytype=off\r\n'
)
KIND = "THM_PART THM_P_DESK THM_P_MENUBAR THM_P_SIDEBAR THM_P_HEADINGS THM_P_TITLEBAR THM_P_ROWS THM_P_COLUMNS " \
       "THM_P_ICONS THM_P_SELECTION THM_P_CURSOR THM_P_SCROLLBAR THM_P_STATUS THM_P_TOOLBAR THM_P_PROGRAMS " \
       "THM_P_BYTYPE THM_P_PALETTE".split()
STYLE = {"THM_P_MENUBAR": "STYLES S_CLOCK", "THM_P_SIDEBAR": "S_WIDE S_NARROW",
         "THM_P_HEADINGS": "S_INVERTED S_BAND S_UNDERLINED S_PLAIN", "THM_P_TITLEBAR": "S_STRIPES S_SOLID S_LINE S_NONE",
         "THM_P_ROWS": "S_9 S_8", "THM_P_COLUMNS": "S_NAME S_DETAILED", "THM_P_ICONS": "S_ON S_OFF",
         "THM_P_SELECTION": "S_INVERT S_BAR S_FRAME", "THM_P_CURSOR": "S_DOTTED S_MARK S_UNDERLINE",
         "THM_P_SCROLLBAR": "S_ARROWS S_THIN", "THM_P_STATUS": "S_ON S_OFF", "THM_P_BYTYPE": "S_ON S_OFF"}
TYPES = "THM_TYPES THM_T_DOCS THM_T_DAS THM_T_SYSTEM THM_T_FOLDERS THM_T_ULTIMATE".split()
COLOURS = "BLACK WHITE RED CYAN PURPLE GREEN BLUE YELLOW ORANGE BROWN LIGHT_RED DARK_GREY GREY LIGHT_GREEN " \
          "LIGHT_BLUE LIGHT_GREY".split()


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def rest(prefix, but=""):
    """The names of the texts that start with PREFIX, without those in BUT."""
    return [n for n in NAMES if n.startswith(prefix) and n not in but.split()]


SOURCE = mktexts.source(os.path.join(ROOT, "lang", "texts.txt"))
NAMES = [name for num, name, _, _, _ in SOURCE if any(num in b for b in BLOCKS)]


class Screens:
    """One language's run."""

    def __init__(self, lang):
        self.lang = lang
        path = "en" if lang == "en" else os.path.join(ROOT, "lang", lang + ".po")
        self.words = {name: mktexts.encode(t, name) for _, name, _, t in mktexts.translated(SOURCE, path)[0]}
        self.font = gwps.Font(mkfont.build(letters.WithLetters(letters.EN, lang)))
        self.k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
        self.s = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"))
        self.kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
        self.g = Gush("set-" + lang, PORT.get(lang, PORT["de"]), [])
        self.v, self.check, self.seen, self.rows = self.g.v, self.g.check, set(), None

    # --- texts on the screen
    def drawn(self, text):
        """TEXT as 9 rows of "0" and "1", without empty columns after it."""
        cols, style = [], 0
        for c in text:
            if c in (24, 27):
                style = gwps.BOLD if c == 24 else 0
            elif c >= 32:
                w, rows, _ = self.font.cell(c, style)
                cols += [[r[x] for r in rows] for x in range(w)]
        while cols and not any(cols[-1]):
            cols.pop()
        while cols and not any(cols[0]):
            cols.pop(0)
        return ["".join(str(c[r]) for c in cols) for r in range(9)]

    def look(self):
        data = bytes(self.v.mem_get(0xA000, 0xA000 + 7999))
        self.rows = ["".join("{:08b}".format(data[(y >> 3) * 320 + x * 8 + (y & 7)]) for x in range(40))
                     for y in range(200)]

    def find(self, text, area=(0, 0, 320, 200), tight=False):
        """The places (x, y, width) where TEXT is on the screen last looked
        at, also inverted, with a clear column on both sides. TIGHT (the
        theme preview, its lines 8 dots apart and on its frame): 8 rows of
        the text's 9, the sides not looked at."""
        glyphs, out = self.drawn(text), []
        n = len(glyphs[0])
        key = max(range(9), key=lambda r: glyphs[r].count("1"))
        for flip in (False, True):
            want = [g.translate({48: 49, 49: 48}) if flip else g for g in glyphs]
            clear = "1" if flip else "0"
            for y in range(max(0, area[1] - 1), min(191, area[3] - 8)):
                x = self.rows[y + key].find(want[key], area[0], area[2])
                while x >= 0:
                    if all(self.rows[y + r].startswith(want[r], x) for r in range(8 if tight else 9)):
                        sides = [self.rows[y + r][c] for r in range(1, 8) for c in (x - 1, x + n) if 0 <= c < 320]
                        if tight or set(sides) <= {clear}:
                            out.append((x, y, n))
                    x = self.rows[y + key].find(want[key], x + 1, area[2])
        return out

    def text(self, name, *parts):
        """Text NAME with PARTS (names of texts or plain words) in its %1 ..."""
        got = self.words[name] if name in self.words else name.encode("latin1")
        for i, p in enumerate(parts):
            got = got.replace(b"%%%d" % (i + 1), self.words.get(p, p.encode("latin1")))
        return got

    def note(self, text):
        """TEXT broken into lines at its words: their places, or None."""
        words, out, y = text.split(b" "), [], 0
        while words:
            for n in range(len(words), 0, -1):
                at = [p for p in self.find(b" ".join(words[:n])) if p[1] > y and (not out or p[0] == out[0][0])]
                if at:
                    break
            else:
                return None
            out.append(at[0])
            y = at[0][1]
            del words[:n]
        return out

    # --- the user
    def settle(self, t):
        self.v.resume()
        time.sleep(t)
        self.v.ping()

    def call(self, routine, a=0, x=0, t=4, main=None):
        """ROUTINE called from MainLoop with A and X (the Drives page's own,
        while its overlay is there)."""
        old = self.v.mem_get(0x849B, 0x849C)
        self.v.mem_set(KEY_STUB, bytes([0xA9, old[0], 0x8D, 0x9B, 0x84, 0xA9, old[1], 0x8D, 0x9C, 0x84,
                                        0xA2, x, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        self.v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        self.settle(t)

    def press(self, x, y, t=2):
        self.g.click(x, y, settle=t)

    def tap(self, name, *parts, area=(83, 16, 320, 176), t=2, lowest=False):
        """A click on the word NAME (an option's box is left of it, its row
        takes the click on the word too). LOWEST: the last one down the page,
        where another text has the word in it as well."""
        self.look()
        at = self.find(self.text(name, *parts), area)
        if not at:
            self.check("%s: the word to click, %s" % (self.lang, name), None, "on the screen")
            return
        x, y, n = max(at, key=lambda p: p[1]) if lowest else at[0]
        self.press(x + min(n // 2, 6), y + 5, t)

    def byte(self, name):
        return self.v.mem_get(self.s[name], self.s[name])[0]

    def poke(self, name, *values):
        self.v.mem_set(self.s[name], bytes(values))

    def goto(self, page, t=3):
        pages.goto(lambda x, y, **kw: self.press(x, y, t), lambda a: self.v.mem_get(a, a)[0], self.s, page)

    def areas(self, name):
        """(x, width) of the button with this text on the page shown (its
        BtnDefs record: x word, y, width, text word)."""
        want = next(mktexts.BASE + num for num, n, _, _, _ in SOURCE if n == name)
        self.v.ping()
        for at in [int(l.split()[1], 16) for l in open(os.path.join(ROOT, "build", "settings", "settings.lbl"))
                   if l.split()[2] == ".BtnDefs"]:         # (one per overlay)
            for i in range(8):
                r = bytes(self.v.mem_get(at + 6 * i, at + 6 * i + 5))
                if r[4] | r[5] << 8 == want:
                    self.v.resume()
                    return r[0] | r[1] << 8, r[3]
        self.v.resume()
        return None

    def ini(self, theme=False):
        """SETTINGS.INI's or the theme file's text."""
        cur, n = self.byte("curText"), None
        if cur == int(theme):
            n = self.v.mem_get(self.s["iniLen"], self.s["iniLen"] + 1)
        else:
            n = [self.v.mem_get(self.s[a] + int(theme), self.s[a] + int(theme))[0] for a in ("textLenLo", "textLenHi")]
        n = n[0] | n[1] << 8
        at = self.s["themeText" if theme else "iniText"]
        return bytes(self.v.mem_get(at, at + n - 1)) if n else b""

    def view(self, screen, texts, notes=()):
        """The screen's picture; TEXTS (a name, or a tuple with its parts; a
        list: one of them) and NOTES (names put together) looked for."""
        self.look()
        self.g.png("set-%s-%s" % (self.lang, screen))
        lost, boxes = [], []
        for item in texts:
            for one in item if isinstance(item, list) else [item]:
                one = (one,) if isinstance(one, str) else one
                at = self.find(self.text(*one), tight=one[0].startswith(PREVIEW))
                if at:
                    break
            if at:
                boxes += [(one[0],) + p for p in at]
                self.seen.add(one[0])
            else:
                lost.append(self.text(*one))
        for names in notes:
            got = self.note(b" ".join(self.text(*((n,) if isinstance(n, str) else n)) for n in names))
            if got:
                boxes += [(names[0] if isinstance(names[0], str) else names[0][0],) + p for p in got]
                self.seen.update(n if isinstance(n, str) else n[0] for n in names)
            else:
                lost.append("note " + str(names))
        over = [(a[0], b[0]) for i, a in enumerate(boxes) for b in boxes[i + 1:]
                if a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and abs(a[2] - b[2]) < (8 if a[0].startswith(PREVIEW) and b[0].startswith(PREVIEW) else 9)
                and not (a[2] == b[2] and (a[1] >= b[1] and a[1] + a[3] <= b[1] + b[3]
                                           or b[1] >= a[1] and b[1] + b[3] <= a[1] + a[3]))]
        low = [b[0] for b in boxes if b[2] <= LINE_Y <= b[2] + 8]     # (on the line over OK ...)
        self.check("%s %s: its %d texts as drawn here" % (self.lang, screen, len(texts) + len(notes)),
                   (lost, over, low), ([], [], []))

    # --- the run
    def start(self):
        v = self.v
        self.settle(14)
        if self.lang != "en":                           # the desktop started again in it
            packs.use(v, self.lang)    # (as menus.py)
            app = bytes(v.mem_get(0x849B, 0x849C))
            sub, ovl = KEY_STUB + 16, self.kern["OvlCall"]
            v.mem_set(KEY_STUB, bytes([0xA9, app[0], 0x8D, 0x9B, 0x84, 0xA9, app[1], 0x8D, 0x9C, 0x84,
                                       0x20, sub & 0xFF, sub >> 8, 0x4C, ENTER_DESKTOP & 0xFF, ENTER_DESKTOP >> 8,
                                       0x20, ovl & 0xFF, ovl >> 8, 170, 3]))
            v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
            self.settle(12)
        self.call(self.k["Settings"], t=8)

    def run(self):
        frame = ["SET_G_LOOK", "SET_G_SYSTEM", "SET_G_STORAGE", "SET_G_PRINTING", "SET_G_PROGRAMS", "SET_TITLE",
                 "SET_OK", "SET_CANCEL", "SET_SAVE"]
        self.start()
        tap, view, press = self.tap, self.view, self.press
        # Look
        self.goto(1)
        view("desktop", frame + rest("TAB_LOOK_") + rest("DSK_"))
        for n in "ICONS ONE_LINE OFF TWO_PANES SIZE SKIP AT_ONCE BY_TYPE".split():
            # (off: the clock's; the toolbar has one too)
            tap("DSK_" + n, t=1, **({"area": (83, 60, 320, 80)} if n == "OFF" else {}))
        view("desktop-set", rest("DSK_"))
        self.goto(6)
        for n, colour in enumerate(COLOURS):
            self.look()
            if n in (0, 1):
                view("pointer%s" % "-set"[:4 * n], rest("PTR_"))
                tap("PTR_CROSS", t=1) if n == 0 else None
            now = [c for c in COLOURS if self.find(self.text("COLOUR_" + c), (83, 76, 320, 100))]
            self.seen.update("COLOUR_" + c for c in now)
            if not now:
                self.check("%s pointer: a colour's name" % self.lang, now, "one")
            tap("+", area=(180, 76, 300, 100), t=1)
        self.theme()
        # System
        self.goto(2)
        spg = "SPG_DEF_ASK SPG_DEF_KEPT SPG_DEF_OLD SPG_DEF_DONE SPG_DEF_NO_OLD SPG_PICK_DRIVE SPG_STEP_IS"
        view("system", rest("TAB_SYS_") + rest("SPG_", spg) + ["SET_NOT_HERE"])
        self.poke("noTurbo", 0)                         # (the stepper, as on an Ultimate 64)
        press(157, 51)
        view("system-set", [("SPG_STEP_IS", "14", "40", "48"), "SPG_STEP"])
        tap("SPG_5MIN")
        tap("SPG_ADD", t=5)
        view("system-pick", ["SPG_SLOW", ("SPG_PICK_DRIVE", "A")])
        press(*PICK_CANCEL, t=2)
        self.goto(2)
        tap("SPG_DEFAULTS", t=3)
        view("system-defaults", ["SPG_DEF_ASK", "SPG_DEF_KEPT", "SPG_DEF_OLD"])
        press(*LEFT, t=4)
        view("system-defaults-no", ["SPG_DEF_NO_OLD"])
        press(*RIGHT)
        self.goto(7)
        view("start", rest("STA_", "STA_OPEN STA_CANCEL STA_CHOOSE"))
        # (the click areas of the buttons right of a wide "add" are moved
        # once, not at every click; the drawing alone does not show it)
        areas = lambda: [self.areas(n) for n in ("STA_REMOVE", "STA_UP", "STA_DOWN")]
        first = areas()
        for _ in range(3):
            tap("usb1")
        self.check("%s start: the buttons' click areas after three clicks" % self.lang, areas(), first)
        self.check("%s start: the areas lie on the words" % self.lang,
                   [bool(self.find(self.text(n), (x, 150, x + w, 176)))
                    for n, (x, w) in zip(("STA_REMOVE", "STA_UP", "STA_DOWN"), first)], [True] * 3)
        tap("STA_ADD", t=4)
        view("start-add", ["STA_CHOOSE", "STA_OPEN", "STA_CANCEL"])
        tap("STA_CANCEL")
        self.time()
        self.goto(11)
        view("language", rest("LANG_", "LANG_NOTE LANG_NOTE2 LANG_FRESH_1 LANG_FRESH_2 LANG_FRESH_BAD"), [("LANG_NOTE", "LANG_NOTE2")])
        tap("English", area=(83, 16, 320, 44))          # GeoUltra's own: the others follow it
        tap("Deutsch", area=(83, 44, 320, 176))
        self.check("%s language: programs, dates and numbers follow, 24 hours" % self.lang,
                   list(self.v.mem_get(self.s["sel"], self.s["sel"] + 4)), [1, 1, 1, 0, 1])
        self.check("%s language: asked for a fresh start later" % self.lang, self.v.mem_get(self.s["langNew"], self.s["langNew"])[0], 0x81)
        self.look()
        tap("Deutsch", area=(83, 16, 320, 44))
        tap("English", area=(83, 44, 320, 176))
        self.check("%s language: back, and they too" % self.lang,
                   list(self.v.mem_get(self.s["sel"], self.s["sel"] + 4)), [0, 0, 0, 0, 0])
        self.call(self.s["FreshAsk"], t=4)
        view("language-fresh", ["LANG_FRESH_1", "LANG_FRESH_2", "FRESH_2"])
        press(*RIGHT, t=4)                              # (no)
        for shown, choose in (("English", "Deutsch"), ("12.11.1986", "1986-11-12")):
            self.look()
            at = self.find(self.text(shown), (83, 16, 320, 176))
            below = (83, at[0][1] + 10 if at else 16, 320, 176)     # (the opened list:
            tap(shown)                                  # a field above may say the same)
            view("language-" + choose.strip("LANG_").lower()[:7], [choose])
            tap(choose, area=below)
        tap("LANG_12", t=1)
        new, was = self.s["langNew"], bytes(self.v.mem_get(0xC0EE, 0xC0F0))     # guDates, guDecimal, guHours
        self.check("%s language: another language and other formats, not saved yet" % self.lang,
                   self.v.mem_get(new, new)[0], 0x81)
        self.poke("langNew", 0x80)                      # (as with other formats only)
        self.call(self.s["FreshAsk"], t=2)
        self.check("%s language: saved formats in use at once, nothing asked" % self.lang,
                   (list(self.v.mem_get(0xC0EE, 0xC0F0)), self.v.mem_get(new, new)[0],
                    self.v.mem_get(self.s["page"], self.s["page"])[0]), ([2, ord(","), 0x80], 0, 11))
        self.v.mem_set(0xC0EE, was)
        self.poke("langNew", 0x81)
        # Storage
        self.goto(12)
        view("tasks", rest("TAB_STOR_") + rest("TSK_", "TSK_NOTE_OWN TSK_NOTE_OWN2 TSK_NOTE_OWN3 TSK_NOTE_START")
             + [("REU_KB", "512"), ("REU_MB", "2")], [("TSK_NOTE_OWN", "TSK_NOTE_OWN2", "TSK_NOTE_OWN3"), ("TSK_NOTE_START",)])
        self.look()
        for i, (x, y, _) in enumerate(self.find(b"+", (160, 16, 320, 100))):
            press(x + 2, y + 5) if i != 1 else None
        self.goto(5)
        drives = [("REU_DRIVES", "%d%s%d" % (a, c, b)) for c in ".," for a in range(12) for b in range(10)]
        view("reu", rest("REU_", "REU_DRIVES REU_KB REU_MB REU_DRIVE")
             + [drives, ("REU_MB", "6"), ("REU_MB", "1"), ("REU_DRIVE", "A"), ("REU_DRIVE", "D")])
        self.look()
        for x, y, _ in self.find(b"-", (130, 145, 280, 176)):
            press(x + 2, y + 5)
        self.drives()
        # Printing
        self.goto(8)
        view("printing", ["TAB_PRINT"] + rest("PRN_", "PRN_NOTE_IEC PRN_NOTE_IEC2 PRN_NOTE_FILES PRN_NOTE_START PRN_IN_USE")
             + [("PRN_IN_USE", "GU Epson FX-80")],
             [("PRN_NOTE_IEC", "PRN_NOTE_IEC2"), ("PRN_NOTE_FILES",), ("PRN_NOTE_START",)])
        for n in ("MPS", "PRN_FAST", "PRN_SYSTEM_ONLY", "Letter", "PRN_C64"):
            # (the paper's "Letter", not the one of the printer "PDF Letter")
            tap(n, area=(190, 64, 320, 84) if n == "Letter" else (83, 16, 320, 176), t=1)
        # Programs
        self.goto(10)
        notes = "CMP_NOTE_START CMP_NOTE_BYPASS CMP_NOTE_BYPASS2 CMP_NOTE_INSTALL"
        dialogues = "CMP_DISCLAIMER CMP_DISCLAIMER2 CMP_DISCLAIMER3 CMP_INST_FOR CMP_INST_FOR2 CMP_INST_AFTER CMP_INST_MANUAL"
        view("compat", rest("TAB_PROG_") + rest("CMP_", notes + " " + dialogues),
             [("CMP_NOTE_START",), ("CMP_NOTE_BYPASS", "CMP_NOTE_BYPASS2"), ("CMP_NOTE_INSTALL",)])
        tap("CMP_ALL", area=(280, 40, 320, 66))        # (not the "all" of "small images")
        for row, screen, text in ((0, None, None), (2, "bypass", [("CMP_DISCLAIMER", "CMP_DISCLAIMER2", "CMP_DISCLAIMER3")]),
                                  (3, "install", [("CMP_INST_FOR", "CMP_INST_FOR2"), ("CMP_INST_AFTER",), ("CMP_INST_MANUAL",)])):
            tap("CMP_ON" if row else "CMP_OFF", area=(126, 24 + 20 * row, 320, 42 + 20 * row), t=3)  # (not in the label: "Anno")
            if screen:
                view("compat-" + screen, [], text)
                press(*RIGHT)
        self.goto(13)
        view("boxes", rest("BOX_", "BOX_NOTE_SIZE BOX_NOTE_SIZE2 BOX_NOTE_ORDER"),
             [("BOX_NOTE_SIZE", "BOX_NOTE_SIZE2"), ("BOX_NOTE_ORDER",)])
        tap("BOX_5")
        tap("BOX_AS_DISK")
        self.serials()
        self.end()

    def theme(self):
        """The Theme page: its parts, styles, icon types, dialogues."""
        tap, view, press = self.tap, self.view, self.press
        small = rest("THM_PREV_")
        self.goto(0)
        for i, part in enumerate(KIND):
            low = ["THM_RGB", "THM_COLOUR", "THM_NONE", "SET_NOT_HERE"] if part == "THM_P_PALETTE" else ["THM_STYLE", "THM_INK"]
            low += ["THM_TYPE", "THM_NONE"] if part == "THM_P_BYTYPE" else [] if i == 16 else ["THM_PAPER"]
            styles = ["THM_" + n for n in STYLE.get(part, "").split()]
            view("theme-%02d" % i, ["THM_THEME", "THM_PART_L", "THM_USE", "THM_COPY", "THM_PALETTE", "THM_DELETE", part]
                 + small + low + styles + (TYPES[:1] if part == "THM_P_BYTYPE" else []))
            if styles:                                  # the last style, and a colour
                tap(styles[-1], area=(116, 54, 320, 84), t=1)
            if part == "THM_P_BYTYPE":
                for t in TYPES[1:]:
                    press(*TYPE_UP, t=1)
                    view("theme-type%d" % TYPES.index(t), [t])
            if i < 16:
                press(*PART_UP, t=1)
        self.want_theme = self.ini(theme=True)
        tap("THM_COPY", t=3)
        view("theme-copy", ["THM_NEW_NAME"])
        self.g.queue("Mine\r", settle=3)
        press(243, 32, t=3)                             # [+]: another theme: save this one?
        view("theme-save", ["THM_SAVE_ASK"])
        press(*RIGHT, t=3)                              # (no)
        self.poke("noFile", 0)                          # (as with an Ultimate)
        tap("THM_DELETE", t=3)
        self.look()
        first = "ask" if self.find(self.text("THM_DEL_ASK", "Mine")) else "used"
        for which in (first, "used" if first == "ask" else "ask"):
            if which == "ask":
                view("theme-delete", [[("THM_DEL_ASK", "Mine"), ("THM_DEL_ASK", "GeoUltra")], "THM_DEL_ASK2"])
            else:
                view("theme-used", ["THM_IN_USE", "THM_IN_USE2"])
            press(*(RIGHT if which == "ask" else LEFT), t=3)  # (no; ok)
            if which == first:
                press(243, 32, t=3)
                tap("THM_DELETE", t=3)
        self.poke("noFile", 1)
        self.look()
        if not self.find(b"Mine"):
            press(243, 32, t=3)

    def time(self):
        """The Time page and its dialogues."""
        tap, view, press = self.tap, self.view, self.press
        self.goto(3)
        view("time", ["TIM_SERVER", "TIM_CLOCK", "TIM_ZONE", "TIM_SUMMER", "TIM_DATE", "TIM_EU", "TIM_OFF", "TIM_NOW", "TIM_SET",
                      "TIM_NONE"])
        tap("TIM_NONE")
        view("time-list", ["TIM_CUSTOM"])
        tap("TIM_CUSTOM", t=3)
        view("time-server", ["TIM_SERVER_ASK", "TIM_SERVER_HINT"])
        self.g.queue("pool.ntp.org\r", settle=3)
        tap("TIM_NOW", t=6)
        view("time-now", ["TIM_NO_TIME"])
        press(*LEFT, t=3)
        view("time-served", ["TIM_FROM_SERVER"])
        tap("TIM_SET", t=3)
        view("time-date", ["TIM_DATE_ASK", "TIM_DATE_HINT"])
        self.g.keys([29] * 20, settle=0.1)
        self.g.keys("2026-13-01 10:00\r", settle=0.3)
        self.settle(3)
        view("time-bad", ["TIM_BAD_DATE"])
        press(*LEFT, t=3)
        self.look()
        if self.find(self.text("TIM_DATE_ASK")):        # (asked again)
            press(*RIGHT, t=3)                          # (cancel)
        tap("TIM_SET", t=3)
        self.g.keys([29] * 20, settle=0.1)
        self.g.keys("2026-12-01 10:00\r", settle=0.3)
        self.settle(3)
        view("time-off", ["TIM_OFF_ASK", "TIM_OFF_NOTE"])
        press(*RIGHT, t=3)                              # (no: the server stays)
        tap("TIM_EU")

    def drives(self):
        """The Drives page; its texts for a mounted DNP drawn by its own
        routines (VICE has no Ultimate)."""
        tap, view, press = self.tap, self.view, self.press
        self.goto(4)
        view("drives", ["DRV_EMPTY", "DRV_CHOOSE", "DRV_NEW"])
        for flags, name in ((0x00, "DRV_LONG_ON"), (0xFF, "DRV_LONG_OFF")):
            self.goto(4)
            for d in range(4):
                self.poke("want", 40, 40, 40, 40)
                self.v.mem_set(self.drv("drv"), bytes([d]))
                self.v.mem_set(self.drv("dType"), b"\x04")
                self.v.mem_set(self.drv("dFlags"), bytes([flags]))
                self.call(self.drv("RowDraw"), t=1)
            view("drives-" + name.lower()[4:], [name, "DRV_NONE", "DRV_TRACKS", "DRV_RESIZE", "DRV_CHOOSE"])
        self.v.mem_set(self.drv("drv"), b"\x01")
        self.call(self.drv("Unmount"))
        view("drives-unmount", [], [(("DRV_UNMOUNT", "B"), "DRV_UNMOUNT2")])
        press(*RIGHT, t=3)                              # (no)
        self.call(self.drv("Error"), x=0x4B)
        view("drives-error", [("DRV_E_NUMBER", "4B")])
        press(*RIGHT, t=3)
        self.goto(4)
        tap("DRV_CHOOSE", t=4)
        view("drives-choose", [("DRV_CHOOSE_FOR", "A"), "DRV_OPEN", "DRV_CANCEL"])
        tap("DRV_CANCEL", t=3)
        tap("DRV_NEW", t=3)
        view("drives-new", ["DRV_NEW_TITLE", "DRV_TYPE", "DRV_NAME", "DRV_IN", "DRV_FOLDER", "DRV_MAKE", "DRV_CANCEL"])
        for _ in range(4):
            self.look()
            if self.find(self.text("DRV_DNP")):
                break
            tap("+", area=(200, 20, 320, 60), t=1)
        view("drives-new-dnp", ["DRV_DNP", "DRV_TRACKS"])
        tap("DRV_MAKE", t=3)
        view("drives-name", ["DRV_NAME_ASK"])
        self.g.queue("Neu\r", settle=3)
        tap("DRV_FOLDER", t=4)
        view("drives-folder", ["DRV_PICK", "DRV_HERE", "DRV_CANCEL"])
        tap("DRV_CANCEL", t=3)
        self.look()
        if self.find(self.text("DRV_CANCEL")):
            tap("DRV_CANCEL", t=3)

    def drv(self, name):
        """A label of the Drives page (pdrives.s: its place in settings.bin.7
        by its neighbours in the label file; other pages have some too)."""
        got = [int(line.split()[1], 16) for line in open(os.path.join(ROOT, "build", "settings", "settings.lbl"))
               if line.split()[2] == "." + name]
        near = self.s["want"]
        return min(got, key=lambda a: abs(a - near)) if name.startswith("d") else got[0]

    def serials(self):
        """The Serials page and its questions."""
        tap, view, press = self.tap, self.view, self.press
        self.goto(9)
        asks = "SER_ASK_OWN SER_ASK_CLASS SER_ASK_ITS SER_ASK_DISK SER_NO_BOOT SER_NO_BOOT2 SER_IN_USE"
        view("serials", rest("SER_", asks) + [[("SER_IN_USE", n) for n in ("58B5", "4755")]])
        tap("SER_FIXED", t=3)
        view("serials-own", ["SER_ASK_OWN"])
        self.g.queue("12ab\r", settle=3)
        tap("SER_ADD", t=3)
        view("serials-class", ["SER_ASK_CLASS"])
        self.g.queue("geoWrite\r", settle=3)
        view("serials-its", ["SER_ASK_ITS"])
        self.g.queue("4321\r", settle=3)
        tap("SER_DISK", t=12, lowest=True)      # (Polish: "z dysku" in "z dysku start." too)
        view("serials-disk", [("SER_ASK_DISK", "58B5", "A")])
        self.g.queue("geoCalc\r", settle=3)
        # as when the desktop starts Settings for a program that refused its
        # number: its class in dataFileName
        self.v.mem_set(DATA_FILE_NAME, b"geoFile".ljust(13, b"\0"))
        self.call(self.s["SerFor"], t=4)
        view("serials-for", ["SER_ASK_ITS"])
        press(*RIGHT, t=3)                              # (cancel)

    def end(self):
        """The two texts written; leaving; the errors of a write."""
        view, press = self.view, self.press
        ini = re.sub(rb"adjust=-?\d+\r\n", b"", self.ini())     # (the clock against VICE's)
        name = os.path.join(ROOT, "build", "harness", "gush", "set-%s" % self.lang)
        open(name + ".ini", "wb").write(ini)
        open(name + "-theme.ini", "wb").write(self.want_theme)
        self.check("%s: SETTINGS.INI's text, the same in every language" % self.lang, ini, WANT_INI)
        self.check("%s: the theme file's text, the same in every language" % self.lang, self.want_theme, WANT_THEME)
        press(271, 185, t=3)                            # Save: the shown theme is not the one in use
        view("use-theme", [[("THM_USE_ASK", "Mine"), ("THM_USE_ASK", "GeoUltra")], "THM_USE_ASK2"])
        press(*RIGHT, t=4)                              # (no)
        press(*RIGHT, t=4)                              # (the language changed: reboot fresh now? no)
        self.poke("dirty", 1)
        press(230, 185, t=3)                            # Cancel
        view("leave", ["SET_LEAVE"])
        press(*RIGHT, t=3)                              # (no)
        self.call(self.s["NoRoom"], t=3)
        view("full", ["SET_INI_FULL"])
        press(*LEFT, t=3)
        self.poke("noFile", 0)
        self.call(self.s["Write"], t=3)
        self.look()
        code = [h for h in range(256) if self.find(self.text("SET_NOT_SAVED", "%02X" % h))]
        view("not-saved", [("SET_NOT_SAVED", "%02X" % code[0] if code else "??")])
        self.check("%s: every text seen but those that need an Ultimate" % self.lang,
                   sorted(set(NAMES) - self.seen - UNSEEN), [])


def test(lang):
    s = Screens(lang)
    try:
        s.run()
    finally:
        s.g.stop()
    return s.g.ok


if __name__ == "__main__":
    ok = [test(lang) for lang in (sys.argv[1:] or ["en", "de"])]
    sys.exit(0 if all(ok) else 1)
