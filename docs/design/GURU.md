# GUru: a terminal for bulletin boards

GUru calls the boards (BBSes) that can be reached over the Internet, in PETSCII and
later in ANSI. Its own program beside GUlliver (GULLIVER.md): the two share the
connection, the address book (`data/shared/ADDRESS.INI`, `telnet://` entries),
downloads and the settings' code, not their core. Beta 7 and 1.0 do not wait for it.
Earlier talks: NETWORK.md; one file for the C64 and the C128: GULLIVER.md.

## Decided (the user)

- The name (2026-11); its own program, one file for the C64 and the C128; only
  commands that firmware 3.14d has (2026-12-27).
- **PETSCII first** (2026-12-30): 40 columns with colours, on both machines. ANSI with
  80 columns is the second step: on 320 dots with letters of 4 dots (2026-11-13; see below),
  on the C128's 80-column screen with letters of 8 x 8 and the VDC's colours.
- **The full screen** (2026-12-30): all 25 rows as the board drew them, no menu bar and
  no status line while connected. A key, or the pointer at the top edge, brings the
  menu back.
- The first entry of the address book: `bbs.idreamtin8bits.com`, port 6510 in PETSCII
  (6500 in ASCII).

## The PETSCII screen (built 2026-12-30, `src/guru/pet.s`)

Every byte changes two tables of 40 x 25, characters (screen codes, bit 7 reversed)
and colours, as the C64's own screen editor would; it draws nothing and says what
changed: a cell, one row up, all empty, the other character set, the bell.

- `$20`-`$7F` and `$A0`-`$FF` are characters; at the right edge the cursor goes to the
  next row, below the last row the screen goes up.
- RETURN (`$0D`, `$8D`) also ends reversed. Cursor right and left go over the edges,
  cursor up stops at the top. HOME and CLR keep colour and reversed.
- DEL pulls the rest of the row to the left; at a row's start it empties the last cell of
  the row above. INST makes room when the row's last cell is empty. A row is 40
  characters: the editor's pairs of rows (80) are not kept.
- The sixteen colour codes, reversed on and off, capitals and small letters, the bell.
  Other codes do nothing.

**Telnet** (`telnet.s`): 255 and a command are taken out, every offer and wish is refused.
Boards that know no telnet send 255 as the letter pi: without a command after it, it is
that letter.

`make test-guru` runs both on a 6502 emulator against the same rules in Python: small
cases, 300 streams of random bytes, 305 for telnet, and that drawing only what was
reported gives the same picture. The rows are a list of
which stored row is where, so a scroll turns 25 numbers and moves no characters.

## The program (first version built 2026-12-30)

`make guru` builds `build/guru/guru.cvt`, 24 blocks; `tests/uci/guru.py 64|40` calls a small
board of its own in VICE and compares every dot. Not in the cartridges yet.

- **Drawing** (`draw.s`): the machine's own characters, read from its ROM at the start, 8 x 8 dots,
  a colour a cell, black paper and border. Bytes from the board change the tables only; which cells
  changed is kept, and all of it comes on the screen at once, many rows up as one move (GEOS's
  MoveData, by the REU). The cursor blinks; the bell lights the border.
- **The connection** (`src/net/tcp.s`, GUlliver's too): the Ultimate's network target through
  FE_UCI, never waiting but for the call itself.
- **From GUlliver:** a telnet link starts GUru with GetFile; the address stands at `$7E00` (net.inc
  DIAL_*), memory that a program's start leaves alone.
- **Kept:** board > keep this board writes it into the address book.
- **The keyboard:** letters as on a C64 in small letters, C= and a letter the graphics on the left of
  the keys, C= and 1 to 8 colours, F1 to F8, the cursor keys, HOME, CLR, INST, DEL.
- **The boards** (`boards.s`): our own entry first, then the `telnet://` lines of the address book, nine
  in all: a digit or a click calls. C: an address typed, `name:port`; without a port 23.
- **The menu** comes with RUN/STOP, or with the pointer at the top edge, and lies over the board's
  screen; the board waits meanwhile. RUN/STOP itself can be sent from it. (The user, 2026-12-30.)

## ANSI: does the plan hold? (looked into 2026-12-30, the user's question)

Yes, in 40 and in 80 columns. A board's ANSI screen is 80 x 25, each letter with a colour of its
own for ink and paper. Welcome screens of six public boards were fetched and drawn as each of our
screens would show them.

| Screen | How | What is lost |
| --- | --- | --- |
| C128, 80 columns, 64 KB VDC RAM | bitmap, letters 8 x 8, a colour byte a letter (18,000 bytes) | nothing; the VDC's 16 colours are the PC's |
| C128, 80 columns, 16 KB | the VDC's text mode, our own letters (about 8 KB) | coloured paper: one ground for all; menus need the bitmap, so the mode has to change for them |
| 320 dots, all 80 columns | letters 4 x 8, two in a cell of 8 x 8 | when both need more than two colours together, one gets the other's |
| 320 dots, 40 of the 80 | the PETSCII drawing as it is, 8 x 8, moving along with the cursor or by key | nothing but the overview; a key changes between the two |

- **The clash is smaller than was thought:** 9 of 569 filled cells (under 2%) in the one picture with
  coloured blocks all over, none in the other five. Solid blocks and blanks need one colour only, so
  a cell is worked out from what its two letters really show. Six screens is few, and only one was
  full of colour: try more before the drawing is final.
- **Letters 4 x 8, not 4 x 6:** 25 rows of 8 fill the 200 lines exactly, blocks and lines join, and
  the colours fall in the cells. The 4 x 6 font of 2026-11-13 stands in them, with own drawings for
  the PC's lines and blocks (code page 437).
- **Colours:** the VIC's nearest; on an Ultimate 64 the PC's own 16 can be loaded as the palette.
- **Memory:** 4 KB for the 80 x 25 table, about 3 KB for the letters, 1 to 2 KB of code; GUru has some
  12 KB left. The rows turn as in `pet.s`.
- **Speed:** as PETSCII's on 320 dots. The VDC gets 8 bytes a letter through its two registers, about
  16,000 for a whole page: to be measured on the real C128, for the emulator says little about it.
- **Not by itself:** some boards send 256 colours or UTF-8, not code page 437: nearest colour, `?`.
- The 80-column PETSCII switch uses the same 80 x 25 table and drawing, with the machine's letters.

Order: the table and the codes (tested in Python first, as `pet.s`), 40 of 80, all 80 on 320 dots, then
the C128's 80 columns together with double-width and 80-column PETSCII.

## To build, in this order

1. Back to GUlliver after a board that it called.
2. A kept board's name and group changed here (now on GUlliver's page of favourites).
3. The desk accessories in the geos menu; what is received kept as text; copy to the clipboard.
4. The C128's 80-column screen (the user, 2026-12-30): a board's 40 columns in letters twice as
   wide, and a switch for boards that send PETSCII in 80 columns.
5. ANSI. 6. Downloads (XMODEM, Punter).
