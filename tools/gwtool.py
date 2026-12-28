#!/usr/bin/env python3
"""gwtool.py - geoWrite documents on a PC: list, convert to 2.x, merge.

    gwtool.py list IMAGE
    gwtool.py convert IMAGE OUT [NAME ...] [--fonts]
    gwtool.py merge IMAGE OUT NEWNAME NAME [NAME ...] [--fonts] [--start=N]
    gwtool.py docx IMAGE OUT.docx NAME [NAME ...] [--page-breaks=records] [--start=N]
    gwtool.py fromdocx IN.docx OUT NAME [--wide]
    gwtool.py md IMAGE OUT.md NAME [NAME ...] [--page-breaks=records]
    gwtool.py frommd IN.md OUT NAME [--wide] [--font=NAME]
    gwtool.py ps IMAGE OUT.ps NAME [NAME ...] [--letter] [--fonts=DIR] [--bitmap] [--de]
                 [--clock=YEAR-MONTH-DAY-HOUR-MINUTE]

IMAGE is a D64, D71, D81 or DNP (a name may carry a DNP folder,
"Writing/Letter"). OUT is a folder (CVT files written there), a new
.d64 / .d81 image (made with VICE's c1541, which must be on the PATH or
in VICE_BIN from .env), or an image that is there already (D64, D71,
D81, DNP: the documents added, one of the same name replaced). `convert` turns geoWrite 1.x documents
(all of them without NAMEs) into geoWrite 2.x documents and copies 2.x
ones as they are; `merge` joins the documents NAME... in that order into
one 2.x document NEWNAME: their pages one after another (each starts on
a new page), their pictures renumbered. --fonts adds the font files the
documents use (by font ID) from IMAGE; --start=N sets the merged
document's first page number (geoWrite's header, 1 by default).
`docx` writes the document (several: joined first, as `merge`) as a
Word document (tools/gwdocx.py); --page-breaks=records starts each
geoWrite page on a new Word page (else only geoWrite's own page breaks).
`fromdocx` makes a geoWrite 2.x document NAME from a Word document
(tools/docxgw.py) in OUT (as above); --wide: 8 inches of text width
instead of 6. Open it once in geoWrite and choose file > update, which
lays the pages out again. `md` and `frommd` do the same with Markdown
(tools/gwmd.py, tools/mdgw.py): `md` writes pictures as PNG files in a
folder beside OUT.md; `frommd` reads pictures named in the Markdown from
beside IN.md; --font=NAME sets the body font by a Word font name (as
`fromdocx` maps them: "Times" gives GU Serif; GU Sans by default).
`ps` writes the document as PostScript (tools/gwps.py) laid out as
geoWrite lays it out: the LW and GU fonts (IDs 27-37) as the
LaserWriter's fonts, real text; any other font drawn from its own
bitmaps, found on IMAGE, in --fonts=DIR (CVT files) or GeoUltra's GU
fonts (build/fonts); BSW and BSW128 as GeoUltra's system font. A4 by
default, --letter for US Letter; --bitmap draws every font from its
bitmaps (the C64's look); ps2pdf makes a PDF of it. DATE, TIME and
PAGE in the header and footer become the date, the time and the page
number, as geoWrite prints them (--de: German geoWrite's DATUM, ZEIT and
SEITE; --clock: another time than now).

What a conversion does (geoWrite 1.x "Write Image V1.x" to 2.x, as
geoWrite 2.1 itself converts a document when it opens one; observed by
comparing a document before and after geoWrite 2.1 converted it, in
VICE, 2026-11-18):
- each page record starts with a ruler of 20 bytes without an escape
  code (left margin, right margin, 8 tab stops); 2.x pages start with a
  27-byte ruler escape ($11, those 20 bytes, the paragraph margin = the
  left margin, $10 for spacing and alignment as geoWrite 2.1 writes it,
  3 reserved zeros); the rest of the page is kept byte for byte;
- the header's class becomes "Write Image V2.0" and its geoWrite 2.x
  fields ($89-$91, 0 in 1.x) are set: first page 1, no title page, no
  header or footer, page height 752 dots (the default without a
  printer: geoWrite repaginates for the printer it prints with).
The 2.x format is Michael Steil's description ("Inside geoWrite - 7:
File Format and Pagination", pagetable.com): records 0-60 pages, 61
header, 62 footer, 64-126 pictures (graphics escape $10, its record in
byte 4); ruler escape $11 (27 bytes), NewCardSet $17 (4 bytes). Rulers
inside the text and pictures of 1.x documents: assumed to be laid out
as their 2.x counterparts without the 7 added ruler bytes (none in the
documents this was made with; reported when met).

Restrictions: geoWrite repaginates on opening when the page height
differs; each merged document starts a new page; 61 pages and 63
pictures at most. Own code (GeoUltra, 2026), the image reading from
tools/mkappsdnp.py.
"""
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mkappsdnp import Image, GeoFile, read_cvt   # noqa: E402
import localcfg  # noqa: E402

