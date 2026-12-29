#!/usr/bin/env python3
"""GeoUltra's texts to tables for the REU (docs/design/LOCALISATION.md).

Usage: mktexts.py inc lang/texts.txt OUT.inc
       mktexts.py table lang/texts.txt en|FILE.po VERSION OUT.bin [128]
       mktexts.py pack lang/texts.txt FILE.po VERSION OUT.gul [128]
       mktexts.py pot lang/texts.txt OUT.pot
       mktexts.py strip lang/companion-de.po OUT.pot (the Companion's template)
       mktexts.py check lang/texts.txt FILE.po

inc: the numbers as constants (T_NAME). table: a language's table, the same
for the cartridge and for a pack on the stick; 128: for the C128, whose home
folder is GEOULTRA128. pack: a language's file for the stick (lang/ in the home
folder; mount.s module 172 loads it): its table with the parts the cartridge
has for German only, in whole pages. pot: the template for a new
language. check: what a translation lacks or has too many.

A table (one REU bank at most; all numbers low byte first):
  $0000  "GUTX", then the layout's number (1)
  $0005  the language ("de"), 8 bytes, zeros after it
  $000D  GeoUltra's version it was made for, 3 bytes
  $0010  its length, the sum of its bytes from $0020 on (words)
  $0014  the system font with the language's letters (codes 129 and up,
         tools/fonts/letters.py): offset, length; offset 0: none needed
  $0018  the same for programs' German character set (charset=de)
  $001C  the six system icons with this language's words (mkicons.py), laid
         out as the kernal's from SysIconOK on: offset, length; offset 0: the
         kernal's own, English
  $0020  2048 words: per number the text's offset, 0: not there. Number 0 is
         no text: its word is a pack's own parts' offset (PACK_*), else 0
  $1020  the texts, each with a zero at its end
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools", "fonts"), os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev")]
import letters  # noqa: E402
import gush6  # noqa: E402
import mkicons  # noqa: E402
import mkfont  # noqa: E402
import system9  # noqa: E402

PIC_ROOM = 112                  # a PIC_ button's bytes in a program, the zero after them included
NUMBERS, INDEX, TEXTS, LAYOUT = 2048, 0x20, 0x1020, 1
PACK_FONT = 0x500               # a pack's fonts for the C128, one this far after the other (font128.s)
BASE = 0xD800                                           # (gettext.s: a number as an address)
RIGHT = 9                                               # {right}: the rest right-aligned (a menu's
                                                        # key); GEOS's FORWARDSPACE, which draws nothing
LANGUAGE = ""                                           # the letters of the language in use
CODES = {"bold": 24, "plain": 27, "cr": 13, "right": RIGHT, "cbm": 128}     # (GEOS: BOLDON,
                                                        # PLAINTEXT; 128: the C= sign)
TOGETHER = {"MENU_": 97,         # texts side by side, by their names' start: their
                                # pixels together (the menu bar: to x 157; the
                                # print progress and the date are right of it;
                                # Settings' tabs: 234 a group, 12 of them a
                                # tab's edges, settings.s DrawTabs)
            "TAB_LOOK_": 198, "TAB_SYS_": 186, "TAB_STOR_": 198, "TAB_PRINT": 222, "TAB_PROG_": 198}


CONSOLE = "SH_"                  # gush's texts, by their names' start: their width
                                # is in the console's columns (one width a letter),
                                # and gush fetches each into DRAWN bytes
DRAWN, FILLED = 64, 48          # a text's bytes with its zero: PutString's buffer
                                # (gettext.s), the desktop's textBuf (errors.s)


def fail(text):
    sys.exit("mktexts: " + text)


def source(path):
    out, seen = [], set()
    for n, line in enumerate(open(path, encoding="utf-8"), 1):
        if not line.strip() or line.startswith("#"):
            continue
        m = re.match(r'(\d+)\s+([A-Z0-9_]+)\s+(\d+|-)\s+"(.*)"\s*;\s*(\S.*)$', line)
        if not m:
            fail("%s:%d: not number NAME width \"text\" ; where" % (path, n))
        num = int(m[1])
        if not 0 < num < NUMBERS or num in seen or m[2] in seen:
            fail("%s:%d: number or name used twice, or out of range" % (path, n))
        seen.update((num, m[2]))
        out.append((num, m[2], None if m[3] == "-" else int(m[3]), m[4], m[5].strip()))
    return out


def po(path):
    """{(name, English): translation}; fuzzy entries left out."""
    out, entry, key, fuzzy = {}, {}, None, False

    def done():
        if entry.get("msgid") and entry.get("msgstr") and not fuzzy:
            out[entry.get("msgctxt", ""), entry["msgid"]] = entry["msgstr"]
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if not line:
            done()
            entry, key, fuzzy = {}, None, False
        elif line.startswith("#"):
            fuzzy = fuzzy or line.startswith("#,") and "fuzzy" in line
        else:
            m = re.match(r'(?:(msgctxt|msgid|msgstr)\s+)?"(.*)"$', line)
            if not m or not (m[1] or key):
                fail("%s: %s" % (path, line))
            key = m[1] or key
            entry[key] = entry.get(key, "") + re.sub(r'\\(.)', lambda c: "\n" if c[1] == "n" else c[1], m[2])
    done()
    return out


def code(letter, where):
    """A letter's code: its place in its language's list (letters.py)."""
    if letter not in LANGUAGE:
        fail("%s: %r is not in this language's letters (tools/fonts/letters.py)" % (where, letter))
    return letters.FIRST + LANGUAGE.index(letter)


def language(path):
    """The language of a PO file's name ("en": the English texts), its letters in use."""
    global LANGUAGE
    name = os.path.splitext(os.path.basename(path))[0]
    if name not in letters.LETTERS:
        fail("%s: no letters for %r in tools/fonts/letters.py" % (path, name))
    LANGUAGE = letters.LETTERS[name]
    return name


