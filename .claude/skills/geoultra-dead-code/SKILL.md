---
name: geoultra-dead-code
description: Finding and removing GeoUltra's dead code - `make deadcode`, how such code comes about, and what only seems dead (published addresses, jump table entries, macro-made names). Load in every code sweep, and when a memory area or segment is a few bytes too full.
---

# Dead code: how to find it, what to do with it

Rule (the user, 2026-12-28): every code sweep looks for dead code.

## The check
- `make deadcode` (tools/dev/deadcode.py; after `make all`, half a second; it
  reads the object files): exports that no module imports, and labels that
  nothing in their file uses. Give part of a path to see only that.
- Every line is a candidate, not a finding: grep the name in src/, tests/ and
  tools/, and read the list below. In a sweep: report new ones since the last
  sweep first, then those in areas that are close to full.
- What the script does not see: a routine used only by dead code (run it again
  after a removal), a branch that is never taken, a flag that is always the
  same, an overlay entry that no stub calls.

## How it comes about
- **A gate written for a design that changed in the same work.** B0_InitVdc
  and B0_ShowVdc (draw80.s, 1c603e8, 2026-12-24): B0_StartScreen and
  B0_SetNewMode (screen80.s) took their jobs before the commit; nothing ever
  called them. Found 2026-12-28, when 6 bytes were missing in block 0's area.
- **Nothing warns:** ld65 links whole modules and does not name unused
  exports; ca65 does not name unused labels; an `.export` looks like use.
- **Rule:** when a routine moves or a new one takes its job, grep the old name
  before the commit and remove it with its export and comments.

## What only seems dead
- **Published addresses** (info.s: guVersion, guDrvFlags, bootName ...; the
  bytes $C000 to $C0FF): programs read them; their place counts, not the label.
- **Jump table entries** (jumptab.txt, jumptab128.txt, the extension table)
  and a file's Start: named in a table, a .cfg or a header.
- **Fall-through names:** a label in the middle of a routine that only says
  what follows (Date, Window, DirUp). The label is unused, the code is not:
  see how the lines above it end before calling it dead.
- **Names made by macros** (LOWER, LOWERS, INB0, the overlays' Ov_ stubs): the
  object files show most; the script skips a name whose bare form is used in
  its file.
- **Variables in a block that is copied whole:** gStamp in filebox80.s has no
  user there, but Block copies gRow0 to gStamp from module 158's: the same
  variables in the same order (2026-12-29).
- **Used by tests only** ("named in tests or tools"): decide whether the test
  needs it (VdcGetReg: tests/vdc); if so, say so in its header comment.
- **Compatibility:** an entry that GEOS 2.0 or HG2G has stays, used or not.

## Removing
- One commit for it, apart from fixes (unless a fix needs the room), with the
  bytes won; build both machines and run the suites of the files touched.
