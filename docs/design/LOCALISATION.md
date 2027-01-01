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
  everywhere); the quick start and all manuals: user, reference, tools
  (done 2026-12-23), and those of the Companion and GeoUltra 128, each
  its own manual (the user, 2026-12-23). Not translated: INI keys,
  folder and file names, error numbers.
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
  Weblate and the German manual too (the user, later that day: corrections
  must be possible as soon as people see the German). The packs stay in 1.1
  (since 2026-12-29: in 1.0).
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
  (Settings; the formats: below).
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
- **REU:** bank 12 English, bank 13 German (`REU_TEXTS`, reumap.inc), in
  the cartridge's mirror, so no bank is taken from the drives. A pack can
  be loaded over bank 13 at the start.
- **GetText** (`src/kernal/gettext.s`, through `guText` at `$C0EB`): text
  A/X to a buffer of r2L bytes at r0; r0-r15 kept. Resident under the I/O
  area, not in an overlay module as decided at first: it fitted there, and
  needs no load. A text the language lacks comes in English.
  `guLang` (`$C0ED`) is the bank in use.
- **First user:** the desktop's error box (errors.s); tests/lang/texts.py
  (both languages, a made-up pack, r0-r3 kept, the box on the screen).
- **Texts by number in tables** (point 1 of the next section; built
  2026-12-23, the desktop's menus the first): `PutString` takes `$D800` +
  a number for an address (`TX_BASE`); `Numbered` (gettext.s, module 170)
  fetches the text into `textLine`, 64 bytes under the I/O area. Fetched
  into the module and copied by the CPU: the REU's DMA runs with I/O on
  and would write to the SID there; the same goes for any buffer given
  to GetText.
- **A menu item's key:** `{right}` in a text puts what follows
  right-aligned at the menu's edge, `{cbm}` is the C= sign, so the key is
  part of the text and the code that placed the keys is gone.
- **The desktop's menus** (desktop.s): `FitMenu` widens a menu to its
  widest text, `MenuLefts` puts each under its title and widens the bar for longer ones
  (to x 157 in German, 150 in English), submenus move along,
  `Marks` writes the `* ` before a choice. The five titles have 97 pixels
  together beside "geos" (`TOGETHER` in mktexts.py: the build stops above
  it). tests/lang/menus.py compares every menu in both languages dot for
  dot with the texts drawn from the font by the test (`make test-lang`).

## German words (checked 2026-12-23, at the user's request)

Looked up in the German deskTop and geoWrite of GEOS 2.0, in GDOS64's
GeoDesk, MegaPatch3 and TopDesk: which word they use, no texts taken over.

| English | German | Used by |
|---|---|---|
| view (menu) | Anzeige | deskTop, GeoDesk |
| view (list, icons, detailed) | Ansicht: Liste, Icons, Details | GeoDesk ("Icon-Modus", "Neue Ansicht") |
| refresh | neu laden | GeoDesk |
| select all | alle auswählen | GeoDesk |
| validate | überprüfen | GeoDesk, TopDesk |
| task | Task | GDOS64 |
| root / (all drives) | Arbeitsplatz / | GeoDesk (its window of the drives) |
| font | Zeichensatz | all |
| save | speichern | all |
| not enough | nicht genügend | GDOS64, MegaPatch3 |
| is there already | ist bereits vorhanden | GDOS64, MegaPatch3 |
| print jobs | Druckaufträge | GDOS64 |
| folder; directory | Ordner; Verzeichnis | TopDesk; GeoDesk |
| clipboard (menu) | Scrap | GEOS 2.0 ("Text Scrap", "Kein Scrap auf Diskette"); the user, 2026-12-23; "Zwischenablage" in running text |

Our own choice, without a model there: Gehe (go; the user, 2026-12-23:
"Gehe zu" is usual but takes the room of the print progress), Design (theme), Ruhezustand (hibernate), Favorit, GeoUltra-Ordner (home).
Different on purpose: ausschneiden and einfügen; geoWrite of 1988 says
"herausschneiden" and "einkleben", but for files today's words are clearer.

## The rest of the design (2026-12-23, second round; all of the points below are built)

The user's choices, interactive:
- **First start in English**, no question and no key: German is chosen on
  Settings > System > Language, where the choice reads "Deutsch".
- **Dates, a setting of their own, four formats:** 12 Nov 1986 (the
  default; the month's name in the language in use), 12.11.1986,
  1986-11-12 and 11/12/1986. (Typing a date on Settings' Time page stays
  YYYY-MM-DD HH:MM.)
- **Numbers, a setting of their own:** 1.5 or 1,5.

Worked out from these and from the code (technical, no choice of the user's):
1. **Texts by number inside menus and dialogues.** DoMenu (`ItemText`),
   DBTXTSTR and DBVARSTR all draw through `PutString`, one text after the
   other, and a menu's text is not read again once it is drawn. So no list
   of texts has to be in memory at the same time (the earlier proposal,
   dropped): a table holds, in place of a text's address, `$D800` + its
   number (`$D800-$DFFF`: 2048 numbers, the I/O area, where no program can
   have a text for PutString). PutString sees such an address, fetches the
   text into a buffer of the kernal's own and draws that. A program's
   tables stay as they are, with a number for an address, and no buffer
   in the program is needed. Texts with `%1` still go through GetText,
   into the program's buffer.
   - Room: the check must be resident outside the I/O area, and that
     segment (CODE) had 2 bytes free: LoadCharSet as loops made the room
     (9 free now). The buffer is under the I/O area: 179 free there,
     120 kept for the letters.
   - To check when building: no text of the kernal's own may lie in
     `$D800-$DFFF`; text loops that do not use PutString (the desktop's
     and Settings' `TextWidth`, buttons) need the same step first.
   - Menus have fixed right edges: a box's width comes from its widest
     text, measured before it is drawn.
2. **The extra letters:** every language's table brings its own glyphs for
   the codes from 129 on (129 is the a umlaut in German, may be e acute in
   French); one language is in use at a time and English needs none, so
   the codes never clash. Added to the system font in the kernal's RAM at
   the start; in English nothing changes. The font gets wider (German: 65
   bytes a line, not 60), which programs can read in `curSetWidth`. Room:
   German about 60 bytes, 14 letters about 120. Latin letters only.
   With the programs' character set on German (locale.s) they go into that
   font as well. (Checked: UseSystemFont always gives the built-in font;
   installed "system fonts" are for programs, so nothing else needs them.)
   Built 2026-12-23, simpler than planned: no single glyphs in the table
   but the whole system font with the letters added, once for each
   character set of programs (`tools/fonts/letters.py`: a language's
   letters and their shapes; German's are 803 and 812 bytes, the
   room at SystemFont is 872). `LangFont` (gettext.s, module 170) copies it over
   the resident font at the cold start; English changes nothing. It counts
   only once the language can be chosen (point 4).
3. **Buttons with words** (built 2026-12-23, otherwise than planned: not
   drawn at run time): mktexts.py makes each picture from its word
   (mkicons.py) and puts it into the language's table. The kernal's six
   (`BTN_`) are copied over its own at the cold start (`LangFont`); the
   desktop's (`PIC_`: Yes to all, splash, the print queue's window) lie in
   the text's place, and GetText brings one like a text just before its
   dialogue (desktop.inc `Picture`), in English when a pack lacks it. GU
   PostScript's A4, Letter, Real and C64 stay the same in every language.
   Test: tests/lang/buttons.py.
4. **Keys in SETTINGS.INI**, `[system]` (built 2026-12-23): `language=de`,
   `dates=` dot, iso or us, `decimal=comma`, `hours=12` (2026-12-24); a missing or unknown value is
   the default (English, 12 Nov 1986, 1.5, 21:42). Read at the cold start by
   module 171 (mount.s SysKeys) into guLang, guDates, guDecimal
   and guHours (`$C0ED`-`$C0F0`); chosen on the Language page, beside `charset=`.
   GeoUltra's language, the programs' characters and the dates are
   **lists that open** (the user, 2026-12-23: with packs there are more
   than two languages; choice.s ROW_LIST): with the packs of 1.1 the page
   adds each installed one to its table. The desktop shows its dates by
   `dates=` (src/desktop/dates.s: Info, the detailed list; the clock in the
   menu bar), its times by `hours=` (dates.s TimeText: the clock, Info; gush's
   status line). Until Beta 5 12 hours was the desktop's own `clock=12`:
   inifile.s OldClock turns that into `hours=12` once; test d16u64.py); Settings' REU page shows its megabytes
   with the sign of `decimal=`. Tests:
   tests/settings/s1.py (the page), langu64.py (the start, on the U64).

**Texts with numbers or names in them** (built 2026-12-23, desktop):
one whole sentence in lang/texts.txt with `%1`, `%2` (numbers) and `%3` (a
name), never pieces put together in the code; one text for one and one for
more ("%1 entry", "%1 entries"), their numbers in a row. list.s `Phrase`
fills them in, in stBuf (80 bytes); `PhraseTo` puts one into a line of the
caller's own, where a box shows several at once; `%4` is a second name,
`%%` a percent sign, `LetterAt` makes a drive letter the `%3`. Done for the
desktop (texts 1-291): menus, side panel, status line, list columns,
progress, Info, validate, the clock, the context menu, every dialogue and
the print queue. Left there: the buttons with words (pictures) and the
built-in themes' names, which are also values. tests/lang/menus.py and
boxes.py find the texts on the screen in both languages.

**Settings** (built 2026-12-23): texts 300-499 and 1000-1199. OK, Cancel
and Save are one empty frame with their words drawn at run time, 7 cards
wide each (6 before: "speichern" is 48 pixels in bold), in English too.
choice.s lays a row's options out by their widths; widgets.s has `Text`,
`Phrase` (%1-%3) and `Notes` (a note broken into lines at its words, a
long one in parts). tests/lang/settings.py opens every page and dialogue
VICE reaches in both languages, finds each text dot for dot, and checks
that SETTINGS.INI and the theme file get the same bytes as before the
move. Not seen there (they need an Ultimate): the Drives page's mount and
image errors, the serials' missing boot disk, the themes' limit. German
words changed while testing: "speichern" for Save; "behalten" and
"neuere" for the copy rule's skip and newer; no "Sie" in the
disclaimers.

Order of building: PutString's step with one desktop menu; the letters;
the settings; the desktop's other texts; then the other programs, one at
a time, by an agent.

**gush (built 2026-12-23, branch `l10n-gush`):** all messages and help,
texts 556-717 (`SH_*`). Differences from the other programs: the width of
an `SH_` text is checked in console columns (53), not pixels, and a text
with `%n` may be 64 bytes (gush's buffer, `txBuf`); the German letters are
also in gush's 6x8 font, so a later pack with other letters needs them
there too (compiled in: not part of the table's file yet); the external
commands `wc` and `gufetch` fetch their own texts (`src/cmds/gushtext.inc`),
the API table is unchanged. See `src/gush/CLAUDE.md` "Texts".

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

## Language packs (started 2026-12-29; nine languages since 2026-12-30)

The user (2026-12-29): a first pack, Dutch; French, Spanish and Swedish in
the same go; each with its own letters in the system font and the smallest
set of GU fonts, as decided for German. The machinery is built once for all
of them; only the texts cost the same per language (941 for the C64 side,
about 18,000 characters in English, and the Companion's). Dutch is the
pilot: the user can review it.

**Decided by the user, 2026-12-29:** all four in 1.0, as files on the stick;
French, Spanish and Swedish come as drafts made by AI that nobody has reviewed,
marked as such, corrections welcome (Dutch is reviewed by the user: done 2026-12-30); no manuals in
these languages for now; the fonts' layouts as below.

**The pack (built 2026-12-29, tested in VICE only):**
- One file a language and machine, `lang/<language>.gul` in the home folder
  (`make packs`; in the release archives' lang/; the C128's own, as its texts
  name GEOULTRA128): the table of mktexts.py, 25 KB (C128: 30), with these parts
  more, found through the index's word 0 (`src/inc/packs.inc`): the number of letters,
  gush's letters in both widths, the C128's four system fonts.
- `[system] language=nl`: at the cold start mount.s module 172 loads the file over
  the German table (REU bank 13) and compares its layout number and sum.
  English when it is missing or damaged. A pack of another GeoUltra version is
  taken: a text it lacks comes in English. So **a text whose meaning or
  %1 changes gets a new number**, or an old pack shows the wrong one.
- A plain reboot brings a session back in the language it had; as for German, a
  change needs "reboot fresh" (Settings asks).
- **Settings > System > Language** lists English, Deutsch and the packs in lang/
  (pcompat.s `Scan`): known ones by name, others by their file's name; eleven in
  all, with English and German (LANGS_MAX). The choice sets dates, numbers and time too; programs' characters
  become English.
- gush and `lp` take their letters from the pack through text number 0
  (`src/inc/gushletters.inc`); there is room for the most letters a
  language in letters.py has.
- Tests: tests/uci/langpack.py (good, missing, damaged, cut, wrong names; C64, C128 in
  40 and 80 columns), tests/uci/langlist.py (chosen in Settings, fresh start in it),
  `make test-lang` with nl (tests/lang/packs.py puts the file into VICE's REU).
- The Companion has the same languages from `lang/companion-<language>.po`. It
  does not copy packs to the stick yet.

**Dutch texts (drafted 2026-12-29 by AI; read and corrected by the user, a native speaker, 2026-12-30):** `lang/nl.po` (all
947; every width checked by mktexts.py) and `lang/companion-nl.po` (the Companion shows
Dutch now). Letters: `tools/fonts/accents.py` puts them together from the base
letters of the three screen fonts. Tested in VICE: `tests/lang/*.py nl`.

**The other eight (drafted 2026-12-30 by AI, nobody has reviewed them):** `lang/da.po`, `es`,
`fi`, `fr`, `it`, `no` (bokmål), `pl`, `sv` and the Companion's `lang/companion-*.po`. All
947 texts each; commands, their options and most names in gush stay English.
- Finnish and Polish count without plural forms ("Tiedostoja: 5", "Pliki: 5"); names stand
  where they need no ending. The Companion uses Polish's three forms.
- Letters: only those the texts use (letters.py); a text with another letter does not build.
- What the build checks since then (mktexts.py): the lines Settings' notes take together
  (`NOTES`), two rows whose options can push into their label (`ROWS`), and that the
  command in a usage line is not translated. `buttons()` packs a button's picture tighter
  (mkicons.py `tight`), or draws the word a pixel aside or higher, when it is over its place.
- Two texts on one page of which one begins with the other ("no", "notas") confuse
  tests/lang/settings.py: choose another word.

The menu bar has "beeld": "weergave" is 15 pixels too wide on the C64.

**GU fonts for documents (built):** GU Serif, GU Sans and GU Mono with each
language's letters, in the places its GEOS fonts have them
(tools/mkgeosfont.py `CHARSETS`, tools/dev/mkgufonts.py, tools/gwps.py `NATIONAL`:
the PostScript writers print them as real fonts):

| Name | ID | `@` | `[` | `\` | `]` | `{` | <code>&#124;</code> | `}` | `~` |
|------|----|---|---|---|---|---|---|---|---|
| GE | + 400 | § | Ä | Ö | Ü | ä | ö | ü | ß |
| NL | + 420 | @ | é | è | ó | ë | ö | ü | ï |
| FR | + 440 | à | ° | ç | § | é | ù | è | ¨ |
| SE | + 460 | @ | Ä | Ö | Å | ä | ö | å | ~ |
| SP | + 480 | @ | Ñ | ç | ¿ | ñ | £ | ¡ | ¨ |
| DA | + 500 | @ | Æ | Ø | Å | æ | ø | å | ~ |
| IT | + 520 | £ | è | é | à | ° | ì | ò | ù |

FR, SE, SP, DA and IT are the places of Berkeley's International FontPack (Roma_FR,
Roma_SE, Roma_SP, looked at 2026-12-29, Roma_DA and Roma_IT 2026-12-30; no glyph data taken). It has no á é í
ó ú for Spanish and no ê for French. **NL is GeoUltra's own proposal:** the FontPack
has no Dutch font and the one Dutch GEOS disk known here no national ones.
At 9 and 10 points the ring of Å and å is a short bar.

**Room for the letters** (the system font in bytes, at average widths;
measured 2026-12-29):

| | letters | C64 (room 872) | C128, 80 columns (room 1010) |
|---|---|---|---|
| Dutch, Swedish | 7 | 794 | 992 |
| Spanish, all | 16 | 866 | 1082 |
| French, all | 28 | 962 | 1205 |
| Polish, all | 18 | 879 | 1104 |
| Czech, all | 30 | 975 | 1218 |

So Dutch and Swedish fitted at once. French, Spanish and Polish keep to the letters their
texts use: at most 840 bytes on the C64 and 1,056 on the
C128, whose room grew to that (the file box's arrows moved out to module 182;
nothing is free there otherwise: `$D8C0` up belongs to the printer driver).

## Which languages, how many, which alphabets (the user, 2027-01-01)

- **The choice:** besides English and German, nine languages of countries where many Commodores were sold,
  as far as the user knows (no sales figures were looked up). Not a judgement on the others: a language is
  added when somebody suggests it, best with a native speaker who will read the texts.
- **For the first release notes with packs** (draft, to be approved with the rest of them):

  > GeoUltra now speaks nine more languages: Danish, Dutch, Finnish, French, Italian, Norwegian, Polish,
  > Spanish and Swedish. I had to start somewhere, and began with countries where, as far as I know, many
  > Commodores were sold. If your language is not there, that says nothing about its importance: tell me
  > which one you miss, and it can be added. For now this is limited to languages in the Latin alphabet:
  > others, such as Greek or Cyrillic, need more letters than the system font has room for. The texts were
  > made with AI, and only the Dutch ones were checked by a native speaker, so corrections are very
  > welcome, and so is anyone who wants to read the texts of a new language.

- **How many:** no limit on the packs that exist. Settings lists eleven languages (`LANGS_MAX`): English, German
  and the first nine packs found in the stick's folder `lang`; a tenth file there is not shown. Who keeps only the packs
  they use never meets it. The limit is the height of the open list, so the tenth pack needs a list that
  scrolls. A pack whose language Settings has no name for is listed by its file name ("pt").
- **Alphabets: Latin only for now** (decided by the user, 2027-01-01; in the manual and the release notes). Not on
  principle: a pack adds its letters to the Latin ones, which stay needed
  (file names, commands, disk names). There are 31 places (129 to 159) and the bytes in the table above.
  - **Latin** with up to about 15 extra letters: works now (Portuguese, for example, by the letters its texts use).
    About 30 (Czech): room has to be made first.
  - **Greek:** small and capital letters with accents, without those that look like Latin ones, are about 40: more than the
    places, and by the table about 180 bytes too many on the C64, 300 on the C128 (estimates). Possible, with
    changes to the fonts' memory. Capitals alone are some ten new letters and would fit today, but all capitals is
    against GeoUltra's own style: for a Greek speaker to say.
  - **Cyrillic:** as Greek, and more letters.
  - **Right to left, or thousands of signs** (Arabic, Hebrew, Chinese, Japanese): no; text drawing and layout are
    not made for them.
  - In all of them only GeoUltra's own texts change; typing and documents in another alphabet are a separate
    subject (keyboard, fonts, printing).

## Polish and Czech: first impact assessment (2026-12-29, asked by the user)

Possible, with the same packs, but each is more work than the four above. In
order of weight:
1. **Room for the letters on the C64.** All 18 Polish letters are about 7
   bytes over the room; narrow letters or leaving out capitals no
   text uses solves that. All 30 Czech ones are about 100 bytes over, so code or
   data must first move out from under the I/O area. The number of codes is
   enough (31, from 129 to 159). Capitals with accents are drawn 6 rows high,
   as Ä Ö Ü are now.
2. **Three plural forms** (1, 2-4, 5 and more; Polish goes by the last
   digits). The C64 side has pairs, "%1 entry" and "%1 entries": about ten
   groups in the desktop, the file box, gush and gufetch. Each needs a third
   text and one shared routine that picks the form. The Companion reads the
   rule from the PO file already.
3. **Documents.** No Polish or Czech GEOS, keyboard or font layout was found
   (a short search; the FontPack has none), so there is nothing to be
   compatible with. The places in a GEOS font are ten at most: the nine small Polish
   letters fit, without capitals; the fifteen small Czech ones do not. A
   layout above 127 does not work in existing programs.
   The fonts GU's are made from (TeX Gyre) have every letter of both. A
   PostScript printer's own fonts mostly do not, so these pages
   would need the letters sent along as dots; not checked further.
4. **Texts:** about 15-25% longer than English is to be expected (German has the
   same and fits); the fit check of the build decides. Word order and cases:
   texts with a name in them (%3) must be worded so that the name needs no
   ending.
5. **Review:** the user reads neither language, so a native speaker is needed
   before a release; without one it stays out.

**Decided by the user, 2026-12-29:** Polish comes in 1.0 after all, after French,
Spanish and Swedish, as an AI draft that nobody has reviewed, marked as such (this
replaces point 5 for Polish; Czech still waits for a native speaker). Its limits:
the nine small letters and only the capitals its texts use (room: 1); counts
worded without a plural form ("Pliki: 5"), so no new code; no letters in
documents, no keyboard; "Polski" as its name in Settings (pcompat.s PackNames).

**Italian, Danish, Norwegian and Finnish too (the user, 2026-12-29):** also in 1.0, so nine
packs; AI drafts that nobody has reviewed, marked as such. Why: where the C64 sold well
(Italy and the Nordic countries; there are hardly any figures by country). Order of
work: Spanish, Italian, Swedish, French, Danish, Norwegian, Finnish, Polish.
- Letters: Danish and Norwegian æ ø å Æ Ø Å (æ and Æ are new drawings, wide ones), é
  where a text needs it; Finnish ä ö and the capitals used, as Swedish; Italian à è é ì
  ò ù and È. All within the room above by their number; to be measured.
- Norwegian is bokmål, `no`.
- Finnish: a noun takes another ending after a number and after most verbs, and its words
  are long: counts worded as for Polish ("Tiedostoja: 5"), names (%1) placed so that they
  need no ending.
- Fonts for documents: Finnish takes GU's SE ones. Danish and Italian: Berkeley's
  places; Norwegian takes the Danish ones (the user, 2026-12-30). All sets are on
  `geoultra-fonts.d81` (samples/build.py), in the releases' `lang` folder.
- Settings' list has room for eleven languages, English and German among them
  (pcompat.s LANGS_MAX, the open list's height): full now; another pack needs a list that scrolls.

Advice before that: first the four, then Polish (only the plurals and a few bytes stand
in the way), then Czech, each when a native speaker offers to review.
GeoUltra's own texts and the Companion first; fonts for documents only on request.

## Order

- **Before 1.0 (groundwork):** the text mechanism (the table in the
  REU, the fetch, the numbering, the PO converter and the fit check),
  the glyphs at 129 and up; new code written with numbered texts; the
  existing texts moved over program by program, each a commit with its
  regression (the error texts first, for #75).
- **1.0 too (since 2026-12-23):** the German translation of the UI and
  gush, in a beta before the release; the German manuals; Weblate linked.
- **1.0 (decided 2026-12-29):** the pack format; Dutch, French, Spanish, Swedish, Polish, Italian, Danish, Norwegian, Finnish. **Later:** other languages as packs.

**Weblate, what it needs:** `lang/*.po` as they are (gettext PO, one file
a language), `lang/geoultra.pot` and `lang/companion.pot` as the templates
for new languages (`mktexts.py pot`; made again when texts change), all in
the main branch. The user has an account on Hosted Weblate (2026-12-24;
free for open source, on request); two components, GeoUltra and Companion,
split by a language filter as their files share `lang/`. Its corrections
come as pull requests, checked by the build (`mktexts.py check`: widths,
placeholders, letters) and merged by the user. Until then, and for those
who prefer it: the issue form "Translation fix" and a pull request on the
PO file (CONTRIBUTING.md section 11).

## Related

- **The Companion (COMPANION.md) is part of this from its start** (the
  user, 2026-12-18): its texts in the same gettext PO files' scheme
  (`lang/companion-<language>.po`, Python's own gettext reads them),
  translated and corrected the same way (AI, Weblate), English and
  German in its first version, every later language pack covering both
  the C64 side and the Companion.
- GeoUltra128 (C128.md): the same tables; the 80-column layouts get
  their own widths in the fit check.
- The 2026-12-18 rule "optimisations must not make UI strings harder to
  localise" (no fragments glued together, no shared words across texts,
  no layouts that only fit English lengths) applies to every text.
