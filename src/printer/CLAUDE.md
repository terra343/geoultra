# GeoUltra printer drivers (src/printer/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skill `geoultra-rom-and-hardware` before changing the serial code (`prnserial.inc`), timing or anything that runs between InitForIO and DoneWithIO, and `geoultra-vice-tests` before changing a test in `tests/print/`. Design: `docs/design/DESIGN.md` ("Printing", "Print spooler", "Colour in GU PDF"). User text: `docs/manuals/GEOULTRA_MANUAL.md` (the Printing chapter). GU PostScript is its own module: `src/psw/CLAUDE.md`.

## What the drivers are
Four GEOS PRINTER files (type "PRINTER", `load = 0x7900`, built by the Makefile rules from `src/printer/*.toml`), all for drive E:
| File | Source | Serves |
|---|---|---|
| GU Epson FX-80 | epson.s | Epson FX-80/JX-80 printers and the Ultimate's virtual printer in Epson emulation: 80 dpi, colour (inks K, C, M, Y by ESC r), 80 x 94 cards |
| GU Commodore MPS | mps.s | MPS-801/803 printers and the Ultimate's printer in Commodore emulation (the firmware's default): 60 dpi across, 7 rows a pass, 60 x 88 cards |
| GU PDF A4, GU PDF Letter | pdf.s (one source, `-D LETTER` for Letter) | PDF files on the Ultimate through the file engine, one file per document in GEOULTRA/print, no printer needed |
| GU PDF A4 data, GU PDF Ltr data | pdfdata.s (+ pdfscript.inc) | APPL_DATA files on drive E: the PDF text (scripts) the PDF driver reads |
- Other files: `printer.cfg` (ld65 config of the four drivers), `pdfdata.cfg` (the scripts, assembled at 0), `prnserial.inc` (shared serial part, included into epson.s and mps.s only).
- Epson and MPS talk to device 4 on the serial bus with their own routines (`prnserial.inc`, any KERNAL ROM, also JiffyDOS): channel 0 (Epson, `PRN_SA = $60`) or 7 (MPS, `$67`). Open, Put and Close run between InitForIO and DoneWithIO (I/O mapped, interrupts off).
- PDF text pages (`StartASCII`, since 2026-12-29, #165): Courier text, 80 x 66, collected in REU bank 27 at `PDFSTRIP_AT` by the kernal (`FE_PDFCOL` `PDF_*`, `src/inc/pdftext.inc` in module 94) and written at the page's end; their scripts are the second part of the data file (`pdfdata.s`, segment TEXT). A page of dots is one 640 x 752 image mask, plus (since 2026-12-02) the paper and ink colour images appended by the kernal (`FE_PDFCOL`, `src/kernal/enginepdf.s`; the bands' colour bytes wait in REU bank 27 at `PDFCOL_AT`, the image's strips at `PDFSTRIP_AT`, 32 written with one command; an empty gupdf.tmp in the print folder says that a page is not done).
- The Ultimate's printer is set up for the chosen driver by the desktop, not here: `src/desktop/prnult.s` (overlay 9).

## The GEOS interface (HG2G chapter 11, entries 20-176 to 20-183)
- The drivers' version stays 2.0 or higher (`src/printer/*.toml`): below it geoWrite's draft and NLQ go to device 4 past the driver (2026-12-30; `tests/print/gwcross.py draft`, `nlq`).
- Jump table at $7900, in this order: InitForPrint (+0), StartPrint (+3), PrintBuffer (+6), StopPrint (+9), GetDimensions (+12), PrintASCII (+15), StartASCII (+18), SetNLQ (+21). Every driver starts with these eight `jmp`s.
- GetDimensions returns the cards across (X) and card rows (Y): Epson 80 x 94, MPS 60 x 88, PDF 80 x 94 (the rows count so that documents paginate as with GEOS's own drivers).
- PrintBuffer: r0 the row's cards, r1 the work buffer, r2 colour bytes (80) or 0, as HG2G. The work buffer (r1, 1920 bytes at most; StopPrint's may be only 640 for ASCII) is kept by the application; state between calls lives in it (Epson W_PHASE, W_FEED; MPS W_COUNT, W_PEND rows waiting). MPS asserts `W_COLS + COLS <= 1920`.
- Zero page: each entry may destroy r3-r15 (PDF r0-r15, kept over the file engine).
- The spooler (`src/kernal/spool.s`) keeps a PRINTER file loaded at $7900 in REU bank 27 and turns the entries except GetDimensions into `jsr SpoolEnt`: calls are recorded and played later from MainLoop. A driver's variables must survive between calls and be re-entrant after the spooler puts it back into its slot. Test both direct and spooled.

## Memory
- `printer.cfg`: RAM $7900, size $0640 (up to $7F3F), segments CODE and BSS (BSS is not cleared at the start).
- Free bytes up to $7F3F from `build/printer/*.map` on 2026-12-18 (recheck after every change, do not trust these numbers):
  - epson: CODE $052F + BSS $18, ends $7E46: 249 bytes free.
  - mps: ends $7CFE: 577 bytes free.
  - pdfa4 and pdfletter: 4 and 3 bytes free since 2026-12-29 (text pages), 28 and 27 before (the image's rows are made in the kernal, `FE_PDFCOL` 3); the scripts stay in the data file.
  - pdfdata.cfg: two parts of 1920 - 770 = 1150 bytes, the dots' (1142 used) and the text pages' (667 used). `pdf.s` DATA_MAX and the cfg must agree.
- Below the driver the background screen ($7680-$78FF) holds geoWrite's bands (see `tests/print/gwbroch.py`); the driver must not touch it.

## Where output goes, and settings
- PDF: `<home>print/<program>-20YYMMDD-HHMMSS.pdf` (home from FE_HOME; folder "print" made when missing; program name from FE_SPOOL 5, 13 characters; time from GEOS's clock at $8516). The file is complete after every page (first page full file, later pages incremental updates with /Prev); opened by the driver at a page's start and end only (FO_WRITE first page, else FO_APPEND) and closed again; the kernal opens it for every 32 strips, so no Ultimate file stays open.
- Epson and MPS: to device 4. The Ultimate's own page files (epson-001.png ...) go to the same print folder, named by `prnult.s`.
- SETTINGS.INI: `[desktop] printer=` names the driver (Settings, Printing page, `src/settings/pprint.s`). `[print] fastbus=on` sets `guPrnFast` (info block $C0FC bit 7, read by `prnserial.inc` Timing, only when the "GU" signature at $C0E0 is present); it shortens the bus set-up and gaps for the Ultimate's printer. `paper=` and `pslook=` are for GU PostScript only.
- Timing under GEOS 2.0: the drivers run there too, so the first branch of `Timing` must give the standard timing without the signature.

## Tests (tests/print/)
- `make test-print` runs ep1.py, mp1.py, pdfsim.py, pdf1.py, gwcross.py, gwbroch.py and the PostScript tests (psref, psc64, psent). In VICE the bytes come from VICE's own printer (device 4, raw output to a file) and are decoded by `epsonstream.py` / `cbmstream.py` and compared dot for dot; `epcall.s` is the Epson caller. `pdfsim.py` runs the PDF driver on py65 with the file engine answered by the test.
- U64 only (ask the user first): `prnu64.py` (all drivers, the Ultimate's printer, PDF read back with mutool), `prnultu64.py` (printer setup), `pickupu64.py`, `epsonspeed.py` and `epsondirect.py` (measurements, not pass/fail).
- A changed driver size or work-buffer use needs the PDF/Epson/MPS tests plus a spooled run.

## Pointers
- Skills: `.claude/skills/geoultra-rom-and-hardware` (IEC timing, $01 and interrupt state), `geoultra-memory-reuse` (work buffer, BSS not cleared), `geoultra-vice-tests`.
- The Makefile rules: `build/printer/%.cvt` and the PDF pair (search "GeoUltra's printer drivers").
- Firmware read for behaviour: GideonZ/1541ultimate `software/io/printer/mps_printer_epson.cc` and `mps_printer_cbm.cc`; credits sit in the file headers.
