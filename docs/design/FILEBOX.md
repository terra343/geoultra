# Programs' file boxes (DBGETFILES), the new design (#62)

Status: design, 2026-12-16; nothing built yet. Issue
[#62](https://github.com/xahmol/geoultra/issues/62) (Bruce Thomas).

## The user's decisions (2026-12-16), all before 1.0

1. **Longer list:** the whole list in the REU instead of GEOS 2.0's 15
   names; arrows that repeat while the button is held; buttons for the
   top and the end.
2. **Taller box:** grown downward only, 9 rows instead of 5; the
   program's own text and buttons stay where the program put them. Back
   to 5 rows when it does not fit or the program has items below the
   list. A setting, on by default.
3. **Sorted:** folders first, then names A-Z (case ignored). A setting,
   on by default.
4. **Extras:** typing a name's first letters jumps to it; a double click
   opens (already there: OvGfPress, as GEOS 2.0); the selected file's
   size and date.
5. **Drive letters for programs that do not ask for them:** known
   programs adapted in memory when they load, as the year-2000 fix does
   (y2k.s): geoWrite, geoPaint, geoCalc, geoFile, geoChart, geoMerge,
   English and German, byte-checked. Other programs keep a box without
   letters. A generic drive remap was rejected: a program's own drive
   (its overlays) and files it keeps open would move with it.

Tested with the original programs, the MegaPatch 3 versions and Werner
Weicht's four-drive versions (his patch texts and notes:
the user's `~/geos-dev/german/apps/4_Lfw_fuer_Geos/4_Lfw_fuer_Geos.d64`).

## Background: who switches the drive

- **GEOS 2.0 programs** keep their own drives. geoWrite 2.1 (mist64/geowrite,
  `appDrive`, `docDrive`, `setDocDrive`) switches back to its document
  drive after the box and opens the name there; its Disk button toggles
  A and B. A drive chosen inside the box is lost (error 1:05, the user's
  test 2026-11-13).
- **MegaPatch 3 versions** set DBSETDRVICON (bit 6 of the DBGETFILES
  byte) and take the answer $88-$8B (drive with bit 7): they switch their
  own drive and open the box again. GeoUltra draws letters for them
  (module 87, drvlist.s). MegaPatch 3 itself replaces the box for every
  program by a larger one (up to 255 files, sorted, typing, partition
  choice through the program's Disk icon), but shows drive icons only on
  request (area6510 e.GetFiles*.txt, -_G3_NewDlgBox; behaviour reference
  only).
- **Weicht's "4 Laufwerke für GEOS"** (1996, free for many years, as
  Werner wrote on #62, 2026-12-16; the
  geoWrite 64 part from Falk Rehwagen's patch): changes the German
  programs' own code (Patch System), for GEOS 64 and 128: the Drive
  button steps through A-D, the box shows the drive letter where the
  disk name was, "create new" shows drive and disk name. geoPublish
  could not be adapted in 1996 (his notes), but he later adapted it for
  four drives for MegaPatch 3 (#62, 2026-12-16): the MP3 geoPublish
  asks for drive buttons too. Starting with a document only from A/B.
- **GDOS64** (darkvision; Werner's pointer, #62, 2026-12-16): the box
  reads about 85 names at a time, with next/previous to read the next
  or the earlier group, so the number of files is limited only by the
  drive's directory (296 on a D81). GeoUltra keeps the whole folder in
  the REU instead (1920 entries, more than any CBM directory holds: a
  D81 296, a native partition's directory as many as the user makes),
  so no paging; to be compared with GDOS64's behaviour (area6510
  sources, behaviour reference only).
- **Wheels** keeps GEOS 2.0's box size, holds the names in expansion RAM
  and shows a window of them, four arrow parts (top, up, down, end), a
  double click (mist64/geos dlgbox1h/1j, `wheels_dlgbox_features`;
  behaviour reference only).

## Today's code

`src/kernal/dialog.s` DbGetFiles (IOCODE): FindFTypes into `fileTrScTab`
(15 x 17 bytes), folders on native drives taking places of the same 15
(GfFolders, GfScan), 5 rows of 14 pixels, the arrows icon (module 11),
presses in module 100 (OvGfPress, double click), letters in module 87.
KEXT and the resident kernal are full: new code goes into modules
(152 of about 254 module numbers are used).

## Design

### The list in the REU

- **Place:** REU bank 17, `$0000-$EFFF` (the ROM mirror's last bank,
  unused below `[serials]` at `$F000`; check mkimage's layout before
  taking it). 60 KB: 32 bytes an entry gives 1920 entries; the cap is
  1920 (the user, 2026-12-16: all that fits; more: the first 1920, a
  note in the info line).
- **Entry (32 bytes):** name (16, padded with $A0 as in the directory),
  kind (0 file, 1 folder, 2 ".."), GEOS type, size in blocks (2), date
  (year, month, day, hour, minute), the directory entry's track/sector
  and index (folders: entering; the info line), spare.
- **Owner:** the task number and a generation count in bank 17 beside
  the list. A task switch while a box is open, and another box in the
  other task, overwrite it: a box whose owner no longer matches reads
  its directory again (its position by name).
- **Reading:** the box's own scan (Get1stDirEntry/GetNextDirEntry), with
  FindFTypes' rules: the GEOS type in r7L, the permanent name prefix in
  r10 (the file's header block, as FindFTypes reads it). While it reads
  (the user, 2026-12-16): the hourglass and a running count in the empty
  list ("reading... 340 files"), drawn after each directory block; a
  count, not a bar, as the total is not known before the directory has
  been read.
- **fileTrScTab:** after every move the 15 names around the window are
  copied there as GEOS 2.0 would have them (programs that look there
  after the box find names); r5's buffer holds the selected name as now.

### Sorting

Folders first (".." on top), then names, case ignored, when the setting
is on (`[system] boxsort=on`, default on); directory order when off. An
index of 2 bytes an entry, sorted in the REU in chunks through a page
buffer (diskBlkBuf is free while the box reads). Target: 300 files in
under a second at 1 MHz (the II+), measured in VICE.

### The taller box

- **Rows:** 9 rows' height instead of 5 (`[system] boxrows=9`, a
  setting, default 9; 5 is GEOS 2.0's box): 8 names and the info line.
- **Grown downward:** the box's bottom goes 56 pixels lower (4 rows of
  14). At GEOS 2.0's default position (lines 32-127) it ends at 183, the
  shadow at 191. The program's items keep their offsets from the box's
  top left; the list's bottom strip (letters, arrows) moves down with
  the bottom.
- **Fallback to 5 rows:** the box at its own position and the new bottom
  (with shadow) below line 199; or any item of the dialog table
  (icons, texts, GETSTRING, a second list) placed below the list's top
  plus 5 rows. Not detectable: a program's own routine (DB_USR_ROUT,
  DBOPVEC, otherPressVec) drawing there; the setting is the way out.
- **The extra strip:** saved to the REU before the box is drawn and put
  back by RstrFrmDialogue, after the program's own recovery, so
  programs that recover only their declared box leave nothing behind.

### Moving through the list

- **Arrows:** a picture of six parts of 10 pixels (top, page up, up,
  down, page down, end; page keys from Spike Dethman's geoPack, the
  user 2026-12-16) in the bottom strip beside the letters (letters
  4 x 13 pixels from x 3, the arrows from x 56 to 116: within the
  124-pixel box). Not an icon since 2026-12-16: the kernal flashed the
  whole icon on a click (the user's U64); module 155's strip press goes
  to module 161 (GfArrow), which inverts only the inside of the part
  pressed while it works, and leaves the dialog's icon slots to the
  program. Held: after 0.4 s a row (or a page) every 0.05 s (jiffies,
  so turbo does not change it) until released.
- **Typing:** without a key routine of the program's own (as GfKeys
  now): up to three letters typed within a second select the first
  name that starts with them; cursor up/down move one row; RETURN opens
  (on a folder: enters it), DEL goes up a folder.

Stage 4 as built (2026-12-16): module 162 (OvGfKeys, through the
resident GfKeys stub) takes the list's keys: RETURN and DEL as before
(moved from module 152), cursor up/down, and '0'-'z' typed: the letters
in gfTyped (3, upper case), gfTypeN, gfTypeT (frameCount, so 50 frames
is a second whatever the turbo) in IODATA; a new start after a second
or after three letters; the first entry in the list's order whose name
(a folder's after its "/", ".." never) starts with them, case ignored;
none: the selection stays. The window follows the selection (Show).
Module 152 now installs GfKeys whenever the dialog has no key routine
(before: only with folders listed); with an OK icon DbKey calls GfKeys
first and presses OK on RETURN when GfKeys did not take it. A program's
own keyVector (and a DBGETSTRING's) is left alone. Test: filebox.py
(typing f3, F15 a second later, cursor keys, a letter no name starts
with, f40 to the end).

After the user's hand test of 2026-12-18 (#62, list 1, test 1): RETURN
did nothing in geoWrite's box, which has OPEN but no OK (GfKeys was the
keyVector, and took RETURN only on a folder). Module 152 now installs
DbKey (resident, dialog.s) instead of GfKeys: the list's keys first, then
RETURN presses OK, or OPEN when the box has no OK. And cursor up/down
redrew every row; Show (module 162) now inverts the old row back and the
new one when the window does not move, and draws the rows only when it
does (quicker at 1 MHz). Test: filebox.py (the inverted rows after the
cursor keys; RETURN in a box with OPEN and no OK). DbKey's 16 bytes
leave the resident CODE segment 2 bytes.
- **Info line** (the user, 2026-12-16): the taller box shows 8 rows
  and, below them, the selected file's size (blocks, as the desktop
  shows it) and date; the 5-row box has none (no room).

### Drive letters for known programs

- A table per program version: its class name (as y2k.s recognises
  them at LdApplic), bytes that must match, and where it keeps its
  document drive (geoWrite 2.1: `docDrive`; the place per version to be
  found from mist64/geowrite and in tests).
- A letter click in such a program: the program's document drive set to
  the chosen one, SetDevice/OpenDisk, the list read again, the box's
  disk-name text drawn anew (to check per program: what the text
  points at). Werner's versions are recognised by their changed bytes
  and left alone (their own Drive button does it); MegaPatch 3 versions
  ask anyway.
- Not for geoPublish at first (its publication stays open while it
  places text or pictures; to be checked). Werner's MegaPatch 3
  geoPublish asks for drive buttons itself, so it gets the letters
  anyway.

Stage 5 as built (2026-12-16; the user's decisions that day: a letter
works as the program's own Drive button, and that button steps through
A-D):
- Berkeley's programs switch their document drive with one idiom:
  ldx var / inx / cpx #9 / beq +2 / ldx #8 / stx var (geoWrite 2.1's
  swapDrive, mist64/geowrite; var in zero page, e.g. geoWrite $D8, or
  absolute, geoPaint 2.0 $5FDF), called after cmp #answer / bne / jsr
  (geoWrite's DRIVE 21, geoPaint's $FF), and choose the disk name with
  cmp #8 / beq +8 / r0 = DrBCurDkNm (B's name for any drive but A).
  Found by scanning the user's disks and memory dumps (apprun): the same
  bytes in geoWrite, geoPaint, geoCalc, geoFile, geoChart and geoMerge,
  English and German; readable on disk (only geoWrite's main record is
  encrypted), but changed in memory as loaded, like the century.
- y2k.s: DrvClasses (the six class names) set y2kOn bit 6 at LdApplic
  (module 134; not switched off by y2k=off); ReadFile then calls
  LoadScan (module 163, which also took over the century scan, freeing
  CODE): inx .. ldx #8 becomes jsr GuNext + 4 nop (drvTog = the routine),
  the name choice jsr GuName + 9 nop, and cmp #answer / bne / jsr drvTog
  gives drvAnswer. GuNext (resident): drvPick when a letter picked one,
  else the next drive with a type, 8-11 and round; GuName: r0 = the
  drive's DrA-DrDCurDkNm.
- Module 87 draws the letters when drvAnswer is set (gfDrvOn 1; MegaPatch
  boxes keep $40); a letter sets drvPick and ends the box with
  drvAnswer, through DbCommand (geoWrite) or the negative path ($FF,
  geoPaint). The program switches itself and reopens the box.
- A desk accessory's boxes get no letters of the program's: LdDeskAcc
  puts drvAnswer aside (drvKeep), RstrAppl restores it.
- Paul Murdaugh's four-drive geoWrite' (same class): its old swapDrive
  is still in memory and gets changed, but nothing calls it (his own
  four-drive code replaced the callers), so no answer, no letters; his
  Drive button with arrows works as he wrote it.
- MegaPatch versions have no such switch (asked-for letters as before).
- geoPublish 1.0 (English and German; the user, 2026-12-25): its overlay
  record 1 has the same switch (Drive answer 23) for its Open box and the box
  for texts and pictures; the publication's own disk name is chosen with
  cmp #8 / bne / jmp, changed too (y2k.s PubEnd). Checked in x128:
  tests/uci/drives128.py (Open box; not yet placing a picture from C).
- Test: tests/drives/drvletters.py (geoWrite 2.1 EN and DE, geoPaint
  2.0: answer, letters, letter C with drive C's name, a document opened
  from C, the Drive button B, C, A, B).

### The name box (#70; built 2026-12-31, for the version after 1.0)

A program's box for a new document's name has the letters and "folder", too.

- **How it is known** (textnum.s `IsNameBox`, module 175 entry 3; dialog.s `NameBox`): at the default place, with a
  text field, CANCEL and an icon whose routine begins with `lda #answer`, the answer of the program's own drive switch
  (y2k.s, module 163). Any other box, and any program GeoUltra does not know, stays as it is.
- **Drawn** by filebox.s `NameDraw` (module 160 entry 3): the letters 58 lines below the box's top, between name and
  buttons; the folder button beside them, on a native drive only. The field for the name goes from 48 to 42 lines below
  the top, off the letters: `IsNameBox` changes that byte in the program's own box (2027-01-01).
- **Programs changed for MegaPatch 3** (the user's geoWrite 2.1): the box has command 7 (x, y: MegaPatch's drive icons)
  in place of the Drive button; known by that, and a letter answers $88-$8B. Until 2027-01-01 the kernal took 7 for a
  command without data: the box lost all its buttons (dialog.s `DbSkip2`).
- geoWrite 2.1 takes its own Drive button away after some changes of drive (a 0 for its picture); the letters do the same.
- **folder** (`NameFolder`, entry 6) opens a list of the folders (dialog.s `FolderBox`); OK leaves the drive in that
  folder, and the program asks for the name again.
- **Tests:** `tests/drives/mpnamebox.py` (the MegaPatch geoWrite, Berkeley's); in VICE by hand with geoWrite 2.1, geoPaint 2.0, Weicht's geoWrite 2.2, geoPaint, geoFile; on GeoUltra128
  `tests/uci/namebox.py` (40: geoPaint; 80: geoWrite 128, needs `GEOULTRA128_SERIAL`, not run yet).
  geoCalc's and geoChart's name boxes have not been seen yet.

### Settings

On the Desktop or Files page: "File boxes: 9 rows" (on/off), "Sorted"
(on/off). SETTINGS.INI `[system] boxrows=`, `boxsort=`; read at the start
(mount.s) into kernal variables the box reads.

## Tests

- VICE: a new suite case with a 100-file D81 and a native folder of 500:
  rows, scrolling (held arrow by holding mouseData), top/end, typing,
  sorting on/off, fileTrScTab contents, r5's name, a task switch in
  between, the 5-row fallback (a box at a low position).
- Programs: geoWrite 2.1 and geoPaint 2.0 (English, German), the
  MegaPatch 3 versions (mpdialog.py), Weicht's versions; geoPublish's
  boxes; programs with their own key routine.
- U64 and II+: speed at 1 MHz (300 files), hibernation with a box open.

## Open questions

1. Which programs' boxes besides geoWrite's and geoPaint's to adapt for
   letters first (geoCalc, geoFile, geoChart, geoMerge follow).

## Build stages and implementation notes (2026-12-16)

Order (the user, 2026-12-16: #62 first, #65 alongside):
1. The list in the REU, the same 5-row box: own directory reader, folders
   first, arrows that repeat while held, top/end parts, fileTrScTab kept,
   the reading count, a task switch handled.
2. Sorting (setting `boxsort=`, on by default).
3. The taller box (8 rows + info line, setting `boxrows=`), the strip
   saved/restored.
4. Typing to jump, cursor keys.
5. Drive letters for known programs.
6. #65, the desktop's count.

Notes for stage 1, from today's code:
- **Sources of the list.** FindFTypes (files.s) ends in SysFTypes:
  for DESK_ACC, FONT and APPLICATION it adds the parent folders' files
  (rootmerge.s, module 17), the program's own folder (docfold.s) and
  drive E's (sysdrive.s OvFTypes, module 15). An own reader would lose
  that. So: for those three types the box keeps calling FindFTypes (15
  names, all sources) and copies the result into the REU list; for all
  other types (documents, printer drivers ...: what programs' Open
  boxes ask for) the box reads the current folder itself, without a
  limit but the cap. Two passes on native drives and 1581 partitions:
  ".." and the folders first, then the files (directory order; sorting
  is stage 2).
- **Filter** as FindFTypes: a used entry, GEOS type = r7L, and with r10
  set the permanent name compared up to r10's end (the header block
  read into fileHeader, as ClassMatch does).
- **Resident room:** IOCODE/IODATA, KCODE and KEXT are full, CODE has 28
  bytes. The box's code moves out of IOCODE into new modules (from 152
  on); what stays resident: DbGetFiles' entry, the vectors' stubs
  (GfPress, GfArrow, GfKeys: overlay code never installs a vector into
  the slot) and the variables (overlay modules lose theirs on every
  nested call). The freed IOCODE holds the new variables.
- **Staging:** a 32-byte entry is built in the overlay scratch
  ($9F70-$9FFF) while the list is read (MainLoop does not run then, so
  write-back and hibernation do not use it), then stashed with SysRAMOp.
- **Owner:** a generation byte in REU bank 17 (first planned at $EFF0;
  built at $F1EF, just below SERIALS_REFUSED, so the cold start zeroes
  both in one stash and the list keeps $0000-$EFFF: 1920 entries; 0 is
  never used, so a resumed session's box reads its folder again), the box's own copy resident (task-local, as the task
  switcher keeps each task's RAM). Checked at every press, arrow and key:
  another task's box read meanwhile, so this one reads its folder again
  and keeps the selected name.
- **Reading count** after each 8 entries from the 33rd on, with
  PutDecimal, in the list's first row.

Stage 1 as built (2026-12-16; src/kernal/filebox.s, src/inc/filebox.inc,
the resident part in dialog.s):
- Modules 152 (set-up, a folder entered, RETURN/DEL), 153 (the reader),
  154 (rows, the bar, fileTrScTab, the name selected) and 155 (presses, the
  colours under the taller box, in 80 columns with 183, the arrows); module 100 entry 0 and module 11 entry 12 (the old press
  and arrows) are empty now. Resident in IOCODE: the stubs, GfFetch/
  GfStash, the generation check (Fresh), the box and row rectangles and
  the reading count (module 153 was 32 bytes too big with it).
- **Not staged in the overlay scratch** after all: the entry buffer
  (gfEnt, 32 bytes) and the generation byte are resident in CODE, not in
  IODATA: at $D000-$DFFF the REU's DMA would meet the I/O chips
  (SysRAMOp banks I/O in). The first try had them in IODATA and every
  name came back wrong.
- **Guards** (after the user's question on room in the REU): the list
  is in the fixed system banks (not the lent or legacy area), so no
  setting or program takes its room; tools/dev/mkimage.py stops the
  build if the cartridge image would reach bank 17 (a full 1 MB
  Megabyter would end at bank 17 $DFFF; today 448 KB, bank 8).
- Module-shared work bytes (gfN, gfRow, gfHold) are resident; a nested
  call must not reuse one its caller still holds (OvGfArrow keeps the
  arrow part in gfHold across GfDraw, so GfDraw's fileTrScTab copy uses
  r4L).
- Arrow repeat: after 20 frames, then every 3 (frameCount), until the
  button is up.
- Test: tests/drives/filebox.py (in `make test-filedialog`): 40 files,
  all listed, fileTrScTab, the four arrow parts, the selection kept in
  view, held repeat, a row clicked, Cancel. VICE runs in warp, so a
  click on the arrows is released when the arrow routine starts (a
  checkpoint), not after a real-time pause.

Stage 2 as built (2026-12-16): the sorting.
- An index in bank 17 from GF_IDX ($E100), 2 bytes a place (the
  entry's number); the cap becomes 1800 (entries $0000-$E0FF, the index
  up to $EFFF). The entries are stashed in read order; GfFetch reads
  through the index.
- Module 156 (GfInsert, from Add): the key (rank: ".." 0, folder 1, file
  2; then the name with a-z folded) compared in a binary search over the
  index, the index above the place moved up one place from its end
  (through fileTrScTab, 120 places a step, or gfEnt, 16, while
  FindFTypes' names are in fileTrScTab), the new number put in.
  `boxsort=off`: the end (read order).
- Module 157 (BoxKeys, from module 121's Keys at the start, through its
  new entry 6, InText): `[system] boxsort=off` -> boxSortOff $80
  (resident, CODE).
- Measured in VICE at 1 MHz, 290 files on a D81 (shuffled): read
  unsorted 173 frames (3.5 s, the directory and the count), sorted about
  277 frames (5.5 s): sorting adds about 2.1 s, over the 1 s aimed at.
  Per name about 8 search steps of two REU transfers (the index word,
  the entry), the overlay change to module 156 and back (about 1,200
  cycles) and the shift. Possible later: sort once after the read (no
  overlay change per name, about 15 % less).
- The Settings switch: on the File boxes page (stage 3).

Stage 3 as built (2026-12-16): the taller box.
- The user's decision (2026-12-16): the switches on a new tab "File
  boxes" in Settings' Programs group (pdesk.s, overlay 1): "Size:
  8 names / 5 names" (`boxrows=5`), "Order: by name / as on disk"
  (`boxsort=off`), from the next fresh start.
- boxOpts (CODE, was boxSortOff): bit 7 boxsort=off, bit 6 boxrows=5;
  module 157 reads both. **Found:** module 157 handed InText (module
  121) a pointer to its key in its own bytes, which module 121 replaces
  in the slot during the call: boxsort= was never found on the U64
  (VICE has no SETTINGS.INI; the tests set the byte). Now the key is
  copied to the overlay scratch ($9F70) first.
- **Found:** a resumed session brought its own boxOpts back (RAM from
  HIBERNAT.BIN). COLD_KEYS holds it as a third byte (mount.s Keep,
  hibernate.s Resumed; Resumed's transfer now through DmaGo with
  command 0 and the bank set after it, to fit module 8).
- Module 158 (Plan, at DoDlgBox before the box is drawn, from module
  11): the table walked (command lengths per HG2G chapter 8; unused
  commands 7-10 take no bytes), one DBGETFILES, no item left of the
  list's right edge and at or below its fifth row, the grown box and
  shadow above line 200, boxrows=5 not set: dbGrow = 56 (CODE). The
  strip's card rows and cards (the box's bottom + 1 to + 64, its left
  to its right + 8) and a new stamp to bank 17 ($EFFB-$EFFF).
- Module 159: the strip's rows to bank 17 $E200 before the box is drawn;
  after RstrFrmDialogue's recovery of the declared box, back from
  there (another box's stamp in between, a task switch: the strip's
  area recovered as the dialog's, RecoverVector or pattern 0).
- Module 160 (from GfCopy, 8 rows only): the info line: "n blocks" /
  "1 block", the date right-aligned by measured width ("12 Nov 26", as
  the desktop's list); "folder" for a folder; nothing for "..", empty
  lists and FindFTypes' names (no directory entry).
- Module 11 draws the dialog with dbGrow added to its bottom
  (GrowRect); GfBoxRect and module 87's letters move with it; module
  152 sets gfRows 8 and draws the line above the info line.
- The list's cap 1800 -> 1700 (the strip's room in bank 17).
- Checked: filebox.py (VICE, 20 checks: 8 rows, the info line, the
  end, the strip as before after Cancel, boxrows=5, a text below the
  fifth row: 5 rows); Paul Murdaugh's geoWrite' (Bruce's disk) in
  apprun: 8 names, "33 blocks / 21 Oct 26", its Open, Drive and Cancel
  in place; after Cancel the screen pixel for pixel as with the 5-row
  box; s9.py (the page's keys); restartu64.py (the keys after a resume).

Stage 5b as built (2026-12-16, the user's request that day: letters also
for Werner Weicht's 4-drive German programs, their Lf-werk button kept):
- Weicht's "next drive" comes in two forms (y2k.s Switch, a table of
  three forms with Berkeley's): geoWrite V2.2 ldx $D8 / inx / cpx #12 /
  bne +2 / ldx #8 / lda driveType-8,x / beq back (gaps skipped);
  geoPaint, geoMerge, geoCalc, geoFile and geoChart inx / cpx #n / beq
  +4 / bcc +2 / ldx #8, n written into the cpx by a drive count before
  it (lda #11 / sta n / ldx #3 / lda driveType,x / bne / dec n / dex /
  bne: 18 bytes, the routine's start). Both become jsr GuNext; the count
  (y2k.s Count) becomes a jmp past it, drvTog = the routine's start,
  which is what the Drive answer calls.
- Their callers: cmp #21 (geoWrite), #$FF (geoPaint), #23 (the other
  four) / bne / jsr routine, as Berkeley's. In geoWrite V2.2 the caller
  comes before the routine: OvLoadScan scans once more when it found a
  routine but no answer (the patches made do not match again).
- No disk-name patch: Weicht's boxes show the drive's letter and name
  themselves ("Lf-wrk C:", "drivec").
- Module 163 is full ($1F0 of $1F0); the count's two operands are not
  compared (the pattern with driveType in it is specific enough).
- tests/drives/drvletters.py: the six from private/geoultra-apps-de.dnp
  (GEOS_DE_4LFW_DISK), 17 checks with Berkeley's.

Stage 6 as built (2026-12-16, #65):
- list.s ReadList: after each entry stored, every COUNT_EVERY (32)
  entries "reading... n" (n as the table counts, ".." included) into
  stBuf and StatusShow (the active pane's half with two panes); not
  drawn when the theme has no status line (tStatus). Inline in the loop,
  not an overlay: ReadList is core code that overlays call (ListRead),
  and such code may not call an overlay (ovlcore.inc). Every 32 instead
  of 16, and no "entries" word: the core had 5 bytes free; MenuBottom
  and IsCurrent (only overlay 9 calls them) moved to overlay 9 to make
  room, 6 bytes left.
- sort.s Sorting: "sorting..." from 64 entries on (overlay 6, at
  SortList's start). Overlay 6 was full: prnult.s (called only from the
  core, SideLoad and Open) moved to overlay 9.
- The status line is drawn anew afterwards as before (ListDraw).
- tests/desktop/d59.py: 100 files on drive C: "reading... 32/64/96",
  "sorting...", then the normal status line; /b (2 entries): no count.
