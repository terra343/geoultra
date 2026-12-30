"""The file browser's disk images (tools/companion/diskimage.py): files and
folders added, copied between images, extracted, renamed and deleted on every
kind of image; every result is checked by the module's own check and read back
with tools/geosdisk.py. A change that fails must leave the file byte for byte;
damaged images are read only and never end the program.

Usage: tests/companion/test_diskimage.py [PART]   (or make test-companion)
"""
import os
import random
import subprocess
import sys
import tempfile

from fakes import ROOT, check, finish
from companion import diskimage
from companion.diskimage import DiskImage, ImageError, create, from_pc

import geosdisk                                          # noqa: E402
from mkappsdnp import GeoFile                            # noqa: E402

TOOL = str(ROOT / "tools" / "geosdisk.py")


def error(work, *args, **more):
    try:
        work(*args, **more)
    except ImageError as e:
        return str(e)
    return ""


def raw(path):
    return open(path, "rb").read()


def geos_file(name, records=None, data=None):
    entry = bytearray(30)
    entry[0], entry[0x15], entry[0x16] = 0x83, int(records is not None), 7
    entry[3:19] = geosdisk.pad(name)
    entry[0x17:0x1C] = bytes((26, 12, 27, 1, 5))
    header = b"\x00\xff" + bytes((3, 21, 0xBF)) + bytes(range(251))
    return GeoFile(bytes(entry), header, data, records)


def pattern(n, seed):
    return random.Random(seed).randbytes(n)


VLIR = [pattern(700, 1), None, b"x", pattern(254, 2), pattern(508, 3), None, pattern(3, 4)]
SEQ = pattern(3000, 5)


def content(gf):
    return gf.header and gf.header[2:], gf.data, gf.records


def names(image, folder=None):
    return [e.name for e in image.entries(folder)]


def one(image, name, folder=None):
    return next(e for e in image.entries(folder) if e.name == name)


def tool_reads(path):
    """geosdisk.py list and extract take it too."""
    return subprocess.run([sys.executable, TOOL, "list", path], capture_output=True, text=True).returncode


def work(temp, kind):
    t = kind + ": "
    path = os.path.join(temp, "disk." + kind)
    image = create(path, "My disk")
    free, empty = image.free_blocks, raw(path)
    check(t + "new: sound, empty, its name", (image.fault, names(image), image.title), ("", [], "My disk"))
    check(t + "no backup yet", os.path.exists(diskimage.backup_name(path)), False)
    n = image.add([geos_file("Records", VLIR), geos_file("Data", data=SEQ)])
    check(t + "two files added", (n, names(image)), (2, ["Records", "Data"]))
    check(t + "the backup is the image as opened", raw(diskimage.backup_name(path)) == empty)
    check(t + "read back the same", [content(image.read(e)) for e in image.entries()],
          [content(geos_file("", VLIR)), content(geos_file("", data=SEQ))])
    again = DiskImage(path)
    check(t + "the file has it, sound", (again.fault, names(again), again.free_blocks),
          ("", ["Records", "Data"], image.free_blocks))
    check(t + "geosdisk reads it", tool_reads(path), 0)
    check(t + "date and type", (one(image, "Data").date, one(image, "Data").geos), ((2026, 12, 27, 1, 5), 7))
    image.rename(one(image, "Data"), "New name")
    check(t + "renamed", names(DiskImage(path)), ["Records", "New name"])
    check(t + "a name that is there", "there already" in error(image.rename, one(image, "New name"), "Records"))
    for bad in ("", "seventeen letters", "\u00dcmlaut"):
        check(t + "refused as a name: %r" % bad, error(image.rename, one(image, "New name"), bad) != "")
    # the same name again: skipped, replaced, another name
    check(t + "skipped", image.add([geos_file("Records", data=b"new")]), 0)
    image.add([geos_file("Records", data=b"new")], clash=lambda name: "replace")
    check(t + "replaced", (names(image).count("Records"), image.read(one(image, "Records")).data), (1, b"new"))
    image.add([geos_file("Records", data=b"2")], clash=lambda name: "Records 2")
    check(t + "another name", image.read(one(image, "Records 2")).data, b"2")
    # nine more: a second directory block
    image.add([geos_file("File %d" % i, data=b"%d" % i) for i in range(9)])
    check(t + "a longer directory", len(names(image)), 12)
    # full: nothing changes
    before = raw(path)
    message = error(image.add, [geos_file("Small", data=b"x"), geos_file("Big", data=bytes(17 << 20))])
    check(t + "full: said", "not enough room" in message)
    check(t + "full: the file is untouched", raw(path) == before and "Small" not in names(image))
    # another order: the same files, nothing else
    was, kept = names(image), {e.name: content(image.read(e)) for e in image.entries()}
    image.move([one(image, was[3]), one(image, was[5])], -1)
    check(t + "two moved up as one row", names(image), [*was[:2], was[3], was[5], was[2], was[4], *was[6:]])
    image.move([one(image, was[3])], 1 << 20)
    check(t + "to the end", names(image)[-1], was[3])
    image.move([one(image, was[3])], -1 << 20)
    check(t + "to the top", names(image)[0], was[3])
    image.order(lambda entries: sorted(entries, key=lambda e: e.name))
    again = DiskImage(path)
    check(t + "by name, sound", (names(again), again.fault), (sorted(was), ""))
    check(t + "each still its own", {e.name: content(again.read(e)) for e in again.entries()} == kept)
    # an entry from before a change
    old = one(image, "File 3")
    image.delete([old])
    check(t + "a file that is gone", "not there" in error(image.delete, [old]))
    image.delete(image.entries())
    dirs = 1 if kind == "dnp" else 0            # (its second directory block stays its own)
    check(t + "all deleted: the room is back", (names(image), image.free_blocks), ([], free - dirs))
    check(t + "the backup is still the first", raw(diskimage.backup_name(path)) == empty)
    # changed by another program
    data = bytearray(raw(path))
    data[-1] ^= 1
    open(path, "wb").write(data)
    check(t + "another program changed it", "another program" in error(image.add, [geos_file("A", data=b"")]))
    check(t + "and it stays as that left it", raw(path) == bytes(data))
    left = [f for f in os.listdir(temp) if f.endswith((".part", ".keep"))]
    check(t + "nothing left over", left, [])


