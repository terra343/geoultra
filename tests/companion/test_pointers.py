"""The Companion's pointers without a window: drawing, undo, 80 columns, the
imports, and the folder on a fake Ultimate (fakes.py).
Usage: tests/companion/test_pointers.py (or make test-companion)
"""
import os

from fakes import FakeUltimate, check, finish
from companion import pointers
from companion.errors import CompanionError, Refused
from companion.ultimate import Stick

import mkpointer

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HOME = "/USB0/GEOULTRA"


def refused(work):
    try:
        work()
    except (CompanionError, AssertionError) as e:
        return type(e).__name__
    return None


def drawing():
    p = pointers.blank().line(0, 0, 3, 3, "#")
    check("a line leaves no gap", [r[:5] for r in p.rows[:5]], ["#....", ".#...", "..#..", "...#.", "....."])
    check("a dot outside: nothing", p.dot(24, 0, "#") == p and p.dot(-1, 0, "#") == p)
    p = p.point(3, 3)
    check("mirrored, with the hot spot", (p.mirrored().rows[0][-1], p.mirrored().hot), ("#", (20, 3)))
    check("mirrored twice", p.mirrored().mirrored(), p)
    check("turned over twice", p.flipped().flipped(), p)
    check("inverted twice", p.inverted().inverted(), p)
    check("moved, what leaves is gone", p.shifted(-2, 0).rows[2][:2], "#.")
    check("the hot spot moves along, never out", (p.shifted(1, 2).hot, p.shifted(-9, -9).hot), ((4, 5), (0, 0)))
    w = pointers.blank(16, 8).dot(5, 3, "#")
    check("a white edge", [r[3:8] for r in w.edged().rows[1:6]], [".....", ".ooo.", ".o#o.", ".ooo.", "....."])
    check("80 columns inverted: black and white", w.edged().inverted().rows[3][4:7], "#o#")

    e = pointers.Editor()
    one = pointers.replace(e.now, main=p)
    e.put(one)
    e.put(pointers.replace(one, main=p.dot(9, 9, "#")), join=True)
    check("changed", e.changed)
    e.undo()
    check("undo takes back the whole stroke", (e.now, e.changed), (pointers.Pointer(), False))
    e.redo()
    check("redo", e.now.main.rows[9][9], "#")
    e.undo()
    e.put(one)
    check("after a new step no redo", e.forth, [])


def files():
    four = pointers.designs()
    for n, d in enumerate(four):
        again = pointers.load(d.text("x").encode())
        check("design %d: the same after a file" % n, again, d)
    check("the hot spots", [(d.main.hot, d.wide.hot) for d in four][3], ((7, 7), (7, 3)))
    d = pointers.replace(four[2], colour=2)
    text = d.text("Hand 2")
    check("mkpointer reads the same", (mkpointer.parse(text)[1:], mkpointer.parse80(text)[0]),
          ((d.main.hot, 2), list(d.wide.rows)))
    check("longest file below 1024 bytes", len(d.text("W" * 15)) <= pointers.MAX_FILE)
    check("without a picture", refused(lambda: pointers.Pointer().text("x")), "BadPicture")
    check("no pointer file", refused(lambda: pointers.load(b"\xff\x00hello")), "BadPicture")
    empty = pointers.replace(d, wide=pointers.blank(16, 8))
    check("an empty picture for 80 columns is left out", "pointer80" in empty.text("x"), False)
    check("names", [pointers.good_name(n) for n in ("Hand 2", "2 hands", "a/b", "W" * 16, "../x", "")],
          [True, False, False, False, False, False])


