# The standard box for a place and a name

Status: built 2026-12-30 (`src/placebox/`, `src/inc/placebox.inc`; `make placebox`), from the user's
wish of that day: GUlliver's box for a download "with directory browsing and drive buttons,
including the USB and SD drives", and as "a standard dialogue in GeoUltra for reuse". GUlliver
uses it. English only so far.

## What it is for

`DBGETFILES` (FILEBOX.md) is GEOS 2.0's box: names on one GEOS drive, no Ultimate storage and no
name to type, and it has to stay so for GEOS programs. This one is for GeoUltra's own programs
and new ones: it asks for a **path** as the file engine takes them (`/a/letters/Name`,
`/usb0/Downloads/x.prg`).

- **Save:** a folder chosen and a name typed. GUlliver (downloads, a page for geoWrite), GUru
  (downloads, a session kept), later Notepad, Dualpad, Dualview, GU PDF.
- **Open:** a file chosen. GUru (uploads), Dualview, the desktop's *mount*.

## On the screen

    +------------------------------------------------------+
    | Save the file as                                     |
    | [A] [B] [C] [D]  [USB0] [USB1] [SD]                 |
    | /usb0/Downloads                                       |
    | +--------------------------------------------+-+      |
    | | ..                                         |^|      |
    | | games/                                     | |      |
    | | manual.pdf                          120 KB |#|      |
    | | tool.prg                             10 KB |v|      |
    | +--------------------------------------------+-+      |
    | Name: [program.prg                         ]          |
    | [  OK  ]            [ New folder ]        [ Cancel ]  |
    +------------------------------------------------------+

- **Places:** only those that are there: mounted drives, and the Ultimate's storage as `/` lists
  it (`FE_OPENDIR` on `/`). Drive E only when opening (it is read-only).
- **List:** folders first, then by name. A click on a folder goes in, `..` up. When saving,
  files are shown (to see what is there), and a click on one takes its name; when opening, a
  double click or OK takes it. Cursor keys, page keys, HOME and the mouse wheel move, as in the
  desktop's list.
- **Name:** the keyboard always writes here, at GEOS's own upright cursor, which blinks (2027-01-01). Its longest is what the place allows: 16 letters on
  a drive, longer on the Ultimate.
- **There already:** when saving, the box asks before it closes: replace, or a key for another
  name. The program is told which it was.
- **Colours:** a frame in GeoUltra's greys, the list and the name black on white, in 40 columns and
  in 80 with colours of 8 x 8 cells; the program's come back.

## For a program

`placebox.inc`: the macro `PlaceBoxCode` puts the routine `PlaceBox` (60 bytes) into the program;
r0 = a block, which with its texts and buffer lies outside $6000-$7FFF:

| Offset | Size | |
|---|---|---|
| 0 | 1 | `PB_OPEN` ($80): a file that is there is chosen, else a name to save under; `PB_DRIVES` ($40): saving, on a drive only (GEOS files, made with the kernal's calls) |
| 1 | 2 | the title (a text) |
| 3 | 2 | a buffer of 128 bytes: in, the folder and name to begin with (a folder that is not there: the nearest one above it); out, the path chosen |
| 5 | 1 | back: `PB_NONE`, `PB_CHOSEN`, `PB_REPLACE` (the file is there: yes, replace it) |
| 6 | 2 | "PB" |

Back: X = 0, or `GetFile`'s error: the box is not on this GeoUltra. The program draws lines 24-191
again itself. It remembers the last place itself, by leaving it in the buffer.

## How it runs

**As a desk accessory**, "GU Place Box", found by `GetFile`: on the program's own disk, or else on
drive E, where it is since 2026-12-31 (the user's choice).
`LdDeskAcc` puts aside the memory it loads over ($6000-$7EFF) and the kernal's state in the REU, and
`RstrAppl` puts them back. So the box works on GeoUltra 0.9.6 Beta 7, too, from the program's disk. It is not in
programs' lists of accessories, as it does nothing when it is opened there: only the first `SYSDRV_DAS` of drive
E's are (sysdrive.s). The routine that calls may itself lie in that memory. The block's
address goes in a0 (`$FB`), which comes back.

The list (up to 512 names, sorted) is in bank 0 of the program's REU part from $4000 on, the
program's colours at $C400: a program that keeps something of its own there cannot use the box.
Network connections and open files stay; what comes meanwhile waits.

What it cannot do: be called **by** a desk accessory (GEOS allows one at a time).

Still to do: the user's language; an ending to show only (".d64").

## Tests

In VICE with the emulated Ultimate, on both machines: each place, folders in and out, a long
folder, names too long, a name that is there, new folder, Cancel; the program's memory, zero
page and screen compared before and after, byte for byte.

## Order

1. The box, with a test program (done: `tests/uci/placebox.py`).
2. GUlliver's downloads and saved pages use it (done).
3. GUru from its start.
4. The others when they are next worked on; not before 1.0 unless the user asks for it.