BLOCK = 254
ESC_GRAPHICS, ESC_RULER, ESC_NEWCARDSET = 0x10, 0x11, 0x17
V1_RULER, V2_RULER = 20, 27
PAGES, HEADER_REC, FOOTER_REC, PIC_FIRST, PIC_LAST = 61, 61, 62, 64, 126
# EMPTY: a document's index has all 127 entries, the unused ones 00 FF
# (an empty record), never 00 00 (no record: GEOS counts usedRecords up to
# the first one, and PointRecord past it gives INV_RECORD). geoWrite 2.x
# reads its header and footer records (61, 62) at once: with 00 00 there
# it stopped with "Error 1:08 reading page", or filled the gap with empty
# pages (the user's U64, 2026-11-18).
PAGE_HEIGHT = 752
CLASS_AT, VERSION_AT = 0x4D, 0x4D + 12         # "Write Image " and "V1.0"
FONT = 8                                        # GEOS file type
C1541 = shutil.which("c1541") or localcfg.C1541


def die(msg):
    sys.exit("gwtool.py: " + msg)


def version(gf):
    """'1.0', '2.1' ... for a geoWrite document, else None."""
    if not gf.header or gf.records is None:
        return None
    cls = gf.header[CLASS_AT:CLASS_AT + 16].decode("latin1", "replace")
    if not cls.startswith("Write Image V"):
        return None
    return cls[13:16]


def files_of(img):
    """(name, GeoFile) of every GEOS file, folders included."""
    out, seen = [], set()

    def walk(start, prefix):
        if start in seen:                       # (a damaged image: a folder in itself)
            return
        seen.add(start)
        for en in img.entries(start):
            name = en[3:19].split(b"\xa0")[0].decode("latin1")
            if en[0] & 0x07 == 6 and img.kind == "dnp":
                walk(tuple(img.block(en[1], en[2])[0:2]), prefix + name + "/")
                continue
            if en[0x15] == 1 and en[0x16]:
                out.append((prefix + name, img.gfile(en)))
    walk(None, "")
    return out


def documents(img):
    """(name, GeoFile) of every geoWrite document, folders included."""
    return [(name, gf) for name, gf in files_of(img) if version(gf)]


def pages(gf):
    return [r for r in gf.records[:PAGES] if r not in (None, "end")]


def ruler_v2(r20):
    """A 1.x page's 20-byte ruler as a 2.x ruler escape."""
    return bytes([ESC_RULER]) + r20 + r20[0:2] + bytes([0x10, 0, 0, 0])


def scan(text, v1, warn, where):
    """Rulers in the text of a 1.x page widened; graphics escapes' records
    listed. Returns (new text, [offsets of graphics record bytes])."""
    out = bytearray()
    pics = []
    i = 0
    while i < len(text):
        b = text[i]
        if b == ESC_NEWCARDSET:
            out += text[i:i + 4]
            i += 4
        elif b == ESC_RULER:
            if v1:
                warn("%s: a ruler inside a 1.x page (widened as at a page's start)" % where)
                out += ruler_v2(text[i + 1:i + 1 + V1_RULER])
                i += 1 + V1_RULER
            else:
                out += text[i:i + V2_RULER]
                i += V2_RULER
        elif b == ESC_GRAPHICS:
            if v1:
                warn("%s: a picture in a 1.x page (its escape taken as 2.x's)" % where)
            pics.append(len(out) + 4)
            out += text[i:i + 5]
            i += 5
        else:
            out.append(b)
            i += 1
    return bytes(out), pics