def imports():
    big = [[1.0 if 10 <= x < 30 and y < 21 else 0.0 for x in range(48)] for y in range(42)]
    p = pointers.fit(big)
    check("half the size", (p.rows[0], p.rows[10], p.rows[11]), ("." * 5 + "#" * 10 + "." * 9, p.rows[10], "." * 24))
    check("a part of it, dot for dot", pointers.fit(big, part=(8, 0)).rows[0], "..####################..")
    check("a part outside: empty", pointers.fit(big, part=(99, 0)).empty)
    square = pointers.fit([[1.0] * 16] * 16, wide=True)
    check("80 columns keep the shape", square, pointers.picture(["#" * 16] * 8, (0, 0), 16, 8))
    small = pointers.fit([[1.0, 0.0], [0.0, 1.0]])
    check("a small one stays as it is", [r[:3] for r in small.rows[:3]], ["#..", ".#.", "..."])
    px = [[(0, 0, 0, 255), (255, 255, 255, 255)], [(255, 255, 255, 0), (255, 255, 255, 255)]]
    check("with transparency: what is not transparent", pointers.darkness(px), [[1.0, 1.0], [0.0, 1.0]])
    check("without: what is dark", [round(v) for v in pointers.darkness(px[:1])[0]], [1, 0])
    for n, d in enumerate(pointers.designs()):
        made = pointers.for_80(d.main)
        check("80 columns made from design %d" % n, not made.empty and "o" in "".join(made.rows))

    one = bytes([0x80, 0, 1] * 21)
    check("63 bytes", pointers.sprites(one)[0].picture.rows[20], "#" + "." * 22 + "#")
    check("a program file of three, the last without its 64th byte",
          len(pointers.sprites(b"\0\x20" + (one + b"\0") * 2 + one, "a.PRG")), 3)
    check("another length", refused(lambda: pointers.sprites(one + b"12")), "BadPicture")
    head = b"SPD\5\0" + (3).to_bytes(2, "little") + bytes(13)
    got = pointers.sprites(head + one + b"\x86" + one + b"\x02" + one + b"\0")
    check("SpritePad 5: colour, multicolour", [(s.colour, s.multicolour) for s in got],
          [(6, True), (2, False), (0, False)])
    check("SpritePad 1", len(pointers.sprites(b"SPD\1\1\0\0\0\0" + (one + b"\1") * 2)), 2)
    check("SpritePad, a header that promises more", len(pointers.sprites(head[:5] + b"\xff\xff" + head[7:] + one + b"\1")), 1)
    check("SpritePad, unknown format", refused(lambda: pointers.sprites(b"SPD\x09" + bytes(80))), "BadPicture")


def folder():
    d = pointers.designs()
    with FakeUltimate({HOME + "/SETTINGS.INI": b"[system]\n"}) as u:
        with Stick("127.0.0.1", port=u.ports["ftp"]) as s:
            check("no folder yet: no pointers", pointers.names(s), [])
            pointers.save(s, "Hand 2", d[2])
            pointers.save(s, "arrow", d[0])
            check("saved, the folder made", pointers.names(s), ["arrow", "Hand 2"])
            check("the same back", pointers.read(s, "Hand 2"), d[2])
            check("no other file left there", sorted(e.name for e in s.listing(HOME + "/POINTERS").values()),
                  ["Hand 2.ini", "arrow.ini"])
            pointers.save(s, "HAND 2", d[1])
            check("saved again under it in capitals: one file", pointers.names(s), ["arrow", "HAND 2"])
            check("... with the new picture", pointers.read(s, "hand 2"), d[1])
            check("a name in use", refused(lambda: pointers.rename(s, "arrow", "Hand 2")), Refused.__name__)
            pointers.rename(s, "arrow", "Pfeil")
            check("renamed", pointers.names(s), ["HAND 2", "Pfeil"])
            pointers.delete(s, "HAND 2")
            check("deleted", pointers.names(s), ["Pfeil"])
            check("deleted already", refused(lambda: pointers.delete(s, "HAND 2")), Refused.__name__)
            for where, name in ((HOME, "a.ini"), (HOME + "/POINTERS", "../SETTINGS.INI"),
                                (HOME + "/POINTERS", "a.crt"), ("/USB0/POINTERS", "a.ini")):
                check("never outside: %s %s" % (where, name), refused(lambda w=where, n=name: s.delete_pointer(w, n)),
                      "AssertionError")
            check("SETTINGS.INI as it was", s.read(HOME, "SETTINGS.INI", 99), b"[system]\n")
    with FakeUltimate({HOME + "/SETTINGS.INI": b"[system]\n", "/USB1/GEOULTRA128/SETTINGS.INI": b""}) as u:
        with Stick("127.0.0.1", port=u.ports["ftp"]) as s:
            both = [HOME + "/POINTERS", "/USB1/GEOULTRA128/POINTERS"]
            check("GeoUltra's and GeoUltra128's folder", pointers.folders(s), both)
            pointers.save(s, "Hand", d[2])
            check("saved in both", [list(s.listing(f)) for f in both], [["hand.ini"]] * 2)
            s.delete_pointer(both[0], "Hand.ini")
            check("in one of them: listed once, read", (pointers.names(s), pointers.read(s, "hand")), (["Hand"], d[2]))
            pointers.rename(s, "Hand", "Hand 3")
            pointers.save(s, "Hand 3", d[2])
            pointers.delete(s, "Hand 3")
            check("deleted in both", pointers.names(s), [])
    with FakeUltimate({"/USB1/GEOULTRA128/SETTINGS.INI": b""}) as u:
        with Stick("127.0.0.1", port=u.ports["ftp"]) as s:
            pointers.save(s, "Hand", d[2])
            check("only GeoUltra128 there", (pointers.names(s), s.is_folder("/USB1/GEOULTRA128/POINTERS")), (["Hand"], True))
    with FakeUltimate({"/USB0/x.txt": b""}) as u:
        with Stick("127.0.0.1", port=u.ports["ftp"]) as s:
            check("no GeoUltra on it", refused(lambda: pointers.names(s)), Refused.__name__)


drawing()
files()
imports()
folder()
finish()