def folders(temp):
    path = os.path.join(temp, "folders.dnp")
    image = create(path, "Folders", 4)
    free = image.free_blocks
    image.make_folder("A/B")                    # (a "/" may be in a name)
    where = image.inside(one(image, "A/B"))
    image.add([geos_file("In it", VLIR), ("Deeper", [geos_file("Low", data=SEQ)])], where)
    deeper = image.inside(one(image, "Deeper", where))
    check("folders: in each other", (names(image), names(image, where), names(image, deeper)),
          (["A/B"], ["In it", "Deeper"], ["Low"]))
    check("folders: sound, and geosdisk reads them", (DiskImage(path).fault, tool_reads(path)), ("", 0))
    image.rename(one(image, "A/B"), "C")
    check("folders: renamed, the header too", bytes(image.disk.get(where)[4:20]), geosdisk.pad("C"))
    image.add([geos_file("Plain", data=b"p")])
    image.move([one(image, "C")], 1)
    entry = one(image, "C")
    check("folders: moved, its header knows where", (names(image), bytes(image.disk.get(where)[0x24:0x27])),
          (["Plain", "C"], bytes((*entry.block, entry.offset))))
    check("folders: moved, all in it still there", (names(image, where), DiskImage(path).fault), (["In it", "Deeper"], ""))
    image.delete([one(image, "Plain")])
    # to the PC and back
    out = os.path.join(temp, "out")
    os.makedirs(out)
    made = image.extract(image.entries(), out)
    check("folders: on the PC", sorted(os.path.relpath(f, out).replace(os.sep, "/") for f in made),
          ["C/Deeper/Low.cvt", "C/In it.cvt"])
    second = create(os.path.join(temp, "second.dnp"), "Second")
    second.add(from_pc([os.path.join(out, "C")]))
    inner = second.inside(one(second, "C"))
    check("folders: and into another image", content(second.read(one(second, "In it", inner))),
          content(geos_file("", VLIR)))
    # from image to image, folder into the same folder: joined
    second.add(image.items(image.entries()), clash=lambda name: "skip")
    check("folders: joined, not twice", (names(second), names(second, inner)), (["C"], ["Deeper", "In it"]))
    d81 = create(os.path.join(temp, "flat.d81"), "Flat")
    check("folders: not on a D81", "Only a DNP" in error(d81.add, image.items(image.entries())))
    d81.add(image.items(image.entries(where))[:1])
    check("folders: a file of one goes there", content(d81.read(d81.entries()[0])), content(geos_file("", VLIR)))
    image.delete(image.entries())
    check("folders: deleted with all in it: the room is back", image.free_blocks, free)


