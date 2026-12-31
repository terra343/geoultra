# GU PostScript: inside

GU PostScript turns a geoWrite 2.x document into a PostScript file on
the Ultimate, in `GEOULTRA/print/<document>.ps`. The pages are laid out
as geoWrite lays them out, so lines and pages break where they break in
geoWrite. `ps2pdf` on a PC makes a PDF of it, and any PostScript printer
prints it. Decisions and plan: docs/design/DESIGN.md, "PostScript writer".

**State (2026-11-19): all six steps.** It writes documents in any
bitmap font (the system fonts, GeoUltra's GU fonts, the user's fonts:
found as geoWrite finds them) with bold, underline, reverse, italic
and outline (as the kernal draws them since #52: #86), tab stops, all alignments and line spacings, pictures, header
and footer, on A4. The LW and GU fonts (IDs 27-37) become the
printer's own fonts as real text: Times, Helvetica, Courier, Avant
Garde, Bookman, Helvetica Narrow, New Century Schoolbook, Palatino,
Zapf Chancery, Symbol, Zapf Dingbats (`realtext.s`); a national font
(the family + 400 for German: GU Serif GE 427, GU Sans GE 428, GU Mono
GE 430, the letters in the DIN 66003 places, #32; + 420 Dutch, 440 French,
460 Swedish, 480 Spanish, 500 Danish, 520 Italian) becomes the same font
re-encoded with those letters (the prolog's `SG` and `DEV`). It is on drive E
and starts from the desktop and from gush with a document. On the U64
(2026-11-19) GeoUTools' manual (11 pages, pictures) takes about a
minute and its file is gwtool ps's byte for byte.

## Use

How to use it is in the user manual, docs/manuals/GEOULTRA_MANUAL.md
("Printing", "PostScript"). This document is about its inside.

## How it works

The application (`src/psw`, assembler, about 7 KB) reads the document
twice through GEOS's VLIR calls (`OpenRecordFile`, `ReadRecord`):

1. **First pass** (`emit.s` Prescan): the header, footer and every page
   record: the number of pages, the page width (640 dots when a ruler
   reaches past 480 in a V2.1 document, else 480), and which characters
   each font and style uses.
2. **Prolog**: the PostScript procedures and one Type 3 font per font
   and style, made from the font's bitmap glyphs as GeoUltra's kernal
   draws them (`font.s`: GlyphBits, a pixel at a time). A glyph has the
   width of its image apart from its advance, as italic leans over the
   next cell; the Type 3 fonts' own procedures (`T3`, `G`, `T3E`, `BG`,
   `BC`) are in the prolog record too. The procedures and the national vectors are
   not in the program: they are its VLIR record 1, made from gwps's
   `PROLOG` (`tools/dev/mkpswprolog.py`, with `pswnat.inc`, the
   national font offsets and suffixes for `realtext.s`), so both writers
   write the same text and a language pack only adds a table entry.
   `emit.s` ProcLoad reads the record at the start through the program's
   own index block (`dirEntryBuf` is its entry then, as for gush's
   overlays: from drive E too) and keeps it in the application's REU
   bank 7; Procs writes it. Without the record, the partial file is
   deleted and the box says "GU PostScript is damaged".
   After the prolog, record 1 holds per language (GEOS's nationality
   order) the header and footer keywords (DATE, TIME, PAGE; DATUM,
   ZEIT, SEITE), the month names and the date's form (gwps
   `KEYWORDS`, #39). Record 2 (`kwinit.s`, linked to run at `$7000`)
   is read by ProcLoad too and run once: the date and time strings from
   GEOS's clock, in the language of `$C010`; `keyword.s` fills each
   page's header and footer in place after reading them (`KwFill`,
   rulers, font cards and graphics passed over; a replacement that would
   not fit leaves the word), the page number the file header's start
   page (`$89`) + the page's index. The first pass fills PAGE with every
   digit, so the Type 3 fonts have all of them (gwps does the same).
3. **Pages**: each page record laid out line by line as geoWrite
   measures lines (`layout.s`: margins, tab and decimal stops, the break
   after the last space, line height and leading, alignment and
   justification), written as runs of text; pictures decompacted as
   image masks (`picture.s`).

The text it writes is exactly what `gwtool ps` (tools/gwps.py) writes
for the same document: the PC tool is the reference. The output goes
through GeoUltra's file engine (`out.s`: `FE_HOME`, `FE_MKDIR`,
`FE_OPEN`, `FE_WRITE`, `FE_CLOSE`). The engine uses GEOS's buffers
`$8100-$84FF` as scratch, and `fileHeader` holds the open document's
record index, so `out.s` keeps those 1 KB around every engine call
(at `$7B40`; found on the U64, where the second page could not be read
after the first write).

Fonts (`font.s`): each font ID the document uses gets a slot (up to 16:
its widths, height, baseline and file name), found with FindFTypes and
the font ID in each FONT file's header. Only one record file can be
open at a time, so the document is closed after the first pass while
the fonts are looked for and their images read for the Type 3 glyphs,
and opened again for the pages.

Memory: the application at `$0400`, the page record at `$2E20` (7 KB),
header and footer, the fonts' widths and names, the output buffer, the
line's characters and the variables up to `$5FFF`; a font image while the prolog is
written, then a picture record, in the background screen's place
(`$6000-$7F3F`; the application draws on the foreground only).

On the C128 (since 2026-12-26 in 80 columns too): the boxes' x are doubled by
GEOS 128's flags (psw.s `DoubleR`, `DoubleX`); in 80 columns `$6000-$7F3F` is
the upper half of what lies behind the boxes, so `Imprint` comes after the last
use of that memory before a box. The document is always measured with the 40
columns' system font (font.s `NarrowFont`, `FE_KEYS` with `KEYS_FONT`), so the
file is the same on either screen; the font under the I/O area is read through
the MMU there (`RamOn`). Test: `tests/uci/ps128.py`.

## Tests

- `tests/print/psc64.py`: GU PostScript in VICE on GeoUTools' manual (11
  pages, pictures), the file engine's Ultimate calls answered by the
  test; its file must be the same as `gwtool ps`'s, byte for byte.
  `--doc=features`: psref.py's test document (GU fonts at 10-24
  points, header and footer, alignments, spacings, decimal tabs)
  against `gwtool ps`, with real text, and a fourth page in the GE
  fonts (from the disk), its German letters checked in ghostscript's
  text. `--letter`, `--c64` click those in the options box (gwtool ps
  `--letter`, `--bitmap`). `--norec`: the program without its record 1
  (its sequential build): the partial file deleted.
- `tests/print/psent.py`: started with a document from gush and from the
  desktop's context menu (the engine's `FE_RUNDOC`: an application on
  drive E with a document), each file the same as `gwtool ps`'s.
- `tests/print/psu64.py`: on the U64, the desktop's "make PostScript"
  on the manual, the file read back over FTP and compared with `gwtool
  ps`'s; the user's files put back.
- `tests/print/psref.py`: `gwtool ps` against geoWrite's own printout,
  dot for dot (docs/manuals/TOOLS_MANUAL.md, "PostScript").
