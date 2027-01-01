# GeoUltra developer guide

How to write a GEOS program that uses GeoUltra's additions, and how to
build and test it. What the additions are, address by address, is in
the [technical reference](TECHNICAL_REFERENCE.md); where calls differ
from GEOS 2.0 in [`DIFFERENCES.md`](DIFFERENCES.md); printer drivers in
[`PRINTER_DRIVERS.md`](PRINTER_DRIVERS.md); finding faults in
[`DEBUGGING.md`](DEBUGGING.md); the GEOS 2.0
interface itself in [`GEOS_REFERENCE.md`](GEOS_REFERENCE.md) and
[`GEOS_API_REFERENCE.md`](GEOS_API_REFERENCE.md).

<!-- toc -->
<ul>
<li><a href="#write-for-geos-20-first">Write for GEOS 2.0 first</a>
</li>
<li><a href="#a-program-made-for-geoultra-the-preferred-way">A program made for GeoUltra: the preferred way</a>
</li>
<li><a href="#an-example-guinfo">An example: guinfo</a>
</li>
<li><a href="#more-examples">More examples</a>
</li>
<li><a href="#programs-for-the-c128-too">Programs for the C128 too</a>
</li>
<li><a href="#building">Building</a>
</li>
<li><a href="#commands-for-gush">Commands for gush</a>
</li>
<li><a href="#testing">Testing</a>
</li>
<li><a href="#contributing">Contributing</a>
</li>
</ul>
<!-- /toc -->

## Write for GEOS 2.0 first

A program written for GEOS 2.0 through its jump table runs on GeoUltra
without changes, as far as GeoUltra matches GEOS 2.0 (the manual's
"What was tested" says what was checked). Use GeoUltra's additions only
after detecting GeoUltra, so the same program keeps running on GEOS 2.0
and its successors:

- **Detect** with the signature "GU" at `$C0E0`, then read the version
  at `$C0E2` (major, minor) if you need a newer function.
- **GeoUltra's own calls may still change until 1.0.** Which of them are fixed from then on
  is proposed in the technical reference,
  ["What will be fixed at 1.0"](TECHNICAL_REFERENCE.md#what-will-be-fixed-at-10-proposal):
  keep to those, and tell us (an issue on GitHub) what you miss. Test your program again
  with each release until then.
- **Do not** jump into the kernal outside the jump table, read its
  internal tables, program the REU's registers directly (use `DoRAMOp`
  and friends: your program gets banks of its own, `ramExpSize` says how many), or talk to
  disk drives over the serial bus: GeoUltra's drives are disk images in
  the REU.

## A program made for GeoUltra: the preferred way

For a new program that needs GeoUltra (its file engine, the network, the REU): how
GeoUltra's own programs are made, and how we would like yours to be. GUlliver and GUru
(`src/gulliver/`, `src/guru/`) are the examples. None of it is a condition for running.

**One program file for the C64 and the C128.** Both kernals have the same jump table and
the same calls of GeoUltra's, and the program finds out at its start where it is:

| | `c128Flag` (`$C013`) bit 7 | `graphMode` (`$3F`) bit 7 |
| --- | --- | --- |
| C64 | 0 | do not read it: on the C64 it is not the screen |
| C128, 40 columns | 1 | 0 |
| C128, 80 columns | 1 | 1 |

The mode in the file header is `"40_80"`, so that the C128 user can start it on both
screens. A program that cannot do both yet names only what it can.

**80 columns: a design of its own, rather than everything twice as wide.** Doubling
(`DOUBLE_W`, `DOUBLE_B`) is the quick way, and right for a small box or a program of one
window. For anything that shows text, lists or pictures, 640 dots are room to use:

- more on the screen: a side panel, a list beside its contents, more columns in a table;
- text in letters of their normal width, not stretched; lines no longer than reads well
  (some 60 to 75 letters), with the rest of the width for something else;
- the dots of 80 columns are half as wide as they are high: pictures and icons need
  their own version, or twice the dots across;
- colour as `SetColorMode` gives it, and a screen that still works in monochrome: a C128
  with 16 KB of VDC memory has no colour at 200 lines.

What makes that possible without two programs:

- **Keep the drawing apart.** The main part (files, network, settings, what is shown
  where in the text) knows no coordinates; it asks the drawing part for widths. There
  are two drawing parts, each an overlay, and only one is loaded (gush:
  `src/gush/gush128.cfg`; GUlliver: [GULLIVER.md](../design/GULLIVER.md), "One file for the
  C64 and the C128").
- Measure text with the system's own widths (`GetCharWidth`), so that another font or
  language still fits.
- Test all three: C64, C128 in 40 and C128 in 80 columns.

**Delivered as a disk image in `GEOULTRA/apps/`** (on a C128 `GEOULTRA128/apps/`). The user
copies one file, and replaces it for an update. The desktop's **Programs** shows what is
there, and starts a program from its image without a drive letter:

- A native image (`.dnp`), as small as it can be: it is held in the REU while it is looked into.
  `python3 tools/geosdisk.py new X.dnp --tracks=2`, then `add`. Programs that belong
  together can share one image, as GUlliver and GUru do.
- The image is there, read-only, only **until the program's first call of the file engine, or
  its first return to MainLoop**, whichever comes first. So read all your own records at the very start and
  keep them: in memory, or in REU banks of your own. After that the drive is the one
  that was current before, and your program's disk is gone.
- So do not look for your own file again later, and keep no settings in it.
- Starting another program from the same image: `FE_RUNSYS` with its name.
- It should also start from an ordinary disk image on a drive. A program that does the
  above does both.

**Data, settings and temporary files** go to folders in GeoUltra's home folder, never into the
image: `FE_FOLDER` gives the path of `data/<program>/` or `temp/<program>/` and makes the
folder. An error means that there is none (no home folder, or a safe start): go on with
your defaults, save nothing, and do not complain at every step. Do not write to GeoUltra's own
`SETTINGS.INI` and `MOUNTS.INI`.

**Good manners:** look for GeoUltra and its version at the start, and say in a box what is missing;
texts apart from the code, for other languages; the user's theme; large blocks to
the REU, and given back at the end; no waiting loop that stops the clock and the
mouse; more than one task may run your program at the same time.

## An example: guinfo

[`docs/examples/guinfo.s`](../examples/guinfo.s) is a complete GEOS
application in ca65 assembler (the examples are in assembler only, for now). It clears the screen, checks for
GeoUltra, and lists the files of drive E through the file engine;
without GeoUltra it says so. A click returns to the desktop.

![guinfo on GeoUltra in VICE: the version, then drive E's files](../images/guinfo.png)

It was built as below and run on GeoUltra in VICE (the picture), and on
GeoUltra128 in 40 and 80 columns (`tests/uci/example.py`). The
parts worth copying:

```
IsGeoUltra:                     ; C set when GeoUltra runs
        clc
        lda $C0E0
        cmp #'G'
        bne @no
        lda $C0E1
        cmp #'U'
        bne @no
        sec
@no:    rts

FileEngine:                     ; A = function, as the function needs
        pha
        clc
        lda $C0E4               ; guExtTable
        adc #30                 ; the FileEngine entry
        sta vector
        lda $C0E5
        adc #0
        sta vector+1
        pla
        jmp (vector)            ; returns to our caller, X = 0 or an error
```

A folder is listed with `FE_OPENDIR` (r0 = a path; A = a handle), then
`FE_READDIR` until it returns X = `FE_END_OF_DIR` (`$48`), then
`FE_CLOSE`. Paths name GEOS drives as `/a`-`/e` and the Ultimate's file
system as `/usb0`, `/usb1`, `/sd`. The other functions, their registers
and errors are in the technical reference, "The file engine".

The folder functions (`GetCurDir`, `SetCurDir`, `DirUp`, `DirRoot`,
`MakeDir`, `RemoveDir`) are reached the same way, at their offsets in
the extension table (+0 to +25).

## More examples

Each is one complete program of 50 to 250 lines in [`docs/examples/`](../examples/),
with the names of addresses in [`ex.inc`](../examples/ex.inc). All were run in VICE:
on the C64 version (clock not) and on GeoUltra128 in 40 and 80 columns
(`tests/uci/example64.py`, `example.py`); not yet on real hardware.

| Program | What it shows | Needs GeoUltra |
| --- | --- | --- |
| [`frame.s`](../examples/frame.s) | the frame of every application: screen, icon table, menu with a submenu, a dialogue box, quitting | no |
| [`counter.s`](../examples/counter.s) | a document of its own: a VLIR file made with `SaveFile`, a record written, read and changed, errors shown | no |
| [`clock.s`](../examples/clock.s) | a desk accessory, with a process that runs twice a second | no |
| [`columns.s`](../examples/columns.s) | 40 and 80 columns, colour in 80, a loop of its own with a moving pointer | for the pointer |
| [`readtext.s`](../examples/readtext.s) | a text file read from the Ultimate through the file engine | yes |
| [`guinfo.s`](../examples/guinfo.s) | detecting GeoUltra, listing a folder (above) | says so |

![frame in 40 columns, columns in 80 columns and the clock over the desktop](../images/examples.png)

**The frame.** GEOS calls a program's start once; it draws its screen, gives GEOS
its tables and returns with `rts`. From then on GEOS's MainLoop calls the
routines the tables name, and each of them returns with `rts` as well. A menu
routine calls `GotoFirstMenu` first, or the menu stays open. `EnterDeskTop` ends
the program.

**The mouse.** `DoMenu` and `DoIcons` switch it on. A program with neither calls
`StartMouseMode` itself, or no click ever reaches it. The routine in
`otherPressVec` is called when the button goes down and again when it comes up:
`mouseData` (`$8505`), bit 7, says which.

```
Click:  lda mouseData
        bpl Quit                ; down
        rts                     ; up: the double click that started us, perhaps
```

**A document.** `SaveFile` makes an empty VLIR file from a file header in the
program; `AppendRecord` gives it a record, `WriteRecord` fills it, and
`CloseRecordFile` writes the index and the block map: without it the changes are
lost, so call it after an error too. Every one of these returns X = 0 or an
error number. The header's fields and the file's blocks are in
[`FILE_FORMATS.md`](FILE_FORMATS.md).

**A desk accessory** is loaded over the program that is running. GEOS saves the
memory between the load and the end address of its header first and puts it back
when the accessory calls `RstrAppl`. So it uses only that memory, stays out of
the top 16 lines (the program's menu) and does not end with `EnterDeskTop`.
`geosapp.py` fills the file up to whole blocks and sets the end address.
Start and size are in [`clock.cfg`](../examples/clock.cfg) and `load` in
[`clock.toml`](../examples/clock.toml).

**A process** is a routine that MainLoop calls every so many frames: a table of
address and frames, `InitProcesses`, then `RestartProcess`. Frames are 50 a second
on PAL and 60 on NTSC; for real time read the clock (`$8516`-`$851B`).

## Programs for the C128 too

A C64 program can run on GeoUltra128 in 40 columns. To run in 80 columns
as well (for a new program preferably with a design of its own for 80 columns:
[the preferred way](#a-program-made-for-geoultra-the-preferred-way)):

- **Say so in the header.** Byte `$60` of the file header, `mode` in
  geosapp.py's TOML: `"40"`, `"40_80"`, `"80"` or `"no128"`. The kernal refuses
  a program in a mode it does not name.
- **Take the width from the kernal**, not 319: at a program's start
  `rightMargin` (`$37`, a word) is 319 or 639. guinfo clears its screen
  that way, and one file runs in both widths:

```
        lda rightMargin         ; 319, or 639 in a C128's 80 columns
        sta r4L
        lda rightMargin+1
        sta r4H
        jsr Rectangle
```

- **Or let the kernal double.** On a C128, `DOUBLE_W` (`$8000`) added to an
  x coordinate, and `ADD1_W` (`$2000`) for a right edge, double it in 80
  columns and do nothing in 40; `DOUBLE_B` (`$80`) does it for widths in
  cards. Do this only when `c128Flag` (`$C013`) has bit 7 set: a C64's
  kernal takes them as part of the number.
- **Read `graphMode`** (`$3F`, bit 7: 80 columns) for a layout of its own,
  after testing `c128Flag`. GeoUltra's desktop, Settings and gush do this:
  one VLIR file with the parts for both screens, and a small starter in
  record 0 that loads the right ones (`src/start128/start.s`).
- **Coordinates in tables** (menus, icons, boxes) take `DOUBLE_W` and `DOUBLE_B`
  too. frame sets them at its start, only on a C128, so that one file runs on
  both machines. The usual box (`DEF_DB_POS`) is doubled by the kernal.
- **Colour in 80 columns:** `SetColorMode` with mode 1 works on every C128, but
  leaves 176 lines; modes 2 to 4 keep 200 lines and need 64 KB of VDC memory. Then
  `ColorRectangle` for the whole screen, with ink * 16 + paper in the VDC's
  colours. The x coordinates are real ones there, not doubled. Mode 0 before
  leaving. From columns:

```
        lda #1
        jsr SetColorMode
        ...                     ; r2L, r2H = top, bottom; r3, r4 = left, right
        lda #$F2                ; white on blue
        jsr ColorRectangle
```

- **In a loop of its own** (one that does not return to MainLoop) a program
  does `cli` first, on every GEOS: its start is called with interrupts off, and
  only MainLoop switches them on. Without it the mouse and the keyboard are dead.
- In such a loop a program
  in 80 columns calls +35 of the extension table, or the pointer stands
  still (`Pointer` in columns; on GEOS 128 2.0 there is no such call).
- **Do not write to the VDC or start a DMA yourself.** The kernal's interrupt
  uses the VDC as well, and DMA needs 1 MHz.

The addresses are in the technical reference, "GeoUltra128".

## Building

GeoUltra's own programs are built with **ca65/ld65** (cc65's assembler
and linker) and packed into GEOS files with GeoUltra's
`tools/dev/geosapp.py`, which writes a CVT file from the binary and a
TOML description of the file header (name, type, class, version,
author, info text, icon). For the example:

    ca65 -o guinfo.o docs/examples/guinfo.s
    ld65 -C docs/examples/guinfo.cfg -o guinfo.bin guinfo.o
    python3 tools/dev/geosapp.py docs/examples/guinfo.toml guinfo.bin guinfo.cvt

[`guinfo.cfg`](../examples/guinfo.cfg) links the program at `$0400`,
where GEOS loads applications; [`guinfo.toml`](../examples/guinfo.toml)
describes its header. `geosapp.py` documents all its keys at its top
(desk accessories, icons, GEOS 128 modes, the start address).

The other examples are linked with [`app.cfg`](../examples/app.cfg), clock with
`clock.cfg`. Put the CVT on a disk image with GeoUltra's `geosdisk` (see the tools
manual), or copy it to the Ultimate's storage and copy it onto a GEOS
drive from the desktop or with gush's `cp`, which converts CVT files:

    python3 tools/geosdisk.py add mydisk.d64 guinfo.cvt

A C library for GEOS programs with Oscar64 (geos-oscar64), which GeoUltra
uses for some of its tests, is to be published separately.

## Commands for gush

gush, GeoUltra's shell, runs external commands: small programs that gush
loads when their name is typed (found along `PATH`, by default
`/e/bin:/USB0/GEOULTRA/bin`), runs with the line's words in a 4 KB area
of its own memory, and forgets again. They use routines gush offers. How to write one is in
[`GUSH_COMMANDS.md`](GUSH_COMMANDS.md).

## Testing

- **In VICE** (3.10 or later, `x64sc`): GeoUltra's cartridge
  (`build/geoultra64.crt`, or `geoultra64.crt` from a release) with a
  16 MB REU: `x64sc -cartcrt geoultra64.crt -reu -reusize 16384`. VICE
  has no Ultimate, so everything that needs the Ultimate's file system,
  network or clock is missing there; GEOS drives, the kernal and drive E
  work. `make vice` does this from the source tree.
- **On an Ultimate 64**: put the CVT on the stick (FTP, or the
  Ultimate's own file browser), copy it onto a GEOS drive from the
  desktop or with gush's `cp` (both convert it back to a GEOS file), and
  start it there.
- GeoUltra's own test harness (`tools/dev/harness/`) drives VICE through
  its binary monitor: `tools/dev/harness/apprun.py NAME` starts a program
  from an applications disk and saves the screen; ARCHITECTURE.md,
  "Conformance harness", explains it.
- **On GeoUltra128**: `build/geoultra128.crt` (`make` builds it) in `x128`, or on a real C128
  with an Ultimate II+. The tests in `tests/uci/` use a VICE with an emulated
  Ultimate, whose file system is a folder on the PC; that VICE is a private
  build for now, so they are skipped or stop without it.
- **A program that hangs on a real C128**: a kernal built with
  `make NMISTOP=1` stops at RESTORE and stays at 1 MHz, and
  `tools/dev/hangread.py ADDRESS kernal128.lbl` then reads over the network
  where it was. (Tried in x128 only so far.) Do not read a running GeoUltra128's memory over the network:
  that is a DMA, and at 2 MHz it damages the C128's RAM.

## Contributing

Changes to GeoUltra itself: see [`CONTRIBUTING.md`](../../CONTRIBUTING.md).
