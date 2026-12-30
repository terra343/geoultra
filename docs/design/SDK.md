# GeoUltra SDK: writing programs for GeoUltra (plan)

Status: the user's wish of 2026-12-23, beside the full technical
documentation: an SDK on the PC, with full support for AI and AI agents
and a VS Code extension; programming on the U64 itself is nice to have
and comes last. Nothing of it is built; the places on the roadmap below
are agreed with the user (2026-12-23): assembler first, C later.

## What is there already

- **The library for C:** geos-oscar64 (runtime and API for GEOS 64/128
  with Oscar64). Its own repository, not public. **Not ready for the SDK
  (0.1.2, 2026-12-23):** it needs a patched Oscar64 (its manual, section
  10) and lists 20 functions as tested. So the SDK starts with assembler;
  C joins when the library is ready.
  Confirmed by the user on 2026-12-29: the examples and the SDK are in assembler
  only for now; whether geos-oscar64 is good and stable enough is decided later.
- **Assembler:** the GeoUltra tools and drivers are built with ca65/ld65
  and `tools/dev/geosapp.py`; the include files are `src/inc/`.
- **Test bench:** `tools/dev/harness/` runs a program in VICE, clicks and
  types, reads memory and takes a picture (`apprun.py`).
- **References:** the GEOS guide and the API per routine
  (`docs/reference/`), GeoUltra's own calls in ARCHITECTURE.md.
- **PC tools:** CVT files, icons, fonts and disk images.

What is missing: a stable, documented description of GeoUltra's own calls
(FE_*, tasks, texts), a project to start from, a test bench that works
outside this repository, and one command for all of it.

## What the documentation still lacks (2026-12-29)

Done that day: the GEOS file structures (`docs/reference/FILE_FORMATS.md`), the differences from
GEOS 2.0 and GEOS 128 with the file box (`docs/reference/DIFFERENCES.md`), printer drivers and debugging
(`PRINTER_DRIVERS.md`, `DEBUGGING.md` there), and five more examples. Still missing, the most useful first:

1. (Done 2026-12-30: which calls stay as they are, and how a program asks; below.)
2. How to write an input driver (in 1.1 with the drivers, [DRIVERS.md](DRIVERS.md)); the printer driver example run
   (`PRINTER_DRIVERS.md`: assembled only).
3. apprun.py and the tools outside this repository.
4. The records of geoFile, geoCalc and geoDex, and the rest of geoPublish's.

## Parts

1. **Documentation** (already on the roadmap: technical reference and
   developer guide), with a list of the calls that stay as they are; the
   others are marked internal. A program must be able to ask which
   version of the calls it runs on, and still work on GEOS 2.0 when it
   uses none of them.
2. **SDK for the PC:** one command, `gusdk`: `new` (a project in C or
   assembler, with menu, icon and texts by language), `build` (CVT and
   disk image), `run` (VICE, or the U64 through the Companion's upload),
   `test` (clicks, keys, the screen compared), `doc CALL`. Windows, macOS,
   Linux; the compilers are fetched by the user, not packed in.
3. **AI and agents:** the SDK's commands as an MCP server, sharing its
   code with the Companion's (COMPANION.md); the calls as a file made for
   reading by machine, from the same source as the reference; an
   AGENTS.md and skills in every new project (known pitfalls, how to
   build and test). An agent can then build, run in VICE, look at the
   picture and correct, without a C64. On a real U64 only when the user
   turns that on.
4. **VS Code extension:** thin, over `gusdk`: build, run and test buttons,
   errors in the editor, the calls' description at the pointer and when
   typing, templates, the VICE picture beside the code. Debugging in the
   source through VICE's monitor: later.
5. **On the U64 (least priority):** gush runs scripts already,
   but has no editor for a file (only for its command line): that would
   come first, then a small assembler as a gush command. A C compiler
   there is not planned.

## Proposed place on the roadmap

- Last beta before 1.0: the list of calls that will be fixed, as a proposal
  (TECHNICAL_REFERENCE.md, "What will be fixed at 1.0").
- **What is fixed at 1.0** (the user, 2026-12-30, in place of "no promise yet" of
  2026-12-29): that list, for all 1.x versions; new calls may be added, everything else is
  internal. GUlliver and GUru are the check: when one of them needs an internal call, the
  list is not right. The drivers' interfaces are not part of it and are fixed later, each
  by itself ([DRIVERS.md](DRIVERS.md)).
- 1.1: part 1 (the technical documentation).
- 1.2: parts 2 and 3 for assembler (the MCP server after the Companion's of 1.1).
- 1.3: part 4.
- Later, without a date: part 5, and C with geos-oscar64 once it is ready
  (then made public).

## To decide when it starts

- One repository for the SDK, or part of this one.
- The licence of the templates and of geos-oscar64, so that programs made
  with them can have any licence.
- Whether the test bench may use GEOS 2.0 as a comparison (the user's own
  disk only, never packed in).
