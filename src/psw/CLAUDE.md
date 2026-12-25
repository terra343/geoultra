# GU PostScript (src/psw/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skill `geoultra-memory-reuse` before changing buffers or BSS here and `geoultra-vice-tests` before changing a test. Inside: `docs/reference/PSW.md`. Design: `docs/design/DESIGN.md` ("PostScript writer"). User text: `docs/manuals/GEOULTRA_MANUAL.md` (Printing, PostScript). The PDF and printer drivers are in `src/printer/CLAUDE.md`.

## What it is
- A GEOS application ("GU PostScript", `psw.toml`, class GUPostScript, load $0400, 40 and 80 columns) on drive E, with three VLIR records: 0 the program, 1 the prolog (PostScript procedures, languages' keyword words, month names, national vectors), 2 `kwinit.bin` (run once at the start). The prolog record is made by `tools/dev/mkpswprolog.py` (with `build/gen/pswnat.inc`) and joined by `tools/dev/vlircvt.py`; without record 1 the partial file is deleted ("GU PostScript is damaged").
- It turns a geoWrite 2.x document into `GEOULTRA/print/<document>.ps`, laid out as geoWrite does. The PC tool `tools/gwps.py` (`gwtool ps`) is the reference: the tests compare the files byte for byte.
- Started with a document (ST_LD_DATA: the desktop's "make PostScript", gush `"/e/GU PostScript" "/b/doc"`) or alone (a file box). Flow in `psw.s`: Start, Defaults (paper and look from SETTINGS.INI), Choose, Options box, Busy, Write, Report, EnterDeskTop.

## Source files
| File | Job |
|---|---|
| psw.s, psw.inc | start, document choice, progress box; shared constants, buffer addresses (psw.inc asserts the buffers end below $6000) |
| emit.s | first pass (Prescan), prolog (ProcLoad, Prolog), pages and runs of text |
| layout.s | geoWrite's line measure (margins, tabs, alignment, line height) |
| font.s | font slots (up to 16 IDs), FindFTypes, glyph bits for the Type 3 fonts |
| realtext.s | LaserWriter and GU fonts (IDs 27-37, national +400 for German) as the printer's own fonts |
| picture.s | geoWrite graphics as image masks |
| keyword.s, kwinit.s | header and footer keywords DATE, TIME, PAGE (DATUM, ZEIT, SEITE) |
| options.s | paper and look box, defaults from `[print]` |
| out.s | output file through the file engine (FE_HOME, FE_MKDIR, FE_OPEN, FE_WRITE, FE_CLOSE), blocks of OUT_MAX 256, number formats |

## Texts
- By number, as everywhere (lang/texts.txt 1330-1343; psw.inc guText): options.s `Phrase` fetches into `rawText`, fills in %1 and leaves the line in `phrase`. The buttons A4, Letter, Real and C64 are compiled pictures, the same in every language.

## Memory (psw.cfg)
- ZEROPAGE $90-$EF (size $60), APP $0400-$2E1F (size $2A20), BSS (VARS) $5AA0-$5FFF (size $0560), KWINIT at $7000 (size $0B40, record 2).
- From `build/psw/psw.map` on 2026-12-26: CODE ends $2BB3, so 620 bytes free (the Type 3 fonts' procedures moved to the prolog record, #86); BSS ends $5FFE, so 1 byte free; KWINIT $13B of $B40.
- The page record sits at $2E20 (7 KB); FONTBUF $6000 (a font image, then a picture record) is in the background screen's place ($6000-$7F3F; the application draws on the foreground only, `dispBufferOn`; in the C128's 80 columns it is part of what lies behind the boxes: `Imprint` after its last use). `ClearBss` at the start: BSS is not cleared by the loader.
- `out.s` keeps GEOS's $8100-$84FF (1 KB, engine scratch and fileHeader) at $7B40 around every engine call.
- Only one record file can be open: the document is closed after the first pass while fonts are searched, then reopened.

## Settings that affect it
- `[print] paper=letter` (else A4) and `[print] pslook=c64` (every font from its bitmaps; else real text for the LW and GU fonts) set the options box's defaults; read with FE_READ of SETTINGS.INI (INI_MAX $0800 in options.s). Language for keywords and months: GEOS nationality ($C010). Year: 2000 + the clock's two digits.

## Tests (tests/print/)
- `tests/uci/ps128.py 80|40 real|c64`: on GeoUltra128, compared with gwtool ps.
- `psc64.py` (VICE, GeoUTools' manual; `--doc=features`, `--norec`, `--letter`, `--c64`), `psent.py` (gush and desktop start), `psref.py` (gwtool ps against geoWrite's own printout), all in `make test-print`. `psu64.py` on the U64 (ask first). The test answers the file engine's Ultimate calls in VICE.
- psc64's text check needs real text: with `--c64 --doc=features` its four umlaut lines fail by design, the byte comparison counts.
- Any change to the written text must be made in `tools/gwps.py` and `src/psw` together, then compared byte for byte.

## Pointers
- Skills: `.claude/skills/geoultra-memory-reuse`, `geoultra-vice-tests`, `geoultra-rom-and-hardware` (U64 and file engine).
- Behaviour read in mist64's reassembled geoWrite and Michael Steil's "Inside geoWrite" (credits in the file headers; no code copied).