def to_v2(name, gf, warn):
    """A GeoFile of the document as geoWrite 2.x: [page texts], header and
    footer records, {old picture record: data}, its header block."""
    v1 = version(gf).startswith("1")
    recs = gf.records
    pg, pic_refs = [], []
    for k, rec in enumerate(pages(gf)):
        if v1:
            head = ruler_v2(rec[:V1_RULER])
            body = rec[V1_RULER:]
        else:
            head, body = rec[:V2_RULER], rec[V2_RULER:]
        body, pics = scan(body, v1, warn, "%s page %d" % (name, k + 1))
        page = head + body
        pg.append(page)
        pic_refs.append([p + len(head) for p in pics])
    hf = [recs[r] if r < len(recs) and recs[r] not in (None, "end") else None
          for r in (HEADER_REC, FOOTER_REC)]
    pics = {r: recs[r] for r in range(PIC_FIRST, min(len(recs), PIC_LAST + 1))
            if recs[r] not in (None, "end")}
    header = bytearray(gf.header)
    if v1:
        header[VERSION_AT:VERSION_AT + 4] = b"V2.0"
        header[0x89:0x92] = bytes([1, 0, 0, 0, 0, 0, 0]) + PAGE_HEIGHT.to_bytes(2, "little")
    return pg, pic_refs, hf, pics, bytes(header)


def build(name, parts, warn):
    """One 2.x document from parts (to_v2 results, in order): its GeoFile."""
    records = [None] * (PIC_LAST + 1)
    page_no, pic_no = 0, PIC_FIRST
    for pg, refs, hf, pics, _ in parts:
        renum = {}
        for old in sorted(pics):
            if pic_no > PIC_LAST:
                die("more than %d pictures" % (PIC_LAST - PIC_FIRST + 1))
            renum[old] = pic_no
            records[pic_no] = pics[old]
            pic_no += 1
        for page, offs in zip(pg, refs):
            if page_no >= PAGES:
                die("more than %d pages" % PAGES)
            page = bytearray(page)
            for o in offs:
                if page[o] in renum:
                    page[o] = renum[page[o]]
                else:
                    warn("%s: a picture record %d not in the document" % (name, page[o]))
            records[page_no] = bytes(page)
            page_no += 1
    first = parts[0]
    for r, data in zip((HEADER_REC, FOOTER_REC), first[2]):
        records[r] = data
    # (all 127 kept, unused ones written 00 FF: see EMPTY)
    header = bytearray(first[4])
    entry = bytearray(30)
    entry[0] = 0x83                                     # USR, closed
    entry[3:19] = name.encode("latin1")[:16].ljust(16, b"\xa0")
    entry[0x15] = 1                                     # VLIR
    entry[0x16] = header[0x45] if len(header) > 0x45 else 7
    return GeoFile(bytes(entry), bytes(header), None, records)


# The new document's icon (own drawing): a page with a folded corner and
# lines of text, 24 x 21 dots.
ICON = [
    "  #################     ",
    "  #              # #    ",
    "  #              #  #   ",
    "  #              #   #  ",
    "  #  #########   ######  ",
    "  #                  #  ",
    "  #  ##############  #  ",
    "  #                  #  ",
    "  #  ###########     #  ",
    "  #                  #  ",
    "  #  ##############  #  ",
    "  #                  #  ",
    "  #  #############   #  ",
    "  #                  #  ",
    "  #  ##############  #  ",
    "  #                  #  ",
    "  #  ########        #  ",
    "  #                  #  ",
    "  #                  #  ",
    "  ####################  ",
    "                        ",
]


def new_header(head_h, foot_h, info):
    """A geoWrite 2.x document's file header block (256 bytes)."""
    h = bytearray(256)
    h[1] = 0xFF
    h[2:5] = bytes([3, 21, 0x80 + 63])
    for y, row in enumerate(ICON):
        row = row[:24].ljust(24)
        for xc in range(3):
            b = 0
            for bit in range(8):
                if row[xc * 8 + bit] == "#":
                    b |= 0x80 >> bit
            h[5 + y * 3 + xc] = b
    h[0x44:0x4D] = bytes([0x83, 7, 1, 0, 0, 0xFF, 0xFF, 0, 0])
    h[0x4D:0x61] = b"Write Image V2.0".ljust(20, b"\0")
    h[0x75:0x89] = b"geoWrite    V2.1".ljust(20, b"\0")
    h[0x89:0x92] = bytes([1, 0, 0]) + head_h.to_bytes(2, "little") + foot_h.to_bytes(2, "little") \
        + PAGE_HEIGHT.to_bytes(2, "little")
    t = info.encode("ascii")[:95]
    h[0xA0:0xA0 + len(t)] = t
    return bytes(h)


