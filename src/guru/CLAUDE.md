# GUru (src/guru/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skills `geoultra-memory-reuse` and, before a test, `geoultra-vice-tests`. Design: `docs/design/GURU.md`; user text: `docs/manuals/GULLIVER_GURU_MANUAL.md`.

## What it is
The BBS terminal: one GEOS application for GeoUltra 64 and 128, 40 and 80 columns. PETSCII and ANSI, telnet, XMODEM and Punter C1 (receiving only). `guru.s` `Tick` (appMain) reads from the board and draws; nothing may wait in a loop.

| File | Job |
| --- | --- |
| guru.s | start, menu, keys, connection, notes, pasting's pace; `Do`: what a menu can do (guru.inc DO_*) |
| far.s | the parts that take turns, and a stub (`f...`) for each of their routines |
| list.s | our own pages: the list, an entry, questions |
| books.s, `src/inc/books.inc`, `boards.inc` | the address books, for GUlliver too; the standard one's boards |
| menu.s | the right button's menu |
| look.s | looking back; the text to be pasted |
| telnet.s, `src/net/tcp.s` | the telnet options; the connection |
| pet.s, ansi.s | what the board sends, to cells |
| draw.s, draw48.s, draw80.s | cells to dots: 40 columns, ANSI on 320 dots, 80 columns |
| boards.s | the address book, shared with GUlliver: read, changed |
| log.s | the session's text (a ring of 64 KB in the REU), place box, screen copy |
| xmodem.s, punter.s | files; xmodem.s has what both need (the file, the progress line, stop) |

## Rules
- The list: `view` has a row's board, folder ($80 + k) or way back; `Cur` gives the marked one's. `sel` is a row, not a board. View reads every entry: `fields` is another one's afterwards.
- What the board sends is not to be trusted: lengths and positions are bounded, a file name is never the board's.
- While a note is shown nothing is read from the board, but for a file that comes; what is to be sent goes out all the same.
- A file's states: RUN/STOP, a hang-up and a full disk can come in each; a finished file is never deleted (sweep 38).
- Protocols from their public descriptions only (`docs/design/GURU.md`); no one's source code.

## Memory
- `guru.cfg`: what stays, from $0400; BSS must end below $4600 (2026-12-31: $427F). Parts at $4600-$5FFF, one at a time: LIST (list.s, boards.s), BOOKS (books.s), FILES (xmodem.s, punter.s), TEXT (log.s in part, look.s), MENU, PCFONT.
- Call a part's routine by its stub (`jsr fList`) from everywhere but the part itself; only variables in BSS last. A text's address in a part is no good to another part.
- $6000-$6FFF: one buffer for all (the address book, a file, a scrap, the pasted text). Whoever uses it on the list's page calls BoardsLoad afterwards (guru.s `Reload`). $7000 the font, $7800-$7AFF an entry taken apart, $7B00 the list's folders, $7E00 net.inc's.
- REU: 0 the place box, 1 the session's text, 2 the parts and, from $8000, the screen's tables while looking back.

## Tests
`tests/guru/pet.py`, `ansi.py`, `xmodem.py`, `punter.py` (simulator; xmodem.py links punter.s too), `tests/uci/guru.py 64|40|80` (VICE, with a board of its own) and the same with `new`, `look` or `books` behind it (list and entries; looking back, pasting; the first start, folders, address books); they can run side by side. All of them: `make test-network`.
