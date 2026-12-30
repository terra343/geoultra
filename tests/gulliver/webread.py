"""src/gulliver/read.s in Python: HTML as text and codes for GUlliver's layout, and
the links' addresses. The measure for the 6510's (read.py compares), so it has the
same small rules and limits, not a browser's."""
import re

END, BREAK, PARA, HEAD, HEADEND, BOLD, BOLDEND, ITALIC, ITALICEND, RULE, ITEM, PRE, PREEND, LINK, LINKEND = range(15)
URL_MAX, TITLE_MAX, NAME_MAX = 254, 63, 10

BLOCKS = "p tr div dl dt dd table center form blockquote address".split()
STYLES = {"b": BOLD, "strong": BOLD, "th": BOLD, "i": ITALIC, "em": ITALIC, "cite": ITALIC}
ENTITIES = {"amp": 38, "lt": 60, "gt": 62, "quot": 34, "apos": 39, "nbsp": 0xA0, "copy": 0xA9, "reg": 0xAE,
            "laquo": 0xAB, "raquo": 0xBB, "middot": 0xB7, "deg": 0xB0, "pound": 0xA3, "euro": 0x20AC,
            "hellip": 0x2026, "mdash": 0x2014, "ndash": 0x2013, "lsquo": 0x2018, "rsquo": 0x2019, "ldquo": 0x201C,
            "rdquo": 0x201D, "bull": 0x2022, "auml": 0xE4, "ouml": 0xF6, "uuml": 0xFC, "Auml": 0xC4, "Ouml": 0xD6,
            "Uuml": 0xDC, "szlig": 0xDF, "eacute": 0xE9, "egrave": 0xE8, "agrave": 0xE0, "ccedil": 0xE7}
FAR = {0x2013: "-", 0x2014: "-", 0x2010: "-", 0x2011: "-", 0x2212: "-", 0x2018: "'", 0x2019: "'", 0x201A: "'",
       0x201C: '"', 0x201D: '"', 0x201E: '"', 0x2026: "...", 0x2022: "*", 0x20AC: "EUR", 0x2122: "(TM)",
       0x2190: "<-", 0x2192: "->", 0x2009: " ", 0x202F: " ", 0x200B: "", 0xFEFF: ""}
LATIN = [" ", "!", "c", "GBP", "*", "JPY", "|", "#", "", "(C)", "a", "<<", "-", "", "(R)", "-",
         "o", "+/-", "2", "3", "'", "u", "#", ".", "", "1", "o", ">>", "1/4", "1/2", "3/4", "?",
         *"A A A A Ae A Ae C E E E E I I I I D N O O O O Oe x O U U U Ue Y Th ss".split(),
         *"a a a a ae a ae c e e e e i i i i d n o o o o oe / o u u u ue y th y".split()]


def alnum(c):
    return chr(c).isalnum() and c < 128


