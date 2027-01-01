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
  no status line while connected. RUN/STOP, or the pointer at the top edge, brings the
  menu back.
- The first entry of the address book: `bbs.idreamtin8bits.com`, port 6510 in PETSCII
  (6500 in ASCII). Its 80-column version (port 8502) is the first of the standard book's group
  "C128 PETSCII 80" (2027-01-01).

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

**Telnet** (`telnet.s`): 255 and a command are taken out, every offer and wish but "binary" is refused.
Boards that know no telnet send 255 as the letter pi: without a command after it, it is
that letter.

`make test-guru` runs both on a 6502 emulator against the same rules in Python: small
cases, 300 streams of random bytes, 305 for telnet, and that drawing only what was
reported gives the same picture. The rows are a list of
which stored row is where, so a scroll turns 25 numbers and moves no characters.

## The program (first version built 2026-12-30)

`make guru` builds `build/guru/guru.cvt`; `tests/uci/guru.py 64|40|80` calls a small
board of its own in VICE and compares every dot. It comes on `gulliver.d81`, with GUlliver.

- **Drawing** (`draw.s`): the machine's own characters, read from its ROM at the start, 8 x 8 dots,
  a colour a cell, black paper and border. Bytes from the board change the tables only; which cells
  changed is kept, and all of it comes on the screen at once, many rows up as one move (GEOS's
  MoveData, by the REU). The cursor blinks; the bell lights the border.
- **The connection** (`src/net/tcp.s`, GUlliver's too): the Ultimate's network target through
  FE_UCI, never waiting but for the call itself.
- **From GUlliver:** a telnet link starts GUru with GetFile; the address stands at `$7E00` (net.inc
  DIAL_*), memory that a program's start leaves alone.
- **Back to GUlliver** (2026-12-31): called from a page, GUru's list and its geos menu say "back to
  GUlliver", which then shows that page again (net.inc DIAL_BACK, addresses to 159 characters; a longer
  one: the start page).
- **Kept:** board > keep this board writes it into the address book. A book GUru cannot read (over
  4 KB) is left alone.
- **The session as text** (`log.s`, 2026-12-31): every row that leaves the screen, at the top or when the
  board clears it, goes to the REU, 64 KB a call; "save the session" writes it and the screen as
  ASCII lines through the place box (PLACEBOX.md) to the stick. "Copy the screen" puts the screen as a
  Text Scrap on the clipboard. Graphics become the nearest sign.
- **Notes:** what was done, or why not, stands in the top row for some seconds.
- **The keyboard:** letters as on a C64 in small letters, C= and a letter the graphics on the left of
  the keys, C= and 1 to 8 colours, F1 to F8, the cursor keys, HOME, CLR, INST, DEL.
- **The menu** comes with RUN/STOP, or with the pointer at the top edge, and lies over the board's
  screen; the board waits meanwhile. RUN/STOP itself can be sent from it. (The user, 2026-12-30.)

## The boards (rebuilt 2026-12-31, `list.s`, `boards.s`)

