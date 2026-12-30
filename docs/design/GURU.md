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
reported gives the same picture. A scroll costs about 56,000 cycles in the tables: on a
C128 at 1 MHz too slow for long texts; the REU can move them.

## To build, in this order

1. The connection, taken out of GUlliver's `http.s` into a part of both.
2. Drawing in 40 columns: the machine's own characters, read from its ROM at the start,
   in the bitmap with a colour a cell; scrolled by moving the bitmap (GUlliver's
   `scroll.s`) and the colours.
3. The keyboard: PETSCII from the keys, C= and SHIFT with a letter for the graphics;
   GEOS's driver makes shortcuts of C= keys.
4. The address book, the menu, one screen to choose a board.
5. ANSI. 6. Downloads (XMODEM, Punter).

Open: the key that brings the menu back; the C128's 80-column screen for a PETSCII board
(40 columns in the middle, or letters twice as wide).
