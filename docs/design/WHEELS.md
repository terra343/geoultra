# GeoUltra: Wheels mode

> **Design record.** A study of 2026-12-31 for version 1.1. Steps 1 to 3 and most of 4 are built on the branch
> `wheels-mode` (`src/kernal/wheels.s`): geoPublish 1.1 starts, makes a document and
> quits; PostPrint II prints a geoPublish document to the same PostScript file as on Wheels 4.4.

Programs written for Wheels 64 that ask for its extras do not run on GEOS 2.0, so not on GeoUltra
either. Wheels mode gives a program from a fixed list the parts of Wheels that it uses; every other
program keeps seeing GEOS 2.0. First: geoPublish 1.1 (Todd Elliott) and PostPrint II, which also brings
PostScript printing from geoPublish. The list holds programs that were tried; there is no promise for
others, nor for programs that want a SuperCPU (PostPrint III).

Issue: [#30](https://github.com/xahmol/geoultra/issues/30), with the proof of concept (December 2026,
GeoUltra 0.9.1, only tried on the Ultimate 64).

## What the proof of concept showed

geoPublish 1.1 starts, makes, opens and saves documents; PostPrint II and III print geoPublish's
documents to PostScript files. They need: a Wheels version number (`$C00F`, `$904F`), `GetNewKernal`
and `RstrKernal` (`$9D80`, `$9D83`) with the REU bank map, colour routines (`$C313`-`$C31F`), a few
GEOS 128 entries (`$C2D7`-`$C2E5`), `OpenRoot`, `OpenDirectory` and `GetHeadTS` in the disk driver
(`$9050`, `$9053`, `$9063`), `cableType` (`$9073`), and the dialog colours at `$9FE2`.

Its way of choosing holds: `OvAppGate` looks at the permanent name at every start and sets the mode;
the code sits in overlay modules. Its way of finding room does not hold: it needs about 205 bytes of
resident memory, and the C64's kernal has 0 to 6 bytes free in each area.

## The same with about 25 resident bytes

| Part | Proof of concept | Now |
| --- | --- | --- |
| Entries at `$C2D7`-`$C321` | 75 bytes of kernal data moved away for good | Put there only for a program in Wheels mode. `$C2D7`-`$C2E3` is Entries128 already; `$C2E4`-`$C322` is `pointerPic`, the picture of the mouse pointer, which is only compared with (irq.s PtrCopy) and written by a new choice of pointer. Kept in the REU meanwhile, put back at the next start: 0 bytes |
| Calls to the modules | 7 stubs and `NormalizeX`, resident, 42 bytes | In the gate module, which is in the overlay slot whenever the program runs: `$C313` and the others jump into the slot: 0 bytes |
| The gate module in the slot | `WheelsStart`, and `OvlBack` in every overlay call | `StartAppl` empties the slot (`ovCur`) as its last step; there `lda wheelsMod / jsr OvlLoad` loads the module, or none (`$FF`). From then on OvlCall itself brings it back after every call: 6 bytes in `KCODE`, 1 for `wheelsMod` |
| Driver area `$904E`-`$9073` | 38 bytes reserved | Only 11 are Wheels': `$904F`-`$9055`, `$9063`-`$9065`, `$9073`. The driver's own variables lie between them: 11 bytes |
| Dialog colours `$9FE2`-`$9FE4` | set again after every overlay call | Set once, at the program's start: 0 bytes. They lie in the modules' scratch; spool.s was the one module that wrote there, its `dataP` is at `$9FD6` now |

Where the 18 bytes came from (step 1, 2026-12-31): stubs that only overlay modules call can lie in
those modules (as `LendFree` and `LendTop` do on the C128).
- `KCODE`: `GuardBoot` and `StageFile` (in module 128 now): 10 bytes, of which the drive letters' two
  state bytes took 2. 9 are free at `$C000-$CFFF`; the gate needs 7.
- The driver area: `GfLetterPress` (module 155) and `GfLetters` (152 and 160), and those two state
  bytes: 12 bytes, 11 for the gaps in the driver's variables (`reudrv.s`, `wheels1-4`).

## What step 2 found (2026-12-31)

