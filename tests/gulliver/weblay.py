"""src/gulliver/lay.s in Python: a page's stream (webread.py) as lines. The measure
for the 6510's (lay.py compares), written from the rules in docs/design/GULLIVER.md
"Laid out"."""
from webread import (BOLD, BOLDEND, BREAK, END, HEAD, HEADEND, ITALIC, ITALICEND, ITEM, LINK, LINKEND, PARA, PRE,
                     PREEND, RULE)

S_BOLD, S_ITALIC, S_HEAD, S_PRE, S_LINK, S_BLANK, S_RULE, S_ITEM = (1 << n for n in range(8))
ON = {BOLD: S_BOLD, ITALIC: S_ITALIC, HEAD: S_HEAD, PRE: S_PRE, LINK: S_LINK}
OFF = {BOLDEND: S_BOLD, ITALICEND: S_ITALIC, HEADEND: S_HEAD, PREEND: S_PRE, LINKEND: S_LINK}
COUNT_MAX = 250


S_PICTURE = S_BLANK | S_RULE


def layout(doc, width, step, char_width, pictures=None):
    """[(position, style, links before, indent, bytes)] for each line. PICTURES: the rows
    of the picture that a link loads, by its number from 1."""
    lines = []
    pos = style = links = indent = 0
    item = gap = leave = drew = False
    start, brk, line_w, word_w, has = (0, 0, 0), None, 0, 0, False
    arg = None

    def put(kind, count):
        nonlocal item
        p, s, n = start
        if kind is None:
            kind = s | (S_ITEM if item else 0)
            item = False
        lines.append((p, kind, n, indent, count))

    for c in doc:
        fresh = False                           # the line begins anew after this byte
        at, pos = pos, pos + 1
        if arg is not None:
            if arg == ITEM:
                indent, item, leave = max(1, min(c, 7)) * step, True, False
            arg, fresh = None, True
        elif c == 32 and drew:
            drew, fresh = False, True
        elif c >= 32:
            drew = False
            if not has:
                has = True
                if leave:
                    leave, indent = False, 0
                if gap:
                    gap = False
                    if lines:
                        put(S_BLANK, 0)
            w = char_width(c, style)
            line_w += w
            if c == 32:
                brk, word_w = (pos, style, links), 0
            else:
                word_w += w
                if brk and line_w > width - indent:
                    put(None, brk[0] - start[0])
                    start, brk, line_w = brk, None, word_w
                if line_w > width - indent:
                    put(None, at - start[0])
                    start, line_w, word_w = (at, style, links), w, w
        elif c == END:
            if has:
                put(None, at - start[0])
            return lines
        elif c in (BREAK, PARA, HEAD, HEADEND, PRE, PREEND, RULE, ITEM):
            fresh = c != ITEM                   # (its depth comes)
            had = has
            if has:
                put(None, at - start[0])
                has = False
            if c == BREAK:
                if not had and lines and not gap and not item:
                    if style & S_PRE:
                        put(S_BLANK, 0)
                    else:
                        gap = True
            elif c == RULE:
                gap, indent, item = False, 0, False
                put(S_RULE, 0)
            elif c == ITEM:
                if indent:
                    gap = False
                arg = c
            else:
                if not item:
                    gap = leave = True
                if c == HEAD:
                    arg = c
            style = (style | ON.get(c, 0)) & ~OFF.get(c, 0)
        else:
            links += c == LINK
            style = (style | ON.get(c, 0)) & ~OFF.get(c, 0)
            rows = (pictures or {}).get(links, 0) if c == LINKEND else 0
            if rows:
                if has:
                    put(None, pos - start[0])
                lines += [(pos, S_PICTURE, links, n, 0) for n in range(rows)]
                drew = fresh = True
        if fresh:
            start, brk, line_w, word_w, has = (pos, style, links), None, 0, 0, False
        elif arg is None and pos - start[0] >= COUNT_MAX:
            if has and brk:
                put(None, brk[0] - start[0])
                start, brk, line_w = brk, None, word_w
                has = line_w > 0
            else:
                if has:
                    put(None, pos - start[0])
                start, brk, line_w, word_w, has = (pos, style, links), None, 0, 0, False
    return lines


def words(doc, lines):
    """The lines as text, for a look: "*" a bullet, "-" a rule."""
    out = []
    for p, s, _n, x, count in lines:
        text, skip = "", False
        for b in doc[p:p + count]:
            if b >= 32 and not skip:
                text += chr(b)
            skip = b in (HEAD, ITEM) and not skip
        out.append(" " * (x // 8 - bool(s & S_ITEM)) + "*" * bool(s & S_ITEM) + ("====" if s & S_PICTURE == S_PICTURE else "----" if s & S_RULE else text.rstrip()))
    return out
