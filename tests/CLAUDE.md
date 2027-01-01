# GeoUltra tests (tests/)

Module context. The project's conventions are in the root CLAUDE.md. Load the skill `geoultra-vice-tests` before writing or changing a test (label clashes, coordinates out of sync with the source, fixed waits, flaky tests, build stamps), and `geoultra-rom-and-hardware` before any U64 test. Harness text: `docs/reference/ARCHITECTURE.md` ("Conformance harness"), `docs/design/GUSH.md` ("Tests").

## Folders
| Folder | Covers | Where it runs |
|---|---|---|
| conformance/ | kernal routines compared with GEOS 2.0 (case files, `CASES` list: name, routine, registers in, `compare` list); one file per area (dialog, disk, files, graphics, menu, text, vlir ...) | VICE, `make conformance` |
| conformance128/ | the oracle for GeoUltra128: what GEOS 128 2.0 does, 40 and 80 columns (13 extra entries, SetNewMode, graphics); `expect` observed, `hg2g` the book (docs/design/C128.md "The oracle") | x128, `make conformance128` (not in the regression); `harness128.py --geoultra` compares GeoUltra128 with the records |
| conformance81/ | the same on 1581 images (alloc81, disk81) | VICE, `make conformance81` |
| kernal/ | keyboard tables against GEOS 2.0 (keys, keysde), rollover (overlapping keys), busy, REU lending (lend, lendcold); x128, in test-desktop80: keys128 (the C128's 88 keys), inline128 (I/O after the inline routines), kcall128 (the KERNAL's entries after InitForIO) | VICE; lendu64 on the U64 |
| engine/ | the file engine (e1-e5, long, serials, validate, rdloads, backup ...), `feharness.py`, `feu64.py` (U64 helper) | VICE; the `*u64.py` files on the U64 |
| input/ | the input drivers' code with made-up port readings (drivers.py, in `make test-keys`), without VICE; the call, the key at the start and the box: uci/inputdrv, inputbox (`make test-inputdrv`), desktop/inputu64 on the U64 |
| gush/ | the shell (g1-g35, gtables), `gushvice.py` is the shared harness; `docpeek.s` helper | VICE; gu64 on the U64 |
| desktop/ | GeoUltra's desktop (d1-d70, starterr) | VICE; `d*u64.py`, du64, tasku64, hib*u64 ... on the U64 |
| uci/ | an emulated Ultimate (VICE with a UCI, the repository vice-uci): standin.py stands in for the U64 (REST and FTP), so that engine/*u64.py run on x64sc and, translated, on x128 (--40, --80); h1 hibernates and resumes GeoUltra128. A fault there: first the firmware's source (skill geoultra-vice-tests) | `make test-uci` |
| desktop80/ | the 80-column desktop: w1, w2 (pictures compared), n1 (name boxes), t1 (tasks), h1 (the folder question), c1 (clock), g1 (hourglass), m1 (the switch between 40 and 80 columns), k1 (ENTER and ESC), i1 (Info and the panel), p1 (the hourglass after a folder and two panes), b1, b2 (the taller file box, folders in it), t2 (colour mode 1 put away), o1 (a program for the other screen), l1 (GeoLudo), r1 (reboot; the start through the function ROM), s1 (gush), s2 (Settings); test-desktop80 also runs print/ep128, print/pdf128, drives/tobasic128, settings/s6 and gush/g34 on the C128's kernal | x128, `make test-desktop80` |
| vdc/ | the 80-column drawing against a model and GEOS 128 | x128, `make test-vdc` (not in the regression) |
| settings/ | Settings pages (s1-s10, pages.py with the groups and tabs, ini.py with `initest.s`) | VICE; `s*u64.py` on the U64 |
| lang/ | GeoUltra's texts in English, German and Dutch (the pack put into VICE's REU, packs.py; any pack by its code), dot for dot on the screen: the tables (texts), menus, boxes, picture buttons, gush, Settings, GU PostScript and GU Folder (tools); `langvice.py` starts the desktop in a language and finds texts | VICE, `make test-lang` |
| drives/ | drives, folders, file boxes and dialogs, ToBasic, 1581 and native images | VICE; `*u64.py` on the U64 |
| fonts/, print/, spool/ | system fonts, printer drivers and PostScript/PDF output, the print spooler | VICE; `*u64.py` on the U64 |
| apps/ | real GEOS applications through apprun.py (geoWrite, geoPaint, samples, German apps, y2k ...) | VICE; themeu64, geoludou64 on the U64 |
| bypass/ | answer to an application's first-run disk check (hook.py) | VICE, `make test-bypass` |
| tools/ | PC tools (`geosdisk`, `resize`, docx/md/ps converters) | no VICE or U64 |
| companion/ | GeoUltra Companion, the PC program (`tools/companion/`): `fakes.py` (an Ultimate's FTP and REST on localhost), test_parts, test_upgrade (a break at every FTP command), test_window (skipped without a display) | no VICE or U64, `make test-companion` (about 1 minute); not in `make regression` |
| gulliver/, guru/ | GUlliver's and GUru's parts in a 6502 simulator (`gulliver/sim.py`) against the same in Python (`webread.py`, `weblay.py`) or a sender of its own; `uci/gulliver.py`, `uci/guru.py`, `uci/placebox.py` 64, 40 or 80: the programs in VICE | `make test-network` (in `make regression`) |
| smoke/ | hardware smoke tests: `gusmoke.s` (Megabyter cartridge), `guseek.c`, `gud64.c` (Oscar64 UCI tests); `c128.py`: the C128 boot ROM and its test screen, `load128.py`: the system's cartridge from reset to the kernal in a 6502 simulation (py65), `load64.py`: the same for the C64's (the empty banks filled in), `speed128.s`: 2 MHz on a real C128 (by hand), and `switch128.s`: the memory map of GeoUltra128 tried out | `make smoke-vice`, `make smoke-u64`; `make test-c128` (headless x128; also runs `make port128`: the kernal's sources assembled for the C128) |

The `*u64.py` suffix means the test needs the Ultimate 64 (REST and FTP, UCI paths). Anything without it runs in headless VICE. VICE has no UCI, so UCI code paths are only checked on the U64.

## Harnesses (tools/dev/harness/)
- `vicemon.py`: client for VICE's binary monitor (mem_get, mem_set, breakpoints, snapshot dump/undump, `screen_pixels()`: the VIC-II's screen, or in x128 the VDC's). `tests/smoke/c128.py` reads text from those pixels with the character ROM.
- `harness.py`: conformance harness. Boots GEOS 2.0 and GeoUltra once each, saves snapshots in `build/harness/<system>.vsf` (reused unless `--rebuild`), then restores one per case, writes the inputs, calls the routine through a trampoline and compares the `compare` items. `--oracle wheels` compares with Wheels instead; `wheelsrun.py` runs programs on Wheels.
- `apprun.py NAME [events]`: runs an application from drive B on GeoUltra and renders the screen. Events: `x,y,p`, `x,y,r`, `k:TEXT`, `w:S`, `s:PNG`, `h:FILE`. `APPRUN_PREHOOK` files (`germanhook.py`, `installhook.py`) run before the program starts. Its other `APPRUN_*` variables are listed in its docstring.
- `harness128.py`: the same for GEOS 128 2.0 in x128 (GEOS_ORACLE128); both RAM blocks and VDC RAM; VICE's x128 snapshot lacks the VDC, which the harness saves and restores itself. `screen128.py`: screen reading shared with `tests/smoke/c128.py`.
- `reumap.py` reads the REU bank numbers from `src/inc/reumap.inc`: use it, never a bare bank number.
- `tests/gush/gushvice.py`: class `Gush(name, port, files, extra, disk)`. Boots with drive A the oracle disk and drive B a D81 built for the test (gush from `build/gush/gush.cvt`, plus `files`). `start()` runs gush from drive B with GetFile; `runsys()` starts a system application; `keys()`, `queue()`, `run()` and `click(x, y)` send input through keyVector (a one-shot appMain routine); `screen()` and `lines()` read gush's text shadow; `png(name)` writes `build/harness/gush/<name>.png`; `until()` waits on a condition; `check(title, got, want)`; `stop()`. `labels()` reads `build/gush/gush.lbl`. Desktop, Settings, drives and spool tests reuse it.
- Oracle and application disks are the user's own and are never committed. They come from `.env` (keys in `.env.example`: GEOS_ORACLE, GEOS_ORACLE81, GEOS_WHEELS, GEOS_APPS_DISK, GEOS_NATIVE_DISK, GEOS_PAINT_IMAGE, GEOS_DE_* ...). Never write their values or paths into tracked files.

## Output convention
- Each check prints one line starting `pass ` or `FAIL ` (title, then the value, and "expected ..." on FAIL), and the script exits 1 if any failed. `tests/bypass/hook.py` ends its lines with `(pass)` or `(FAIL)` instead. `tools/dev/regression.py` counts exactly these forms, so a new test must print them.
- Most files define a local `check(title, got, want)` or use `Gush.check`. Reuse the pattern in the neighbouring files; do not invent another output format.
- Each file starts with a docstring: what it covers, the design document, where the screens go, and `Usage:`. Keep it current when the test changes.
- Screens go to `build/harness/...`, never into the tree.

## make regression
- `make regression` (`tools/dev/regression.py`) runs the suites in order, one `make` target each: conformance, conformance81, test-engine, test-lang, test-fonts, test-native, test-d71, test-folders, test-filedialog, test-sysfont, test-gush, test-desktop, test-print, test-tobasic, test-settings, test-part81, test-desktop81, test-bypass, test-keys, test-c128, test-desktop80, test-uci, test-inputdrv and test-network (GUlliver, GUru, the place box); the UCI suites only when the VICE with an emulated Ultimate is installed. `SUITES="test-gush test-keys"` runs a subset.
- Each suite's full output is in `build/regression/<suite>.log`. The table shows ok or FAILED, passed and failed counts, time and at most 10 FAIL lines. A suite whose make fails without a FAIL line shows its last log lines.
- About 45 minutes (`--jobs 10`). Run it through the `regression` agent (own git worktree), not in the main conversation.
- The suites rebuild from `src/`: make no src edits in the main tree while a regression runs there; work in a scratch copy.
- Kernal changes need test-engine. Every new jump table routine needs conformance cases before it counts as done.
- The `*u64.py` tests are not in the regression set. `make test-desktop-u64`, `test-engine-u64`, `test-gush-u64` and `test-upgrade-u64` run groups on the U64; other `*u64.py` files are run directly (see their Usage line).

## U64 tests
- Ask the user first, every time; they may be using the machine. Check that the cartridge setting is "" before `make deploy`; never deploy while GeoUltra runs.
- Never run one under `timeout`: a killed test does no cleanup. Run it in the background and wait for the notice.
- Write only on copies in `/USB0/GEOULTRA/test`. Check MOUNTS.INI first: the user may have sample images on a drive letter. Tests that write to mounted drives call `require_test_drives()` (`tests/engine/feu64.py`).
- A test that changes MOUNTS.INI, SETTINGS.INI or HIBERNAT.BIN puts it back in a `finally:` block (s5u64.py: MOUNTS.INI and HIBERNAT.BIN; d8u64.py: SETTINGS.INI). A new U64 test does the same, including the scratch folder it made.
- `make smoke-u64` switches the REU and Command Interface on for the test; `make smoke-u64-restore` switches them off.
- Oscar64 test code that hands buffers to REU DMA uses `volatile` buffers and `__noinline` REU wrappers (`docs/reference/OSCAR64_MANUAL.md`).

## Adding a test
1. Put it in the folder of its area, named like its neighbours (`dNN.py`, `sNN.py`, `*u64.py` for the U64). Start from a similar file and keep its docstring layout.
2. Add its line to the matching make target (`test-desktop`, `test-settings`, `test-gush`, `test-engine` ...), or a new target, then its name to `SUITES` in `tools/dev/regression.py` and to `.PHONY`. A test that no target runs is never run.
3. Read numbers from the source, not from memory: `src/inc/engine.inc`, `reumap.inc`, labels from `build/*/*.lbl`, `pages.py` for Settings tabs. Change source and test in one commit.
4. Kernal jump table routine: conformance cases in `tests/conformance/` written from HG2G (`docs/reference/GEOS_API_REFERENCE.md`), compared against GEOS 2.0 (`GEOS_ORACLE`).
5. A test with a fixed wait, a shared label name or a state left open is the usual cause of a flake: see the skill.
6. Run the single test, then its suite (`make test-...`), then report the pass count in the commit.

## Pointers
- Skills: `geoultra-vice-tests`, `geoultra-rom-and-hardware`, `geoultra-overlays` (label clashes).
- Hand-test results: `docs/design/HANDTESTS.md`; hardware results: `docs/design/VERIFIED.md`; sweeps: `docs/design/SWEEPS.md`.
- `make xref` writes `build/xref.txt`: grep it for a label's address and callers before reading source.