- **REU partitions are needed.** The geoPublish 1.1 in circulation (Todd Elliott's disk, and Bruce
  Thomas's) asks for a partition of two banks with `SvRamDevice` and looks for it again with
  `RamDevInfo`; its published source takes banks with `RamBlkAlloc`, and the proof of concept answered
  `SvRamDevice` with an error. Group 0 now has eight partitions, kept with the bank map. They last until
  the next program starts (in Wheels: across sessions).
- **One way for all entries.** The stubs in the gate module would fail when a dialogue's own routine
  calls them (another module is in the slot then). So every entry is `jsr WGate`, one stub among the
  entries at `$C2FE`, and module 191 finds in the return address which entry it was: no resident bytes,
  and it works with any module in the slot.
- **The bank map is made at the first `GetNewKernal`**, not at the start: the program's REU is lent after
  the gate (lend.s).
- Resident: 9 bytes in all in `KCODE` (`wheelsMod`, and the module loaded in `StartAppl`), 11 in the driver area.
  Modules 189-192. The kernal's copy in the cartridge image moved behind the fonts (bank 14; `mkimage.py` `@END`, the C128's the same), as the
  modules had reached drive E's bank: 30 more fit now.
- Open: when the partition is refused, geoPublish shows no message but ends in "System error near
  $D230" (whether it does so on Wheels too is not known).

## What step 3 found (2027-01-01)

- **PostPrint II B4.0** ("PP II" in `WList`) needed two things more: the dialogue colours (`progColours` at
  `$9FE2`-`$9FE4`) and the desktop's drive, partition and type at `$8868`-`$886A`, which it puts back with
  `SetDevice` and `OpenRoot`.
- **The same file as on Wheels 64 4.4, byte for byte** (18,358 bytes): Todd Elliott's licence document for
  geoPublish 1.1, printed as plain ASCII. The document's text is a second file ("geoPub EULA"), and the titles
  are text only when a font with a LaserWriter ID is on a drive; on GeoUltra those are the GU fonts of
  drive E, for Wheels they were copied to the disk. Without them PostPrint sends the titles as
  pictures, there too.
- After PostPrint's Exit the kernal's bytes, the version and MoveData are GEOS 2.0's again.
- Test: `tests/apps/wheels.py print`.
- A geoWrite document (the samples' Brochure, 5 pages) and a geoPaint page (the logo) print to files too,
  in VICE; their pages looked at with ghostscript, not compared with Wheels' (2027-01-01). The icons GEOWRITE and GEOPAINT
  only start those programs ("Not available..." without them on a drive). Not tried yet: its own projects
  (LAYOUT) and its printer ports.

## To solve on the way

- **Pointer:** the entries lie over `pointerPic`, so every picture counted as a program's own, and a
  chosen pointer whose hot spot is not at the top left was a few dots off. In this mode `PtrCopy` (irq.s)
  compares with `mousePicData` (wheels.s `SetCmp` changes the address in its code; each task's snapshot
  has its own), where the design is too: 0 resident bytes. A program that puts a picture of its own into
  `mousePicData` itself gets the design's hot spot. The task list showed the entries' bytes as its
  pointer; it takes the program's picture in this mode now (task.s). Both 2027-01-01.
- **Putting back** must happen on every way out: the next program, the desktop, a task closed, a
  crash. `RepairJumpTab` runs in both `StartAppl` and `EnterDeskTop`; the picture belongs with it.
- **Tasks and hibernation:** nothing to do. Everything per program lies in RAM that the task's snapshot
  keeps, the slot with the gate module too. Tried in VICE on 2027-01-01: geoPublish with a second task
  (`tests/apps/wheels.py tasks`), and both programs put away and resumed by a new VICE with an emulated
  Ultimate (`tests/uci/wheelshib.py`: the program's memory and PostPrint's modules in the REU byte for
  byte, all entries, its way out). On the Ultimate 64 the same night (`tests/desktop/wheelsu64.py`,
  firmware 3.16): PostPrint put away, the machine rebooted, resumed, and the licence printed after that;
  the file on the stick is the one of Wheels 4.4.
- **The current folder in the driver** (2027-01-01, sheet W1): PostPrint calls `GetHeadTS` but takes the
  header's track and sector from Wheels' driver, `$905C` and `$905D`. GeoUltra had its write-back flags of
  drives C and D there, mostly 0/0, which `OpenDirectory` takes for the root: a document in a folder of a native
  drive was printed without pages. `GetHeadTS` fills those two bytes now (`wheels4`; C64 only), and the
  driver's own variables lie elsewhere. Test: `tests/apps/wheels.py folder`, the same file as on Wheels 4.4.
- **A file list from the program's own search** (2027-01-02, sheet W1): for its EPS and JPEG pictures geoPublish
  sets bit 7 of r7L and gives a search routine in r5 (HG2G2022: "r5 FILTER"). The box took r5 for the name
  buffer and listed nothing; a name chosen would have gone over geoPublish's code. Module 193 calls the routine
  until it sets the carry; its r5 is the name buffer then. Test: `tests/apps/wheels.py picture`; the picture's
  place on the page is an empty frame, on Wheels 4.4 too.
- **Not ours** (compared with Wheels 4.4, 2027-01-02): the hardly readable drive letters in geoPublish's Create
  box are its own pictures; its picture box has no drive buttons and cuts the disk's name off there too. "P.S."
  in it stands for no list; the button beside it goes on to EPS and JPEG.
- **PostPrint's icons GEOWRITE and GEOPAINT** look for a file of that name in the current folder of each drive.
  Both programs start from a drive's main folder (tried in VICE, 2027-01-02); in the apps disk's folders Writing and
  Graphics they are "Not available...". For the manual. LAYOUT takes the system's colours: normal in VICE with
  GeoUltra's standard ones, like on Wheels; the odd colours of sheet W1 were not seen there.
- **Open: an empty drive as the destination.** PostPrint offers all four drives, ignores the error of a drive
  without a disk and writes on without end. That an empty drive D showed B's disk name (W1) was not
  repeated in VICE.
- **MoveData** by the CPU for these programs (PostPrint keeps modules in REU bank 0): `sysRAMFlg`
  bit 7, as in the proof of concept. Tested with bytes in bank 0 (`tests/apps/wheels.py`, 2027-01-01).
- **BSW's geoPublish 1.0** has the same permanent name (1.1's header says V1.0 too) but needs nothing of
  Wheels. It is told apart by its size, 398 or 399 blocks against 420 (`WList`), and runs without the
  mode since 2027-01-01, after it crashed once in it on the Ultimate 64.