def write_cvt(gf, path):
    """A CVT (the layout c1541 -geoswrite reads, as tools/dev/vlircvt.py)."""
    sig = bytearray(gf.entry[:30]) + b"PRG formatted GEOS file V1.0"
    sig += bytes(BLOCK - len(sig))
    header = gf.header[2:2 + BLOCK].ljust(BLOCK, b"\0")
    out = bytearray(sig) + header
    if gf.records is None:
        out += gf.data
    else:
        table = bytearray()
        body = bytearray()
        for rec in gf.records:
            if rec is None or rec == "end":
                table += b"\x00\xff"
                continue
            n = max(1, (len(rec) + BLOCK - 1) // BLOCK)
            last = len(rec) - (n - 1) * BLOCK + 1
            table += bytes([n, last])
            body += rec + bytes(n * BLOCK - len(rec))
        out += table.ljust(BLOCK, b"\0") + body
    blocks = (len(out) - BLOCK) // BLOCK
    out[0x1C:0x1E] = blocks.to_bytes(2, "little")
    open(path, "wb").write(out)


def fonts_of(parts):
    ids = set()
    for pg, *_ in parts:
        for page in pg:
            i = 0
            while i < len(page):
                if page[i] == ESC_NEWCARDSET and i + 3 < len(page):
                    ids.add((page[i + 1] | page[i + 2] << 8) >> 6)
                    i += 4
                elif page[i] == ESC_RULER:
                    i += V2_RULER
                elif page[i] == ESC_GRAPHICS:
                    i += 5
                else:
                    i += 1
    return ids - {0}


def font_files(img, ids):
    """The font files (GEOS type FONT) whose ID is in ids."""
    out = []
    for en in img.entries():
        if en[0x16] != FONT or not en[0x13]:
            continue
        gf = img.gfile(en)
        if not gf.header:                       # (not readable: the Companion's images)
            continue
        fid = gf.header[0x80] | gf.header[0x81] << 8     # (the header's font ID)
        if fid in ids:
            out.append(gf)
    return out


def new_document(name, pg, head, foot, pics, info):
    """The GeoFile of a new geoWrite 2.1 document NAME from page records."""
    import datetime
    recs = list(pg) + [None] * (PIC_LAST + 1 - len(pg))
    recs[HEADER_REC], recs[FOOTER_REC] = head, foot
    for r, data in pics.items():
        recs[r] = data                      # (all 127 kept: EMPTY)

    def height(rec):
        return 0 if not rec else max(1, rec.count(b"\r")) * 13
    entry = bytearray(30)
    entry[0] = 0x83
    entry[3:19] = name.encode("latin1")[:16].ljust(16, b"\xa0")
    entry[0x15], entry[0x16] = 1, 7
    now = datetime.datetime.now()
    entry[0x17:0x1C] = bytes([now.year % 100, now.month, now.day, now.hour, now.minute])
    header = bytearray(new_header(height(head), height(foot), info))
    if any(p[:1] == b"\x11" and (p[3] | p[4] << 8) > 480 for p in pg):
        header[VERSION_AT + 3] = ord("1")   # wide (640 dots): "V2.1", or geoWrite 2.1
                                            # prints it as a 480-dot page (tests/print/
                                            # psref.py, 2026-11-19)
    return GeoFile(bytes(entry), bytes(header), None, recs)


def save_new(out, name, pg, head, foot, pics, info):
    """new_document (fromdocx, frommd, gwgen) into OUT (output: a folder of
    CVTs, a new image, or added to an image that is there)."""
    output([new_document(name, pg, head, foot, pics, info)], out)
    print("%s: %d pages, %d pictures%s" % (name, len(pg), len(pics),
          ", header" if head else "") + (", footer" if foot else ""))


def output(files, out):
    """files (GeoFiles) to a folder of CVTs, into a new D64/D81, or added
    to an image that exists (geosdisk.py add --replace: a file of the
    same name replaced; until 2026-11-25 the image was made anew, and the
    tools manual's two gptool imports into one image kept only the
    second)."""
    ext = os.path.splitext(out)[1].lower()
    if ext in (".d64", ".d71", ".d81", ".dnp") and os.path.exists(out):
        tmp = tempfile.mkdtemp()
        paths = []
        for gf in files:
            p = os.path.join(tmp, gf.name.replace("/", "_") + ".cvt")
            write_cvt(gf, p)
            paths.append(p)
        r = subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "geosdisk.py"),
                            "add", out] + paths + ["--replace"], capture_output=True, text=True)
        shutil.rmtree(tmp)
        if r.returncode:
            die((r.stderr or r.stdout).strip()[-300:])
        print("%s: %d files added" % (out, len(files)))
        return
    if ext in (".d64", ".d81"):
        tmp = tempfile.mkdtemp()
        r = subprocess.run([C1541, "-format", "converted,gw", ext[1:], out], capture_output=True, text=True)
        for gf in files:                # (a call for each file: after a VLIR file c1541
            if r.returncode:            # writes only a sequential one's first block)
                break
            p = os.path.join(tmp, gf.name.replace("/", "_") + ".cvt")
            write_cvt(gf, p)
            r = subprocess.run([C1541, out, "-geoswrite", p], capture_output=True, text=True)
        shutil.rmtree(tmp)
        if r.returncode or not os.path.exists(out):
            die("c1541: %s" % (r.stderr or r.stdout).strip()[-300:])
        print("%s: %d files" % (out, len(files)))
    else:
        os.makedirs(out, exist_ok=True)
        for gf in files:
            p = os.path.join(out, gf.name.replace("/", "_") + ".cvt")
            write_cvt(gf, p)
            print(p)


