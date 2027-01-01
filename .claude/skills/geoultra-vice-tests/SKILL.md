---
name: geoultra-vice-tests
description: GeoUltra's known test-harness pitfalls - VICE and U64 tests in tests/ and tools/dev/harness/, tests/gush/gushvice.py, label clashes between overlays, click coordinates, fixed waits, flaky tests, build stamps. Load before writing or changing a test, when a test fails once but passes alone, and in every code sweep.
---

# VICE and U64 tests: known patterns

## Overlay labels clash (same address, several names)
- Symptom: a test reads or writes the wrong variable; value from another module.
- Cause: overlay labels all lie in $5000-$5FFF; a `.lbl` holds several with one name.
- Rule: read labels with `out.setdefault(...)` (first one wins) or check the
  file; core labels are safe. (Also 2026-12-24: `Unpress`, in four overlays,
  called from tests/desktop80/t1.py: a jump into another overlay's code.) Gush helper took the last of two `lineLen` (the
  module's over the editor's): sweep 2026-11-06 (3).
- Source: src/settings/CLAUDE.md; sweep 2026-11-06.

## Coordinates and constants out of sync with the source
- Symptom: a test that passed yesterday clicks the wrong thing or counts wrong.
- Cases: pages.py TABS and button positions after pages moved (Settings groups);
  d12 clicked paste after "open in new task" joined the menu (89f7376); d3, g20,
  sysfont after drive E grew (4e7b602); e1 had FE_COUNT as a fixed 40 (6223752);
  d23, d31, tasku64 had the REU layout hard-coded (7706775); gu64 shadowed its
  own `out()` helper (e407580, ae5e73d).
- Rule: read numbers from `engine.inc`, `reumap.inc`, labels (`tabX`, BtnDefs)
  instead of writing them; change source and test in one commit.
- Check: grep the test for bare numbers that appear in a source table.

## A check late in a test disturbs state, or never runs
- Symptom: later checks fail only in one order; a question or dialog left open.
- Cases: g25 left rm's question open; d52 read one byte too many (sweep
  2026-12-10 (8)); an early `return` before the last checks.
- Rule: a check must not change selection, path, view, sort, pane, INI keys, or
  restore them; or it goes last. Add a case to the nearest test of its area.
- Source: src/desktop/CLAUDE.md "Tests".

## Fixed pauses instead of waiting for the state
- Symptom: fails 1 run in 5-7, or only under load or in the full regression;
  passes alone.
