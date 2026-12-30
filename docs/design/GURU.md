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
  80 columns is the second step: on 320 dots with letters of 4 x 6 dots (2026-11-13),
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
- **The connection** (`tcp.s`): the Ultimate's network target through FE_UCI, never waiting but
  for the call itself. Written to serve GUlliver too; its `http.s` still has its own.
- **The keyboard:** letters as on a C64 in small letters, C= and a letter the graphics on the left of
  the keys, C= and 1 to 8 colours, F1 to F8, the cursor keys, HOME, CLR, INST, DEL.
- **The boards** (`boards.s`): our own entry first, then the `telnet://` lines of the address book, nine
  in all: a digit or a click calls. C: an address typed, `name:port`; without a port 23.
- **The menu** comes with RUN/STOP, or with the pointer at the top edge, and lies over the board's
  screen; the board waits meanwhile. RUN/STOP itself can be sent from it. (RUN/STOP was chosen
  here, for boards hardly use it; the user has not said yes to it yet.)

## To build, in this order

1. `tcp.s` in GUlliver as well.
2. A telnet link in GUlliver starts GUru; a board kept in the address book from here.
3. The desk accessories in the geos menu; what is received kept as text; copy to the clipboard.
4. The C128's 80-column screen: it is a 40-column program now.
5. ANSI. 6. Downloads (XMODEM, Punter).

Open: is RUN/STOP the right key for the menu; the C128's 80-column screen for a PETSCII board
(40 columns in the middle, or letters twice as wide).
