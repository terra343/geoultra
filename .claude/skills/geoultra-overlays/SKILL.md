---
name: geoultra-overlays
description: GeoUltra's known overlay pitfalls - kernal overlay modules (OvlCall, the $9D80 slot, module numbers) and the $5000 overlays of the desktop, Settings and gush (ovlcore.inc, ovl.s stubs). Load before adding or moving a routine between core and overlay, calling a stub, adding BSS or tables to an overlay, or changing a module, and in every code sweep.
---

# Overlays: known patterns

Two systems. Kernal modules: `src/kernal/overlay.s`, OVL_SIZE $1F0 bytes in the slot
$9D80, from REU $020000, `jsr OvlCall / .byte module, entry`. Application overlays:
`src/inc/ovlcore.inc`, records 1-n at TRANS ($5000, $1000 bytes), stubs in `src/*/ovl.s`.

## Calling another overlay's stub from an overlay
- Symptom: crash or wild jump after the call; the return lands in other code.
- Cause: the stub fetches its overlay over the running one; the return
  address then points into the new overlay's bytes.
- Rule: an application overlay calls only the core and its own stubs. Core
  code that an overlay calls must not call an overlay. A routine that may fetch
  another overlay is the last call (`jmp`), never one to return from:
  actions.s ends with `jmp Reread` (Reread can fetch OV6 SortList).
