# GeoUltra Settings (src/settings/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skill `geoultra-memory-reuse` before changing any buffer, BSS or overlay variable here. Design: `docs/design/SETTINGS.md`. User text: `docs/manuals/GEOULTRA_MANUAL.md` (Settings chapter).

## What it is
- A GEOS application (VLIR file "GU Settings", `settings.toml`, load $0400) on drive E. It is started from the desktop's geos menu and toolbar, and from gush.
- Record 0 is the core. Records 1-8 are overlays, one or more pages each (`OVL_N = 8` in `ovl.s`; the table below), loaded into the transient area $5000-$5FFF by `ovlcore.inc` (shared with gush and the desktop; `ovl.s` names the bank and the stubs). If the overlay records cannot be read, the stubs do nothing (OvlFail).
- Layout: frame, side list of 5 groups, 14 pages as tabs in the title bar (`settings.inc`, PAGE_*, GROUPS_N, TABS_MAX), buttons OK, Cancel, Save.
- SETTINGS.INI is read whole at start (`Load`), edited in memory, and written on OK or Save. With no Ultimate (VICE) `noFile` is set: nothing is read or written and the pages show defaults.
- Most changes wait for the write. The Drives page acts at once through the file engine. Several keys are read by the kernal only at the next fresh start.

## Source files
| File | Page or job | Segment |
|---|---|---|
| settings.s | start, frame, groups and tabs, Load/Write, core buffers | CODE, BSS |
| chrome.s | theme parsing, Settings' own screen in the theme, `Dialog` | CODE, BSS |
| choice.s | choice-row widget | CODE, BSS |
| widgets.s | buttons (ButtonDraw, OnButton); texts by number (Text, TextWidth, Phrase, Arg, Notes) | CODE, BSS |
| sbar.s | scroll bar (SbarDraw, SbarPress; caller fills sbX, sbY0, sbY1, sbTop, sbCount, sbRows) | CODE, BSS |
| tdef.s | theme file format tables (themedef.inc) | DATA |
| ovl.s | overlay stubs | CODE, DATA |
| wide.s | only with `COLS80` (build/settings80, the C128's 80 columns; one file with the 40-column program: src/start128/start.s): the drawing calls in the page's units, the colours on the VDC. A new GEOS call that takes an x goes through it (settings.inc); code that writes COLOR_MATRIX sets `flushDue` | CODE, BSS |
| help.s, helptab.inc | only with `COLS80`: the panel that explains; a new choice row gets a T_HLP_ text and a line in helptab.inc | CODE, DATA, BSS |
| pdesk.s | Desktop page, File boxes page | OV1 |
| pcompat.s | Compatibility page, Language page | OV1 |
| pprint.s | Printing page | OV1 |
| pptr.s | Pointer page; own pointers (#43), whose file and list are read into the core's `names` | OV2 |
| pser.s | Serials page | OV2 |
| psys.s | System page (turbo, slow list, hibernate) | OV3 |
| ptime.s | Time page | OV4 |
| ptheme.s | Theme page (editor) | OV5 |
| preu.s | REU page, Tasks page | OV6 |
| pdrives.s | Drives page (drives, folder browser, new image form) | OV7 |
| pstart.s | Start page (auto-exec list, home device; C128: the screen after a start) | OV8 |

## Memory
- `settings.cfg`: APP $0400-$4FFF (size $4C00), overlays OV1-OV8 each at $5000, size $1000, SPARE $7F40-$7FFF (`textBuf`; GEOS leaves it to the application, past the background screen).
- Free bytes from `build/settings/settings.map` on 2026-12-25, after the texts moved to the tables. Recheck after every change; do not trust these numbers.
  - Core: ends at $4F8B, so only 116 bytes are free. SPARE is full. With COLS80 (build/settings80/settings.map): 37 bytes, with NAMES_MAX 96.
  - OV1 2243, OV2 490, OV3 2347, OV4 1076, OV5 645, OV6 1899, OV7 967, OV8 2450.
- The core is nearly full. This is why theme parsing lives in chrome.s, and why the folder browser buffers are in the core.
- Zero page $80-$9F is the module's own (ZEROPAGE segment).
- Overlay code is only in place while its page is shown. A table handed to choice.s or widgets.s is read while that overlay is loaded.

## Shared core buffers (settings.s BSS)
- `iniText` (INI_MAX 2048), `themeText` (THEME_MAX 1024), `themeNames`, `themePath`, `themeTmp`.
- `bpath` (128), `tpath` (146), `kinds` (NAMES_MAX 128), `names` (NAMES_MAX * NAME_LEN 48): the folder browser's buffers. They are used by pdrives.s and pstart.s.
- `bOwner` (#76): 1 means `bpath` holds the Drives page's folder. pdrives.s (Home, BrowseStart) sets it. pstart.s clears it where it takes `bpath` for itself. The owner checks it before trusting the contents.
- BSS is not cleared at the start. `Load` sets what must be zero: iniSkip, curText, bOwner, themeDirty, themeLoaded, langNew, dirty, noFile. A new BSS variable read before it is written must be set there too, with a comment saying why.

## Texts (docs/design/LOCALISATION.md)
- Every text is a number (lang/texts.txt 300-499 and 1000-1199, German in lang/de.po). What is written into SETTINGS.INI and the theme files stays in the code, never a text by number.
- `TX_BASE + T_*` goes to PutString, DBTXTSTR and `TextWidth` as an address. A text with %1-%3 goes through `Arg` and `Phrase` into `phraseBuf` (62 bytes, cut there). `Notes` breaks a page's notes into lines at their words.
- `textBuf` is scratch: `Text`, `TextWidth` of a number, `Phrase` and `Notes` overwrite it. `phraseBuf` holds only the last `Phrase`: draw it before the next one.
- choice.s `Layout` moves the options right where a longer language needs it, and back from the page's edge. Its tables are in `fileTrScTab` and live only inside one call.
- OK, Cancel and Save share one empty frame 7 cards wide (from x 128, a card between them; the Makefile's `ButtonIcon`), their words drawn at run time.
- Language page: the first row's options are made at the page's start (pcompat.s `Scan`: English, Deutsch, each `lang/*.gul` of the home folder, LANGS_MAX in all); this row is the last one of `LangRows`, drawn at the top, because its number of options changes.
- A note or a row of options that grows in another language must end above the button line and before x 318: `tests/lang/settings.py` finds each text dot for dot, but look at the German screens too.

## INI text
- `src/inc/ini.inc`: `IniFind`, `IniSet`, `IniDel` work on one text at a time. They destroy A, X, Y, r0-r7. The includer sets `iniBase`, `iniMax`, `iniLen`.
- `curText` selects the text (0 SETTINGS.INI, 1 the theme file). `UseSettings` and `UseTheme` switch, and keep the other text's length in `textLenLo/Hi`.
- `iniSkip` passes over that many lines of a repeated key (slow=, autoexec=). Each call resets it to 0. $FF makes IniSet add a new line.
- `dirty` marks SETTINGS.INI changed, `themeDirty` the theme text. Both are written by `Write` (settings.s). The theme goes to THEMES/<name>.ini.
- Choice rows (choice.s): the table is rows, then per row a baseline y, label, section, key, option count, default, and per option an x, text and value. The option shown is the one whose value the INI holds. With the key absent, or the value unknown, the default is shown. A value of 0 takes the key out. A click writes the key, also on the default shown (#74). A row with ROW_LIST in its default is a list that opens instead of boxes (Language page): at most as many options as fit above the buttons, 12 pixels each; the page is drawn again after the click.

## Dialogs
- `Dialog` (chrome.s): DoDlgBox over the desk's colours; the answer is in A and r0L.
- `Ask2` (settings.s): a dialog at A/X over the page's plain colours, keeping r5 (NameDlg's input); A is the answer. The caller redraws its part.
- DBGETSTRING edits its buffer in place, so for a Cancel that must keep the old text, copy the buffer first and put it back (pdrives.s AskName, #76).

## Tests
- `tests/lang/settings.py` (in `make test-lang`): every page and dialogue VICE reaches, English, German and Dutch (another pack by its code), clicking the words themselves; the INI and theme bytes written must be the same as before the texts moved. About 9 minutes a language. Screens: `build/harness/gush/set-<language>-<screen>.png`. The language list with packs on the stick: `tests/uci/langlist.py`.
- `tests/settings/s*.py` run in VICE (headless build). `s*u64.py` run on the U64 (ask the user first). `ini.py` with `initest.s` tests ini.inc.
- Tests read labels from `build/settings/settings.lbl` and the desktop's `desktop.lbl`. Overlay labels all lie in $5000-$5FFF and clash between overlays, so read them with `out.setdefault(...)` (first one wins). Core labels (`tabX`, `tabXH`) are safe.
- `pages.py` `goto()` opens a page as a user does: a click on its group, then on its tab, with the tab's x read from `tabX`/`tabXH`. Update its TABS table when pages or groups change.
- Button and row coordinates in tests come from the source's tables, for example pdrives.s `BtnDefs`, pdesk.s COL1/COL2, and the SIDE_TOP and SIDE_ROW values from `settings.inc`. Change the source and the test together.
- VICE has no Ultimate, so the INI text starts empty and nothing is written there. Anything that reads or writes the file needs the U64 tests.
