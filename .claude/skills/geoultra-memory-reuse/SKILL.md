---
name: geoultra-memory-reuse
description: GeoUltra's known bugs from memory reuse - buffers shared by pages or overlays, state computed once but used per pane, BSS assumed zero. Load before changing or adding buffers, BSS or overlay variables, pane or page state in the desktop, Settings or the kernal, and in every code sweep.
---

# Memory reuse: known patterns

Rule (the user, 2026-12-18): for every buffer or variable, know who
writes it, who else may find another's leftovers in it, and wipe it or
mark it (an owner flag) before reuse.

## BSS is not cleared at a program's start
- Symptom: wrong values on the first use only; differs between VICE
  and the U64.
- Cases: Settings Load, iniSkip (2026-11-13: the first row read was
  wrong on the U64); Settings bpath (#76: the new-image form showed
  garbage).
- Rule: every BSS variable read before it is written gets set in the
  start routine (Load, init), with a comment naming why.
- Check: for a new `.res` in BSS, grep its first read and its first
  write; the write must come first on every path.

## A buffer shared by two pages or overlays
- Symptom: one page shows another page's text (a path, an INI value).
- Case: #76, Settings' bpath, the Drives page's browser buffer, kept
  in the core for room, also used by the Start page (pstart.s Down,
  BrowseStart). Fix: bOwner (settings.s), set by the owner, cleared by
  the borrower; the owner checks it before trusting the contents.
- Rule: a buffer imported by more than one page or module gets an
  owner flag or is rebuilt before each use; comment at both ends
  ("hidden coupling", CLAUDE.md).
- Check: `grep -n "\.import.*<buffer>" src/` - more than one
  importer: who writes it, who assumes it?

## State computed once for the screen, used per pane
- Symptom: with two panes, one pane draws in the other's place.
- Case: #77, the icon view's gridCard computed by Derive (IconLayout,
  overlay 1) for the pane active then; Other/SetGeom swaps panes
  without it. Fix: IconLayout keeps gridMargin, SetGeom sets gridCard
  = listL/8 + gridMargin.
- Rule: every geometry or layout value used while drawing a pane is
  either in the swapped pane block (list.s PANE_VARS, SwapPane) or set
  by SetGeom.
- Check: for a variable used in ListDraw's paths, is it in PANE_VARS,
  set by SetGeom, or truly the same for both panes?

## One setting for both panes, redrawn for one
- Symptom: the other pane keeps showing the old view.
- Case: #77, viewMode is one for both panes; View redrew only the
  active pane. Fix: panes.s DrawOther.
- Rule: a change to a shared setting redraws both panes (Other, Plain,
  Other) or both from memory.

## The REU keeps its contents over a reboot
- Symptom: a fresh start on the U64 finds the last session's state; in
  VICE all is well (its REU starts empty).
