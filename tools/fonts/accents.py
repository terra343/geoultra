# Letters with accents for GeoUltra's screen fonts, put together from a font's
# own letters: system9.py, system9w.py (80 columns: strokes two pixels wide)
# and gush6.py. GeoUltra's own design. All three have capitals on rows 0-6
# and small letters on rows 2-6, so an accent has rows 0 and 1 above a small
# letter; a capital loses one of its middle rows and has row 0 above it, as
# the German capitals. Under a letter: rows 7 and 8 (gush: 7 only).

# mark: its rows above a small letter, above a capital (one row)
MARKS = {
    "acute": (["..#", ".#."], "..#"),
    "grave": (["#..", ".#."], "#.."),
    "circumflex": ([".#.", "#.#"], ".#."),
    "dots": (["#.#", "..."], "#.#"),
    "ring": ([".##.", "#..#"], ".#."),
    "tilde": (["####", "...."], "####"),
    "dot": (["#", "."], "#"),
}
WIDE = {
    "acute": (["...##", ".##.."], "...##"),
    "grave": (["##...", "..##."], "##..."),
    "circumflex": ([".##.", "#..#"], ".##."),
    "dots": (["##..##", "......"], "##..##"),
    "ring": ([".####.", "##..##"], ".##."),
    "tilde": (["######", "......"], ".#####"),
    "dot": (["##", ".."], "##"),
}
# letter: (its base, mark)
LETTERS = {
    "\u00e1": ("a", "acute"), "\u00e9": ("e", "acute"), "\u00ed": ("i", "acute"), "\u00f3": ("o", "acute"),
    "\u00fa": ("u", "acute"), "\u00e0": ("a", "grave"), "\u00e8": ("e", "grave"), "\u00f9": ("u", "grave"),
    "\u00e2": ("a", "circumflex"), "\u00ea": ("e", "circumflex"), "\u00ee": ("i", "circumflex"),
    "\u00f4": ("o", "circumflex"), "\u00fb": ("u", "circumflex"), "\u00eb": ("e", "dots"), "\u00ef": ("i", "dots"),
    "\u00e5": ("a", "ring"), "\u00f1": ("n", "tilde"), "\u00e7": ("c", "cedilla"),
    "\u00c1": ("A", "acute"), "\u00c9": ("E", "acute"), "\u00cd": ("I", "acute"), "\u00d3": ("O", "acute"),
    "\u00da": ("U", "acute"), "\u00c0": ("A", "grave"), "\u00c5": ("A", "ring"), "\u00d1": ("N", "tilde"),
    "\u00bf": ("?", "turned"), "\u00a1": ("!", "turned"),
    "\u00ec": ("i", "grave"), "\u00f2": ("o", "grave"), "\u00c8": ("E", "grave"),
    "\u00e6": ("ae", "drawn"), "\u00f8": ("o", "drawn"), "\u00c6": ("AE", "drawn"), "\u00d8": ("O", "drawn"),
    "\u0105": ("a", "ogonek"), "\u0119": ("e", "ogonek"), "\u0107": ("c", "acute"), "\u0144": ("n", "acute"),
    "\u015b": ("s", "acute"), "\u017a": ("z", "acute"), "\u017c": ("z", "dot"), "\u0142": ("l", "drawn"),
    "\u015a": ("S", "acute"), "\u017b": ("Z", "dot"), "\u0141": ("L", "drawn"),
}
# Letters not made of another one and a mark: their first row, and the rows
# for system9.py, system9w.py and gush6.py (5 columns).
DRAWN = {
    "\u00e6": (2, [".##.##.", "...#..#", ".######", "#..#...", ".###.##"],
               [".####.###.", "....##..##", ".#########", "##..##....", ".####.####"],
               ["####.", "..#.#", ".####", "#.#..", ".####"]),
    "\u00f8": (2, [".####", "#..##", "#.#.#", "##..#", "####."],
               [".######", "##..###", "##.#.##", "###..##", "######."],
               [".####", "#..##", "#.#.#", "##..#", "####."]),
    "\u00c6": (0, ["..#####", ".#.#...", "#..#...", "######.", "#..#...", "#..#...", "#..####"],
               ["..########", ".##.##....", "##..##....", "#########.", "##..##....", "##..##....", "##..######"],
               [".####", "#.#..", "#.#..", "####.", "#.#..", "#.#..", "#.###"]),
    "\u00d8": (0, [".####", "#..##", "#.#.#", "#.#.#", "#.#.#", "##..#", "####."],
               [".######", "##..###", "##.#.##", "##.#.##", "##.#.##", "###..##", "######."],
               [".####", "#..##", "#.#.#", "#.#.#", "#.#.#", "##..#", "####."]),
    "\u0142": (0, [".#.", ".#.", ".##", "##.", ".#.", ".#.", ".#."],
               [".##.", ".##.", ".###", "###.", ".##.", ".##.", ".##."],
               [".##..", "..#..", "..##.", ".##..", "..#..", "..#..", ".###."]),
    "\u0141": (0, [".#..", ".#..", ".##.", "##..", ".#..", ".#..", ".###"],
               [".##..", ".##..", ".###.", "###..", ".##..", ".##..", ".####"],
               [".#...", ".#...", ".##..", "##...", ".#...", ".#...", ".####"]),
}