class Read:
    def __init__(self):
        self.doc, self.links, self.title = bytearray(), [], ""
        self.state = self.text
        self.space, self.start, self.pre, self.in_title, self.in_link = False, True, False, False, False
        self.depth, self.last = 0, PARA

    def run(self, page):
        for c in page:
            while self.state(c):                # (true: the byte once more)
                pass
        if self.state == self.entity:
            self.entity_end()
        self.link_off()
        self.doc.append(END)
        return bytes(self.doc), self.links, self.title

    # --- text
    def text(self, c):
        if c == 60:
            self.name, self.closing, self.state = "", False, self.open
        elif c == 38:
            self.name, self.state = "", self.entity
        elif c >= 0x80:
            if c < 0xC0 or c >= 0xF8:
                self.char(63)
                return
            self.left = 1 if c < 0xE0 else 2 if c < 0xF0 else 3
            self.code = c & (0x1F, 0x0F, 0x07)[self.left - 1]
            self.state = self.utf
        else:
            self.char(c)

    def utf(self, c):
        if c & 0xC0 != 0x80:
            self.state = self.text
            self.char(63)
            return True
        self.code = (self.code * 64 + (c & 63)) & 0xFFFF
        self.left -= 1
        if not self.left:
            self.state = self.text
            self.letter(self.code)

    def letter(self, code):
        if code < 0x80:
            self.char(code)
        else:
            for c in LATIN[code - 0xA0] if 0xA0 <= code < 0x100 else FAR.get(code, "?"):
                self.char(ord(c))

    def char(self, c):
        if self.in_title:
            if c <= 32:
                c = 32
                if not self.title or self.title[-1] == " ":
                    return
            if len(self.title) < TITLE_MAX:
                self.title += chr(c)
        elif c > 32:
            if c != 127:
                self.space_out()
                self.start = False
                self.emit(c)
        elif not self.pre:
            if not self.start:
                self.space = True
        elif c == 10:
            self.send(BREAK)
        elif c != 13:
            for _n in range(4 if c == 9 else 1):
                self.emit(32)

    def emit(self, c):
        self.last = 32
        self.doc.append(c)

    def send(self, code):
        self.last = code
        self.doc.append(code)

    def space_out(self):
        if self.space:
            self.space = False
            self.emit(32)

    def line(self, code):
        self.space, self.start = False, True
        self.send(code)

    def para(self):
        if self.last != PARA:
            self.line(PARA)

    # --- "&...;"
    def entity(self, c):
        if c != 59:
            if (alnum(c) or c == 35) and len(self.name) < NAME_MAX:
                self.name += chr(c)
                return False
            self.entity_end()
            return True
        self.entity_end()

    def entity_end(self):
        self.state = self.text
        name = self.name
        if name[:1] == "#":
            hexa = name[1:2] in ("x", "X")
            digits = name[2:] if hexa else name[1:]
            good = re.fullmatch("[0-9a-fA-F]*" if hexa else "[0-9]*", digits)
            code = int(digits or "0", 16 if hexa else 10) & 0xFFFF if good else 0
            self.letter(code or 63)
        elif name in ENTITIES:
            self.letter(ENTITIES[name])
        else:
            for c in "&" + name:
                self.char(ord(c))

    # --- tags
    def open(self, c):
        if c == 47:
            self.closing = True
        elif c == 33:
            self.dashes, self.state = 0, self.bang
        elif c == 63:
            self.state = self.declaration
        elif alnum(c) and c > 57:
            self.state = self.tag_name
            return True
        elif self.closing:                      # ("</ >": nothing)
            self.state = self.declaration
        else:
            self.state = self.text
            self.char(60)
            return True

    def tag_name(self, c):
        if alnum(c):
            if len(self.name) < NAME_MAX:
                self.name += chr(c | 0x20)
            return False
        self.tag, self.value, self.bad, self.has = self.name, bytearray(), False, False
        self.state = self.attribute
        return True

    def attribute(self, c):
        if c == 62:
            self.done()
        elif c > 32 and c != 47:
            self.name, self.state = "", self.attribute_name
            return True

    def attribute_name(self, c):
        if c == 62:
            self.done()
        elif c == 61 or c <= 32:
            wanted = {"a": "href", "img": "alt"}.get(self.tag)
            self.taken, self.quote = self.name == wanted and not self.has, 0
            self.has |= self.taken
            self.state = self.value0 if c == 61 else self.gap
        elif len(self.name) < NAME_MAX:
            self.name += chr(c | 0x20)

    def gap(self, c):
        if c == 61:
            self.state = self.value0
        elif c > 32:
            self.state = self.attribute
            return True

    def value0(self, c):
        if c == 62:
            self.done()
        elif c > 32:
            self.state = self.in_value
            if c not in (34, 39):
                return True
            self.quote = c

    def in_value(self, c):
        if self.quote and c == self.quote or not self.quote and c <= 32:
            self.state = self.attribute
        elif not self.quote and c == 62:
            self.done()
        elif self.taken:
            if len(self.value) >= URL_MAX:
                self.bad = self.bad or c != 0
            elif c not in (10, 13):
                self.value.append(c)
                if self.value.endswith(b"&amp;"):
                    del self.value[-4:]

    def bang(self, c):
        if c == 45:
            self.dashes += 1
            if self.dashes == 2:
                self.state = self.comment
            return False
        self.state = self.declaration
        return True

    def comment(self, c):
        if c == 45:
            self.dashes = min(self.dashes + 1, 2)
        elif c == 62 and self.dashes == 2:
            self.state = self.text
        else:
            self.dashes = 0

    def declaration(self, c):
        if c == 62:
            self.state = self.text

    def raw(self, c):
        c = c | 0x20 if 65 <= c <= 90 else c
        if c == ord(self.end[self.at]):
            self.at += 1
            if self.at == len(self.end):
                self.state = self.declaration
        else:
            self.at = int(c == 60)

    # --- what a tag does
    def done(self):
        self.state = self.text
        t, on = self.tag, not self.closing
        if t in BLOCKS:
            self.para()
        elif t == "br":
            self.line(BREAK)
        elif t == "hr":
            self.line(RULE)
        elif t in ("h1", "h2", "h3", "h4", "h5", "h6"):
            self.line(HEAD if on else HEADEND)
            if on:
                self.doc.append(int(t[1]))
        elif t in ("ul", "ol"):
            self.depth = min(self.depth + 1, 7) if on else max(self.depth - 1, 0)
            self.para()
        elif t == "li":
            if on:
                self.line(ITEM)
                self.doc.append(self.depth)
        elif t in STYLES:
            self.space_out()
            self.send(STYLES[t] + (not on))
            if t == "th":
                self.space = not self.start
        elif t == "td":
            self.space = not self.start
        elif t == "pre":
            self.pre = on
            self.line(PRE if on else PREEND)
        elif t == "title":
            self.in_title = on and not self.title
        elif t in ("script", "style") and on:
            self.end, self.at, self.state = "</" + t, 0, self.raw
        elif t == "a":
            self.link_off()
            if on and self.value and not self.bad and not self.in_title and self.value[0] != 35:
                self.links.append(bytes(self.value).split(b"\0")[0])
                self.space_out()
                self.in_link = True
                self.send(LINK)
        elif t == "img" and self.value:
            for c in b"[" + bytes(c if c < 0x80 else 63 for c in self.value.split(b"\0")[0]) + b"]":
                self.char(c)

    def link_off(self):
        if self.in_link:
            self.in_link = False
            self.send(LINKEND)


