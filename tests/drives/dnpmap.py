"""Is a DNP image's block map right? problems(IMAGE): every folder, file,
VLIR record and info block followed from the root header; a list of what
is wrong (empty: nothing): blocks used twice or outside the image, blocks
in use that the map calls free (the next file would be written over
them), blocks taken that belong to nothing, and a last track in the BAM
(1/2 $08) other than the image's. For tests that write onto DNP drives
(tests/gush/g27.py, tests/desktop/d61u64.py). Own code; the format as in
tools/geosdisk.py."""

TRACK = 65536


def problems(image, most=6):
    tracks, used, wrong = len(image) // TRACK, {}, []

    def block(t, s):
        at = (t - 1) * TRACK + s * 256
        return image[at:at + 256]

    def use(t, s, what):
        if not 1 <= t <= tracks:
            wrong.append("%s: %d/%d is outside" % (what, t, s))
        elif (t, s) in used:
            wrong.append("%s: %d/%d is %s too" % (what, t, s, used[t, s]))
        else:
            used[t, s] = what
            return True
        return False

    def chain(t, s, what):
        while t and use(t, s, what):
            t, s = block(t, s)[:2]

    def folder(t, s, path):
        t, s = block(t, s)[:2]
        while t and use(t, s, "directory of " + (path or "/")):
            data = block(t, s)
            for entry in (data[i + 2:i + 32] for i in range(0, 256, 32)):
                if not entry[0]:
                    continue
                name = path + "/" + entry[3:19].split(b"\xa0")[0].decode("latin1")
                if entry[0] & 15 == 6:
                    if use(entry[1], entry[2], name):
                        folder(entry[1], entry[2], name)
                    continue
                if entry[22] and entry[19]:
                    use(entry[19], entry[20], name + " (info)")
                if entry[22] and entry[21] == 1:
                    if use(entry[1], entry[2], name + " (index)"):
                        index = block(entry[1], entry[2])
                        for i in range(2, 256, 2):
                            if index[i]:
                                chain(index[i], index[i + 1], "%s record %d" % (name, i // 2 - 1))
                else:
                    chain(entry[1], entry[2], name)
            t, s = data[:2]

    for s in range(34):                             # boot, header, BAM
        used[1, s] = "the system's"
    folder(1, 1, "")
    header = block(1, 1)
    if header[171]:                                 # the border block
        used.setdefault((header[171], header[172]), "the border block")
    if block(1, 2)[8] != tracks:
        wrong.append("the BAM's last track is %d, the image has %d" % (block(1, 2)[8], tracks))
    for t in range(1, tracks + 1):
        for s in range(256):
            free = image[0x200 + 32 * t + (s >> 3)] >> (7 - (s & 7)) & 1
            if free == ((t, s) in used):
                wrong.append("%d/%d: %s" % (t, s, used[t, s] + ", but free in the BAM" if free
                                            else "taken, belongs to nothing"))
    return wrong[:most] + (["and %d more" % (len(wrong) - most)] if len(wrong) > most else [])