def encode(text, where):
    out = bytearray()
    for part in re.split(r"(\{\w+\})", text):
        if re.fullmatch(r"\{\w+\}", part):
            if part[1:-1] not in CODES:
                fail("%s: %s is no control code" % (where, part))
            out.append(CODES[part[1:-1]])
            continue
        for c in part:
            if c in letters.SHAPES:
                out.append(code(c, where))
            elif 32 <= ord(c) < 127:
                out.append(ord(c))
            else:
                fail("%s: the system font has no %r" % (where, c))
    return bytes(out)


def width(text):
    """Pixels in the system font, bold a pixel more a letter; %1: two digits,
    %%: a percent sign."""
    total, bold = 0, 0
    for part in re.split(r"(\{\w+\}|%[\d%])", text):
        if part.startswith("{"):
            bold = {"{bold}": 1, "{plain}": 0}.get(part, bold)
            total += {"{cbm}": system9.WIDTHS[96] + bold, "{right}": 6}.get(part, 0)
        else:
            part = "%" if part == "%%" else "DD" if re.fullmatch(r"%\d", part) else part
            total += sum((letters.SHAPES[c][0] if c in letters.SHAPES else system9.WIDTHS[ord(c) - 32]) + bold for c in part)
    return total


def columns(text):
    """A console text's columns, %1 counted as two."""
    return len(re.sub(r"%\d", "DD", text))


def translated(texts, path):
    """texts in the language of path; (list, problems)."""
    language(path)
    if path == "en":
        return [(num, name, room, text) for num, name, room, text, _ in texts], []
    table, out, bad = po(path), [], []
    for num, name, room, text, _ in texts:
        got = table.pop((name, text), None)
        if got is None:
            bad.append("%s: not translated" % name)
            continue
        if sorted(re.findall(r"%\d|\{\w+\}", got)) != sorted(re.findall(r"%\d|\{\w+\}", text)):
            fail("%s %s: its %%1 or {codes} differ from the English text's" % (path, name))
        out.append((num, name, room, got))
    bad += ["%s: %r is no text any more" % key for key in table]
    return out, bad