def postscript(img, docs, names, out, warn, fonts=None, paper="a4", real=True, clock=None,
               lang="en", smooth=False):
    """The documents NAMES of DOCS (documents(img)) as one PostScript file OUT
    (gwps.py). Fonts: from the image, the folder FONTS and build/fonts. (The
    pages, the font IDs that were not found.) SMOOTH: GEOS's text fonts as a
    printer's (gwps.SMOOTH)."""
    import glob
    import gwps
    parts = [to_v2(n, docs[n], warn) for n in names]
    gf = build("out", parts, warn)
    recs = gf.records + [None] * (PIC_LAST + 1 - len(gf.records))
    pg = [r for r in recs[:PAGES] if r]
    files = font_files(img, fonts_of(parts))
    for d in ([fonts] if fonts else []) + [os.path.join(os.path.dirname(os.path.dirname(
            os.path.abspath(__file__))), "build", "fonts")]:
        files += [read_cvt(f) for f in sorted(glob.glob(os.path.join(d, "*.cvt")))]
    h = docs[names[0]].header
    height = (h[0x90] | h[0x91] << 8) or 752
    missing = gwps.write(out, pg, recs[HEADER_REC], recs[FOOTER_REC],
                         {r: recs[r] for r in range(PIC_FIRST, PIC_LAST + 1) if recs[r]},
                         gwps.Fonts(files), paper=paper, page_height=height,
                         title_page=bool(h[0x8B] & 0x80), title=", ".join(names), real=real,
                         head_h=h[0x8C] | h[0x8D] << 8, foot_h=h[0x8E] | h[0x8F] << 8,
                         start_page=h[0x89] | h[0x8A] << 8, clock=clock, lang=lang, smooth=smooth,
                         version=bytes(h[VERSION_AT:VERSION_AT + 4]))     # (the first
                                                # document's: 1.x ones convert to V2.0)
    return len(pg), missing


