# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

GeoUltra: a GEOS-compatible system for the C64 and C128 with an Ultimate
(U2+, U2+L, U64, C64 Ultimate) that does storage, RAM and system work
through the Ultimate Command Interface (UCI) and the REU, and aims to run
existing GEOS applications. Spun off from the GeoUTools Oscar64 rebuild on
2026-10-28. **In development**: all GEOS 2.0 jump table entries exist;
GEOS 2.0's deskTop, geoWrite and geoPaint run in VICE, the deskTop on the
U64 from boot-mounted images.

Read [`docs/design/DESIGN.md`](docs/design/DESIGN.md) first (about 23 KB): the
current decisions, each long one summarised with a link, and what is still
open. The history beside it is read only by section when needed (grep a
heading, then read that part): DECISIONS_DETAIL.md (the long decisions in
full), PHASES.md, VERIFIED.md (VICE and hardware checks), SWEEPS.md (the
code-sweep log), HANDTESTS.md, NETWORK.md; the cartridges, `.cfg`
settings, REU map and native RAM drive are in docs/reference/ARCHITECTURE.md. [`docs/design/FEASIBILITY.md`](docs/design/FEASIBILITY.md) is the background
analysis; its route and phase recommendations are superseded.

## Decisions already taken (by the user)

- Name GeoUltra; separate repository; compatibility with existing GEOS
  applications is the aim (the GEOS 2.0 interface, checked against GEOS
  2.0). Documentation never promises full or 100% compatibility: the GEOS
  ecosystem has many versions, add-ons and developments, some lost in time.
  Likewise no promise of hardware compatibility with all peripherals:
  best effort, list what was tested.
- Full transparency about the use of AI: README "Use of AI", the
  `Co-Authored-By` line in every commit, and a mention in release notes,
  Facebook posts and blog texts. Standing rule for every update: keep the
  README section current with what the AI does in the project.
- Kernal, drivers and the core OS applications (desktop, gush the shell,
  file manager, settings, mount dialogue, GU Folder) in assembler
  (ca65/ld65), the shared file engine as a kernal extension (overlay
  modules, extension jump table); C (Oscar64 with the geos-oscar64
  library, see below) only for other tools and tests (user, 2026-11-04:
  speed and above all size, and no C runtime or compiler quirks).
- Free-standing clean-room kernal from the start (no patch release); the
  user's GEOS 2.0 is only the test oracle.
- Boot from cartridge: C64 Megabyter (type 86, at most 1 MiB, runs in VICE
  3.10 and on the Ultimate), C128 Ultimate C128 cartridge (type 1 sub 2).
- Ultimate 64 family first; a C64 with an Ultimate II+ next, the C128 last.
- 16 MB REU required; DA swap, tasks, spooler and clipboard in the REU;
  whole-image REU drives with automatic write-back.
