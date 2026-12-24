"""GEOS files made for a test (tests/gush/g29.py and on), as CVT files that
VICE's c1541 -geoswrite puts on a disk: any type, class, author, parent
program, comment and date; sequential, or VLIR with records. The layout:
docs/reference/GEOS_REFERENCE.md "CVT"."""

APPLICATION, APPL_DATA, FONT, DESK_ACC = 6, 7, 8, 5


def text(s, size, pad=b"\0"):
    return s.encode("latin1")[:size].ljust(size, pad)


def make(path, name, data, gtype=APPL_DATA, cls="", version="V1.0", author="", parent="",
         comment="", date=(26, 12, 24, 10, 31)):
    """A CVT at PATH. DATA: bytes (sequential) or a list of records (VLIR;
    None: an empty record). CLS and PARENT: up to 12 characters, each with a
    version behind it (PARENT as "geoWrite    V2.1" whole)."""
    vlir = not isinstance(data, bytes)
    head = bytearray(256)                       # (byte n of the header block)
    head[0:5] = bytes((0, 255, 3, 21, 0xBF))
    for i in range(63):
        head[5 + i] = 0xFF if i < 3 or i >= 60 else 0x81
    head[0x44], head[0x45], head[0x46] = 0x83, gtype, 1 if vlir else 0
    head[0x4D:0x4D + 16] = text(cls, 12, b" ") + text(version, 4)
    head[0x61:0x61 + 20] = text(author, 20)
    head[0x75:0x75 + 16] = text(parent, 16)
    head[0xA0:0xA0 + 96] = text(comment, 96)
    if vlir:
        index, body = bytearray(254), b""
        for i, rec in enumerate(data):
            if rec is None:
                index[2 * i:2 * i + 2] = bytes((0, 255))
                continue
            blocks = max(1, (len(rec) + 253) // 254)
            index[2 * i:2 * i + 2] = bytes((blocks, len(rec) - 254 * (blocks - 1) + 1))
            body += rec.ljust(254 * blocks, b"\0") if i < len(data) - 1 else rec
        body = bytes(index) + body
    else:
        body = data
    size = 1 + (len(body) + 253) // 254
    entry = (bytes((0x83, 0, 0)) + text(name, 16, b"\xA0") + bytes((0, 0, 1 if vlir else 0, gtype))
             + bytes(date) + bytes((size & 255, size >> 8)))
    first = (entry + b"PRG formatted GEOS file V1.0").ljust(254, b"\0")
    with open(path, "wb") as f:
        f.write(first + bytes(head[2:]) + body)
    return path


def trim(image, lengths):
    """Sequential files of a D81 IMAGE (a bytearray) ended after their data
    (LENGTHS: name to bytes, at most 254): c1541 links the last block of a
    sequential GEOS file as a full one."""
    def at(track, sector):
        return ((track - 1) * 40 + sector) * 256
    left = dict(lengths)
    track, sector = 40, 3
    while track:
        d = at(track, sector)
        for e in range(d, d + 256, 32):
            name = bytes(image[e + 5:e + 21]).rstrip(b"\xA0").decode("latin1")
            if name in left:
                block = at(image[e + 3], image[e + 4])
                image[block:block + 2] = bytes((0, left.pop(name) + 1))
        track, sector = image[d], image[d + 1]
    if left:
        raise ValueError("%s: not on the disk" % ", ".join(left))
