# GeoUltra gush (src/gush/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skills `geoultra-overlays` (before adding or moving a routine between core and overlay, or touching a stub), `geoultra-memory-reuse` (before changing any buffer, BSS or HIGHBSS variable) and `geoultra-vice-tests` (before writing or changing a test) here. Design: `docs/design/GUSH.md`. Commands and external modules: `docs/reference/GUSH_COMMANDS.md`. User text: `docs/manuals/GEOULTRA_REFERENCE.md` (chapter "gush, the shell").

## What it is
- The shell: a GEOS application (VLIR file "gush", `gush.toml`, class "gush", 40-column mode, load $0400) with a text console (53 columns, 25 rows of 6x8 cells, row 0 the status line, own font from `tools/fonts/gush6.py`), a line editor, commands over the file engine, variables, scripts, control flow, redirection and pipes, completion.
- Started from the desktop (geos > GeoUltra > gush, toolbar), from GU Folder's gush button, or by the file engine from drive E (FE_RUNSYS; boot setting). `Start` at $0400 jumps to `Begin` (gush.s); `OvlInit` is the first thing there (it needs `dirEntryBuf` still holding gush's own entry).
- A word that is no command names a GEOS application, desk accessory, document (its program starts with it, `RunDoc`), PRG (run in BASIC, asked first) or script (prog.s, script.s). Applications replace gush, desk accessories come back.
- The API table at $0403 (gush.s) is for external commands; it never moves, new entries only at its end, `API_VERSION` up (module.s).

## Source files
| File | Job | Segment |
|---|---|---|
| gush.s, gush.inc | start, API table, shared constants (COLS, LINE_MAX, ARGS_MAX, FE_* codes) | CODE, BSS |
| text.s | texts by number: `TextAt`, `Phrase`/`SayPhrase` (%1-%3), `txBuf` | CODE, DATA, BSS |
| console.s, console80.inc | screen, status line, text shadow; the .inc: the C128's 80 columns (`COLS80`). The C128's gush (build/gush128, gush128.cfg, `SCREENS`) holds console.s twice, for 40 and for 80 columns, and screen.s loads the one it needs, drawn by the VDC, with the desktop's dates.s. Anything that depends on the width uses COLS, CELL_W, ROWS_LAST | CODE, HIGHBSS |
| edit.s | line editor, history in the REU (HIST_BANK) | CODE, BSS |
| back.s | scrolling back: the lines that leave the screen kept in the REU, shown at the prompt | CODE, DATA, OV5 |
| parse.s | words, quotes, $NAME, wildcards, redirection markers | CODE, BSS, HIGHBSS |
| globs.s | cp, mv, rm: the files of a word, also of a pattern with more matches than a line holds (`FilesOf`, `NextFile`; list in REU bank 3) | CODE, HIGHBSS |
| cmds.s | `Run`, the `Commands` table, help, exit clear echo pwd cd | CODE |
| flow.s | statements, if/while/for (`Exec`) | CODE |
| script.s, vars.s | scripts and source, variables | CODE, BSS |
| redir.s | `>`, `>>`, `<`, pipes (PIPE_BANK) | CODE, BSS |
| prog.s, module.s | starting programs; external commands ("GCMD" modules) | CODE |
| drives.s | `b:` drive switch, folder per drive (DRV_BANK) | CODE |
| ovl.s | overlay loader (ovlcore.inc), the stubs | CODE, DATA |
| files.s, newer.s, tree.s, sys.s, hist.s | cp mv rm mkdir rmdir df; cp -u; cp -r, rm -r; mount umount resize mkimg free reboot; history file | OV1 |
| sysset.s, test.s | turbo date ntp; test [ read true false | OV2 |
| complete.s, valid.s, alias.s, docrun.s | completion with the left-arrow key; validate; aliases and function keys; a document's program (`src/inc/appfind.inc`, shared with the desktop's OV6) | OV3 |
| net.s | ifconfig, wget | OV4 |
| ls.s, view.s | ls; cat, more (geoWrite documents and text scraps as text) | OV5 |
Commands that live in `/e/bin` (wc, gufetch, info, lp) are in `src/cmds/`, not here.