- Check: grep each new `jsr` target in `build/xref.txt`: core or same overlay.
- Case: Settings' "Reboot fresh now?" (pcompat.s Ov_FreshAsk, asked over any
  page) used Plain, which ends in DrawPage and so fetches the shown page's
  overlay: it returned into that one, and hung or not by the bytes there
  (#107). An overlay's question over another page: Ask2, then `jmp DrawPage`.
- Case: a core routine that overlays call starts to need an overlay: the
  sidebar's headings went to overlay 3 (fold.s, 2027-01-01), so SideRedraw's
  callers in overlay 7 (FavAdd, TaskBack) had to end with it. Before moving
  a routine out of the core, list who calls its callers.
- Source: ovlcore.inc header, src/desktop/CLAUDE.md, 7973127.

## Core code that calls an overlay's routine without a stub
- Symptom: works right after one of that overlay's commands, hangs after
  another overlay was loaded (gush: a PRG's name typed after `test`).
- Cause: the linker takes the direct import (`.import Ask`), the routine
  is only there while its overlay is.
- Rule: an overlay exports `Ov_NAME`s for the core, never the plain name;
  the core calls the `Stub`. State the routine keeps in its overlay (gush's
  flagF, the answer "a") may be the last command's: an entry for the core
  resets it (AskRun).
- Check: a symbol exported from an OVn segment and imported in a file
  whose code is in the core.
- Source: 2026-12-23, gush's RunPrg.

## An overlay's DATA and tables are rebuilt on each fetch
- Symptom: a value set on the last visit is back at its start value.
- Cause: the overlay is read again from the REU; DATA and BSS inside it are
  scratch. Same for a kernal module's variables.
- Rule: lasting variables go in the core's BSS. A table handed to choice.s or
  widgets.s is read only while that overlay is loaded (Settings).
- Source: ovlcore.inc, src/settings/CLAUDE.md, overlay.s header.

## A kernal module that calls another module loses its own values
- Symptom: after a nested module call a parameter or pointer is gone.
- Case: sweep 2026-12-10 (5) (test d53): a palette call from module 96
  refetched the module and lost target and base.
- Rule: OvlCall fetches the previous module back, so code stays, but the
  module's own bytes (variables too) are fetched anew: keep values that must
  survive a nested call outside the module (resident BSS, $9F70-$9FFF
  scratch, the stack). A stub is always its own `jsr`, never inline in a
  routine's middle (OvlCall would return from the whole routine).
- Case: drvlist.s Here (2026-12-28) kept the old drive in `at` over OpenDisk:
  0 afterwards, so the drive was not put back. On the stack now.
- Case: #95, the task switch (module 96) set its target slot and then
  wrote the open VLIR file (UpdateRecordFile). With that file on a DNP the
  BAM's module loaded meanwhile and the target came back as 0: the new
  desktop took the first task's slot. A driver or file call counts as an
  overlay call: on another drive type it may be one.
- Source: overlay.s header; sweeps 2026-10-30, 2026-12-10.

## The overlay slot is not a home for data or vectors
- Symptom: a callback, a string or a vector reads another module's bytes.
- Case: the overlay slot used as EnterDeskTop's name string (sweep
  2026-11-06 (2), fixed in its own commit).
- Rule: no vector into the slot; no string or buffer that must outlive the call
  lives in the slot or in a module; keep it resident.

## OvlInit must be the first thing at start
- Symptom: overlays do not load (stubs are no-ops via OvlFail), or load from the
  wrong file after a `cd` or drive change.
- Cause: OvlInit reads the records from the application's own directory entry,
  which is still in dirEntryBuf only right after GetFile/FE_RUNSYS. It then keeps
  them in the application's REU bank.
- Rule: nothing before OvlInit touches dirEntryBuf or the disk; boot-only code
  (desktop `Ov_Boot` in OV5) must not be called again later.
- Source: ovlcore.inc header; src/desktop/CLAUDE.md.

## Full segments
- Symptom: link error (segment overflow) or `.assert` in ovl.s ($9000 limit);
  or a build with 0 bytes left that cannot take the next fix.
- Cases: desktop core 0 bytes (sweep 2026-11-13), overlay 3 full with the
  font code (2026-11-19), resident kernal KLO 2 / KIO 1 / KHI 4 (2026-11-25),
  modules 0, 22, 102 without room (dispatcher 8 bytes left, 2026-11-05).
  Room made by moving routines out: 701f096 (Derive), 01feb0c, 01e123c.
- Rule: read `build/<app>/*.map` before adding code; the free-bytes tables in
  the module CLAUDE.md files go stale. Say in the commit what moved out. A new
  kernal module goes into the module table of docs/reference/ARCHITECTURE.md in
  the same commit (the table lagged at 80, then 150: sweeps 2026-11-25, 2026-12-16).
- Check: `make xref`, then grep the segment; the module's number is not used
  twice (modules from 128 are in REU bank 3; $FF is NO_MODULE).

## Nested overlay calls and stack
- Symptom: stack runs over in deep paths (nested folder copy, application start).
- Rule: each nested call takes a frame; an application start uses about 104
  bytes. Sweep 2026-11-05: 164 bytes left with `cp -r` five folders deep.

## Couplings through link order
- Case: InitTextPrompt's code in module 100 after dialog.s (sweep 2026-11-25).
- Rule: comment both ends of any dependence on link order or module position.

## Kernal OvlCall written inline returns from the whole routine
- Symptom: everything after an inline `jsr OvlCall / .byte m, e` in the
  middle of a routine silently never runs (Beta 4/4a: MountAll skipped
  the fonts, Keep and the mount table on every Ultimate start; #87).
- Cause: OvlCall drops the stub's return address and returns to the
  stub's caller (overlay.s header).
- Rule: a mid-routine call goes through its own stub routine
  (`Name: jsr OvlCall / .byte m, e`, then `jsr Name`); inline only as a
  deliberate tail call, marked "(a tail call)".
  With something on the stack (`php`, `pha`) it is worse: OvlCall
  returns to that value and the machine hangs.
- Check: `tests/engine/inline.py` (in `make test-engine`).
- Source: ab3fdbd (introduced), #87 (fixed); again in FE_NTP without a
  server (2026-12-24; it also lacked the I/O: RtcClock needs
  `CPU_PORT` = RAM_IO). VICE has no Ultimate: a new path behind
  `uciPresent` is only tested by a start on the U64.

## The $9F70 scratch is the file engine's during an engine call
- Symptom: a module called through the file engine (FE_*) returns
  X = 0 but its results land nowhere (#87's note buffer, 2026-12-19).
- Cause: FE_WORK = $9F70; argR (the caller's r0-r4) is at $9F7E.
- Rule: a module reached from an engine call keeps its buffers in its
  own bytes (if it calls no other module meanwhile) or past the
  engine's work area (engine.inc's layout), never at $9F70 blindly.
- Source: #87.

## A table in an overlay changed in place
- Symptom: buttons' click areas wander further at every click; the first
  drawing looks right.
- Cause: a routine adds to records in the overlay, counting on a fresh copy.
  OvlGo fetches only when ANOTHER overlay is there: the changed records stay.
- Rule: set values (constant + shift), or a flag next to the records in the
  overlay (0 again with every fetch: pstart.s `placed`).
- Check: read the records before and after three clicks, not the picture
  (tests/lang/settings.py `areas`).
- Source: sweep 28, 2026-12-23.

## A stub that only one module calls needs no resident memory
- When the resident segments are full: a kernal stub (`jsr OvlCall`, two
  bytes) may lie in the module that calls it: OvlCall reads the two bytes
  before it fetches, and fetches the module back afterwards.
- Check: all users of the name in build/xref.txt are in that one segment, and
  no test calls it by its label.
- Source: the C128's KCODE, 2026-12-25 (LendFree, TallPlan ...).

## An import that names another overlay's variable
- Symptom: Settings' language did not set the other rows; bytes of the
  overlay in memory changed.
- Cause: pcompat.s imported `row`, meaning choice.s's, which did not export
  it; ptheme.s did, a variable in overlay 5. The linker is content, the
  address lies in whatever overlay is loaded.
- Rule: a name imported across modules is checked in build/xref.txt (its
  segment: core, or the importer's own overlay); a common name (`row`, `at`)
  is exported under one of its own (`choiceRow := row`).
- Check: `grep -n "export.*NAME" src/PROGRAM/*.s` before importing.
- Source: the language page, 2026-12-24.

## A loop of a program's own in 80 columns
- Symptom: the pointer stands still, or clicks land where it was before the loop.
- Cause: MainLoop draws the soft pointer and calls appMain; a loop with
  GetNextChar does neither, and `mouseUnits` keeps its old value.
- Rule: in the loop, with COLS80, the kernal's extension table + 35 and
  MouseUnits (desktop: LoopMouse; Settings: ptime.s Under).
- Check: grep GetNextChar and pressFlag in src/desktop, src/settings, src/gush.
- Source: sweep 33, Settings' server list, 2026-12-25.

## OvlCall in the middle of running code
- Symptom: a crash, or code skipped, right after a call of a module.
- Cause: `OvlCall` returns to the caller of the stub it stands in, not to
  the code after its `.byte module, entry`.
- Rule: only as `label: jsr OvlCall / .byte MOD, ENTRY`, called with `jsr label`.
  A module made of two sources: its jump list in the one linked first
  (alphabetical), with an assert that it lies at $9D80.
- Check: every `jsr OvlCall` stands directly at a label.
- Source: init.s and startpic.s, the start picture, 2026-12-26.

## A C128 stub under I/O called at the cold start
- Symptom: the C128 stops while starting (a crash, the stack at its end).
- Cause: gate128.s's stubs of `IOCODE` (SetMsePic, the file routines ...) lie
  at $D000-$D8BF, seen with all RAM only; the cold start and the file engine
  run with I/O on.
- Rule: from a module that also runs then, `jsr FarToB0`, `.addr B0_NAME - 1`
  (it keeps the port), not `jsr NAME`.
- Check: NAME's address in build/kernal128.lbl: $Dxxx is under I/O.
- Source: pointer80.s, 2026-12-25.
- **Code added to a module's segment from another file came first** (OVL123, 2026-12-26: the font search ran the wheel's code, geoWrite went back to the desktop). Cause: ld65 puts the segment's parts in the order of the object files, not in that of the entries. Rule: the `jmp` table and everything else of a module in one file, or in a file linked later. Check: the `.map`, the first part of `OVLn` is the table's file.
- **A named label put in place of an unnamed one** (pdrives.s BrowsePress, 2026-12-26: `:` became `BrowseBar:`, so the `bcs :+` before it went to the next `:`, past the scroll bar; #149). ca65 says nothing. Rule: when a `:` goes, look at every `:+`, `:++` and `:-` around it. Check: a real click in the test, not only the key or the wheel (`tests/uci/drvlist128.py`).
- **A call put in before another one lost its argument in A** (GUlliver, 2026-12-31: `jsr ImprintRectangle` before `jsr PaintMenu`, which takes the menu's number in A: open menus kept the colours of what was under them; two test disks had it). Rule: before adding a call, read the header of the next one: what does it take in A, X, Y? Check: the colours in the test's picture, not only the dots (tests/uci/gulliver.py, `papers`).
- **Code after `jsr OvlCall` never ran** (input.s, 2026-12-31: the driver was fetched, its start was not). Cause: as above, OvlCall returns to the stub's caller. Rule: the call in a routine of its own, what follows it in the caller. Check: nothing but `.byte MOD, ENTRY` after a `jsr OvlCall`.
- **A jump one `:` short after code was added** (task.s Popup, 2026-12-31: the task pop-up no longer opened, C64 and C128). Rule: a named `@label` when a branch goes over new code. Check: the pop-up's test after every change in task.s (tests/uci/t1.py).
