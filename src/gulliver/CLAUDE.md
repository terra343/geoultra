# GUlliver (src/gulliver/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skills `geoultra-memory-reuse` (almost every buffer here has more than one user) and `geoultra-vice-tests` before a test. Design: `docs/design/GULLIVER.md`; how programs keep their files: `docs/design/PROGRAMS.md`; user text: `docs/manuals/GULLIVER_GURU_MANUAL.md`.

## What it is
- The web and Gopher browser: one GEOS application for GeoUltra 64 and 128, 40 and 80 columns, with four VLIR records. It needs GeoUltra (file engine calls `FE_UCI`, `FE_FOLDER`).
- Everything goes a piece at a time from appMain (gulliver.s `Tick`), so a page that comes can be stopped and used. Nothing may wait in a loop for the network.
- What comes from the network is not to be trusted: every copy has its limit, every number its range.

## The way of a page
`url.s` (address made whole, `UrlGate`: https through the gateway) > `http.s` with `src/net/tcp.s` or `gopher.s` (fetched) > `body.s` (by type; `feed.s` for idreamtin8bits.com) > `read.s` (HTML to the stream of `doc.inc`) > `page.s` (stream, links, lines in the REU) and `lay.s` (lines) > `show.s` (drawn), `pics.s` (pictures), `scroll.s`, `select.s`, `theme.s`.

## Code that takes turns in the background screen
`marks.s` `Overlay` borrows $6000-$7FFF, fetches a part from the REU, runs it and gives the screen back. Its message (A/Y) is copied, the part itself is gone afterwards: no address in it may be kept.

| Part | Files | Job |
| --- | --- | --- |
| MARKS, INI | marks.s | gateway, settings, own pages |
| FAVS, FAVP | favs.s, favpage.s | the favourites; their pages |
| COPY, DOCX, PAINT | copy.s, save.s, paint.s | clipboard; geoWrite; geoPaint |
| DOWN | down.s | downloads, the place box, GUru started |
| BOOK | bookpage.s | the address books (`src/inc/books.inc`, for GUru too) |
| STRT | startpage.s | the start page's own links, shown and changed |
| CTX | ctx.s | the right button's menu |

## Memory
- `gulliver.cfg`: program $0400 up, BSS must end below $6000 (2026-12-31: $5FF4, 11 bytes free, and 5 before PAGES moves up a page: buffers in LOW fill that gap); records 1 to 3 are loaded once and kept in the REU. The parts' room is in the `.cfg`; ld65 says when one is full.
- ONCE and FIRST (the start) lie where PAGES, FONT and BSS go later: nothing in them may be called after the start.
- REU banks 1-7: the list at the top of `page.s`. A new use is added there.

## Limits
`web.inc`: ROWS 15, FAV_PICKS 6, FAVS_MAX 99, GROUP_MAX 16, address box 60 letters. A change also goes into GULLIVER_GURU_MANUAL.md.

## Tests
- `tests/gulliver/read.py`, `lay.py`, `web.py`: the 6502 code in a simulator against the same in Python (`webread.py`, `weblay.py`): change both.
- `tests/uci/gulliver.py 64|40|80 [part]`: in VICE with an emulated Ultimate; each machine a run of its own. All of them: `make test-network`.
- The gateway's side: `tools/companion/webgate.py`, `tests/companion/test_webgate.py`.
