#!/usr/bin/env python3
"""The C128 kernal's calls between the RAM blocks, checked in the object
files (docs/design/C128.md, "The kernal's gates"): code of block 1 above
$E000 (CODE ...) and code of block 0 (B0CODE) have the same addresses, so a
jsr or jmp from one to the other's label assembles and links, and runs the
wrong bytes. Every jsr, jmp and branch in the linked parts whose target is
in $E000-$FEFF is compared with where the source file has the label.

Usage: chkblock0.py SOURCE.s ...
Works on the sources: the labels of a file's segment B0CODE (SEG_B0_...)
against the calls in its other segments, and the other way round.
"""
import re
import sys

BLOCK0 = {"B0CODE", "SEG_B0_IO", "SEG_B0_HI", "SEG_B0_POINTS"}
SEGMENT = re.compile(r'\s*\.segment\s+"?(\w+)"?')
LABEL = re.compile(r"(\w+)\s*(?::(?!=)|=\s*\*)")
CALL = re.compile(r"\s*(?:@?\w*:)?\s*(jsr|jmp|b[a-z]{2})\s+(\w+)\b")
COND = re.compile(r"\s*\.(if\w*|else|endif|macro|endmacro)\b(.*)")


def lines128(path):
    """The lines the C128 gets: .if MACHINE = ... followed; other
    conditions both ways; macros left out."""
    stack, macro = [], False
    for number, line in enumerate(open(path), 1):
        line = line.split(";")[0].rstrip()
        m = COND.match(line)
        if m:
            word, rest = m.groups()
            if word == "macro":
                macro = True
            elif word == "endmacro":
                macro = False
            elif macro:
                continue
            elif word.startswith("if"):
                t = re.match(r"\s*(?:::)?MACHINE\s*(<>|=)\s*(64|128)", rest)
                stack.append(None if not t else (t.group(2) == "128") == (t.group(1) == "="))
            elif word == "else" and stack[-1] is not None:
                stack[-1] = not stack[-1]
            elif word == "endif":
                stack.pop()
            continue
        if not macro and False not in stack:
            yield number, line


def check(path):
    segment, where, calls = "CODE", {}, []
    for number, line in lines128(path):
        m = SEGMENT.match(line)
        if m:
            segment = m.group(1)
            continue
        block = segment in BLOCK0
        m = LABEL.match(line)
        if m:
            where[m.group(1)] = (block, segment)
        m = CALL.match(line)
        if m:
            calls.append((number, m.group(2), block))
    bad = 0
    for number, name, block in calls:
        if name in where and where[name][0] != block and where[name][1] not in ("KCODE", "DATA"):
            print("%s:%d: %s is in the other RAM block" % (path, number, name))
            bad += 1
    return bad


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sys.exit(1 if sum(check(p) for p in sys.argv[1:]) else 0)