def main(argv):
    args = [a for a in argv[1:] if not a.startswith("--")]
    with_fonts = "--fonts" in argv
    start = next((int(a[8:]) for a in argv if a.startswith("--start=")), None)
    if not args:
        sys.exit(__doc__.strip().split("\n\n")[1])
    warnings = []
    warn = warnings.append
    cmd = args[0]
    if cmd == "list" and len(args) == 2:
        for name, gf in documents(Image(args[1])):
            pics = sum(1 for r in gf.records[PIC_FIRST:] if r not in (None, "end"))
            print("%-24s V%s  %2d page(s)%s" % (name, version(gf), len(pages(gf)),
                  ", %d picture(s)" % pics if pics else ""))
        return
    if cmd == "fromdocx" and len(args) == 4:
        import docxgw
        width = 640 if "--wide" in argv else 480
        pg, head, foot, pics, warns = docxgw.convert(args[1], width)
        save_new(args[2], args[3], pg, head, foot, pics, "From a Word document by GeoUltra's gwtool.")
        for w in warns:
            print("warning: " + w)
        return
    if cmd == "frommd" and len(args) == 4:
        import mdgw
        width = 640 if "--wide" in argv else 480
        name = next((a[7:] for a in argv if a.startswith("--font=")), mdgw.SANS)
        pg, head, foot, pics, warns = mdgw.convert(args[1], width, name)
        save_new(args[2], args[3], pg, head, foot, pics, "From a Markdown text by GeoUltra's gwtool.")
        for w in warns:
            print("warning: " + w)
        return
    if cmd == "md" and len(args) >= 4:
        import gwmd
        img = Image(args[1])
        docs = dict(documents(img))
        for n in args[3:]:
            if n not in docs:
                die("%s: no geoWrite document of that name in %s" % (n, args[1]))
        parts = [to_v2(n, docs[n], warn) for n in args[3:]]
        gf = build("out", parts, warn)
        recs = gf.records + [None] * (PIC_LAST + 1 - len(gf.records))
        pg = [r for r in recs[:PAGES] if r]
        breaks = next((a[14:] for a in argv if a.startswith("--page-breaks=")), "explicit")
        n = gwmd.write(args[2], pg, recs[HEADER_REC], recs[FOOTER_REC],
                       {r: recs[r] for r in range(PIC_FIRST, PIC_LAST + 1) if recs[r]},
                       page_breaks=breaks, title=", ".join(args[3:]))
        print("%s: %d pages from %d document(s), %d picture(s)" % (args[2], len(pg), len(parts), n))
        for w in warnings:
            print("warning: " + w)
        return
    if cmd == "ps" and len(args) >= 4:
        img = Image(args[1])
        docs = dict(documents(img))
        for n in args[3:]:
            if n not in docs:
                die("%s: no geoWrite document of that name in %s" % (n, args[1]))
        clock = next((tuple(int(x) for x in a[8:].split("-")) for a in argv
                      if a.startswith("--clock=")), None)
        if clock is not None and len(clock) != 5:
            die("--clock=YEAR-MONTH-DAY-HOUR-MINUTE")
        count, missing = postscript(
            img, docs, args[3:], args[2], warn,
            fonts=next((a[8:] for a in argv if a.startswith("--fonts=")), None),
            paper="letter" if "--letter" in argv else "a4", real="--bitmap" not in argv,
            clock=clock, lang="de" if "--de" in argv else "en")
        print("%s: %d pages from %d document(s)" % (args[2], count, len(args) - 3))
        for fid in missing:
            warn("font ID %d, %d points: not found, drawn in the system font" % (fid >> 6, fid & 63))
        for w in warnings:
            print("warning: " + w)
        return
    if cmd == "docx" and len(args) >= 4:
        import gwdocx
        img = Image(args[1])
        docs = dict(documents(img))
        for n in args[3:]:
            if n not in docs:
                die("%s: no geoWrite document of that name in %s" % (n, args[1]))
        parts = [to_v2(n, docs[n], warn) for n in args[3:]]
        gf = build("out", parts, warn)
        recs = gf.records + [None] * (PIC_LAST + 1 - len(gf.records))
        pg = [r for r in recs[:PAGES] if r]
        names = {}
        for f in font_files(img, fonts_of(parts)):
            names[(f.header[0x80] | f.header[0x81] << 8)] = f.name
        breaks = next((a[14:] for a in argv if a.startswith("--page-breaks=")), "explicit")
        gwdocx.write(args[2], pg, recs[HEADER_REC], recs[FOOTER_REC],
                     {r: recs[r] for r in range(PIC_FIRST, PIC_LAST + 1) if recs[r]}, names,
                     start_page=start or 1, page_breaks=breaks)
        print("%s: %d pages from %d document(s)" % (args[2], len(pg), len(parts)))
        for w in warnings:
            print("warning: " + w)
        return
    if cmd not in ("convert", "merge") or len(args) < 3 + (cmd == "merge") * 2:
        sys.exit(__doc__.strip().split("\n\n")[1])
    img = Image(args[1])
    docs = dict(documents(img))
    names = args[3:] if cmd == "convert" else args[4:]
    if cmd == "convert" and not names:
        names = list(docs)
    for n in names:
        if n not in docs:
            die("%s: no geoWrite document of that name in %s" % (n, args[1]))
    parts = [to_v2(n, docs[n], warn) for n in names]
    if cmd == "convert":
        files = [build(n.split("/")[-1], [p], warn) for n, p in zip(names, parts)]
    else:
        files = [build(args[3], parts, warn)]
        if start is not None:
            h = bytearray(files[0].header)
            h[0x89:0x8B] = start.to_bytes(2, "little")
            files[0].header = bytes(h)
        print("%s: %d pages from %d documents" % (args[3], sum(len(p[0]) for p in parts), len(parts)))
    if with_fonts:
        files += font_files(img, fonts_of(parts))
    output(files, args[2])
    for w in warnings:
        print("warning: " + w)


if __name__ == "__main__":
    main(sys.argv)