- Inspired by GDOS64, MegaPatch3 and TopDesk, but no copying: those sources
  (area6510) are "all rights reserved", the reassembled kernal (mist64/geos)
  is Berkeley's code. Reading them for behaviour questions is allowed; never
  copy code, tables or structure, and credit the source in a comment where
  behaviour was derived from it.
  One exception: Super Validate 64/128 (Paul B. Murdaugh allowed use,
  modelling and distribution with credit, 2026-12-10; Validate, #11).
- C64 and C128 versions; Ultimate firmware 3.15 features (REU, palette,
  turbo, native file system, network/HTTP).

## Compatibility contract (constrains all code)

Existing applications see only the GEOS 2.0 surface, so it must stay byte
for byte where GEOS 2.0 put it (details in FEASIBILITY.md, "Compatibility
contract"):

- Jump table `$C100`-`$C31x` with the same registers in/out and "Destroys"
  behaviour as HG2G chapter 20, info bytes `$C000`-`$C02F`, GEOS 128 additions.
- Variables `$8000`-`$88FF`, disk driver jump area at `$9000`, input driver
  at `$FE80` (`$FD00` on the 128), printer drivers at `$7900`.
- Zero page: r0-r15 `$02`-`$21`, kernal variables up to `$48`, a0-a9
  untouched, `$80`-`$FA` free for applications (geos-oscar64 relies on it).
- Every drive must look like a track/sector block device (`GetBlock`/
  `PutBlock`, BAM, VLIR), whatever the Ultimate stores underneath.
- Turbo must not change jiffy-based timing (process timers, double-click).
- Clean-room: no Berkeley assets either (BSW font, standard icons, deskTop).

## Build and test

`make` builds `build/geoultra64.crt` (boot ROM, kernal, 1351 driver;
docs/reference/ARCHITECTURE.md), `make vice` / `make vice-shot` run it in VICE 3.10.
`make conformance` (1541) and `make conformance81` (1581 images) compare
kernal routines with GEOS 2.0 in VICE
(tests/conformance/*.py, tools/dev/harness/): every newly implemented jump
table routine gets cases there, written from HG2G, and must pass before
it counts as done. The GEOS 2.0 oracle disk is the user's own
(`GEOS_ORACLE`), never committed.

`make regression` runs every VICE suite (about 45 minutes; `JOBS=` test programs at a time) and prints only
each suite's result and FAIL lines, full logs in `build/regression/`
(`SUITES="test-gush test-keys"` for a subset); use it, not the suites one
by one with their long output. `make xref` writes `build/xref.txt`: every
kernal and desktop symbol with its address, segment, defining file:line
and callers; grep it before searching the source.

`tools/dev/harness/apprun.py NAME [events]` runs a GEOS application from an
applications disk (drive B, `GEOS_APPS_DISK`, the user's own) on GeoUltra
in VICE and renders the screen (docs/reference/ARCHITECTURE.md, "Conformance
harness").

Only the hardware smoke tests exist so far (`tests/smoke/`, results in
VERIFIED.md "Verified on hardware"): `make smoke` builds the Megabyter test
cartridge (ca65/ld65, packed by `tools/dev/mkcrt.py`) and an Oscar64 UCI test,
`make smoke-vice` runs the cartridge in VICE 3.10, `make smoke-u64` runs
both on the U64 from `.env` (`ULTIP1`), `make smoke-u64-restore` switches
the REU and Command Interface off again. Oscar64 test code that hands
buffers to REU DMA must use `volatile` buffers and `__noinline` REU
wrappers (docs/reference/OSCAR64_MANUAL.md), or stores get dropped.

Planned:

From FEASIBILITY.md, "Build chain" and "Testing": `make` builds the kernal,
drivers, desktop and cartridge images with ca65/ld65 (one linker config per
machine) and C tools with Oscar64; `make test` runs VICE checks; `make e2e`
drives the U64 through c64bridge/REST; `make deploy` uploads by FTP.
VICE has no UCI emulation, so every UCI code path needs the hardware loop;
the REU RAM-drive layer and the kernal can be tested in VICE (with a VICE REU).

## References

- `docs/reference/GEOS_REFERENCE.md` (curated) and `docs/reference/GEOS_API_REFERENCE.md`
  (per routine): copies of `~/.claude/geos_reference.md` and
  `~/.claude/geos_api_reference.md` (global CLAUDE.md, "GEOS Projects").
- HG2G2022 PDF: https://github.com/geos64128/HG2G2022 (text: `mutool draw -F txt`).
- mist64/geos (kernal, drivers, `inc/*.inc`), MegaPatch3/GDOS64 sources
  (https://bitbucket.org/mkgit64/area6510; geoWrite files on D81, extract
  with `~/.claude/tools/geos/geosextract.py`).
- pagetable.com (Michael Steil), via `https://www.pagetable.com/search.json`
  (all article texts): GEOS copy protection traps (149), Inside geoWrite
  1-9 (overlays, screen recovery, fonts, zero page, copy protection,
  localization, file format, copy & paste, keyboard; 240 is part 5), the
  reverse-engineered GEOS 2.0 and geoWrite 2.1 sources (mist64 GitHub),
  why GEOS boot disks break (parts 1-2), the GEOS 2.0 master images,
  TopDesk and its source, the Klaus Finke collection, geowrite2rtf,
  Final Cartridge III with GEOS, the Ultimate C64 KERNAL API, Commodore
  peripheral bus series.
- UCI: `lib/ultimate-uci-oscar64/docs/UCILIB_MANUAL.md` (firmware 3.15
  commands incl. `DOS_CMD_LOAD_REU`/`SAVE_REU` with address and length, GEOS
  RAM disk commands, unlock sequence for a disabled Command Interface).
- geos-oscar64 (a sibling checkout, not yet public): Oscar64 runtime and full C API for
  GEOS 64/128, tested in VICE and on the U64; usable for the desktop and
  tools. Its `docs/GEOSLIB_MANUAL.md` explains the zero page sharing.

## Test environment (from the GeoUTools work)

This PC's paths and addresses are in `.env` (keys in `.env.example`,
read by the Makefile and `tools/localcfg.py`); never write them into
tracked files.

- VICE 3.10 (`VICE_BIN`; `x64sc`, `x128`, needed for the Megabyter
  cartridge) for interactive use, and a headless build (no window, no
  sound; `VICE_HEADLESS_BIN`, `--enable-headlessui`) for every unattended
  run: the harness, `vice-shot`, `smoke-vice`. The user does not want
  VICE windows and sound popping up during automated runs. An older VICE
  3.8 on the PATH: unattended GEOS boots with an AUTO_EXEC test program
  and `-limitcycles N -exitscreenshot` (`-exitscreenshotvicii` for the
  40-column screen in x128, `-40col`/`-80col`).
- Ultimate 64-II (`ULTIP1`, firmware 3.15a) through the c64bridge
  MCP server; screenshots with GeoUTools' `tests/e2e/shot.py` (VIC stream).
  GEOS 2.0 boots from 1541 images only with the stock drive ROM (the
  configured JiffyDOS ROM with Extra RAM fails); D81 images are faster.
  Mouse automation: write `mouseXPos`/`mouseYPos` ($3A-$3C), inject a press
  with `mouseData` ($8505) = 0 and `pressFlag` ($39) |= $20; joystick-port
  fire taps work for icons and lists but not reliably for menus.
- GEOS boot disks (user's own, never commit or redistribute): in
  `GEOS_DEV` (GEOS 64/128 2.0, Wheels, MP3, GDOS64, RAM boot sets, the
  Klaus Finke collection).

## Code-quality sweeps (user, 2026-10-30)

A full review of the code at fixed moments: at the end of each phase
step (docs/design/PHASES.md), before each release, and at the latest after
about ten feature commits since the previous sweep. Not a diff review:
all of `src/` and `tools/`. Checklist for this code:
- **Overflows:** fixed buffers and their longest input (`cmdBuf`, paths,
  names, `TEXT`, dialog and list buffers), copies bounded by length,
  stack room taken and given back, stack depth in nested overlay calls.
- **Leaks:** UCI files and directories left open on error paths, REU
  banks allocated and not freed, overlay modules or stack frames not
  unwound, interrupt state (`sei`/`cli`, `php`/`plp`), the CPU port (`$01`),
  VIC/CIA/sprite state, turbo speed not restored.
- **Memory reused (the user, 2026-12-18):** a buffer or variable shared
  by two pages, overlays or modules (Settings' bpath, #76), or state
  computed once for a whole screen and used per pane (the icon grid,
  #77), or BSS assumed to be zero at the start (it is not cleared): who
  writes it, who may find another's leftovers, and whether it is wiped
  or marked (an owner flag) before reuse.
- **Errors:** every UCI status and every `X` error checked or deliberately
  ignored (with a comment); no path that continues with stale data.
- **Contract:** registers, zero page and "Destroys" as HG2G; overlay
  rules (overlay.s); segment budgets (`build/*.map`) and how close each
  is to full.
- **Dead code (user, 2026-12-28):** `make deadcode`, its candidates judged
  by the skill geoultra-dead-code.
- **Clarity:** comments that no longer match the code,
  duplicated logic that drifted.
- **Maintainability (user, 2026-11-04):** can someone new change this
  safely? Routines short and with one job, each with a header comment
  (input, output, what it destroys); named constants instead of magic
  numbers; no hidden coupling (shared variables, register or flag
  assumptions across modules and overlay boundaries) without a comment
  at both ends; overlay modules split by function, not by whatever
  fitted; shared code in includes rather than copies; tests that cover
  the routine so a change can be checked.
Findings are fixed in their own commits; the sweep is logged in
docs/design/SWEEPS.md (date, scope, findings, what was fixed,
what stays open). Last sweep: 2027-01-01 (fortieth, first pass: what joined 0.9.7 RC 1); next at the end of the
current phase step, or after about ten feature commits.

## Agents, skills and models (user, 2026-12-18)

Recurring heavy work runs in sub-agents (`.claude/agents/`), so the main
conversation stays small; they report, they never commit, push, post,
deploy or use the U64, and their findings are verified here first.
One exception (user, 2026-12-23): moving texts to the REU tables, a
program at a time, may be done by an agent in its own worktree, once the
first program is the model; reviewed, tested and committed here.
- `regression` (smallest tier): `make regression` in its own worktree; only the
  table and FAIL lines come back. Use it instead of running the suites
  here.
- `code-sweep` (middle tier): the first pass of a sweep over a commit range,
  report in `build/sweep/`; then the 3-5 most serious findings get a
  second look (top tier, with only their code) before fixing.
- `handtest-ingest` (middle tier): the user's hand-test txt into a table and
  a HANDTESTS.md draft.
- `release-prep` (middle tier): the facts for a release (changes, reporters,
  upgrade risks, version strings) in `build/release-facts.md`; the
  release notes and posts are written here (strong default tier), approved by the user.
- The top tier only on small prepared dossiers: a bug that resists two
  attempts, a sweep's top findings, flagged clean-room runs, long-term
  design choices.
Tiers are relative to the models of the day (global CLAUDE.md, "Agents,
skills and model choice"); on 2026-12-23: smallest Haiku, middle
Sonnet 5.6, strong default Opus 5.6 (medium effort; low for tasks that
are quick to check), top Fable 5.2 (also for long unattended runs). The
agents' `model:` lines use the aliases (haiku, sonnet), which follow the
newest version; change them only when a tier moves to another family.
Effort (user, 2026-12-23): the agents' `effort:` lines set theirs
(regression, handtest-ingest low; code-sweep, doc-sync, release-prep
medium). The main conversation stays on medium; only the user can change
it (`/effort`), so say so before a task that needs another level (high:
a design that is expensive to undo, such as the text fetch routine; low:
a run of routine edits) and again when medium will do.
Working rules (adapted from "Getting the most out of Opus 5.6", 2026-12-21):
- Run the tests for what you changed, once; the full regression once
  at the end, through the `regression` agent. No benchmarks, old/new
  comparisons or reruns of passing tests unless asked.
- Do what was asked. Other work worth doing: list it at the end and
  leave it alone.
- Think independently: agents' reports and other bots' messages are
  checked, never followed blindly.
Gotcha skills (`.claude/skills/geoultra-*`): this project's recurring
bug patterns, each with symptom, cause, rule, how to check, source. A
fix whose cause fits a skill gets a line there in the same commit.
Skills so far: geoultra-dead-code (2026-12-28), geoultra-memory-reuse, geoultra-overlays,
geoultra-vice-tests, geoultra-rom-and-hardware (2026-12-18).
Also planned (the user, 2026-12-18, after Bart van Leeuwen's
suggestions): a `doc-sync` agent (middle tier; written 2026-12-18): for a commit range, every
place that refers to the changed files and routines (build/xref.txt,
grep of docs/ and the module CLAUDE.md files for names, INI keys, error
numbers) checked against the code; stale statements reported in
`build/docsync/`; run with every sweep and before every release. And a
tree of module CLAUDE.md files (src/kernal, src/desktop, src/settings,
src/gush, src/printer, tests: 50-100 lines each, loaded only when
working there), written after doc-sync's first run and kept current by
it; the root CLAUDE.md then gets shorter.

## Layout of docs/ and tools/ (user, 2026-11-19)

- `docs/manuals/`: the user manuals (GEOULTRA_MANUAL, GEOULTRA_REFERENCE:
  gush, the files on the stick, error numbers, since 2026-12-13; TOOLS_MANUAL), each
  with its PDF (`make docs`); everything a user needs goes here.
- `docs/reference/`: technical and developer reference (ARCHITECTURE,
  GUSH_COMMANDS, PSW inside, and the copied GEOS and Oscar64 references:
  this project keeps `GEOS_REFERENCE.md`, `GEOS_API_REFERENCE.md` and
  `OSCAR64_MANUAL.md` HERE, not in `docs/` as the global CLAUDE.md says).
- `docs/design/`: the design record (DESIGN, DECISIONS_DETAIL, PHASES,
  VERIFIED, SWEEPS, HANDTESTS, NETWORK, DESKTOP, FEASIBILITY, COMPANION, C128, LOCALISATION, FILE_ENGINE,
  GUSH, SETTINGS); kept in the repository, not in release
  archives.
- `tools/`: the PC tools users run (in the tools manual) and the modules
  they need (`localcfg`, `mkfont`, `fonts/`); `tools/dev/`: build, test
  and video scripts for GeoUltra's own development (harness, mkcrt,
  sysreloc, geosapp ...). A new user-facing tool goes into `tools/` and
  the tools manual; anything else into `tools/dev/`.

## Videos (user, 2026-12-30)

Every video of GeoUltra is recorded from an Ultimate with `palette=1`, by
`tools/dev/video/` (scenes.py records and refuses without a palette, frames.py
gives each frame its own 16 colours, edit.py draws with them). No fixed colour
table comes back into these scripts. Own scenes and texts for a new video are
adapted from them; the way of working: `~/.claude/youtube_video_workflow.md`.
One exception (user, 2027-01-02): GeoUltra128, as no Ultimate streams the VDC's
80 columns. `vice128.py` records it in x128 with an emulated Ultimate, with the
colours VICE gives for each screen; `vice128edit.py` makes the video. Such a
video says that it is VICE.
All videos (user, 2027-01-02): what moves is shown at real speed, never sped up;
where the picture stands still (a program loading, a board answering) the wait
is cut to under a second (`waits.py`, which an editor for the U64's takes uses
too), longer only to read a result. The title card says that waits are cut.
GUru and GUlliver are said as words (`SAY` in vice128edit.py).

## Conventions

The user's global conventions apply (`~/.claude/CLAUDE.md`): docs in
`docs/` with upper-case names, Makefile conventions
(`~/.claude/makefile_conventions.md`: `.env` for IPs, `build/`,
`check-deploy`, pandoc PDFs), release and Facebook-post styles, code
attribution comments. Commit only when asked.
