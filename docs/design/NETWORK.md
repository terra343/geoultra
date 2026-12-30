# GeoUltra: network and Ultimate applications

> **Design record.** This document records how a part of GeoUltra was
> decided and planned; parts describe plans that changed later. The
> manuals (docs/manuals/) describe GeoUltra as it is.

Moved out of DESIGN.md on 2026-12-09.

## Roadmap: network and Ultimate applications (the user, 2026-11-12)

The public summary of what is planned and known is docs/ROADMAP.md
(since 2026-12-02); this record keeps the details.

On the roadmap (the user, 2026-11-12: all of them), after the first
release; the order below is the suggested one (smallest first, each
building on the one before), to be fixed when phase 3 ends. The Ultimate
gives TCP and UDP sockets (UCI
network target: connect, read up to a packet of 896 bytes, write; no
listening sockets in firmware 3.15) and an HTTP target (firmware 3.15;
the library's functions are untested on hardware, and a raw exchange
does not show the server's status code).

- **Telnet BBS client with PETSCII and colour: feasible, medium scope.**
  The cleanest way is for the terminal to switch the VIC to text mode
  with the machine's own character ROM while it runs (exact PETSCII, 16
  colours per character, hardware scrolling help; no glyphs copied) and
  back to the GEOS bitmap for its menus and dialogs, GEOS's interrupt
  and processes running on. A bitmap renderer (40 x 25 in 8 x 8 cells,
  one colour pair per cell, as PETSCII has) would also work, with REU
  DMA for scrolling. Needed: PETSCII control codes (colours, reverse,
  cursor, clear), a minimal telnet negotiation (IAC answered with
  refusals), its own keyboard reading for the C= and SHIFT graphics keys
  (GEOS's driver turns C= + key into shortcuts), a phone book, and
  downloads (XMODEM, Punter) through the file engine onto any drive.
  Speed is not the problem: the socket delivers far faster than a modem.
- **A light web browser for HTTP sites: feasible, larger scope.** The
  target (the user, 2026-11-12) is exactly the sites made for old
  machines: FrogFind (search and modern pages simplified, served over
  HTTP) and the like (68k.news, text-only sites). HTTPS: research on
  supporting it in the Ultimate's firmware is going on (the user); if it
  comes, the browser takes it through the firmware, not on the 6502. GEOS suits the
  rendering: proportional fonts, bold and italic, headings in larger
  sizes, word wrap, links as underlined text. Pages kept in the REU (16
  MB) and parsed as a stream; HTTP/1.0 over a raw TCP socket (status
  codes and redirects); UTF-8 folded to the GEOS character set; forms
  only as simple search fields; images left out (alt text), at most
  small ones later. A Gopher client is the cheap first step: plain text
  and menus, the same rendering and history, a fraction of the work.
- **The terminal in GEOS's look (the user's question, 2026-11-12):**
  keeping the menu bar and the task bar, in hi-res, is possible: the
  GEOS bitmap's colours go per 8 x 8 cell, as PETSCII's per character
  (one background), so a 40-column grid on the cells keeps every
  character's colour exactly; the glyphs drawn into the bitmap from the
  machine's own character ROM at run time; scrolling by REU DMA. The
  cost is rows: the menu bar (2 cell rows) and a status or task bar (1)
  leave 22 of a BBS's 25. Suggested: a 40 x 22 window on the bottom
  rows as the normal view, plus a key for a full 40 x 25 screen (the
  menu back by key or the pointer at the top); to settle in the
  terminal's design round.
- **Looked into again 2026-12-30** with welcome screens of real boards: GURU.md "ANSI: does the plan
  hold?" (letters 4 x 8, the clash is small, the C128 without loss). It replaces what follows here.
- **Decided (the user, 2026-11-13): ANSI with 80 columns in a 4 x 6
  font**, the 4x6 font of the u64-bbcbasic project (`src/fonts/4x6.bdf`:
  X11's misc-fixed 4x6 by Janne V. Kujala, public domain; credited in
  the source and the README): 80 columns fill the 320 pixels, 6-pixel
  rows give 33 rows in 200 lines (25 of a BBS beside the menu and the
  task bar); the colour clash of two characters per cell as described
  below.
- **ANSI as well (the user's question, 2026-11-12):** the colours fit:
  ANSI gives each character a foreground and a background, a hi-res
  cell has exactly one of each (also the 16 backgrounds of "iCE
  colours"); with an Ultimate 64 palette the 16 VIC colours become the
  PC's 16 (exact, as the theme palettes), on an Ultimate II+ the
  nearest VIC colours. The character set (code page 437's box drawing
  and blocks) must be own drawings, 8 pixels high (clean-room: not the
  PC's font). The limit is width: ANSI is 80 columns, 320 pixels give
  4-pixel characters, two per colour cell, so two neighbours of
  different colours clash (plain text and menus mostly fine, detailed
  art not). Suggested: both views by key: 80 columns (4 x 8 glyphs,
  the whole width, the cell's colours from one of its two characters)
  and 40 columns (8 x 8 glyphs, exact colours, the view panning with
  the cursor or the mouse); 22 rows beside the menu and the task bar,
  the full-screen switch for 25. The C128's VDC has 80 columns but in
  text mode one background for all characters; its bitmap mode has
  cells as on the C64. Speed (the user, 2026-11-12): the C128 runs at 2
  MHz at most and reaches the VDC through two registers, a byte at a
  time, while the U64's turbo makes software drawing and scrolling
  cheap; the U64 is the better target. To decide later (the user).
- **The order** (in rising order of scope; the browser last, after the
  Gopher client and the terminal):
  1. *Fetch* (a gush command first, a dialog later): a file from an
     HTTP URL onto a drive or the Ultimate, CVT files converted as with
     copy. Small; gives access to GEOS software archives.
  2. *A plain text editor* for files on the Ultimate and SEQ files
     (MOUNTS.INI, SETTINGS.INI, themes, read-me files): those cannot be
     opened from the desktop now. Small to medium, reuses the desktop's
     fonts and dialogs.
  3. *A calendar desk accessory* on the NTP clock (month view, the
     date's day of the week). Small.
  4. *A music desk accessory on the Ultimate 64's Ultimate Audio* (MOD
     files played by the hardware, so GEOS keeps running; the library
     has the MOD player). Small to medium; U64 only.
  5. *A Gopher client* (above), as the network's showcase before any
     browser. (Since 2026-11-26: a mode of GUlliver, which comes first
     after 1.0; see "Scope of 1.0".)
  6. *The BBS terminal* (above).
  7. *The web browser* (above), on the Gopher client's rendering and
     history.

  Wave64 (Maurice Randall, B2.9 of 2001, a Wheels network program;
  received 2026-12-10 for #30) overlaps GUlliver and the BBS terminal.
  It is a reference for their behaviour only (no code read or copied)
  and a test case for Wheels mode, not a replacement for either.