def alike(temp):
    """Names that look alike, and folders gone meanwhile (the sweep of 2026-12-29)."""
    def plain(name, data):
        gf = geosdisk.plain("X", data)
        return gf._replace(entry=diskimage.renamed(gf.entry, name)) if hasattr(gf, "_replace") else \
            type(gf)(diskimage.renamed(gf.entry, name), None, data, None)
    image, asked = create(os.path.join(temp, "alike.d64"), "Alike"), []

    def clash(name):
        asked.append(name)
        return "replace"
    image.add([plain(b"\xb0\xb1", b"keep me")])
    image.add([plain(b"\xad\xae", b"new")], clash=clash)
    check("alike: both shown as ??, both there, nothing asked",
          ([image.read(e).data for e in image.entries()], names(image), asked), ([b"keep me", b"new"], ["??", "??"], []))
    image.add([plain(b"\xad\xae", b"newer")], clash=clash)
    check("alike: the same bytes: asked and replaced",
          (sorted(image.read(e).data for e in image.entries()), asked), ([b"keep me", b"newer"], ["??"]))
    image.add([plain(b"\xc1\xc2", b"shifted")])
    check("alike: shifted letters stay so", diskimage.raw_name(image.entries()[-1].raw), b"\xc1\xc2")
    image.add([plain(b"TWICE", b"1"), plain(b"TWICE", b"2")], clash=clash)
    check("alike: two of one name both arrive", (names(image)[-2:], asked), (["TWICE", "TWICE 2"], ["??"]))
    # two names of the disk that are one on the PC
    image.add([plain(b"A/B", b"slash"), plain(b"A_B", b"line")])
    out = os.path.join(temp, "alike")
    os.makedirs(out)
    made = image.extract(image.entries()[-2:], out, clash=lambda name: "replace")
    check("alike: both on the PC", [(os.path.basename(m), raw(m)) for m in made],
          [("A_B.prg", b"slash"), ("A_B (2).prg", b"line")])
    # a folder that was deleted or undone from the other side
    dnp = create(os.path.join(temp, "gone.dnp"), "Gone", 4)
    dnp.make_folder("Outer")
    outer = dnp.inside(one(dnp, "Outer"))
    dnp.make_folder("Inner", outer)
    inner = dnp.inside(one(dnp, "Inner", outer))
    dnp.undo()
    before = raw(dnp.path)
    check("gone: not there after undo", (dnp.has_folder(outer), dnp.has_folder(inner)), (True, False))
    dnp.delete([one(dnp, "Outer")])
    before = raw(dnp.path)
    for what in (lambda: dnp.add([geos_file("Lost", data=b"x")], outer), lambda: dnp.make_folder("Lost", outer),
                 lambda: dnp.order(list, outer)):
        check("gone: refused", bool(error(what)))
    check("gone: the image as it was", raw(dnp.path) == before)


def from_the_pc(temp):
    path = os.path.join(temp, "pc.d64")
    image = create(path, "PC")
    files = {"prog.prg": b"\x01\x08abc", "a very long name indeed.txt": b"text", "no kind": b"",
             "\u00dcber.seq": b"u", "bad.cvt": bytes(30) + b"PRG formatted GEOS file V1.0"}
    for name, data in files.items():
        open(os.path.join(temp, name), "wb").write(data)
    good = [os.path.join(temp, n) for n in files if n != "bad.cvt"]
    image.add(from_pc(good))
    check("from the PC: names and kinds", [(e.name, e.cbm) for e in image.entries()],
          [("PROG", "PRG"), ("A VERY LONG NAME", "SEQ"), ("NO KIND", "PRG"), ("_BER", "SEQ")])
    check("from the PC: a damaged CVT", "damaged" in error(from_pc, [os.path.join(temp, "bad.cvt")]))
    out = os.path.join(temp, "pcout")
    os.makedirs(out)
    image.extract(image.entries(), out)
    check("to the PC: the same bytes", raw(os.path.join(out, "PROG.prg")), files["prog.prg"])
    check("to the PC: there already: kept", image.extract(image.entries(), out), [])
    made = image.extract(image.entries()[:1], out, clash=lambda name: name)
    check("to the PC: another name", [os.path.basename(m) for m in made], ["PROG (2).prg"])
    entry = diskimage.Entry("CON", b"\x82" + bytes(29), (1, 1), 2)
    check("to the PC: a name Windows keeps for itself", diskimage.pc_name(entry), "_CON.prg")