## Memory
- `gush.cfg`: APP $0400-$4FFF (size $4C00); OV1-OV5 each at $5000, size $1000, files `%O.1`-`%O.5` (CVT by `tools/vlircvt.py`); HIGH $6000-$7F3F (size $1F40); ZP $80-$DF (`$E0-$EF` belong to external commands).
- Free bytes from `build/gush/gush.map` on 2026-12-25, texts by number (area end minus segment end). Recheck after every change; do not trust these numbers.
  - Core: CODE, DATA, BSS end at $4B8B, about 1,100 free (the C128's: $4429 of $44FF, 214; 2026-12-26).
  - Free: OV1 47, OV2 1,604, OV3 441, OV4 1,113, OV5 924; HIGHBSS ends at $7C72, about 717 free.
- OV1 has the least room, then OV3 (alias.s, and docrun.s with appfind.inc's folder table): new commands go to OV5 or OV2 unless they must be resident.
- Overlays: `OvlInit` reads each record once into REU bank `OVL_BANK` (7); a stub fetches the overlay when another one is in place. Overlay code may call the core and its own overlay's stubs, never another overlay's (the return would land in other code; `gtables.py` checks this). An overlay's DATA comes back as built with each fetch: scratch only. Without the records the stubs run `OvlFail` (the line fails, quietly).
- REU banks of gush: 0 MoveData's scratch, 1 history, `b:` folders and from $8900 the lines scrolled off (back.s), 2 cp -r (`TREE_BANK`), 3 HIGH (`HIGH_BANK`, while a desk accessory runs; else globs.s's list, and lp's (src/cmds/lp.s Flip)), 4 scripts, 5 typed lines (`LINE_BANK`) and from $8000 the third pipe area, 6 pipes, 7 overlays. A new bank use must be added to these comments in all files that name them.
- HIGHBSS (the screen shadow, words, file texts, paths) sits in the background screen buffer, which gush does not draw on.

## Commands
- The table `Commands` (cmds.s): per command `.byte "name", 0` then `.word Routine`, ended by `.byte 0`. Nothing else may go between them (`gtables.py` checks the pairs).
- To add a command:
  1. Write the routine (header comment: input, output, destroys) in the file of its group; overlay commands get a `Stub Name, N` line in ovl.s (the stub carries the core name, the overlay holds `Ov_name`; see the skill geoultra-overlays).
  2. Add its name and routine to `Commands` (completion reads the same table).
  3. Add a use `SH_U_NAME` to `lang/texts.txt` (the last one is `SH_U_LP`; `CmdHelp`'s end in cmds.s goes with it) for `help NAME`, and the name to `SH_HELP1`-`SH_HELP7` (52 characters at most: 53 wraps).
  4. Set `failed` for an error and use `Fail`/`Gush`/`Say`; status is `$?`.
  5. Check the segment budget (above), add a case in the matching `tests/gush/g*.py`.
  6. Docs: `docs/design/GUSH.md` (Commands), `docs/manuals/GEOULTRA_REFERENCE.md` (chapter gush, "Commands", then `make docs` for the PDF), and `docs/reference/GUSH_COMMANDS.md` only when the external-command API or the `/e/bin` list changes. Add a line to `docs/CHANGELOG.md` for a release.
- UI text is lower case with grammatical capitals (user's rule); keep strings whole, not fragments.

## Texts (messages and help)
- Every message and help line is a numbered text: `lang/texts.txt` (`SH_*`, from 556 on, not in one block) and `lang/de.po`, built by `tools/dev/mktexts.py` into `build/gen/texts.inc` (`T_SH_*`) and the REU tables. No message strings in `.s` files. Command names, options, output that scripts read (pwd, ls, echo, `$?`) and INI keys are not translated.
- `ldtext T_SH_X` gives A/Y for `Say`, `Gush`, `Print` and `Ask`: an "address" from `TX_BASE` ($D800) up is a text's number (text.s `TextAt`).
- A text is fetched into `txBuf` (64 bytes, so 63 characters) and lasts until the next fetch: print it or copy what you need first. It must not be a buffer a redirection, pipe or script uses.
- Names and numbers: whole sentences with `%1`-`%3`; set the parts with `PhStr`, `PhNum`, `PhLong` (X = 0-2), then `SayPhrase` or `Phrase`. `phW` (a number's width) goes back to 1 after each phrase.
- Width: `SH_` texts are checked in console columns (53), a `%n` counted as 2: allow for what goes in.
- `help NAME` matches the name at the start of an `SH_U_*` line, so the name stays first in every language. Answers: `SH_YNA` holds the language's yes, no, all letters; y, n, a always work.
- A language's letters are codes 129 up (German: 129-135), drawn by `tools/fonts/gush6.py`; at the start `Letters` (`src/inc/gushletters.inc`, in the console and `lp`) fetches those of the language in use from its text table and sets `lettersEnd`. German's are built in, English draws them too; room for LETTERS_MAX.
- External modules (`src/cmds`) fetch their own texts with `gushtext.inc` (`guText`, their own buffer); no API entry for it.

## File engine
- All file work goes through `FileEngine` (gush.s; entry 6 of the extension jump table at `guExtTable`): A function (`FE_*` in gush.inc), Y, r0-r4. Functions and errors: `docs/design/FILE_ENGINE.md`; the codes come from `engine.inc`.
- Close every handle on every error path (FE_OPENDIR/FE_OPEN then FE_CLOSE). A redirected input is the handle in `inHandle`; output goes through `sinkBuf` (redir.s).
- Paths: drive E by path (`/e/...`), names may hold "/" (issue #26); the engine's pattern in the last part does wildcards (parse.s).

## Shared state and BSS
- BSS is not cleared at the start; HIGHBSS neither. Every variable that must start at zero is set in the init routines (`Begin`, `VarsInit`, `DrivesInit`, `ConInit`). A new variable read before written must be set there, with a comment saying why. See `.claude/skills/geoultra-memory-reuse/SKILL.md` (#76, #77).
- Shared buffers: `sinkBuf` (redirection and pipes), `argc/argLo/argHi` and the `ARGBUF_SIZE` word bytes (also read by modules), `vars` (`VARS_SIZE`; aliases are entries there whose names start with `ALIAS_MARK`), the text shadow (the tests read it), `pwdBuf`. RunPiped's `stage`, `more`, `srcAt` and the input around a pipeline (`keptIn`) are kept by depth, since a stage may run a script. A redirection or script state belongs to its level (`sinkDepth`, `inDepth`, `DEPTH_MAX`): check what a nested script may find from its caller.
- Statements run inside `keyVector`: a command cannot wait for the next keyVector call, so questions read the key queue (`GetNextChar`, files.s).

## Tests
- `tests/gush/g1.py`-`g34.py` run in VICE (headless build): console and editor g1/g2/g11/g22, parsing g3/g12/g25, files and drives g4/g8/g20/g21/g26/g28, programs g5-g7/g9/g23, redirection, scripts, flow, pipes, completion g13-g17, modules g18/g24, a document's program and info g29, aliases, function keys and `read -n` g30, `ls` filters and `cp -u` g31, geoWrite documents in cat and more g32, back to gush after a program, `$FIRST` g33, scrolling back g35 (the C128: `tests/desktop80/s4.py`), lp g34 (`cvtfile.py` makes their GEOS files), network g19, turbo/date g10. `gtables.py` checks the command table and the overlay rule (no build of VICE needed). `gu64.py` runs on the U64 (ask the user first). `make test-gush` runs the set; `make regression` includes it.
- `gushvice.py` is the common harness: it boots GeoUltra with the user's GEOS 2.0 disk on A, a test D81 on B with gush, starts gush with GetFile, sends keys through keyVector and reads the text shadow from `build/gush/gush.lbl` (or renders a PNG in `build/harness/gush/`). Overlay labels clash (all in $5000-$5FFF): first one wins, see the skill geoultra-vice-tests.
- VICE has no Ultimate: turbo, date, ntp, ifconfig, wget and anything on the Ultimate's file system need `gu64.py`. `docpeek.s` is a test program that keeps what GEOS passed at $5000 (g9).
- Screen texts in tests come from the source: change a message and its test together.
- `tests/lang/gush.py en|de` (in `make test-lang`): every `SH_` text through `Say`, then what VICE can produce by commands. A new text is shown by the first part; add a command for it where VICE can.

## Pointers
- Skills: `geoultra-overlays`, `geoultra-vice-tests`, `geoultra-memory-reuse`, `geoultra-rom-and-hardware` (REU DMA, UCI status, `$01`).
- `docs/design/GUSH.md` (design, "Memory", "Tests"), `docs/design/FILE_ENGINE.md`, `docs/reference/GUSH_COMMANDS.md`, `docs/reference/ARCHITECTURE.md`, `build/xref.txt` for symbols and callers.
- Shared includes: `src/inc/ovlcore.inc` (overlay loader), `treewalk.inc` (shared with the desktop), `prgrun.inc`.