- Cases: the lending table (2026-12-16: hibernation saved 6.4 MB); the
  file engine's state with its magic "FE" (2026-12-24: the desktop opened
  `/b`, no longer mounted; old handles open).
  The other way round (#109, 2026-12-24): what is written only on the good
  path is noise after a power-on (the home path and the mount table, when no
  home folder was found: the start hung). Test the failing path with a
  random REU too.
  And the request of "open in new task" (#55, 2026-12-24): only the popup
  cleared it, so after a power-on the desktop took noise for a path and
  searched for its end for ever (no menu bar, no pointer). A search for a
  zero byte in data from the REU always gets a limit. Random bytes alone
  hid it (a zero came soon): test with a REU and a RAM without any zero
  byte (tests/desktop/d66.py).
- Rule: state in the REU that must not outlive the session is cleared in
  init.s LendClear, before HibResumeOvl (a resumed session brings its
  own bank 1). A magic number shows only that it was set up once.
- Check: for each table in reumap.inc: who clears it at the cold start?

## Leftovers in the C64's own areas
- Symptom: a ROM routine waits for ever, or behaves as if a device
  were busy.
- Case: #71, the boot loader's code in page 2 left the ROM's RS-232
  flags ($02A1, ENABL) set; LISTEN waited in $F0A4. Fix: init.s clears
  ROM_ENABL. Clearing all of pages 2-3 broke the test harness (it uses
  page 3): clear only what the ROM reads.

## Text left from a dialog after Cancel
- Symptom: a cancelled text dialog still changed the value.
- Case: #76, DBGETSTRING edits its buffer in place (fName); Cancel
  kept the typed name. Fix: AskName copies it first and puts it back
  on CANCEL.
- Rule: every DBGETSTRING on a live value works on a copy, or restores
  it on CANCEL.

## REU assumed clean (VICE hides it)
- Symptom: "<garbage> refused to run" at the first start of a fresh
  install on a real machine (Werner Weicht, Beta 4).
- Cause: the refusal note in REU bank 17 was cleared only on the path
  with a GEOULTRA folder; after a power-on the REU holds random bytes.
  VICE's REU image is built zeroed by the harness, so no VICE test can
  see it; the U64 tests always run with a home folder.
- Rule: every REU area the kernal or desktop reads before writing is
  cleared on every cold-start path (with and without home folder or
  Ultimate), not only on the usual one.
- Check: grep each REU area's readers; follow MountAll's early exits.
  Planned: VICE tests start with a filled REU, a U64 fresh-install test.
- Source: efb0ebd (and e7bc09d, the same note after a power-on).

## Banks given away before their owner has saved them
- Symptom: (found by reading) a DNP drive with unsaved changes made
  larger: its image on the stick gets blocks of another drive.
- Cause: FE_RESIZE's check for room ran the real search (Banks0), which
  since #91 moves other drives over this drive's banks, before Mount had
  written it back. A check that became an action when the routine behind
  it learnt to move things.
- Rule: a check before the work only counts (enginecompact.s Room);
  whatever moves or frees memory comes after the owner's write-back. When
  a routine gets a new side effect, look at every caller.
- Check: callers of Banks0/Compact; tests/engine/resizemoveu64.py.
- The same sweep: a task arriving after a switch kept a drive that
  another task had unmounted (Resync skipped empty entries).
- Source: twenty-seventh sweep, 2026-12-23.

## One copy in the REU, its owner's mark in each task's RAM
- Symptom: after a task switch a DNP drive counts another drive's free
  blocks; a write marks blocks in the wrong map, PutDirHead puts the wrong
  header and map on the disk (#95).
- Cause: a switch swaps all 64 KB of RAM, not REU bank 1: natLoaded (whose
  BAM is in the working copy) came back as it was, the copy did not.
- Rule: a RAM variable that says what an REU area (or chip) holds is
  worthless after a switch: clear it, or read the area again, in Resync
  (enginecompact.s). What the program had in memory is bamDrive's, not
  always curDrive's.
- Check: for each REU area shared by tasks, which RAM variable describes
  it, and who sets that in Resync? tests/engine/taskbam.py.

## A test on "something is shown" that also stops its neighbours
- Symptom: a file copied from drive E onto a DNP: its blocks free in the
  target's map, the next file written over it (since Beta 1).
- Cause: while E is shown (sysActive) the driver skipped the map's working
  copy for every drive, meant only for E's own slot.
- Rule: a global "mode" flag needs the drive it is about beside it
  (sysSlot). A routine that writes what is in memory (PutDirHead) checks
  whose it is: natLoaded, bamDrive (task.s OvCommit).
- Check: tests/gush/g27.py, tests/engine/taskbam.py; after every test that
  writes on a DNP, `problems(image)` of tests/drives/dnpmap.py.

## A register the other path happened to set
- Symptom: a DNP made smaller kept the old last track in its map.
- Cause: SysRAMOp's command (Y) was only set on the way for "larger".
- Rule: at a label that two paths reach, set every register the call
  needs; test both paths by the result on the disk, not by the size shown.
- Source: enginesize.s Resize, 2026-12-23; tests/desktop/d61u64.py.

## The background screen used as a buffer
- Symptom: noise where a box was, after it closes.
- Cause: the kernal takes what is behind a box from $6000-$7F3F, whatever
  dispBufferOn says; psw's prolog record lay there and grew (#86).
- Rule: an application that uses that memory calls ImprintRectangle for the
  screen before a box that follows such use (psw.s Imprint).
- Check: a screenshot just after the box closed (tests/print/psc64.py).
- Source: the user's retest, 2026-12-23.

## Lasting state in the REU shared by all tasks
- Symptom: back in a task, the desktop showed the other task's folder.
- Cause: a task switch swaps the 64 KB of RAM only; the file engine's
  current folder (FE_CWD, REU bank 1) stayed the other task's.
- Rule: state in REU bank 1 that belongs to a task is kept per slot at a
  switch (taskcwd.s; the VIC, the palette and the BAM likewise).
- Check: tests/desktop/d23.py asks the engine (FE_PWD), not the screen.
- Source: #99, 2026-12-23.

## An argument register not set before a GEOS call
- Symptom: desk accessories left an empty "foreground buff" file.
- Cause: GetFile passes r10L on to an accessory; the desktop and gush left
  in it whatever the file engine had put there (HG2G: must be 0).
- Rule: set every register HG2G lists for the call, also those "no longer
  used": old programs still read them.
- Check: put a wrong value in the register on the way (tests/desktop/d46.py).
- Source: #80, 2026-12-23.

## A list's selector changed by the redraw
- Symptom: the favourites' new order was gone after reboot fresh.
- Cause: `which` (side.s) says which of two lists a routine works on; the
  redraw between the change and the save walks both and leaves it on the
  other, so the recent list was saved instead.
- Rule: a shared selector is kept over any call that draws, or passed on.
- Again the same day: Settings' language row asked `row` after the page was
  drawn (pcompat.s Ov_LangPress); it compares the choice itself now.
- Check: read the file that was saved, not the screen (tests/desktop/d64.py).
- Source: the user's hand test, 2026-12-24.

## A flag tested after a compare in between
- Symptom: `cp` of 40 files copied none and said nothing.
- Cause: `lda name,y / cmp #'/' / ... / beq @end`: the end of the text was
  asked after the compare, whose Z it then was.
- Rule: test for the end right after the load; a `sta` keeps the flags, a
  `cmp` does not. A loop that cannot fail silently says so when it does.
- Check: a test that looks at the files, not only at "no message"
  (tests/gush/g28.py).
- Source: #89, 2026-12-24.

## A pointer in r2-r9 handed to a dialogue past another call
- Symptom: New folder began with an old path, and OK found an empty name.
- Cause: DBGETSTRING read its line's address from r5; `Dialog` first
  colours the box's area, which in 80 columns destroys r2-r5.
- Rule: a dialogue table names a zero page variable of the program's own
  (`nameInput`), not r5, unless DoDlgBox is the very next call.
- Check: grep the tables for `, r[0-9]`; the string pointer ($24) while the
  box is open (tests/desktop80/n1.py).
- Source: the user's C128, 2026-12-25.
  Again in Settings 80 the same day: ColorRectangle itself takes r5 (HG2G does
  not list it); s2.py types a name into a box.

## A pending flag cleared without what the flag stood for
- Symptom: the pointer stayed an hourglass after switching to two panes.
- Cause: ListRead leaves the hourglass on (`IdleKeep`) when a sort is due
  (`sortPending`), and whoever sorts calls `Idle`; panes.s's Sorted cleared
  the flag and sorted, without it.
- Rule: a routine that clears a "still to do" flag takes over everything
  the flag's owner left to it; look at each place that clears it.
- Check: `grep -n "sta sortPending" src/desktop/*.s`; tests/desktop80/p1.py.
- Source: src/desktop/panes.s, 2026-12-25 (also in Beta 5).

- **An overlay called from INIT code changes r0-r15.** Symptom: of the images
  in MOUNTS.INI only the first was mounted. Cause: a module called at the end
  of a mount used `r1`, ParseList's place in the text. Rule: before calling a
  module from mount.s or init.s, look which of r0-r15 its callers hold; the
  module saves them. Check: tests/engine/mntu64.py ("A and B as they were").
  Source: #116, 2026-12-25.

- **In 80 columns `$6000-$7F3F` lies behind the boxes too.** Symptom: rubbish
  where a box of GU PostScript was. Cause: a buffer at `$7B40`, harmless in 40
  columns (rows below the box), is lines 87-99 in 80. Rule: imprint after the
  last use of the background screen's memory, on both screens.
  Source: psw.s Imprint, #131, 2026-12-26.

- **A register that chooses a sub-function, not set by one caller.** Symptom:
  gush's `reboot` answered "error 0" and stayed. Cause: FE_REBOOT got a mode in
  Y (0 afresh, 1 and 2 keep the session) after gush's call was written; Y held
  what HistSave left. Rule: when a call gets a new input, set it in every caller
  (grep the FE_ name in all of src/). Check: tests/gush/gu64.py's last part.
  Source: gush/sys.s CmdReboot, #134, 2026-12-26.

## A kernal variable that still holds the program before's value
- Symptom: the buttons of Settings' Drives page do nothing, all else works;
  some time later they do again.
- Cause: the page told the wheel from a click by `keyData`, which keeps the
  last key code: $FE/$FF after the wheel was turned in the desktop. Every click
  was taken for the wheel until another key was pressed.
- Rule: what tells two kinds of event apart is set by both, not only by one
  (settings.s `Press` clears `keyData`, `Wheel` has it set).
- Check: a test that puts the other event's value there first (tests/settings/wheel.py).
- Source: the user's C128, hand test of 2026-12-27.
- **The slot's picture, two users** (task.s AskBox and the automatic save, 2026-12-27): on the C128 DlgScreen
  keeps the picture under a box in slot bank B (task128.s Out), and the automatic hibernation puts the picture
  there too, 30 s after the last key, from the box's own MainLoop: the box came back as "the picture under it".
  **Rule:** before MainLoop runs (DoDlgBox) while something of yours lies in a slot bank, keep hibLimit at 0.
  **Check:** `grep "177, 0"` and what runs until the 177, 3 after it; tests/uci/h1.py makes the save due.
- **GetText's zero, one past a table.** Symptom: gush crashed the second time its
  console started. Cause: GetText puts a zero into the last byte of the buffer it is given, used or
  not; the buffer was the end of the font, and the byte after it code. Rule: give it a byte
  more than you want, with nothing else in it. Check: an assert on the place
  (src/inc/gushletters.inc). Source: 2026-12-29.
- **Read, change, write back: after a read that failed.** Symptom: an address book with one entry where there
  were many. Cause: BoardsLoad left an empty buffer when the file could not be read, and BoardKeep added its line and
  wrote that. Rule: the read says so (C) when it failed other than by "no such file", and the writer
  gives up then. Check: `grep` each caller of a load that is followed by a save. Source: sweep 37, 2026-12-31.
- **One "stopped" for two moments.** Symptom: RUN/STOP just after a file had come deleted it. Cause: the
  "a file is coming" flag stayed set for the board's farewell, after the file was closed, and the stop routine deletes
  whatever that flag belongs to. Rule: when a state outlives its file, the stop routine asks which part it is in.
  Check: a stop in every state of a transfer (tests/guru/punter.py late_stop). Source: sweep 38, 2026-12-31.
- **Clicks that work only after a menu.** Symptom: a click did nothing in GUru until its menu had been opened once.
  Cause: a program that calls neither DoMenu nor DoIcons at its start has no `mouseVector`; nothing else sets it.
  Rule: such a program calls StartMouseMode itself (C clear). Check: a test's first click, before any menu
  (tests/uci/guru.py "the board, by a click"). Source: 2026-12-31.
- **The menu's action takes the page's buffer.** Symptom (by reading): GUru's address book overwritten with a copy of
  the screen. Cause: the top menu works on every page; its action used $6000, reloaded only on the list's page, not
  on an entry's. Rule: who writes a buffer back to a file loads it anew first, and a shared action restores it for
  every state that uses it. Check: each menu action in the middle of each page's input (tests/uci/guru.py new).
  Source: sweep 39, 2026-12-31.
- **One byte for several requests.** Symptom (by reading): CTRL + a cursor key stopped the print queue. Cause: `sta
  taskReq` over another's bit. Rule: a request is `ora`ed in, or its taker does the others' work each time too
  (task.s Popup). Source: sweep 39, 2026-12-31.
- **"This slot's banks are free", while they are not.** Symptom (found before it went out): with four drives in use a disk
  image gone into was loaded over drive D's own REU banks. Cause: the search for free banks (module 68 `First`, 169
  `Other`) leaves out drive `mSlot`, right for a mount, whose old image is unmounted first; a borrowed slot's drive is
  still there. Rule: who loads for a borrowed slot sets mSlot to 4 meanwhile (module 90 Enter). Check: with four drives in
  use, compare each drive's banks with its image file afterwards (tests/uci/programs.py 64). Source: 2027-01-01.

## State that only one way in sets up
- **Symptom:** works after the normal start, not when another program starts
  it with a document or an address; going to the start page "cures" it.
- **Cause:** a variable read or found by one screen (GUlliver's start page
  looked up the gateway), while a second way in skips that screen (GUru
  opens GUlliver on an address): gateHost stayed empty.
- **Rule:** what the whole program needs is set up in its start code, not in
  the page that happens to come first.
- **Check:** list the ways in (desktop, a document, another program, back
  from hibernation) and test each with a case that needs the state (https,
  not only http).
- Source: GUlliver from GUru, 2027-01-01 (tests/uci/gulliver.py board).

## An answer that one kind of place leaves out
- **Symptom:** gush's `ls -l /usb0` showed "(Graphics)" behind every file
  after an `ls` of a drive; right when it was the first `ls`.
- **Cause:** FE_READDIR fills the short name on GEOS drives only; on the
  Ultimate it leaves the buffer as it was, and gush printed it.
- **Rule:** empty an optional output before the call, each time in a loop.
- **Check:** ask for the kind that fills it first, then for the other.
- Source: ls.s, 2027-01-02 (tests/uci/gushdevices.py).