def fits(texts, path):
    wide = ["%s: %d pixels, room for %d: %s" % (name, width(text), room, text)
            for _, name, room, text in texts if room and not name.startswith(CONSOLE) and width(text) > room]
    wide += ["%s: %d columns, room for %d: %s" % (name, columns(text), room, text)
             for _, name, room, text in texts if room and name.startswith(CONSOLE) and columns(text) > room]
    for _, name, _, text in texts:                      # the buffers they are fetched into
        room = FILLED if "%" in text and not name.startswith(CONSOLE) else DRAWN
        if len(encode(text, name)) >= room:
            wide.append("%s: %d bytes, room for %d: %s" % (name, len(encode(text, name)), room - 1, text))
    for start, room in TOGETHER.items():
        got = [text for _, name, _, text in texts if name.startswith(start)]
        if sum(map(width, got)) > room:
            wide.append("%s*: %d pixels, room for %d: %s" % (start, sum(map(width, got)), room, " ".join(got)))
    if wide:
        fail("%s, too wide:\n  " % path + "\n  ".join(wide))


def fonts(language):
    """The system font with the language's letters, for English and for
    German programs (none for a language without letters)."""
    if not letters.LETTERS.get(language):               # (a made-up one in a test, too)
        return []
    out = [mkfont.build(letters.WithLetters(base, language)) for base in (letters.EN, letters.DE)]
    if max(map(len, out)) > letters.FONT_ROOM:
        fail("%s: its font takes %d bytes, room for %d" % (language, max(map(len, out)), letters.FONT_ROOM))
    return out


def buttons(texts, language):
    """The kernal's system icons with this language's words, each in the
    English one's place (SysIconOK on)."""
    words = {name[4:]: text for _, name, _, text in texts if name.startswith("BTN_")}
    if language == "en" or not words:
        return b""
    slots, mkicons.font = mkicons.slots(), letters.WithLetters(letters.EN, language)
    out = b""
    for (name, english), room in zip(mkicons.LABELS, slots):
        data = bytes(mkicons.compact(mkicons.icon(encode(words.get(name, english), "BTN_" + name).decode("latin-1"))))
        if len(data) > room:
            fail("%s BTN_%s: its picture takes %d bytes, room for %d" % (language, name, len(data), room))
        out += data.ljust(room, b"\0")
    return out


def picture(name, width, text, language):
    """A PIC_ text's bytes: the button with the word on it (mkicons.py)."""
    mkicons.font = letters.WithLetters(letters.EN, language)
    data = bytes(mkicons.compact(mkicons.icon(encode(text, name).decode("latin-1"), width)))
    if len(data) >= PIC_ROOM:
        fail("%s %s: its picture takes %d bytes, room for %d" % (language, name, len(data), PIC_ROOM - 1))
    return data


def parts(language, c128):
    """A pack's own parts (index word 0; src/inc/packs.inc PACK_*), their offsets from
    where they start: the number of letters; the offsets of gush's letters in
    6 and in 8 pixels; the C128's four system fonts (font128.s), or 0."""
    small, large = gush6.letter_bytes(language), gush6.letter_bytes(language, True) if c128 else b""
    sizes, data = [7, 7 + len(small)], small + large
    four = b""
    if c128:
        import mkfonts128
        for wide in ("", "w"):
            for charset in (0, 1):
                font = mkfonts128.font(wide, language, charset)
                if len(font) > PACK_FONT:
                    fail("%s: a font of %d bytes for the C128, room for %d" % (language, len(font), PACK_FONT))
                four += font.ljust(PACK_FONT, b"\0")
    return len(letters.LETTERS[language]), sizes[0], sizes[1] if c128 else 0, 7 + len(data) if c128 else 0, data + four