- Cases: d9 (1 in 7, `settle()` lets VICE run, 4ccb04c); tobasic (CPU port still 7
  after a fixed 4 s, d2fff51); d16 (fixed 5 s for the desktop, sweep 2026-11-15
  (6), 064f694); g18 (#40, 601918e); GetString's RETURN cut short and presses
  before MainLoop took them (#37, #38, 536a6d7).
- Rule: poll a condition (`Gush.until`, wait for keyVector to return, wait for the
  prompt) with a long upper limit and a message; no `sleep`; the VICE must keep
  running while waiting.
- Check: grep new tests for `sleep(` and for fixed run-cycle counts.

## A hook set at an arbitrary PC
- Symptom: a call hangs or crashes depending on where VICE stopped; differs per build.
- Case: y2k test set the PC where geoPublish stopped; a stop in an IRQ or ROM
  routine broke it (23ca832, "the y2k flakiness of the regressions").
- Rule: make calls as a program does: put the stub in appMain ($849B, stub at
  KEY_STUB $C0A0), let MainLoop run it, restore appMain. A stub in low memory can
  be overwritten by the program's own start (d16).

## Builds differ by their stamp; stale outputs
- Symptom: the failure depends on the build; "worked at the previous commit".
- Cause: BUILD_ID (Makefile, time mod 65536) is in the kernal and in the
  hibernation file; layout shifts with it. 30a74a4: the info splash had no
  dependency on VERSION_* and shipped an older version.
- Rule: to compare, build the previous commit in a git worktree and run the same
  test (as DESIGN.md's note on two U64 failures, 543f209). Any generated file
  needs its inputs in the Makefile.

## Tests that run an older build
- Cases: e3u64, e4u64, mntu64 booted whatever cartridge the U64's flash held
  (sweep 2026-11-14 (3)); gu64 fetched the image while a write-back was pending
  and ran an old gush (sweep 2026-11-05 (4)).
- Rule: the test sets up the cartridge or image it tests, or stops.

## Suites and regressions
- A new test belongs in its Makefile suite: six desktop tests were not in
  `test-desktop` (sweep 2026-11-25 (5)); 53134f3 added two to test-desktop-u64.
- `make regression` rebuilds: do not edit src/ while it runs (work in a scratch copy).
- A U64 test: ask the user, never `timeout` it, check MOUNTS.INI first
  (geoultra-rom-and-hardware).
- VICE has no UCI: nothing is read or written there (Settings `noFile`, INI
  text empty); anything with files on the stick needs the U64 tests.
- A started program loads over a result area: drvlettersu64 read FE_TASK's X
  from a place the program overwrote (sweep 2026-12-16 (7)); read results before
  handing control on, or from a safe area.

## DMA from a test stub without I/O
- Symptom: a test's REU stash or fetch through appMain or a trampoline
  "works" but nothing moves; reads show stale RAM (2026-12-19: planted
  bytes never reached the REU, a VICE peek showed "BF BF ... o").
- Cause: GEOS runs with $01 = $30; writes to $DF0x land in RAM.
- Rule: a stub that touches I/O does php, sei, saves $01, sets $35, and
  puts $01 back and plp afterwards (tests/desktop/freshu64.py plant/peek).
- Check: read back what was stashed before trusting a test built on it.
- Source: 36fd75e (#85).

## A kept result hides a change
- Symptom: a suite passes in the main tree for weeks and fails in a
  fresh worktree with the same code (psref, 2026-12-19, #86).
- Cause: the test reused a result from an older build
  (build/harness/print/psref.raw, made before #52's italic/outline).
- Rule: a test that keeps a printout or screen redoes it when the
  cartridge (build/geoultra64.crt) is newer than the kept file.
- Check: grep tests for kept files reused without a date check.
- Source: #86.

## c1541 cuts a sequential GEOS file after a VLIR one
- Symptom: a desk accessory from a test disk shows garbage (GU Folder's gush
  button striped, "d failB" for "Drive B"); its test still passed.
- Cause: VICE's `c1541`, several `-geoswrite` in one call: after a VLIR file
  a sequential one gets only its first block (link 0/255).
- Rule: one `c1541` call a file (gushvice.py, gwtool.py do).
- Check: look at a test's picture, not only at its pass lines; compare the
  loaded memory with the .bin (tests/gush/g7.py).
- Source: found 2026-12-23 with the German GU Folder.

## A routine called by setting PC, wherever the CPU was
- Symptom: a call through a trampoline does nothing, or the program goes wild,
  after an unrelated change (d5's clock, 2026-12-23: after #100 the overlay left
  loaded was another one).
- Cause: the monitor may stop inside a driver or an interrupt: `$01` is $35 or
  $36 there, and the I/O area hides the kernal's RAM at $D000. The call goes
  well as long as it needs nothing from there.
- Rule: a trampoline starts with `sei`, `lda #$30`, `sta $01`; better still, call
  through appMain (KEY_STUB), which runs from MainLoop.
- Check: grep `0x78, 0x20` in tests/.
- Source: tests/desktop/d5.py.

## Suites side by side in one tree: shared work files
- Symptom: a SyntaxError in a hook file, "0 bytes" or missing dots in
  ep1, mp1, psent; they pass alone.
- Cause: tests/print/ (and some others) write the same names under
  build/harness/; a network namespace keeps the ports apart, not files.
- Rule: tests/print/ep1, mp1 and psent one after another, or each in
  its own tree. A fresh worktree also lacks `geos.vsf` (keys, keysde:
  `make conformance` first) and `private/` (d44, y2k are skipped).
- Source: 2026-12-24.

## A press written into pressFlag is lost
- Symptom: once in some fifty runs a click does nothing (a list stays
  open), the steps after it fail, and keys typed on then crash the program.
- Cause: the monitor stops VICE anywhere, also inside the kernal's
  `sei` / lda pressFlag / and / sta; what the test writes there is
  overwritten by the sta. Hardware cannot do this: interrupts are off.
- Rule: `Vice.quiet()` (on until the I flag is clear) before writing
  pressFlag or the key queue; `mem_set` does it itself for mouseData
  ($8505), so write that before pressFlag.
- Source: tests/lang/settings.py, Time page, 2026-12-24.

## appMain written while the C128 reads it
- Symptom: about one run in six, a "System error" box in the middle of a
  C128 test, the steps after it fail; other runs pass.
- Cause: the C128's kernal reads the vector in two instructions (gate128.s
  CallOut); a monitor write between them gives the old low byte with the new
  high one. The C64's `jmp (vector)` is one instruction: safe.
- Rule: write appMain with the CPU stopped at MainLoop (w1.py
  `at_mainloop`).
- Check: a checkpoint on IrqBrk shows the BRK's address.
- Source: tests/desktop80/w2.py, 2026-12-24.

## An old VICE answers for the new one
- Symptom: a test reads nonsense, the same test on another port passes; the PC
  is busy. Cause: a test stopped halfway left its VICE running, which still
  listens on the port, so the monitor talked to that one. Rule: start VICE with
  `vicemon.launch` (the port must be free; VICE ends with the test). Check:
  `ps -eo pid,args | grep x128`. Source: 2026-12-27, nine left from the day before.

## A stand-in for the engine without the pointer's entry
- Symptom: in 80 columns no box on the screen; the CPU loops inside the
  test's own recorder at $7F40.
- Cause: the 80-column desktop calls the pointer's shape at a fixed distance
  from feVec (icons.s Arrow, POINTER80 - FE_ENTRY).
- Rule: a recorder put into feVec has that entry too.
- Check: tests/desktop80/h1.py 80; its `recorder` is the model.
- Source: 2026-12-25.

## A stop from the event queue
- Symptom: a test that waits for its checkpoint goes on at once and reads
  variables that are empty or from before.
- Cause: `wait_event` returns the oldest queued event; `key`, `call` and
  `at_mainloop` leave their own stops in the queue.
- Rule: `v.events.clear()` before the resume, and the PC compared with the
  checkpoint's address. A variable in an overlay is read at such a stop, not
  later: under warp a new minute comes every few seconds and the clock's
  overlay lies over it.
- Check: run the test three times at once.
- Source: tests/desktop80/i1.py, 2026-12-25.

## An address that is in both of the C128's blocks
- Symptom: a program started from a stop "at MainLoop" goes wrong after a
  kernal call that worked (1 run in 4): it runs on in drawing code.
- Cause: the kernal has code at `$E000` in block 1 and in block 0; a
  checkpoint knows only the address. The stop came in graphics.s, with the
  RAM at the top common, and the gate put that view back.
- Rule: with the address, compare `mmuRam` (`$D506`, bit 3 clear: block 1),
  as `at_mainloop` in tests/desktop80/w1.py does. The same with labels: the
  nearest one in kernal128.lbl can be the other block's.
- Check: VICE's CPU history (monitor command `$86`) shows the bytes run.
- Source: tests/desktop80/b1.py, 2026-12-25.

## A fault on the emulated Ultimate (tests/uci/)
- Symptom: a U64 test fails on the stand-in (VICE with a UCI, the
  repository vice-uci), or GeoUltra gets another answer than on the U64.
- Cause: often the emulation: it listed "." and "..", numbered its error
  texts, gave folders a size, renamed over an existing file.
- Rule (the user, 2026-12-25): look at the firmware's source first
  (GideonZ/1541ultimate at the tag of the released firmware, now v3.15a:
  software/filemanager/dos.cc, filemanager.cc, software/filesystem/,
  software/io/command_interface/) and only then call it GeoUltra's fault.
  Wrong in the emulation: mend it in vice-uci with the source file named in a
  comment. In doubt: ask the U64.
- Check: `-uciloglevel 3` (build/uci/vice.log) has each command.
- Source: tests/uci/standin.py, e3u64.py, 2026-12-25.

- **The stand-in's VICE stands still while a test only waits.** Symptom: a
  step (new task, session save) has not happened after 10-25 s, but happens
  when memory is polled. Cause: a monitor request that arrives during it
  leaves VICE stopped until the next one. Rule: standin.py's `pulse` sends one
  twice a second; a test on VICE directly polls. Source: hibtasku64.py,
  2026-12-25.
- **A test passes on the old build.** After a build error the old .crt and
  .reu are still there. Rule: `make ... && test`, and look at the build's
  result first. Source: module 97 too long, 2026-12-25.
- **A new test's file name already exists.** tests/desktop80/s2.py was
  overwritten by a new test; its neighbour's import failed. Rule: `ls` before
  writing a new file. Source: 2026-12-25.
- **Parallel runs share a file.** Symptom: `mnt-ini` empty or missing now and
  then. Cause: the C64's and both C128 runs of one test wrote the same names in
  build/harness/engine. Rule: a folder of its own per run (mntu64.py, SCRATCH).
  Source: 2026-12-25.
- **Two x128 with the emulated Ultimate at once.** Symptom: one of them does
  not answer, or both show the other's state. Rule: `C128_PORT=NNNN`, another
  for each run. Source: side128.py, l1.py, 2026-12-26.
- **Mounts from MOUNTS.INI missing in a test.** Cause: lines without the
  section. Rule: a test's MOUNTS.INI starts with `[drives]`. On the U64 the
  letters are the user's own: a test that needs a drive writes its own file
  and puts the user's back (geoludou64.py needs C). Source: 2026-12-26.
- **Print tests side by side fail.** Cause: they share
  build/harness/print/apps.d64. Rule: through regression.py, which gives each
  a tree of its own. Source: 2026-12-26.
- **A click only closes a menu.** Symptom: a menu's box never opens. Cause:
  another menu was still down, and the press was spent on closing it. Rule: a
  click on empty ground first, then the menu. Source: l1.py, 2026-12-26.
- **A test on the U64 leaves GeoUltra running.** Then a deploy is refused and
  the user's restored session can be overwritten. Rule: the test stops it at
  its end, before the user's files go back. Source: geoludou64.py, 2026-12-26.
- **The PC set at any moment.** Symptom: a hook that stops VICE and sets the PC
  to its own code fails now and then, or in 3 of 4 runs, with a machine gone to
  BASIC. Cause: the stop was inside the kernal's work (an overlay, a driver).
  Rule: first run to `MainLoop` (sp5.py's mainloop()). A temporary breakpoint's
  hit can get lost on a busy PC: a permanent one, the PC polled, then deleted.
  Source: sp5.py, start.py, 2026-12-26.
- **A change that "breaks" a test may only move a byte.** GU Folder zeroed
  `$05FB` for weeks; it showed when gush's code shifted (#143). Rule: compare
  the damaged address in main too before blaming the new code. Check:
  tests/lang/tools.py compares the memory under a desk accessory.
- **One tree fails, a fresh one passes.** Symptom: a program "crashes" in one
  tree only. Cause: a file under build/ was overwritten by hand (`xxd a b`
  writes into b; psw.bin was a hex dump). Rule: compare build/ with a fresh
  worktree's before looking for a bug; `cat FILES | xxd`. Source: 2026-12-26.
- **A routine put in appMain, read after a fixed wait.** Symptom: a value is
  the one of the read before (drive B named as drive A), and the next calls
  do nothing. Cause: on a busy PC the desktop had not run the code at $849B
  yet; the next stub then saved that code's address as the desktop's. Rule:
  clear the result first, then wait until $849B holds the desktop's address
  again (hibmoveu64.py, turn()). Source: 2026-12-28, one regression of many.
- **A C128 test on yesterday's kernal.** Symptom: a fix does nothing on
  GeoUltra128, or an old fault "comes back". Cause: `make` builds the cartridge
  but not `build/system128.reu` and `build/load128.bin`, which start128.py uses.
  Rule: `make build/system128.reu build/load128.bin` before a single C128 test
  (the suites do it). Source: openfile.py, 2026-12-29.
- **VICE stops a little after a checkpoint's event.** Symptom: registers and
  memory put back after a stub, yet the program crashes at once, or not every time. Cause:
  the CPU ran on past the stub's end (or into a waiting interrupt) before the
  monitor had it. Rule: a stub run in a stopped program ends in a `jmp` to
  itself, with interrupts off. Check: PC and `$01` after wait_event.
  Source: tests/lang/packs.py, 2026-12-29.
- **A mouse set in memory is not a mouse.** Symptom: a test clicks and moves by
  writing `mouseData` and `mouseXPos`, and passes; on the real machine the mouse is
  dead. Cause: such writes work with interrupts off too, the driver's reading does not
  (a program's start runs with interrupts off). Rule: for a program with a loop of
  its own, change the driver's old pot value (C128 `$FD0C` in block 1) and look
  whether `mouseXPos` follows. Source: tests/uci/example.py, `columns`, 2026-12-30.
- **A word looked for on the screen is found inside another one.** Symptom: a language test
  fails in one language only, far from the cause (Settings: `y2k=off` missing in Italian,
  another serial number in Polish). Cause: "no" is in "Anno 2000", "z dysku" in
  "z dysku start."; also a number is not the first word in every language. Rule: give the
  click an area without the labels, or `lowest=True`; compare with the numbers as `#`.
  Source: tests/lang/settings.py, gush.py, 2026-12-30.
- **RAM block 1's page 0 is not the zero page (C128).** Symptom: `graphMode` read as 0 in
  80 columns, a fault looked for that is not there. Cause: `mem_get(..., APP)` reads block 1;
  the zero page and the stack are block 0's. Rule: those with the default bank ("ram" of
  Vice128). Source: #160, 2026-12-30.
- **A test's scratch bytes are not free on the C128.** Symptom: a test fails on x128 only,
  after a change to something else; it reads back odd values (159). Cause: `$C0A0` in the
  information page, free on the C64, has kernal code there (INFOCODE, since #160). Rule: on
  x128 use `$02D0` of block 1 (gushvice.py `KEY_STUB`, w1.py `STUB`; standin.py changes the
  address by itself). Source: tests/engine/autou64.py, 2026-12-30.
- **A vector written from outside can be read half old, half new (C128).** Symptom: "System
  error near $0309" now and then, `appMain` 0. Cause: gate128.s `CallOut` reads the vector's
  bytes one after the other, interrupts off; only a monitor or REST write gets between.
  Rule: no write while the PC is in `CallOut` (standin.py `Machine128.write` steps past it).
  Source: hibmoveu64.py, 1 run in 15, 2026-12-30.
- **With `-warp` the moment is over before the test is connected.** Symptom: "timed out" at
  `wait_event`, by the computer's load; the program itself runs. Rule: no `-warp` when the
  checkpoint is in the start (3.10 cannot switch it on later). Source: tests/smoke/load64.py.
- **A crashed test has no FAIL line.** Look for `Traceback` and `make: ***` in the logs too.
- **c1541 writes only the first block of a sequential CVT that follows a VLIR one.** Symptom: a program
  or accessory crashes in what is all zeros behind its first 254 bytes. Rule: `-geoswrite` the
  sequential files first. Source: tests/uci/gulliver.py, 2026-12-30.
- **A key helper that calls the desktop's `Key` crashes in another program** (`w1.Tasks.key`). Rule: put
  keys in the queue (`press`), or call what `keyVector` holds. Source: tests/uci/placebox.py.
- **A submenu that closes at once in a C128 test.** Symptom: the menu bar is there, the
  submenu is not. Cause: `click` presses and lets go at the same place; GEOS has put the
  pointer into the submenu by then, letting go puts it back on the bar. Rule: in menus
  `d.mouse(x, y)`, a press alone. Check: `menuNumber` ($84B7) is 1. (tests/uci/guru.py, 2026-12-30)
- **A date that is tomorrow.** VICE runs fast, and GEOS's clock with it: a test of an hour can pass
  midnight. Compare with GEOS's `year` ($8516), not with the PC's. (tests/uci/gulliver.py, 2026-12-30)
- **Two test runs in one tree.** Symptom: an address of another run's web server in a page (64 favs: the search
  went to a port nobody in that test had). Cause: a part was run again while the set was still busy in the same
  tree, and both use the same stick in build/uci/gulliver-64. Rule: one run per tree and machine at a
  time; a repeat goes into another copy. Check: `grep` the strange port in the other logs. Source: 2026-12-31.
- **A pointer read between its two bytes.** Symptom: a message that is on the screen reads as rubbish. Cause: the
  test stopped the machine between `sta note` and `sty note + 1`. Rule: read such a word again when its value
  cannot be right. Check: tests/uci/gulliver.py `said`. Source: 2026-12-31.
- **One label, two modules.** Symptom: a variable reads as nonsense in a test, on one machine only. Cause: ld65's
  label file has local labels too; `count` stood in menu.s and in ansi.s, and the last one won. Rule: a name that a
  test reads is used once in the program. Check: `grep -c "\.name$"` in the .lbl file is 1. Source: guru, 2026-12-31.
- **GeoUltra128 tested as it was hours ago.** Symptom: a change has no effect on the C128 in VICE, or a request
  put at a label's address stays there; or old tests pass that should not. Cause: plain `make` builds the cartridge, but
  the harness starts `build/system128.reu`, which only `make system128` renews. Rule: `make && make system128` before a
  C128 test run by hand. Check: `system128.reu` is newer than `kernal128.lbl`. Source: keypointer128.py, 2026-12-31.
- **A VICE left running fills the disk.** Symptom: no space left, one log of
  34 GB (a line for each hit of a breakpoint on `$DC01`). Cause: harness.py
  and vdc.py started VICE themselves, so it did not end with its test. Rule:
  every VICE with a monitor through `vicemon.launch()`: it ends with the test,
  and at a file of 256 MB (MAX_FILE). Check: `grep -rn 'Popen' tests tools/dev`
  for a VICE with a log file of its own. Source: 2026-12-31.