def damaged(temp):
    good = create(os.path.join(temp, "good.d64"), "Good")
    good.add([geos_file("One", VLIR), geos_file("Two", data=SEQ)])
    data = bytearray(raw(good.path))
    path = os.path.join(temp, "bad.d64")

    def opened(changed):
        open(path, "wb").write(changed)
        return DiskImage(path)
    bam = bytearray(data)
    at = good.disk.off(18, 0)
    for t in range(1, 36):                      # every block marked as free
        if t != 18:
            n = good.disk.spt(t)
            bam[at + 4 * t:at + 4 * t + 4] = bytes([n]) + ((1 << n) - 1).to_bytes(3, "little")
    image = opened(bam)
    check("a wrong block map: said", "marked as free" in image.fault)
    check("... it can be read", content(image.read(one(image, "Two"))), content(geos_file("", data=SEQ)))
    check("... and not changed", (error(image.delete, image.entries()) != "", raw(path) == bytes(bam)), (True, True))
    entry = one(good, "Two")
    shared = bytearray(data)
    where = good.disk.off(*entry.block) + entry.offset
    shared[where + 1:where + 3] = one(good, "One").raw[1:3]
    check("two files in the same blocks: said", "share blocks" in opened(shared).fault)
    circle = bytearray(data)
    first = (entry.raw[1], entry.raw[2])
    circle[good.disk.off(*first):good.disk.off(*first) + 2] = bytes(first)
    image = opened(circle)
    check("a file in a circle: said", "circle" in image.fault and "circle" in error(image.read, one(image, "Two")))
    outside = bytearray(data)
    outside[good.disk.off(*first):good.disk.off(*first) + 2] = bytes((99, 0))
    check("a file that leaves the image: said", "outside" in opened(outside).fault)
    # a name from a C64's own format command: capitals are shifted letters (found with Beta 7)
    shifted = bytearray(data)
    at = good.disk.off(*good.root) + (0x90 if good.kind in ("d64", "d71") else 4)
    shifted[at:at + 16] = b"\xc7EO\xd5LTRA".ljust(16, b"\xa0")
    opened(shifted)
    check("the disk's name with shifted letters", DiskImage(path).title, "GEOULTRA")
    for title, bad in (("empty", b""), ("a text", b"hello"), ("40 tracks", bytes(196608))):
        open(path, "wb").write(bad)
        try:
            check("no image: " + title, DiskImage(path).fault != "")
        except ImageError:
            print("pass no image: " + title)
    errors = bytes(good.disk.data) + bytes([1]) * 683
    image = opened(errors)
    image.delete(image.entries()[:1])
    check("the error bytes stay", raw(path)[-683:], bytes([1]) * 683)
    dice, others = random.Random(7), []
    for n in range(150):
        changed = bytearray(data if n % 10 else dice.randbytes(len(data)))
        for _ in range(30):
            changed[dice.randrange(len(changed))] = dice.randrange(256)
        for _ in range(1 + n % 3):              # (map and directory)
            changed[at + dice.randrange(2 * 256)] = dice.randrange(256)
        try:
            image = opened(changed)
            for e in image.entries():
                error(image.read, e)
            error(image.add, [geos_file("New", data=b"new")])
            if DiskImage(path).fault != image.fault:
                others.append("a sound image made unsound")
        except ImageError:
            pass
        except BaseException as e:              # noqa: B902 (SystemExit too)
            others.append(repr(e))
    check("150 damaged images: no other error", others, [])


def many(temp):
    """Changes at random on two kinds; after each the image is as a plain
    list of files says, sound, and with the free blocks that belong to it."""
    for kind in ("d71", "dnp"):
        dice, wrong = random.Random(11), []
        path = os.path.join(temp, "many." + kind)
        image, want = create(path, "Many"), {}
        for step in range(80):
            name = "N%d" % dice.randrange(12)
            if dice.random() < 0.6:
                data = dice.randbytes(dice.choice((0, 1, 254, 255, 508, 5000)))
                gf = geos_file(name, data=data) if dice.random() < 0.5 else geos_file(name, [data, None, data])
                image.add([gf], clash=lambda _: "replace")
                want[name] = content(gf)
            elif name in want:
                image.delete([one(image, name)])
                del want[name]
            fresh = DiskImage(path)
            if fresh.fault or {e.name: content(fresh.read(e)) for e in fresh.entries()} != want:
                wrong.append((step, fresh.fault))
        check(kind + ": 80 changes at random", wrong, [])


PARTS = {**{kind: lambda temp, kind=kind: work(temp, kind) for kind in diskimage.KINDS},
         "folders": folders, "alike": alike, "pc": from_the_pc, "damaged": damaged, "many": many}


if __name__ == "__main__":
    if len(sys.argv) == 1:                      # (all at once: they wait for the disk mostly)
        runs = [subprocess.Popen([sys.executable, __file__, part]) for part in PARTS]
        sys.exit(1 if any([r.wait() for r in runs]) else 0)
    with tempfile.TemporaryDirectory() as temp:
        PARTS[sys.argv[1]](temp)
    finish()