def _trim(rows):
    """ROWS {row: "#."} without empty rows and outer empty columns: (rows, columns)."""
    rows = {y: r for y, r in rows.items() if "#" in r}
    size = max(map(len, rows.values()))
    rows = {y: r.ljust(size, ".") for y, r in rows.items()}
    left = min(r.index("#") for r in rows.values())
    right = max(r.rindex("#") for r in rows.values()) + 1
    return {y: r[left:right] for y, r in rows.items()}, right - left


def build(char, glyph, wide=False, height=9):
    """CHAR from GLYPH(base letter) = {row: ink}: (ink's columns, {row: ink})."""
    base, mark = LETTERS[char]
    if mark == "drawn":
        top, *sizes = DRAWN[char]
        lines = sizes[1 if wide else 2 if height == 8 else 0]
        return len(lines[0]), {top + y: r for y, r in enumerate(lines)}
    rows, size = _trim(glyph(base))
    if mark == "turned":                                # upside down, from row 2 to 8
        last = min(8, height - 1)
        out = {last - y: r[::-1] for y, r in rows.items() if last - y >= 0}
        return size, out
    if mark == "cedilla":
        hook = ["..##..", ".##..."] if wide else [".#", "#."]
        for y, r in zip(range(7, height), hook):
            rows[y] = (" " * ((size - len(r) + 1) // 2) + r).replace(" ", ".").ljust(size, ".")
        return size, rows
    if mark == "ogonek":                                # under its last stroke
        hook = ["##.", ".##"] if wide else ["#.", ".#"]
        for y, r in zip(range(7, height), hook):
            rows[y] = r.rjust(size, ".")
        return size, rows
    small, capital = (WIDE if wide else MARKS)[mark]
    if base.isupper():
        top = [capital]
        middle = next((y for y in (3, 4, 2, 1) if rows[y] == rows[y + 1]), 3)
        rows = {y + (y < middle): r for y, r in rows.items() if y != middle}
    else:
        if base == "i":
            rows = {y: r for y, r in rows.items() if y > 1}
        top = small
        if base == "i" and mark == "grave":             # (so too)
            top = ["####.."] if wide else ["##."]
        if base == "i" and mark == "acute":             # (off the stem, or it is a long s)
            top = ["..####"] if wide else [".##"]
    new = max(size, len(top[0]))
    pad = (new - size) // 2
    rows = {y: "." * pad + r + "." * (new - size - pad) for y, r in rows.items()}
    for y, r in enumerate(top):
        if mark == "dots" and new > len(r) + 1:         # as far apart as the letter is wide
            r = r[:len(r) // 2] + "." * (new - len(r) - (new - len(r)) % 2) + r[len(r) // 2:]
        left = (new - len(r) + (mark == "acute")) // 2
        if "#" in r:
            rows[y] = "." * left + r + "." * (new - len(r) - left)
    return new, rows