- **That crash is not explained** (HANDTESTS.md, sheet W1): the last scroll went from the page's right
  edge to its left in one go, 41 steps, and the memory from $A110 to just past $C000 was 0 after it. In VICE the
  same path ran, and some 300 random scrolls (six runs, 1 MHz) with a write trap from $BF50 to $C00F, without damage.
  Version 1.1 still scrolls in this mode: on the Ultimate 64 at full speed 60 pushes against the edges, 40 of them
  right to left and back in one go, without damage (`tests/desktop/wheelscrollu64.py`, 2027-01-02; its licence
  document, one page at full size). The cause of 1.0's crash stays unknown.
- **`OpenDirectory` with a wrong track and sector** (done, 2027-01-01): an error, or a block that is no
  folder's header (error 10), leaves the drive in the folder it was in. 0/0, a 1581's 40/0 and anything
  on a 1541 or 1571 are the root. It lies in module 192 now, for room. Not tried on a native image.
- **The C128:** its kernal has other holes (KB0, KLO and KHI are full) and Wheels 128 other entries. Not in the
  first version; in GeoUltra128 such a program is refused with a message, if it does not run by itself.
- **PostPrint III** (SuperRAM, `SvRamDevice`) and group 10: not in the first version.

## Clean room

The proof of concept's `wheels.s` is own code from published descriptions (HG2G2022 chapter 21) and from how
the programs call Wheels; its authors read geoPublish 1.1's source for behaviour (Todd Elliott's; it
may be passed on freely) and looked at PostPrint's calls in a disassembly. No Wheels code was read.
Checked on 2026-12-31 by machine against the reassembled Wheels and GEOS sources (mist64/geos, with
the method of tools/dev/cleanroom.py, windows of 12 instructions): 9 of 543 windows occur there too,
all of them rows of `lda #`/`sta` to r0-r3 or rows of jump table entries. The rule stays: Wheels' own
code is not read; its behaviour is seen by running it (tools/dev/harness/wheelsrun.py, Wheels 64 4.4).

## Steps

1. The room: move the stubs, the driver's variables, `wheelsMod`. Nothing changes for any program;
   the full regression must be the same.
2. The gate, the entries, the bank map (modules after 188), the list with geoPublish 1.1. Test in VICE:
   start, create, open, save, quit; the desktop and geoWrite afterwards; a second task.
3. The colour routines and directory calls, PostPrint II: a PostScript file, compared with the one it
   writes on Wheels 4.4 itself.
4. On the Ultimate 64: hibernation (done, 2027-01-01); both programs by hand and a printer port (open).
5. Manual and roadmap: which programs, tried with what (the English manual done, 2027-01-01; the German one when
   the hand tests are in).

The programs are the user's and Bruce Thomas's copies in the private test set; none is in the repository
or in a release.