def read(page):
    return Read().run(page)


# --- idreamtin8bits.com's feed (src/gulliver/feed.s)

FIELDS = {"title": 160, "date": 10, "slug": 100, "summary": 240}


def feed_html(data):
    """The feed's JSON as the HTML feed.s makes of it."""
    out = [b"<title>IDreamtIn8Bits.com</title><h1>IDreamtIn8Bits.com</h1>"]
    fields, known, value_next, i = dict.fromkeys(FIELDS, b""), None, False, 0
    while i < len(data):
        c, i = data[i:i + 1], i + 1
        if c in b",[":
            value_next = False
        elif c == b"{":
            fields, value_next = dict.fromkeys(FIELDS, b""), False
        elif c == b":":
            value_next = True
        elif c == b"}":
            value_next = False
            if fields["title"] and fields["slug"]:
                out += [b"<h2><a href=/u64-feed/", fields["slug"], b".txt>", fields["title"], b"</a></h2><p>",
                        fields["date"] and fields["date"] + b": ", fields["summary"]]
                fields = dict.fromkeys(FIELDS, b"")
        elif c == b'"':
            text, room, i = string(data, i, FIELDS.get(known, 0) if value_next else 7)
            if value_next and known:
                fields[known] = text
            if not value_next:
                name = text.decode("latin1")
                known = name if name in FIELDS else None
    return b"".join(out)


def string(data, i, room):
    """(a JSON string from I on as HTML, at most ROOM bytes, where it ends)."""
    out, full = b"", False

    def put(b):
        nonlocal out
        if not full and len(out) < room:
            out += b
    while i < len(data) and data[i:i + 1] != b'"':
        c, i = data[i:i + 1], i + 1
        if c == b"\\" and i < len(data):
            c, i = data[i:i + 1], i + 1
            if c == b"u":
                full = full or len(out) + 8 >= room
                for b in (b"&", b"#", b"x", *(data[i + n:i + n + 1] for n in range(4)), *([b";"] if len(data) >= i + 4 else [])):
                    put(b)
                i += 4
                continue
            c = b" " if c in b"nrt" else c
        if c >= b" ":
            if c in b"<&":
                if len(out) + 8 < room:
                    for n in range(len(word := b"&lt;" if c == b"<" else b"&amp;")):
                        put(word[n:n + 1])
            else:
                put(c)
    return out, room, i + 1


def gopher_html(data, host):
    """A Gopher menu as the HTML gopher.s makes of it; its icons as "@@n@@" (gopher_doc)."""
    def text(b):
        return b.replace(b"&", b"&amp;").replace(b"<", b"&lt;")

    def code(b):
        return b"".join(b"%c" % c if bytes([c]).isalnum() or c in b"-./_~" else b"%%%02X" % c for c in b)
    out = [b"<title>", text(host.encode()), b"</title><pre>"]
    rows = data.replace(b"\r", b"").split(b"\n")
    for row in rows[:-1] + ([rows[-1]] if rows[-1] else []):
        row = row[:254]
        if row == b".":
            continue
        kind, part = row[:1], row[1:].split(b"\t")
        if kind in (b"", b"\t"):
            pass
        elif kind in b"i3" or len(part) < 4:
            out += [b"   ", text(part[0])]
        elif kind not in b"017h":
            out += [b"@@6@@", text(part[0])]
        elif kind == b"h" and part[1].startswith(b"URL:"):
            out += [b"@@:@@", b'<a href="', text(part[1][4:]).replace(b'"', b"%22"), b'">', text(part[0]), b"</a>"]
        else:
            out += [b"@@%c@@" % b"78:9"[b"10h7".index(kind)], b'<a href="gopher://', code(part[2]), b":", code(part[3]), b"/", kind, code(part[1]), b'">',
                    text(part[0]), b"</a>"]
        out.append(b"\n")
    return b"".join(out)


def gopher_doc(data, host):
    """read() of it, with the icons as the letters they are in the page ($86 on)."""
    doc, *more = read(gopher_html(data, host))
    return (re.sub(b"@@(.)@@", lambda m: bytes([0x80 + m[1][0] - 0x30]), doc), *more)


def post_html(data):
    """A post's text as HTML."""
    text = data.replace(b"\r", b"").replace(b"&", b"&amp;").replace(b"<", b"&lt;")
    return re.sub(b"\n\n+", b"\n<p>", text)