- **The list:** our own entry first, then the `telnet://` lines of the address book without a group, then each group as a
  folder with its number of boards (2026-12-31, the user's choice); 45 boards in all, 16 folders, nine rows on a
  page. RETURN, a digit or a click opens a folder; DEL or its first row goes back. A new board belongs to the open folder.
  One is marked: cursor keys or the wheel move the mark, RETURN calls it. A digit or a click calls at once.
- **An entry** can be changed (name, address, group, type), added, removed after a question, and moved up or
  down. Each change is written at once. The start page's star of GUlliver stays as it is.
- **The type** stands behind the address, so GUlliver keeps it without knowing it, and a click there passes it
  on: nothing (PETSCII, and ANSI when the board shows that), `/ansi`, `/80` (PETSCII in 80 columns, on the C128's
  80-column screen; 40 elsewhere). "Keep this board" writes `/80` when that is what is shown.
- Which line of the file is changed is told by counting the `link=` lines, GUlliver's among them.
- `B`: the address books (GULLIVER.md "Address books"); D there and a digit or a click removes one, after a question.
- `C`: an address typed, `name:port`; without a port 23.

## The right mouse button (2026-12-31, `menu.s`)

| Under the pointer | What it offers |
| --- | --- |
| a board in the list (it gets the mark) | call, change, move up, move down, remove |
| the rest of that page | call another address, a new board |
| a board's screen | copy the screen, paste, look back, save the session, receive with XMODEM or Punter, hang up |
| a web address there | open it in GUlliver (hangs up), copy the address, copy the screen, paste, look back |
| after the end | copy the screen, look back, save the session, back to the list |

An address is a word that begins with `http://`, `https://`, `gopher://` or `www.`, or (the user, 2027-01-01) names with
dots whose last is a country's two letters or com, org, net, edu, gov, dev, app, info, online, up to its end or a "/"
(menu.s `Bare`): no file name, number, mail address or `name:port`. In one row; a full stop or
the like behind it is left out. All of it but the address's two is in the menu bar or on a key, too.

## Looking back and pasting (2026-12-31, `look.s`)

- **Look back** (the menu, or the wheel up in a board): the session's text (`log.s`) over the board's
  screen, 23 lines, without its colours. Cursor up, down and the wheel: four lines; left, right: a page; HOME,
  CLR: the oldest, the newest. RUN/STOP, RETURN or a click: the board. It waits meanwhile; its screen's tables
  lie in the REU.
- **Paste** sends the text on the clipboard as if typed, 25 to 30 letters a second and a rest after each
  RETURN, at most 4 KB. RUN/STOP or the menu stops it.

## Parts that take turns (2026-12-31, `far.s`, `guru.cfg`)

GUru was full. What is not always needed runs at $4600, one part at a time: the list, files, the text
functions, the right button's menu, and the tables that the PC's letters are made from. All lie in the one file
behind the program, go to the REU at the start (bank 2) and are fetched by the call. A part has no variables of its
own. A part that calls another comes back afterwards.

## 80 columns (built 2026-12-31, `src/guru/draw80.s`)

On the C128's 80-column screen a board's 40 columns stand in letters twice as wide. "Boards in 80
columns" in the board menu, there only, is for boards that send PETSCII for 80 columns: letters of 8 x 8,
the full width; what stands on the screen stays, and the choice holds until GUru ends (a board's own type goes first). Our own pages
stay in 40.

- A row is drawn a dot line at a time, its changed cells in one run, so the VDC counts its address
  itself; `font` is turned once for that (all first lines, then all second ones). Rows go up by the
  VDC's own copying. The interrupts are off for one line or piece at a time.
- The colours need 64 KB of VDC RAM (GEOS's colour mode 2), nearest of the VDC's sixteen: orange and brown
  are both dark yellow, dark grey and black stay apart. With 16 KB black on light grey, as GEOS's.
- The tables have rows of 80 cells on every machine (pet.s STRIDE); `cols` says how many are used.
- Not yet seen on a real C128: how fast it is there.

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

### Built 2026-12-31

- **`ansi.s`:** the codes, into the same tables as PETSCII's: characters as the PC numbers them, ink and
  paper in ANSI's order. Cursor (`A`-`H`, `f`, `d`, `s`, `u`), erasing (`J`, `K`, `X`), cells and rows in and
  out (`P`, `@`, `L`, `M`, `S`), colours (`m`: 16, bright, turned; of 256 or a red-green-blue value the
  nearest), and the answers to `5n` and `6n`. Others are read and left out. A full row goes on in the next at
  once, as ANSI.SYS does. `tests/guru/ansi.py`: small cases and 300 streams by chance against the
  same in Python.
- **The characters** (`tools/dev/mkcp437.py`): letters and digits from the machine's own ROM, the lines from
  which way their arms go, blocks and signs own drawings. The accents are put on the ROM's letters; a
  capital goes down a row for its own (2026-12-31).
- **Seen by itself:** PETSCII has no ESC, so the first `ESC [` turns a board's screen into ANSI's. "This board in ANSI" in the board menu does it by hand, and back.
- **The keys** send ASCII then: DEL a backspace, the cursor keys and F1 to F8 as xterm's, C= and a letter
  Control.
- **The session as text** keeps letters, and makes `+`, `-`, `|` and `#` of lines and blocks.
- **On 320 dots** (the C64, the C128's 40 columns; `draw48.s`): all 80 columns, letters of 4 x 8 from the
  public domain font 4x6 (Janne V. Kujala; `tools/fonts/src/4x6.bdf`), lines and blocks our own. Two letters
  share a cell of one ink and one paper: a blank counts only its paper, a full block only its ink, and a letter
  is turned round where that gives both their colours; else the left one's colours count. The colours are the
  VIC's nearest. A row takes at most 27 ms at 1 MHz.

### Files from a board: XMODEM (2026-12-31)

- **board > receive with XMODEM**, once the board says that it waits: the place box asks where to and under which
  name, then GUru asks the board to begin (`xmodem.s`). Blocks of 128 and 1024 bytes, with a CRC, or a sum for old
  boards. The menu bar's place shows how much there is; RUN/STOP stops it. A file that does not come whole
  is deleted.
- XMODEM sends no length: a file ends with up to 127 bytes 26 more than it had (1023 with blocks of 1 KB). They stay, as they could be
  its own. Disk images and programs do not mind.
- **Telnet and files:** a server that speaks telnet sends a 255 in the file twice, one that does not, once. GUru
  starts with what the board has shown (`spoken`) and changes over after a block that is bad or cut. "Binary"
  (RFC 856) is the one option it agrees to.
- **Tests:** `tests/guru/xmodem.py`, a sender in Python against the 6502 code: both sizes, CRC and sum, with
  and without telnet, damaged, lost, cut and repeated blocks, stopped by either side, no room.
  `tests/uci/guru.py`: a file over the network onto the stick.

### Punter (2026-12-31)

- **board > receive with Punter** (`punter.s`), on XMODEM's file, progress line and RUN/STOP. Punter C1, one
  file at a time, as Steve Punter's own text and Michael Steil's "The Punter C1 Protocol" (pagetable.com)
  describe it. The board sends the file's kind first; GUru does not use it, as the place box has the name.
- Where the two differ, both work: a first block with or without the kind, the end with SYN or S/B, one or
  three S/Bs as the farewell. The rest of the farewell does not reach the screen.
- C1 has no word for stopping: after RUN/STOP GUru says BAD once and then nothing, so that a board that waited
  for a word on its block says ACK, and gives up after its 12 tries (some 7 seconds).
- The file has its exact length, unlike with XMODEM.
- **Tests:** `tests/guru/punter.py`, a sender in Python: blocks of 40 to 255, with and without telnet, a slow
  line, damaged and lost blocks and words, hung up, stopped, no room. `tests/uci/guru.py`: over the network.
  No real board yet.
- Not there: several files in one go (Multi-Punter), sending.

## Real boards (tried 2026-12-31, in VICE through a relay on the PC)

- **ANSI**, on the C128's 80 columns and on the C64: ACiD Underworld, The Bottomless Abyss, Fluph, Xibalba,
  Distortion, The Pharcyde, Black ICE, Agency (20 for Beers and aBSiNTHE on the C128 only). Each was seen as ANSI by itself; the screen's
  characters and colours were those of the test's model, after up to 228,000 bytes.
- **PETSCII**, on the C64: iDreamtIn8Bits, Retrocampus, Word, The Hidden, Retrohack, The Cabin, Cottonwood,
  Borderline, Particles! (which chose ANSI). Up to the login only; no files.
- **PETSCII in 80 columns**, on the C128's 80-column screen: Elevenses, Vertrauen, Digital Rainbow, Commodore Archive,
  Funtopia, Jersey Jam, Taco Pronto, Magnum, 4d2 dot org, C3BBS, Halcyon, HispaMSX, End of the Line; all Synchronet,
  whose port for it is 128 (64 for 40 columns). The nine PETSCII boards in 40 columns were right there, too, in double width.
- **No Telnet answers on those ports:** Synchronet asks its Telnet questions there as well, but takes the refusals for
  what the caller types: "n'" stood behind "Login:". `telnet.s` `mute`: on ports 64 and 128, and for a board of type
  `/80`, nothing is refused aloud. Synchronet then calls the connection "raw" and works.
- **A call starts in small letters and capitals** since then: Cottonwood, Particles!, Borderline and The Cabin write
  their first lines for that and do not switch; the others switch for themselves.
- aBSiNTHE sends plain text before its first ANSI code: its first lines are in the wrong case unless the board's type
  is "ANSI from the start".

## To build, in this order

1. Sending files (XMODEM, Punter). 2. Texts on the function keys, such as a name; no passwords, for the
   stick can be read by anyone. 3. Calling again until a busy board answers. 4. Several files in one go
   (Multi-Punter, YMODEM), later ZMODEM.
5. The desk accessories in the geos menu. 6. The PC's sixteen colours exact, by the Ultimate's palette.
