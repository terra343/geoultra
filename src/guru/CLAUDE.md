# GUru (src/guru/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skills `geoultra-memory-reuse` and, before a test, `geoultra-vice-tests`. Design: `docs/design/GURU.md`; user text: `docs/manuals/NETWORK_MANUAL.md`.

## What it is
The BBS terminal: one GEOS application for GeoUltra 64 and 128, 40 and 80 columns. PETSCII and ANSI, telnet, XMODEM and Punter C1 (receiving only). `guru.s` `Tick` (appMain) reads from the board and draws; nothing may wait in a loop.

| File | Job |
| --- | --- |
| guru.s | start, menu, keys, list, connection, notes |
| telnet.s, `src/net/tcp.s` | the telnet options; the connection |
| pet.s, ansi.s | what the board sends, to cells |
| draw.s, draw48.s, draw80.s | cells to dots: 40 columns, ANSI on 320 dots, 80 columns |
| boards.s | the list, from the favourites it shares with GUlliver |
| log.s | the session's text (a ring of 64 KB in the REU), place box, screen copy |
| xmodem.s, punter.s | files; xmodem.s has what both need (the file, the progress line, stop) |

## Rules
- What the board sends is not to be trusted: lengths and positions are bounded, a file name is never the board's.
- While a note is shown nothing is read from the board, but for a file that comes; what is to be sent goes out all the same.
- A file's states: RUN/STOP, a hang-up and a full disk can come in each; a finished file is never deleted (sweep 38).
- Protocols from their public descriptions only (`docs/design/GURU.md`); no one's source code.

## Memory
`guru.cfg`: BSS must end below $6000 (2026-12-31: $5D44); $6000-$6FFF is the shared buffer (Punter's block at $6F00), the font at $7000-$77FF.

## Tests
`tests/guru/pet.py`, `ansi.py`, `xmodem.py`, `punter.py` (simulator; xmodem.py links punter.s too), `tests/uci/guru.py 64|40|80` (VICE, with a board of its own). All of them: `make test-network`.
