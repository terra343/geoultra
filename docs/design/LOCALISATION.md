# GeoUltra in other languages (impact assessment and design)

Status: assessed and decided with the user on 2026-12-18 (interactive
choices, each with its pros and cons); issue #33. It refines DESIGN.md's
"Localisation" (2026-12-09): the two settings, the German character set
for programs (1.0, done) and the language packs on the stick stay; the
way GeoUltra's own texts are stored changes (below).

## Impact (measured 2026-12-18)

- About 1,840 texts, roughly 24 KB of English, inside the code: the
  kernal (system dialogues, errors, the mount dialogue) 6.5 KB, the
  desktop 5.6 KB, Settings 5.0 KB, gush 3.4 KB, GU PostScript 1.8 KB, the
  printer drivers 1.0 KB (a rough count that also includes INI keys and
  file names, which are not translated).
- German is 20-35% longer than English, and several segments are full
  (the desktop core 28 bytes free, its overlays 4, 7 and 9 at 0-2 bytes,
  the kernal's INIT 44 bytes): a German version built from the same code
  does not fit.
- Boxes and buttons are measured for English; umlauts exist in the
  system font only in the DIN 66003 slots, used when the programs'
  character set is German; tests compare texts and screenshots.
- Feasible, once the texts are out of the code.

## Decisions

- **Texts as numbered tables in the REU.** Every UI text gets a number
  (a named constant in the source); the code asks for text N, fetched
  from a table in the REU that is loaded at the start from the cartridge
  (English, German) or from a pack on the stick. This frees most of the
  24 KB from the code segments (the room problem solved too, as the
  error texts for #75 are the first step), and a language pack is only
  a table, no code. (Replaces 2026-12-09's "a build step makes German
  images from a translation file".)
- **Umlauts and other letters at codes 129 and up** in GeoUltra's system
  font (128 is the C= sign): ä ö ü ß Ä Ö Ü first, room for é è à ç å
  and more for later packs. GEOS programs never use those codes, so the
  UI language is independent of the programs' character set. The extra
  glyphs live in the REU and are swapped in for GeoUltra's own screens.
- **Translated:** the UI of all GeoUltra programs (desktop, Settings,
  the system's dialogues and errors, the mount dialogue, GU Folder, GU
  PostScript, the boot and safe-start screens); gush's messages and help
  (command names, options and paths stay English, so scripts work
  everywhere); the user manual and the quick start. Not translated:
  INI keys, folder and file names, error numbers, the reference and
  tools manuals.
- **Format: gettext PO** (`lang/<language>.po`), the English text as
  the key, a comment with where it is used and its maximum width; a
  Python converter in the build makes the C64 tables.
- **Fit check in the build:** every text slot declares its maximum width
  in pixels; the build measures each translation with the system font
  and fails with a list of the texts that do not fit.
- **Translation by AI, corrections from people welcome.** The German
  (and later languages) drafted by the AI in the words German GEOS used
  ("Diskette", "Datei", "Drucker"), stated openly as with all AI use.
  Corrections through **Hosted Weblate** linked to the repository
  (free for open-source projects): anyone corrects a text in the
  browser; Weblate opens a pull request; it is checked here (the fit
  check, consistency) and merged by the user. A "translation" issue
  template for those who prefer an issue; correctors thanked in the
  release notes like other reporters.
- **Packs:** `GEOULTRA/lang/<language>` on the stick, checked against
  the version; a text the pack lacks is shown in English, with a note
  once at the start ("the <language> pack is for version X; some texts
  in English").
- **Switching:** at the next fresh start (as both settings since
  2026-12-09); open programs and a hibernated session keep theirs.
- **German manual:** the English manual stays the source; at each
  release the changed sections are translated again (the release-prep
  agent lists them; translated on the strong tier).
- **Languages:** German in the cartridge with English; then Dutch, French,
  Swedish and Spanish as packs (their GEOS disks for the programs' side:
  Dutch and Swedish at zimmers, the International FontPack and
  geowrite-fr for French, Drean's Spanish GEOS).

## Decisions of 2026-12-23 (the user, interactive; they go before the ones above)

- **German in 1.0, not 1.1:** all of the UI and gush's messages and help.
  The German manual, Weblate and the packs stay in 1.1.
- **One kernal service** fetches a text by number, for all of GeoUltra's
  programs and the kernal's own dialogues (code in an overlay module; no
  copy per program).
- **Layouts fixed while moving:** a screen without room for longer texts
  is made roomier, or laid out by measured width, in the same step.
- **Shortcuts (C= + letter) the same in every language.**
- **German wording neutral** ("Diskette einlegen"): no du, no Sie.
- **Review:** a beta before 1.0 with German built in; corrections by
  issue or forum64.
- **Dates and numbers: a setting of their own**, apart from the language
  (Settings; the formats offered are still to be designed).
- **Work:** the mechanism and the first program (the desktop, error texts
  first) in the main conversation; then an agent in its own worktree, a
  program at a time, each change reviewed, tested and committed in the
  main conversation. On a branch; merged after Beta 5.
- **The room freed** goes first to the sidebar's menu (#75).
- **Ready for language packs from the start** (the packs themselves
  later). So the mechanism of 1.0 must have, and a test must show with a
  made-up pack: one table format for the cartridge and for a file on the
  stick; the language kept by name, not as English/German; room in the
  REU for a table loaded at the start; its size, checksum and version
  checked, and English when they do not fit; a text a pack lacks shown
  in English; the letters at 129 and up part of the table's file; text
  numbers that are never used again for another text.
- Found: the cartridge's ROM mirror is in the REU (banks 2-17) at every
  start, so tables in the system image need no further banks.

## The mechanism (built 2026-12-23 on the branch `localisation`; a proposal until the user has reviewed it)

- **Source:** `lang/texts.txt`, a line a text: its number (fixed for
  good, never used again), its name, the pixels it may take, the English
  text, where it is used. `lang/de.po` the German, by name and English
  text. `tools/dev/mktexts.py` makes the constants (`texts.inc`), a table
  per language, the template for a new language, and checks a translation
  (missing texts, `%1` places, letters the font lacks, too wide: the
  build stops).
- **Table:** the same for the cartridge and for a pack: a header (layout
  number, language by name, version, length, checksum, the place of its
  extra letters), an index of 2048 words, the texts. At most one bank.
- **REU:** bank 9 English, bank 10 German (`REU_TEXTS`, reumap.inc), in
  the cartridge's mirror, so no bank is taken from the drives. A pack can
  be loaded over bank 10 at the start.
- **GetText** (`src/kernal/gettext.s`, through `guText` at `$C0EB`): text
  A/X to a buffer of r2L bytes at r0; r0-r15 kept. Resident under the I/O
  area, not in an overlay module as decided at first: it fitted there, and
  needs no load. A text the language lacks comes in English.
  `guLang` (`$C0ED`) is the bank in use.
- **First user:** the desktop's error box (errors.s); tests/lang/texts.py
  (both languages, a made-up pack, r0-r3 kept, the box on the screen).

## Open, for the user's review

1. **The extra letters** (proposal, the user asked about packs on
   2026-12-23). Every language's table brings its own glyphs, for the
   codes from 129 on: 129 is the a umlaut in German and may be e acute in
   French. One language is in use at a time and the English texts need
   none, so the codes never clash. At the start they are added to the
   system font in the kernal's RAM; in English nothing changes. The
   font gets wider then (German: 65 bytes a line instead of BSW 9's 60),
   which programs can read in `curSetWidth`.
   Room: German about 60 bytes, a pack with 14 letters about 120; 244
   bytes are free under the I/O area with GetText in place, so 120 can
   be kept for them. Latin letters only: Greek or Cyrillic would need a
   font of their own.
   To settle: a system font loaded from disk lacks the letters (add them
   to it as well, or draw GeoUltra's texts in the built-in font), and the
   German font for programs (DIN places, locale.s) must have them too.
   To build: the letters per language in mktexts.py (now fixed to the
   German ones), the glyphs in the table.
2. **Menus and dialogues with several lines** need all their texts in
   memory at the same moment (GEOS takes pointers). Proposal: a second
   call that fetches a list of texts into one buffer and fills in the
   pointers; to be tried on the desktop's menus before anything else is
   moved. It saves room only where screens can share one buffer.
3. **The setting:** `[system] language=` on Settings' Language page, and
   the date and number formats beside it.

## Inventory (2026-12-23, by two agents; lists in build/lang/*.tsv, not verified line by line)

| Part | Texts | Bytes |
|---|---|---|
| desktop | 280 | 3,852 |
| kernal | 21 | 321 |
| Settings, gush, tools, screen saver | 535 | 7,822 |
| button images (their words are pixels) | 20 | 1,711 |

Less than the first estimate above, which counted INI keys and names too:
moving the texts frees less room than hoped. Before a text moves:
- **Names that are also values:** the built-in themes' names, the theme
  parts, styles and colours are written to files: a separate text to show.
- **Sentences from pieces:** the validate reports (desktop and gush),
  Info, print queue, progress line, gush's prompts: whole sentences with
  `%1`, `%2`.
- **Plurals by adding "s":** infobox.s, spool.s, valid.s: a text for one
  and a text for more.
- **Letters patched at fixed places** (drive letters, digits): `%1`.
- **Answers:** gush's y/n/a are compared in code: a text of their own.
- **Tight places:** the menu bar (150 pixels for five titles), System's
  tabs, the options on the Desktop page (22-28 pixels), button images.

## Order

- **Before 1.0 (groundwork):** the text mechanism (the table in the
  REU, the fetch, the numbering, the PO converter and the fit check),
  the glyphs at 129 and up; new code written with numbered texts; the
  existing texts moved over program by program, each a commit with its
  regression (the error texts first, for #75).
- **1.0 too (since 2026-12-23):** the German translation of the UI and
  gush, in a beta before the release.
- **1.1:** the German manual, Weblate linked, the pack format; then the other languages as packs.

## Related

- **The Companion (COMPANION.md) is part of this from its start** (the
  user, 2026-12-18): its texts in the same gettext PO files' scheme
  (`lang/companion-<language>.po`, Python's own gettext reads them),
  translated and corrected the same way (AI, Weblate), English and
  German in its first version, every later language pack covering both
  the C64 side and the Companion.
- GeoUltra 128 (C128.md): the same tables; the 80-column layouts get
  their own widths in the fit check.
- The 2026-12-18 rule "optimisations must not make UI strings harder to
  localise" (no fragments glued together, no shared words across texts,
  no layouts that only fit English lengths) applies to every text.