def table(texts, language, version, pack=None):
    """The language's table; PACK (None, False, True): the file of a pack for
    the C64 (False) or the C128."""
    index, body, at = bytearray(2 * NUMBERS), bytearray(), {}
    for num, name, room, text in texts:
        data = (picture(name, room, text, language) if name.startswith("PIC_") else encode(text, name)) + b"\0"
        if data not in at:                              # (the same bytes once)
            at[data] = TEXTS + len(body)
            body += data
        index[2 * num:2 * num + 2] = at[data].to_bytes(2, "little")
    places = b""
    for part in (fonts(language) or [b"", b""]) + [buttons(texts, language)]:
        places += (TEXTS + len(body) if part else 0).to_bytes(2, "little") + len(part).to_bytes(2, "little")
        body += part
    if pack is not None:
        at = TEXTS + len(body)
        count, small, large, four, data = parts(language, pack)
        index[0:2] = at.to_bytes(2, "little")
        body += bytes([count]) + b"".join((at + o if o else 0).to_bytes(2, "little") for o in (small, large, four)) + data
        body += bytes(-(TEXTS + len(body)) % 256)       # (whole pages: the loader's sum)
    size = TEXTS + len(body)
    if size > 0xFFFF:
        fail("%s: %d bytes, more than a bank" % (language, size))
    head = b"GUTX" + bytes([LAYOUT]) + language.encode().ljust(8, b"\0")
    head += bytes(int(v) for v in version.split(".")) + size.to_bytes(2, "little")
    head += (sum(index + body) & 0xFFFF).to_bytes(2, "little") + places
    return head.ljust(INDEX, b"\0") + index + body


def strip(po, out):
    """OUT: the PO file PO without its translations, as a template."""
    text = open(po, encoding="utf-8").read()
    entries = [e for e in re.split(r"\n\s*\n", text.strip()) if 'msgid ""\nmsgstr' not in e]
    ids = [re.search(r"^msgid .*(?:\n\".*)*", e, re.M).group(0) for e in entries]
    for i in sorted({i for i in ids if ids.count(i) > 1}):
        fail("%s: twice: %s" % (po, i))                 # (gettext tools and Weblate refuse it)
    with open(out, "w", encoding="utf-8") as f:
        f.write('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n'
                '"Plural-Forms: nplurals=INTEGER; plural=EXPRESSION;\\n"\n')
        for e in entries:
            e = re.sub(r'^(msgstr(?:\[\d\])?) ".*"(?:\n".*")*', r'\1 ""', e, flags=re.M)
            f.write("\n" + e + "\n")


def main(argv):
    if len(argv) == 4 and argv[1] == "strip":
        return strip(argv[2], argv[3])
    if len(argv) < 4:
        sys.exit(__doc__)
    what, texts = argv[1], source(argv[2])
    if what == "inc":
        with open(argv[3], "w") as f:
            f.write("; Generated by tools/dev/mktexts.py from lang/texts.txt\n")
            f.write("PIC_ROOM = %d\n" % PIC_ROOM)
            f.write("TX_BASE = $%04X          ; TX_BASE + T_NAME: a text as an address (PutString)\n" % BASE)
            f.write("TX_RIGHT = %d\n" % RIGHT)
            f.writelines("T_%-20s = %d\n" % (name, num) for num, name, _, _, _ in texts)
    elif what in ("table", "pack") and len(argv) in (6, 7):
        got, bad = translated(texts, argv[3])
        if argv[6:] == ["128"]:
            got = [(num, name, room, re.sub(r"\bGEOULTRA\b", "GEOULTRA128", text)) for num, name, room, text in got]
        fits(got, argv[3])
        name = language(argv[3])
        data = table(got, name, argv[4], argv[6:] == ["128"] if what == "pack" else None)
        open(argv[5], "wb").write(data)
        print("texts %s: %d of %d, %d bytes" % (name, len(got), len(texts), len(data)))
        for line in bad:
            print("  " + line)
    elif what == "pot":
        with open(argv[3], "w", encoding="utf-8") as f:
            f.write('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n')
            for _, name, room, text, where in texts:
                f.write('\n#. %s%s\nmsgctxt "%s"\nmsgid "%s"\nmsgstr ""\n'
                        % (where, "; at most %d pixels" % room if room else "", name, text))
    elif what == "check":
        got, bad = translated(texts, argv[3])
        fits(got, argv[3])
        print("\n".join(bad) or "complete")
        sys.exit(1 if bad else 0)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
