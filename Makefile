# GeoUltra Makefile
#
# System (docs/reference/ARCHITECTURE.md, "Build"):
#   make              build build/geoultra64.crt
#                     and build/geoultra128.crt (docs/design/C128.md)
#   make test-c128    checks the C128's cartridge and its test screen
#                     (build/test128.crt; make vice128 runs that in x128)
#   make vice         run it in VICE 3.10 (16 MB REU, 1351 mouse in port 1)
#   make vice-shot    run unattended, screenshot to build/vice.png
#   make deploy       the cartridge to the Ultimate's DEPLOYDIR
#                     (ULTIP1 and DEPLOYDIR in .env), to start it from there
#   make conformance81  the same for 1581 images (GEOS 2.0 on a 1581)
#   make conformance  compare kernal routines with GEOS 2.0 in VICE
#                     (tests/conformance/*.py; your own GEOS 2.0 disk:
#                     GEOS_ORACLE=path, default $(GEOS_DEV)/
#                     GEOS64-v2.0-unkeyed.d64; CONF_REBUILD=1 makes new
#                     snapshots of both systems)
#
# Hardware smoke tests (docs/design/VERIFIED.md, "Verified on hardware"):
#   make smoke        build build/smoke/gusmoke.crt and guseek.prg
#   make smoke-vice   run the cartridge in VICE 3.10 with a 16 MB REU,
#                     screenshot to build/smoke/vice.png
#   make smoke-u64    run both on the Ultimate 64 (REU and Command
#                     Interface switched on temporarily, not saved;
#                     restore with make smoke-u64-restore)

# This PC's settings: .env (gitignored; copy .env.example and fill it
# in). Every key has a default that needs nothing of a particular PC;
# the scripts read the same file (tools/localcfg.py).
-include .env
ULTIP1 ?= <set_ULTIP1_in_.env>
VICE_BIN ?=
VICE_HEADLESS_BIN ?=
OSCAR64 ?= oscar64
GEOUTOOLS ?= ../GeoUTools
GEOS_DEV ?= private
export VICE_BIN VICE_HEADLESS_BIN GEOUTOOLS GEOS_DEV

CA65    = ca65
LD65    = ld65
# VICE 3.10 or later (the Megabyter cartridge): from VICE_BIN, else the PATH
VICE    = $(if $(VICE_BIN),$(VICE_BIN)/,)x64sc
X128    = $(if $(VICE_BIN),$(VICE_BIN)/,)x128
# A headless VICE (no window, no sound) for unattended runs, if there is one
VICEHL  = $(if $(VICE_HEADLESS_BIN),$(VICE_HEADLESS_BIN)/x64sc,$(VICE))
C1541   = $(if $(VICE_BIN),$(VICE_BIN)/,)c1541
GEOSAPP = tools/dev/geosapp.py
PYTHON  = python3

UCILIB  = lib/ultimate-uci-oscar64/include
SMOKE   = build/smoke
REST    = http://$(ULTIP1)/v1
CARTCFG = $(REST)/configs/C64%20and%20Cartridge%20Settings
DEPLOYDIR ?= /SD/geoultra/

# A recipe that fails removes its target (a failed ld65 once left a
# kernal64.bin that make took as up to date; 2026-12-02).
.DELETE_ON_ERROR:

.PHONY: test-inputdrv test-network test-guru gulliver test-gulliver-vice test-gulliver test-uci test-desktop80 test-images pot doctoc all docs samples release test-lang test-samples test-keys regression xref checkcfg vice vice-shot deploy conformance conformance81 conformance128 test-settings test-bypass test-c128 test-vdc vice128 port128 test-native test-tobasic test-d71 test-folders test-filedialog test-sysfont test-fonts test-print fonts test-desktop81 test-desktop test-desktop-u64 test-upgrade-u64 test-part81 test-companion companion-pictures test-engine test-engine-u64 test-gush test-gush-u64 smoke smoke-vice smoke-u64 smoke-u64-d64 smoke-u64-restore \
        check-deploy clean
GEOS_ORACLE ?= $(GEOS_DEV)/GEOS64-v2.0-unkeyed.d64

all: build/geoultra64.crt build/geoultra64.cfg build/geoultra128.crt build/geoultra128.cfg

# The Ultimate settings for the cartridge, applied by firmware 3.15 when
# the .crt is started from its file browser (docs/design/DESIGN.md "Ultimate
# settings"); the kernal's start-up check covers the other ways.
build/%.cfg: src/cfg/%.cfg
	@mkdir -p build
	cp $< $@

# Every item and value of the .cfg against the Ultimate in .env.
checkcfg: check-deploy
	$(PYTHON) tools/dev/checkcfg.py src/cfg/geoultra64.cfg $(ULTIP1)

# --- System drive (drive E, docs/design/DESIGN.md "System drive") ------------

# GeoUltra's own GEOS files, assembled at $0400 and packed as CVT by
# tools/dev/geosapp.py (a copy of geos-oscar64 0.1.2's: it pads desk
# accessories to whole blocks), written to a D64 with VICE's c1541.
SYSFILES = build/tools/gufolder.cvt build/tools/gusystem.cvt build/gush/gush.cvt build/cmds/wc.cvt build/cmds/gufetch.cvt build/cmds/info.cvt build/cmds/lp.cvt build/desktop/desktop.cvt \
           build/settings/settings.cvt build/tools/splash.cvt build/fonts/.done \
           build/printer/epson.cvt build/printer/mps.cvt \
           build/printer/pdfa4.cvt build/printer/pdfa4data.cvt \
           build/printer/pdfletter.cvt build/printer/pdfletterdata.cvt build/psw/psw.cvt \
           build/placebox/placebox.cvt

build/tools/%.bin: src/tools/%.s src/tools/%.cfg
	@mkdir -p build/tools
	$(CA65) -g -I src/inc -I src/cmds -I build/gen -o build/tools/$*.o $<
	$(LD65) -C src/tools/$*.cfg -m build/tools/$*.map -Ln build/tools/$*.lbl -o $@ build/tools/$*.o

# GU Folder's gush button, drawn like the system icons (tools/dev/mkicons.py).
build/gen/gushicon.inc: tools/dev/mkicons.py tools/fonts/system9.py
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mkicons.py --icon $@ GushIcon gush

build/tools/gufolder.bin: build/gen/gushicon.inc build/gen/texts.inc
build/tools/gusystem.bin: src/cmds/gufetch.s src/cmds/gushtext.inc build/gen/texts.inc $(wildcard src/inc/*.inc)

# The file icons of GeoUltra's own programs (tools/dev/mkappicon.py: a
# picture of what each does with the logo's U as a badge; splash the U).
APPICONS = build/icons/desktop.icon build/icons/settings.icon build/icons/gush.icon \
           build/icons/postscript.icon build/icons/folder.icon build/icons/splash.icon \
           build/icons/pdfdata.icon
build/icons/%.icon: tools/dev/mkappicon.py
	@mkdir -p build/icons
	$(PYTHON) tools/dev/mkappicon.py $* $@

build/tools/%.cvt: build/tools/%.bin src/tools/%.toml $(GEOSAPP) $(APPICONS)
	$(PYTHON) $(GEOSAPP) src/tools/$*.toml $< $@

# GU PostScript (src/psw, docs/design/DESIGN.md "PostScript writer"): psw.s
# first (its Start at $0400), then the other modules.
PSWSRCS = src/psw/psw.s $(filter-out src/psw/psw.s,$(wildcard src/psw/*.s))
PSWOBJS = $(patsubst src/psw/%.s,build/psw/%.o,$(PSWSRCS))

build/psw/%.o: src/psw/%.s src/psw/psw.inc src/inc/machine.inc build/gen/texts.inc
	@mkdir -p build/psw
	$(CA65) -g -I src/psw -I build/gen -o $@ $<

# Its options box's buttons, drawn like the system icons.
build/gen/pswicons.inc: tools/dev/mkicons.py tools/fonts/system9.py
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mkicons.py --icon build/gen/pswa4.inc IconA4 "A4"
	$(PYTHON) tools/dev/mkicons.py --icon build/gen/pswletter.inc IconLetter "Letter"
	$(PYTHON) tools/dev/mkicons.py --icon build/gen/pswreal.inc IconReal "Real"
	$(PYTHON) tools/dev/mkicons.py --icon build/gen/pswc64.inc IconC64 "C64"
	cat build/gen/pswa4.inc build/gen/pswletter.inc build/gen/pswreal.inc build/gen/pswc64.inc > $@

build/psw/options.o: build/gen/pswicons.inc

build/psw/psw.bin: $(PSWOBJS) src/psw/psw.cfg
	$(LD65) -C src/psw/psw.cfg -m build/psw/psw.map -Ln build/psw/psw.lbl -o $@ $(PSWOBJS)

# GU PostScript is VLIR: record 0 the program, record 1 its prolog's
# procedures, national vectors and keyword languages, made from
# tools/gwps.py (as pswnat.inc, realtext.s's national fonts), so both
# writers write the same (#32, #39); record 2 the keywords' start code
# (kwinit.s, linked to run at $7000: build/psw/kwinit.bin with psw.bin).
build/gen/pswprolog.bin build/gen/pswnat.inc &: tools/dev/mkpswprolog.py tools/gwps.py
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mkpswprolog.py build/gen/pswprolog.bin build/gen/pswnat.inc

build/psw/realtext.o: build/gen/pswnat.inc

build/psw/psw.cvt: build/psw/psw.bin src/psw/psw.toml $(APPICONS) build/gen/pswprolog.bin tools/dev/vlircvt.py
	$(PYTHON) $(GEOSAPP) src/psw/psw.toml $< build/psw/psw-seq.cvt
	$(PYTHON) tools/dev/vlircvt.py build/psw/psw-seq.cvt $@ build/gen/pswprolog.bin build/psw/kwinit.bin

# The boot splash as a data file on drive E (bitmap, then colours), which
# the desktop's GeoUltra info shows (ctxmenu.s).
# Its status line says how to leave it (mksplash.py's own mode).
# Its version comes from VERSION_* here, so it depends on the Makefile (0.9.2
# Beta 3 shipped a v0.9.1 info splash built before the version bump).
build/tools/splash.bin: tools/dev/splash/mksplash.py tools/dev/splash/idi8b-logo.png tools/fonts/system9.py Makefile build/gen/years.inc
	@mkdir -p build/tools build/gen
	GU_VERSION=v$(VERSION_MAJOR).$(VERSION_MINOR).$(VERSION_PATCH) $(PYTHON) tools/dev/splash/mksplash.py build/gen/splashinfo.bin build/gen/splashinfo_col.bin \
		build/gen/splashinfo.png "A key or a click: back to the desktop"
	cat build/gen/splashinfo.bin build/gen/splashinfo_col.bin > $@

# The C128's for 80 columns (mksplash128.py, info).
build/tools/splash80.bin: tools/dev/splash/mksplash128.py tools/dev/splash/mksplash.py tools/dev/splash/idi8b-logo.png \
		tools/fonts/system9.py tools/fonts/system9w.py Makefile build/gen/years.inc
	@mkdir -p build/tools build/gen
	GU_VERSION=v$(VERSION_MAJOR).$(VERSION_MINOR).$(VERSION_PATCH) $(PYTHON) tools/dev/splash/mksplash128.py --info $@ build/gen/splashinfo80.png \
		"A key or a click: back to the desktop"

# gush, the GeoUltra shell (docs/design/GUSH.md): src/gush, its font generated by
# tools/fonts/gush6.py.
GUSHSRCS = src/gush/gush.s $(filter-out src/gush/gush.s,$(wildcard src/gush/*.s))
GUSHOBJS = $(patsubst src/gush/%.s,build/gush/%.o,$(GUSHSRCS))   # gush.o first: its Start at $0400

build/gen/gushfont.inc: tools/fonts/gush6.py tools/fonts/letters.py
	@mkdir -p build/gen
	$(PYTHON) $< $@

build/gush/%.o: src/gush/%.s src/gush/gush.inc $(wildcard src/inc/*.inc) build/gen/gushfont.inc build/gen/gushfont_max.inc build/gen/texts.inc
	@mkdir -p build/gush
	$(CA65) -g -I src/inc -I src/gush -I build/gen -o $@ $<

build/gush/gush.bin: $(GUSHOBJS) src/gush/gush.cfg
	$(LD65) -C src/gush/gush.cfg -m build/gush/gush.map -Ln build/gush/gush.lbl -o $@ $(GUSHOBJS)

build/gush/gush.cvt: build/gush/gush.bin src/gush/gush.toml tools/dev/vlircvt.py $(APPICONS)
	$(PYTHON) $(GEOSAPP) src/gush/gush.toml $< build/gush/gush-seq.cvt
	$(PYTHON) tools/dev/vlircvt.py build/gush/gush-seq.cvt $@ $<.1 $<.2 $<.3 $<.4 $<.5

# The C128's gush: one program for 40 and 80 columns (src/gush/screen.s). Its
# console twice, as records 6 and 7; the desktop's dates.s in the latter.
GUSH128OBJS = $(patsubst src/gush/%.s,build/gush128/%.o,$(filter-out src/gush/console.s,$(GUSHSRCS))) \
              build/gush128/console40.o build/gush128/console80.o build/gush128/dates.o
GUSH128DEPS = src/gush/gush.inc src/gush/console80.inc $(wildcard src/inc/*.inc) build/gen/gushfont.inc \
              build/gen/gushfont80.inc build/gen/gushfont_max.inc build/gen/texts.inc

build/gen/gushfont_max.inc: tools/fonts/gush6.py tools/fonts/letters.py
	@mkdir -p build/gen
	$(PYTHON) tools/fonts/gush6.py $@ max
build/gen/gushfont80.inc: tools/fonts/gush6.py tools/fonts/letters.py
	@mkdir -p build/gen
	$(PYTHON) $< $@ 80

build/gush128/%.o: src/gush/%.s $(GUSH128DEPS)
	@mkdir -p build/gush128
	$(CA65) -g -D SCREENS=1 -I src/inc -I src/gush -I build/gen -o $@ $<

build/gush128/console40.o build/gush128/console80.o: build/gush128/console%.o: src/gush/console.s $(GUSH128DEPS)
	@mkdir -p build/gush128
	$(CA65) -g -D SCREENS=1 -D COLS80=$(if $(filter 80,$*),1,0) -I src/inc -I src/gush -I build/gen -o $@ $<

build/gush128/dates.o: src/desktop/dates.s src/desktop/desktop.inc $(wildcard src/inc/*.inc) build/gen/texts.inc
	@mkdir -p build/gush128
	$(CA65) -g -D COLS80=1 -D DATES_SCR80=1 -I src/inc -I src/desktop -I build/gen -o $@ $<

build/gush128/gush.bin: $(GUSH128OBJS) src/gush/gush128.cfg
	$(LD65) -C src/gush/gush128.cfg -m build/gush128/gush.map -Ln build/gush128/gush.lbl -o $@ $(GUSH128OBJS)

build/gush128/gush.cvt: build/gush128/gush.bin src/gush/gush.toml tools/dev/vlircvt.py $(APPICONS)
	$(PYTHON) $(GEOSAPP) src/gush/gush.toml $< build/gush128/gush-seq.cvt --set mode=40_80
	$(PYTHON) tools/dev/vlircvt.py build/gush128/gush-seq.cvt $@ $<.1 $<.2 $<.3 $<.4 $<.5 $<.6 $<.7

# GeoUltra's texts (docs/design/LOCALISATION.md): their numbers for the
# sources, a table per language for the REU.
VERSION3 = $(VERSION_MAJOR).$(VERSION_MINOR).$(VERSION_PATCH)
build/gen/texts.inc: lang/texts.txt tools/dev/mktexts.py
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mktexts.py inc $< $@
TEXTTOOLS = tools/dev/mktexts.py tools/dev/mkicons.py tools/mkfont.py $(wildcard tools/fonts/*.py) Makefile
build/gen/texts_en.bin: lang/texts.txt $(TEXTTOOLS)
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mktexts.py table $< en $(VERSION3) $@
build/gen/texts_%.bin: lang/%.po lang/texts.txt $(TEXTTOOLS)
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mktexts.py table lang/texts.txt $< $(VERSION3) $@
# (the C128's: its home folder is GEOULTRA128)
build/gen/texts128_en.bin: lang/texts.txt $(TEXTTOOLS)
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mktexts.py table $< en $(VERSION3) $@ 128
build/gen/texts128_%.bin: lang/%.po lang/texts.txt $(TEXTTOOLS)
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mktexts.py table lang/texts.txt $< $(VERSION3) $@ 128

# The language packs for the stick (lang/ in the home folder; docs/design/
# LOCALISATION.md, "Language packs"): every translation the cartridge has not.
PACK_LANGS = $(filter-out de companion-%,$(basename $(notdir $(wildcard lang/*.po))))
PACKS64 = $(PACK_LANGS:%=build/packs/%.gul)
PACKS128 = $(PACK_LANGS:%=build/packs128/%.gul)
packs: $(PACKS64) $(PACKS128)
.PHONY: packs
build/packs/%.gul: lang/%.po lang/texts.txt $(TEXTTOOLS)
	@mkdir -p $(@D)
	$(PYTHON) tools/dev/mktexts.py pack lang/texts.txt $< $(VERSION3) $@
build/packs128/%.gul: lang/%.po lang/texts.txt $(TEXTTOOLS)
	@mkdir -p $(@D)
	$(PYTHON) tools/dev/mktexts.py pack lang/texts.txt $< $(VERSION3) $@ 128

# GeoUltra's desktop (docs/design/DESKTOP.md): src/desktop, on drive E.
DESKSRCS = $(wildcard src/desktop/*.s)
# The copyright's years (YEARS above); written only when they change.
build/gen/years.inc: FORCE
	@mkdir -p build/gen
	@echo '.define YEARS "$(YEARS)"' | cmp -s - $@ || echo '.define YEARS "$(YEARS)"' > $@

# The small icons of the 80-column desktop (own drawings, text art in the tool).
build/gen/icons80.inc: tools/dev/mkicons80.py
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mkicons80.py $@

# The icon view's 24 x 21 generic icons (own drawings, text art in the tool).
build/gen/bigicons.inc: tools/dev/mkbigicons.py
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mkbigicons.py $@

# The mount dialog's drive buttons, drawn like the system icons.
DRVICONS = $(patsubst %,build/gen/drvicon_%.inc,A B C D)
build/gen/drvicon_%.inc: tools/dev/mkicons.py tools/fonts/system9.py
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mkicons.py --icon $@ DriveIcon$* $*

build/desktop/desktop.cvt: $(DESKSRCS) src/desktop/desktop.inc build/gen/texts.inc $(DRVICONS) $(APPICONS) build/gen/bigicons.inc src/desktop/desktop.cfg src/desktop/desktop.toml $(wildcard src/inc/*.inc) build/gen/years.inc
	@mkdir -p build/desktop
	for f in $(DESKSRCS); do $(CA65) -g -I src/inc -I build/gen $(VERDEFS) -o build/desktop/$$(basename $$f .s).o $$f || exit 1; done
	$(LD65) -C src/desktop/desktop.cfg -m build/desktop/desktop.map -Ln build/desktop/desktop.lbl -o build/desktop/desktop.bin build/desktop/desktop.o $(patsubst src/desktop/%.s,build/desktop/%.o,$(filter-out src/desktop/desktop.s,$(DESKSRCS)))
	$(PYTHON) $(GEOSAPP) src/desktop/desktop.toml build/desktop/desktop.bin build/desktop/desktop-seq.cvt
	$(PYTHON) tools/dev/vlircvt.py build/desktop/desktop-seq.cvt $@ build/desktop/desktop.bin.1 build/desktop/desktop.bin.2 build/desktop/desktop.bin.3 build/desktop/desktop.bin.4 build/desktop/desktop.bin.5 build/desktop/desktop.bin.6 build/desktop/desktop.bin.7 build/desktop/desktop.bin.8 build/desktop/desktop.bin.9 build/desktop/desktop.bin.10

# The same for 80 columns (the C128's; src/desktop/wide.s, docs/design/C128.md).
build/desktop80/desktop.cvt: $(DESKSRCS) src/desktop/desktop.inc build/gen/texts.inc $(DRVICONS) $(APPICONS) build/gen/icons80.inc build/gen/bigicons.inc src/desktop/desktop.cfg src/desktop/desktop.toml $(wildcard src/inc/*.inc) build/gen/years.inc
	@mkdir -p build/desktop80
	sed -e 's/"GeoUltra Desktop"/"GeoUltra Desk 80"/; s|\.\./\.\./build|..|' src/desktop/desktop.toml > build/desktop80/desktop.toml
	for f in $(DESKSRCS); do $(CA65) -g -I src/inc -I build/gen $(VERDEFS) -D COLS80=1 -o build/desktop80/$$(basename $$f .s).o $$f || exit 1; done
	$(LD65) -C src/desktop/desktop.cfg -m build/desktop80/desktop.map -Ln build/desktop80/desktop.lbl -o build/desktop80/desktop.bin build/desktop80/desktop.o $(patsubst src/desktop/%.s,build/desktop80/%.o,$(filter-out src/desktop/desktop.s,$(DESKSRCS)))
	$(PYTHON) $(GEOSAPP) build/desktop80/desktop.toml build/desktop80/desktop.bin build/desktop80/desktop-seq.cvt
	$(PYTHON) tools/dev/vlircvt.py build/desktop80/desktop-seq.cvt $@ build/desktop80/desktop.bin.1 build/desktop80/desktop.bin.2 build/desktop80/desktop.bin.3 build/desktop80/desktop.bin.4 build/desktop80/desktop.bin.5 build/desktop80/desktop.bin.6 build/desktop80/desktop.bin.7 build/desktop80/desktop.bin.8 build/desktop80/desktop.bin.9 build/desktop80/desktop.bin.10

# GeoUltra Settings (docs/design/SETTINGS.md): src/settings, on drive E; the
# frame of its OK, Cancel and Save buttons drawn like the system icons (their
# words are texts, lang/texts.txt).
SETSRCS = $(wildcard src/settings/*.s)
build/gen/buttonicon.inc: tools/dev/mkicons.py tools/fonts/system9.py Makefile
	@mkdir -p build/gen
	$(PYTHON) tools/dev/mkicons.py --icon $@ ButtonIcon "" 56

build/settings/settings.cvt: $(SETSRCS) src/settings/settings.inc build/gen/texts.inc build/gen/buttonicon.inc $(APPICONS) build/gen/pointers.inc src/settings/settings.cfg src/settings/settings.toml $(wildcard src/inc/*.inc)
	@mkdir -p build/settings
	for f in $(SETSRCS); do $(CA65) -g -I src/inc -I src/settings -I build/gen -o build/settings/$$(basename $$f .s).o $$f || exit 1; done
	$(LD65) -C src/settings/settings.cfg -m build/settings/settings.map -Ln build/settings/settings.lbl -o build/settings/settings.bin build/settings/settings.o $(patsubst src/settings/%.s,build/settings/%.o,$(filter-out src/settings/settings.s,$(SETSRCS)))
	$(PYTHON) $(GEOSAPP) src/settings/settings.toml build/settings/settings.bin build/settings/settings-seq.cvt
	$(PYTHON) tools/dev/vlircvt.py build/settings/settings-seq.cvt $@ build/settings/settings.bin.1 build/settings/settings.bin.2 build/settings/settings.bin.3 build/settings/settings.bin.4 build/settings/settings.bin.5 build/settings/settings.bin.6 build/settings/settings.bin.7 build/settings/settings.bin.8

# The same for the C128's 80 columns (src/settings/wide.s), a part of the one
# program build/settings128/settings.cvt.
build/settings80/settings.cvt: $(SETSRCS) $(wildcard src/settings/*.inc) build/gen/texts.inc build/gen/buttonicon.inc $(APPICONS) build/gen/pointers.inc src/settings/settings.cfg src/settings/settings.toml $(wildcard src/inc/*.inc)
	@mkdir -p build/settings80
	for f in $(SETSRCS); do $(CA65) -g -D COLS80=1 -I src/inc -I src/settings -I build/gen -o build/settings80/$$(basename $$f .s).o $$f || exit 1; done
	$(LD65) -C src/settings/settings.cfg -m build/settings80/settings.map -Ln build/settings80/settings.lbl -o build/settings80/settings.bin build/settings80/settings.o $(patsubst src/settings/%.s,build/settings80/%.o,$(filter-out src/settings/settings.s,$(SETSRCS)))
	$(PYTHON) $(GEOSAPP) src/settings/settings.toml build/settings80/settings.bin build/settings80/settings-seq.cvt
	$(PYTHON) tools/dev/vlircvt.py build/settings80/settings-seq.cvt $@ $(foreach n,1 2 3 4 5 6 7 8,build/settings80/settings.bin.$n)

# External gush commands (docs/reference/GUSH_COMMANDS.md): src/cmds/NAME.s linked
# at gush's transient area (src/cmds/cmd.cfg), a GEOS APPL_DATA file of
# class "gush cmd" (src/cmds/NAME.toml).
build/cmds/%.cvt: src/cmds/%.s src/cmds/%.toml src/cmds/cmd.cfg src/cmds/gushapi.inc src/cmds/gushtext.inc build/gen/texts.inc build/gen/gushfont.inc build/gen/gushfont_max.inc $(wildcard src/inc/*.inc)
	@mkdir -p build/cmds
	$(CA65) -I src/inc -I src/cmds -I build/gen -o build/cmds/$*.o $<
	$(LD65) -C src/cmds/cmd.cfg -m build/cmds/$*.map -o build/cmds/$*.bin build/cmds/$*.o
	$(PYTHON) $(GEOSAPP) src/cmds/$*.toml build/cmds/$*.bin $@

# DocPeek, the test application of tests/gush/g9.py (gush's "program
# document"): linked like gush.
build/gush/docpeek.cvt: tests/gush/docpeek.s tests/gush/docpeek.toml src/gush/gush.cfg
	@mkdir -p build/gush
	$(CA65) -I src/inc -o build/gush/docpeek.o $<
	$(LD65) -C src/gush/gush.cfg -o build/gush/docpeek.bin build/gush/docpeek.o
	$(PYTHON) $(GEOSAPP) tests/gush/docpeek.toml build/gush/docpeek.bin $@

# Drive E (docs/reference/ARCHITECTURE.md "System drive"): build/sysdrive-plain.dnp
# is an ordinary native image with folders (src/sysdrive.toml,
# tools/mkappsdnp.py); build/sysdrive.dnp, the one in the cartridge, has
# its track numbers moved above SYSDRV_TRACK (tools/dev/sysreloc.py,
# src/inc/sysdrive.inc) and ends after its last used track.
SYSDRV_TRACK  := $(shell sed -n 's/^SYSDRV_TRACK  *= *\([0-9]*\).*/\1/p' src/inc/sysdrive.inc)
SYSDRV_TRACKS := $(shell sed -n 's/^SYSDRV_TRACKS *= *\([0-9]*\).*/\1/p' src/inc/sysdrive.inc)
build/sysdrive.dnp: $(SYSFILES) src/sysdrive.toml src/inc/sysdrive.inc tools/mkappsdnp.py tools/dev/sysreloc.py
	$(PYTHON) tools/mkappsdnp.py src/sysdrive.toml
	$(PYTHON) tools/dev/sysreloc.py build/sysdrive-plain.dnp $@ $(SYSDRV_TRACK) $(SYSDRV_TRACKS)

# The C128's desktop and Settings: one file for 40 and 80 columns, the core and
# overlays of both behind a starter (src/start128/start.s).
build/settings128/settings.cvt: build/settings/settings.cvt build/settings80/settings.cvt src/start128/start.s src/start128/start.cfg src/inc/ovlcore.inc tools/dev/vlircvt.py
	@mkdir -p build/settings128
	$(CA65) -D PARTS=9 -I src/inc -o build/settings128/start.o src/start128/start.s
	$(LD65) -C src/start128/start.cfg -o build/settings128/start.bin build/settings128/start.o
	$(CA65) -g -D REC_BASE=1 -I src/inc -I src/settings -I build/gen -o build/settings128/ovl40.o src/settings/ovl.s
	$(CA65) -g -D COLS80=1 -D REC_BASE=10 -I src/inc -I src/settings -I build/gen -o build/settings128/ovl80.o src/settings/ovl.s
	$(LD65) -C src/settings/settings.cfg -Ln build/settings128/core40.lbl -o build/settings128/core40 build/settings/settings.o $(patsubst build/settings/ovl.o,build/settings128/ovl40.o,$(patsubst src/settings/%.s,build/settings/%.o,$(filter-out src/settings/settings.s,$(SETSRCS))))
	$(LD65) -C src/settings/settings.cfg -Ln build/settings128/core80.lbl -o build/settings128/core80 build/settings80/settings.o $(patsubst build/settings80/ovl.o,build/settings128/ovl80.o,$(patsubst src/settings/%.s,build/settings80/%.o,$(filter-out src/settings/settings.s,$(SETSRCS))))
	$(PYTHON) $(GEOSAPP) src/settings/settings.toml build/settings128/start.bin build/settings128/settings-seq.cvt --set mode=40_80
	$(PYTHON) tools/dev/vlircvt.py build/settings128/settings-seq.cvt $@ $(foreach c,core40 core80,build/settings128/$(c) $(foreach n,1 2 3 4 5 6 7 8,build/settings128/$(c).$(n)))

build/desktop128/desktop.cvt: build/desktop/desktop.cvt build/desktop80/desktop.cvt src/start128/start.s src/start128/start.cfg src/inc/ovlcore.inc tools/dev/vlircvt.py
	@mkdir -p build/desktop128
	$(CA65) -D PARTS=11 -I src/inc -o build/desktop128/start.o src/start128/start.s
	$(LD65) -C src/start128/start.cfg -o build/desktop128/start.bin build/desktop128/start.o
	$(CA65) -g -D REC_BASE=1 -I src/inc -I src/desktop -I build/gen -o build/desktop128/ovl40.o src/desktop/ovl.s
	$(CA65) -g -D COLS80=1 -D REC_BASE=12 -I src/inc -I src/desktop -I build/gen -o build/desktop128/ovl80.o src/desktop/ovl.s
	$(LD65) -C src/desktop/desktop.cfg -Ln build/desktop128/core40.lbl -o build/desktop128/core40 build/desktop/desktop.o $(patsubst build/desktop/ovl.o,build/desktop128/ovl40.o,$(patsubst src/desktop/%.s,build/desktop/%.o,$(filter-out src/desktop/desktop.s,$(DESKSRCS))))
	$(LD65) -C src/desktop/desktop.cfg -Ln build/desktop128/core80.lbl -o build/desktop128/core80 build/desktop80/desktop.o $(patsubst build/desktop80/ovl.o,build/desktop128/ovl80.o,$(patsubst src/desktop/%.s,build/desktop80/%.o,$(filter-out src/desktop/desktop.s,$(DESKSRCS))))
	$(PYTHON) $(GEOSAPP) src/desktop/desktop.toml build/desktop128/start.bin build/desktop128/desktop-seq.cvt --set mode=40_80
	$(PYTHON) tools/dev/vlircvt.py build/desktop128/desktop-seq.cvt $@ $(foreach c,core40 core80,build/desktop128/$(c) $(foreach n,1 2 3 4 5 6 7 8 9 10,build/desktop128/$(c).$(n)))

# The C128's drive E: gush, Settings and the desktop for both screens.
build/sysdrive128.dnp: $(SYSFILES) build/tools/splash80.cvt build/desktop128/desktop.cvt build/gush128/gush.cvt build/settings128/settings.cvt src/sysdrive.toml src/inc/sysdrive.inc tools/mkappsdnp.py tools/dev/sysreloc.py
	sed -e 's|sysdrive-plain|sysdrive128-plain|; s|"../build/gush"|"../build/gush128"|; s|"../build/desktop"|"../build/desktop128"|; s|"../build/settings"|"../build/settings128"|; s|"tools:splash.cvt",|"tools:splash.cvt", "tools:splash80.cvt",|' src/sysdrive.toml > build/sysdrive128.toml
	$(PYTHON) tools/mkappsdnp.py build/sysdrive128.toml
	$(PYTHON) tools/dev/sysreloc.py build/sysdrive128-plain.dnp $@ $(SYSDRV_TRACK) $(SYSDRV_TRACKS)

# --- System -----------------------------------------------------------

GEN      = build/gen
KOBJ     = build/kernal
# The machine a source is assembled for (src/inc/machine.inc): the C64's
# kernal, drivers and boot ROM; the C128's boot ROM, and `make port128`.
FOR64    = -D MACHINE=64
FOR128   = -D MACHINE=128
K128     = build/k128
# BYPASS=0 builds without the serial-number-per-application module
# (src/kernal/bypass.s, docs/design/DESIGN.md "Serial number").
BYPASS  ?= 1
ifeq ($(BYPASS),1)
KSRCS    = $(wildcard src/kernal/*.s)
KDEFS    = -D BYPASS=1
else
KSRCS    = $(filter-out src/kernal/bypass.s,$(wildcard src/kernal/*.s))
KDEFS    =
endif
# NMISTOP=1: RESTORE stops GeoUltra128 for good, to find a hang (irq.s,
# tools/dev/hangread.py). Never for a release; build it in a tree of its own.
ifeq ($(NMISTOP),1)
KDEFS   += -D NMISTOP=1
endif
DRVSRCS  = $(wildcard src/drivers/*.s)
INPSRCS  = src/input/mouse1351.s
INCS     = $(wildcard src/inc/*.inc src/kernal/*.inc)
KOBJS    = $(patsubst src/kernal/%.s,$(KOBJ)/%.o,$(KSRCS)) \
           $(patsubst src/drivers/%.s,$(KOBJ)/%.o,$(DRVSRCS)) \
           $(KOBJ)/mouse1351.o $(KOBJ)/jumptab.o $(KOBJ)/sysfont.o $(KOBJ)/sysicons.o
VICEOPTS = -default +sound -cartcrt build/geoultra64.crt -reu -reusize 16384 \
           -mouse -controlport1device 3

$(GEN)/jumptab.s: src/kernal/jumptab.txt tools/dev/genjumptab.py $(KSRCS) $(INPSRCS)
	@mkdir -p $(GEN)
	$(PYTHON) tools/dev/genjumptab.py $< $@ $(KSRCS) $(INPSRCS)

# The version: vMAJOR.MINOR.PATCH-YYYYMMDD-HHMM (as UBoot64-v2), the
# time stamp the build's. The kernal's info block holds the numbers
# (src/kernal/info.s, $C0E2 and $C0F5), GeoUltra info shows them; the
# clock also starts at the build date (VICE; on the Ultimate the cold
# start then reads its real-time clock).
VERSION_MAJOR = 0
VERSION_MINOR = 9
VERSION_PATCH = 7
VERDEFS = -D VERSION_MAJOR=$(VERSION_MAJOR) -D VERSION_MINOR=$(VERSION_MINOR) -D VERSION_PATCH=$(VERSION_PATCH)
#
# SOURCE_DATE_EPOCH=<seconds> fixes every date in the build (this stamp,
# BUILD_ID below, the dates of the GEOS files: tools/dev/geosapp.py), so
# two builds can be compared byte for byte after a `make clean`:
#   make SOURCE_DATE_EPOCH=1798023600
SOURCE_DATE_EPOCH ?=
ifneq ($(SOURCE_DATE_EPOCH),)
export SOURCE_DATE_EPOCH
STAMP_FROM    = -d @$(SOURCE_DATE_EPOCH)
endif
BUILD_STAMP  := $(shell date $(STAMP_FROM) "+%y %m %d %H %M")
# The years of the development, for the copyright line (splash, info box):
# 2026, from the next year on 2026-2027 ...
YEARS        ?= $(shell y=$$(date $(STAMP_FROM) +%Y); if [ $$y -gt 2026 ]; then echo 2026-$$y; else echo 2026; fi)
export YEARS
BUILDDATE    := $(shell echo $(BUILD_STAMP) | awk '{printf "-D BUILD_YEAR=%d -D BUILD_MONTH=%d -D BUILD_DAY=%d -D BUILD_HOUR=%d -D BUILD_MINUTE=%d", $$1, $$2, $$3, $$4, $$5}') \
                -D VERSION_MAJOR=$(VERSION_MAJOR) -D VERSION_MINOR=$(VERSION_MINOR) \
                -D VERSION_PATCH=$(VERSION_PATCH)

# The time stamp follows every change of the kernal or the system drive.
$(KOBJ)/info.o: $(KSRCS) $(DRVSRCS) build/sysdrive.dnp

# Rebuild the kernal objects when BYPASS changes.
$(KOBJ)/.bypass: FORCE
	@mkdir -p $(KOBJ)
	@echo $(BYPASS) | cmp -s - $@ || echo $(BYPASS) > $@

FORCE:

# The hibernation file carries the kernal's build ID: these two objects are
# rebuilt with every kernal change (src/kernal/hibernate.s).
BUILD_ID := $(shell expr $$(date $(STAMP_FROM) +%s) % 65536)
$(KOBJ)/hibernate.o $(KOBJ)/hibresume.o: $(KSRCS) $(DRVSRCS)

$(KOBJ)/%.o: src/kernal/%.s $(INCS) $(KOBJ)/.bypass build/gen/texts.inc
	@mkdir -p $(KOBJ)
	$(CA65) -g -I src/inc -I build/gen $(BUILDDATE) $(KDEFS) $(FOR64) -D BUILD_ID=$(BUILD_ID) -o $@ $<

# The mouse pointer's designs (own drawings, text art in the tool), for
# module 86 (src/kernal/pointer.s).
$(GEN)/pointers.inc $(GEN)/pointers80.inc &: tools/dev/mkpointers.py tools/companion/designs.py
	@mkdir -p $(GEN)
	$(PYTHON) tools/dev/mkpointers.py $(GEN)/pointers.inc $(GEN)/pointers80.inc

$(KOBJ)/pointer.o: src/kernal/pointer.s $(GEN)/pointers.inc $(INCS) $(KOBJ)/.bypass
	@mkdir -p $(KOBJ)
	$(CA65) -I src/inc -I $(GEN) -o $@ $<

# The input drivers as modules of the kernal (src/kernal/input.s): each linked at its place.
INPUTS   = mouse1351 joystick neos
INPUT64  = $(patsubst %,build/input64/%.bin,$(INPUTS))
INPUT128 = $(patsubst %,build/input128/%.bin,$(INPUTS))
$(INPUT64): build/input64/%.bin: src/input/%.s src/input/driver.cfg $(INCS)
	@mkdir -p build/input64
	$(CA65) -I src/inc $(FOR64) -o build/input64/$*.o $<
	$(LD65) -C src/input/driver.cfg -o $@ build/input64/$*.o
$(INPUT128): build/input128/%.bin: src/input/%.s src/input/driver128.cfg $(INCS)
	@mkdir -p build/input128
	$(CA65) -W0 -I src/inc $(FOR128) -o build/input128/$*.o $<
	$(LD65) -C src/input/driver128.cfg -o $@ build/input128/$*.o

$(KOBJ)/input.o: src/kernal/input.s $(INPUT64) $(INCS)
	@mkdir -p $(KOBJ)
	$(CA65) -g -I src/inc --bin-include-dir build/input64 $(FOR64) -o $@ $<
$(K128)/input.o: $(INPUT128)

$(KOBJ)/%.o: src/drivers/%.s $(INCS)
	@mkdir -p $(KOBJ)
	$(CA65) -I src/inc $(FOR64) -o $@ $<

$(KOBJ)/mouse1351.o: src/input/mouse1351.s $(INCS)
	@mkdir -p $(KOBJ)
	$(CA65) -I src/inc $(FOR64) -o $@ $<

# (872: FONT_ROOM, tools/fonts/letters.py)
$(GEN)/sysfont.s: tools/fonts/system9.py tools/fonts/system9de.py tools/mkfont.py Makefile
	@mkdir -p $(GEN)
	$(PYTHON) tools/mkfont.py $< $@ SystemFont --room=872 tools/fonts/system9de.py

# The German system font (#32): modules 141-142 (src/kernal/localefont.s).
$(GEN)/sysfont_de.bin: tools/fonts/system9de.py tools/fonts/system9.py tools/mkfont.py
	@mkdir -p $(GEN)
	$(PYTHON) tools/mkfont.py $< $@

$(KOBJ)/localefont.o: src/kernal/localefont.s $(GEN)/sysfont_de.bin
	@mkdir -p $(KOBJ)
	$(CA65) --bin-include-dir $(GEN) -o $@ $<

$(GEN)/sysicons.s: tools/dev/mkicons.py tools/fonts/system9.py
	@mkdir -p $(GEN)
	$(PYTHON) tools/dev/mkicons.py $@

$(KOBJ)/sysicons.o: $(GEN)/sysicons.s
	@mkdir -p $(KOBJ)
	$(CA65) -o $@ $<

$(KOBJ)/sysfont.o: $(GEN)/sysfont.s
	@mkdir -p $(KOBJ)
	$(CA65) -o $@ $<

$(KOBJ)/jumptab.o: $(GEN)/jumptab.s
	@mkdir -p $(KOBJ)
	$(CA65) -o $@ $<

build/kernal64.bin build/reudrv64.bin build/init64.bin build/overlays64.bin build/kbf64.bin &: $(KOBJS) \
		src/kernal/kernal64.cfg
	$(LD65) -C src/kernal/kernal64.cfg -m build/kernal64.map -Ln build/kernal64.lbl \
		-o $@ $(KOBJS)

# The overlay modules ($1F0 bytes each from the linker) spread to a stride
# of $200 in the REU, so OvlLoad computes a module's address (overlay.s).
build/overlays64s.bin: build/overlays64.bin
	$(PYTHON) -c "import sys; d=open(sys.argv[1],'rb').read(); n=len(d)//0x1F0; assert len(d)==n*0x1F0; open(sys.argv[2],'wb').write(b''.join(d[i*0x1F0:(i+1)*0x1F0]+bytes(0x10) for i in range(n)))" $< $@

SPLASH   = $(GEN)/splash.bin $(GEN)/splash_col.bin $(GEN)/splash_msg.bin $(GEN)/splash.inc

$(SPLASH) &: tools/dev/splash/mksplash.py tools/dev/splash/idi8b-logo.png tools/fonts/system9.py build/kernal64.bin build/gen/years.inc
	@mkdir -p $(GEN)
	GU_KERNAL=build/kernal64.bin $(PYTHON) tools/dev/splash/mksplash.py --boot $(SPLASH)

# The splash comes first: the boot ROM copies it with the CPU (--cpu 2).
$(GEN)/image.bin $(GEN)/image.inc &: build/kernal64.bin build/reudrv64.bin build/init64.bin build/kbf64.bin \
		build/overlays64s.bin build/sysdrive.dnp \
		$(GEN)/texts_en.bin $(GEN)/texts_de.bin $(K128)/fonts128.bin \
		$(SPLASH) tools/dev/mkimage.py
	@mkdir -p $(GEN)
	$(PYTHON) tools/dev/mkimage.py --cpu 2 $(GEN)/image.bin $(GEN)/image.inc build/overlays64s.bin@REU \
		$(GEN)/splash.bin@A000 $(GEN)/splash_col.bin@8C00 build/kbf64.bin@BF40 build/kernal64.bin@C000@END \
		build/reudrv64.bin@9000 build/init64.bin@4E80 build/sysdrive.dnp@BANK4 \
		$(GEN)/texts_en.bin@BANKC $(GEN)/texts_de.bin@BANKD $(K128)/fonts128.bin@BANKE

build/boot.o: src/boot/boot.s $(GEN)/image.inc $(SPLASH) $(INCS)
	$(CA65) -I src/inc -I $(GEN) --bin-include-dir $(GEN) $(FOR64) -o $@ $<

build/boot.bin: build/boot.o src/boot/boot.cfg
	$(LD65) -C src/boot/boot.cfg -o $@ $<

build/geoultra64.crt: build/boot.bin $(GEN)/image.bin tools/dev/mkcrt.py tools/dev/mkimage.py
	$(PYTHON) tools/dev/mkcrt.py --leave-empty $@ "GEOULTRA" build/boot.bin $(GEN)/image.bin

# --- C128 (docs/design/C128.md) ----------------------------------------
# The groundwork: the Ultimate's C128 cartridge with a test screen (what
# the start-up found). Bank 0 is the program; the banks of PATTERN128
# (probe128.s, bankList) carry a pattern, for the check of the ROM bank
# register: build/test128.crt. build/boot128.bin alone is a plain 32 KB external function
# ROM, which VICE's x128 runs (-cartfrom).
PATTERN128 = 1,2,4,8,16,31
BOOT128OBJS = build/boot128.o build/probe128.o

$(BOOT128OBJS): build/%.o: src/boot/%.s src/boot/screens128.inc src/inc/machine.inc src/inc/hw.inc src/inc/hw128.inc src/inc/uci.inc Makefile
	@mkdir -p build
	$(CA65) -g -I src/inc $(BUILDDATE) $(FOR128) -o $@ $<

build/boot128.bin: $(BOOT128OBJS) src/boot/boot128.cfg
	$(LD65) -C src/boot/boot128.cfg -m build/boot128.map -Ln build/boot128.lbl -o $@ $(BOOT128OBJS)

# The decided memory map tried out (tests/smoke/switch128.s): a function ROM
# for x128 only, with the cartridge's own start-up.
build/switch128.o: tests/smoke/switch128.s src/inc/machine.inc src/inc/hw.inc src/inc/hw128.inc Makefile
	@mkdir -p build
	$(CA65) -g -I src/inc $(FOR128) -o $@ $<

# What damages RAM at 2 MHz on a real C128? (tests/smoke/speed128.s)
build/speed128.o: tests/smoke/speed128.s src/inc/machine.inc src/inc/hw.inc src/inc/hw128.inc Makefile
	@mkdir -p build
	$(CA65) -g -I src/inc $(FOR128) -o $@ $<
build/speed128.bin: build/boot128.o build/speed128.o src/boot/boot128.cfg
	$(LD65) -C src/boot/boot128.cfg -m build/speed128.map -Ln build/speed128.lbl -o $@ build/boot128.o build/speed128.o
build/speed128.crt: build/speed128.bin tools/dev/mkcrt.py
	$(PYTHON) tools/dev/mkcrt.py --c128 $@ "SPEED128" $<

build/switch128.bin: build/boot128.o build/switch128.o src/boot/boot128.cfg
	$(LD65) -C src/boot/boot128.cfg -m build/switch128.map -Ln build/switch128.lbl -o $@ build/boot128.o build/switch128.o

# The 80-column drawing (src/vdc/, interface src/inc/vdc.inc) with its test
# ROM for x128, and `make test-vdc`: its cases against a Python model and
# against GEOS 128 2.0 (your own disk, as conformance128; without one only
# the model). VDC_PORT: the first of the 4 monitor ports.
VDCOBJS = $(patsubst src/vdc/%.s,build/vdc/%.o,$(sort $(wildcard src/vdc/*.s)))
VDCINCS = src/inc/vdc.inc src/inc/geos.inc src/inc/machine.inc src/inc/hw.inc src/inc/hw128.inc
$(VDCOBJS): build/vdc/%.o: src/vdc/%.s $(VDCINCS) Makefile
	@mkdir -p build/vdc
	$(CA65) -g -I src/inc $(FOR128) -o $@ $<

build/vdc/vdctest.o: tests/vdc/vdctest.s $(VDCINCS) Makefile
	@mkdir -p build/vdc
	$(CA65) -g -I src/inc $(FOR128) -o $@ $<

build/vdc/vdctest.bin: build/boot128.o build/vdc/vdctest.o $(VDCOBJS) tests/vdc/vdctest.cfg
	$(LD65) -C tests/vdc/vdctest.cfg -m build/vdc/vdctest.map -Ln build/vdc/vdctest.lbl -o $@ \
		build/boot128.o build/vdc/vdctest.o $(VDCOBJS)

test-vdc: build/vdc/vdctest.bin
	$(PYTHON) tests/vdc/vdc.py

build/test128.crt: build/boot128.bin tools/dev/mkcrt.py
	$(PYTHON) tools/dev/mkcrt.py --c128 $@ "GEOULTRA128 TEST" $< --pattern-at $(PATTERN128)

# The kernal's sources assembled for the C128 (not linked: the port itself
# comes after 1.0), so that MACHINE = 128 keeps assembling, and the list of
# the places still to do, their PORT128 marks: build/port128/list.txt.
PORT128SRCS = $(KSRCS) $(DRVSRCS) $(INPSRCS)
port128: $(INPUT128) $(GEN)/pointers.inc $(GEN)/texts.inc $(GEN)/sysfont_de.bin $(K128)/fonts128.inc
	@mkdir -p build/port128
	@$(PYTHON) tools/dev/genjumptab.py --c128 src/kernal/jumptab.txt,src/kernal/jumptab128.txt build/port128/jumptab.s $(KSRCS) $(INPSRCS)
	@(for f in $(PORT128SRCS) build/port128/jumptab.s; do \
		$(CA65) -g -I src/inc -I $(GEN) -I $(K128) --bin-include-dir $(GEN) --bin-include-dir build/input128 $(BUILDDATE) $(KDEFS) \
			$(FOR128) -D BUILD_ID=$(BUILD_ID) -o build/port128/$$(basename $$f .s).o $$f || exit 1; \
	done) 2> build/port128/ca65.txt || { cat build/port128/ca65.txt; exit 1; }
	@sed -n 's/^\([^ ]*\): Warning: .*port: /\1 /p' build/port128/ca65.txt > build/port128/list.txt
	@cat build/port128/list.txt
	@echo "assembled for the C128: $(words $(PORT128SRCS)) sources, $$(wc -l < build/port128/list.txt) places to port"

# The C128's kernal (docs/design/C128.md, "The kernal's gates"): linked with
# kernal128.cfg and what it shares with the C64's; build/system128.reu is an
# REU image with the system in it, build/load128.bin the function ROM that
# starts it from there (x128 has not the Ultimate's cartridge).
K128OBJS = $(patsubst %.s,$(K128)/%.o,$(notdir $(PORT128SRCS))) $(K128)/jumptab.o $(K128)/sysfont.o $(K128)/sysicons.o \
           $(patsubst %,build/vdc/%.o,bitmap draw sprites vdc)
$(K128)/jumptab.s: src/kernal/jumptab.txt src/kernal/jumptab128.txt tools/dev/genjumptab.py $(KSRCS) $(INPSRCS)
	@mkdir -p $(K128)
	$(PYTHON) tools/dev/genjumptab.py --c128 src/kernal/jumptab.txt,src/kernal/jumptab128.txt $@ $(KSRCS) $(INPSRCS)
$(K128)/jumptab.o: $(K128)/jumptab.s
	$(CA65) -g -o $@ $<
# The fonts of both screens (font128.s), room for the largest at SystemFont;
# the dialogue buttons in RAM block 0, where the drawing is in 80 columns.
$(K128)/fonts128.bin $(K128)/fonts128.inc &: tools/dev/mkfonts128.py tools/mkfont.py $(wildcard tools/fonts/system9*.py) tools/fonts/letters.py
	@mkdir -p $(K128)
	$(PYTHON) tools/dev/mkfonts128.py $(K128)/fonts128.bin $(K128)/fonts128.inc
$(K128)/sysfont.o: tools/fonts/system9.py tools/mkfont.py $(K128)/fonts128.inc
	$(PYTHON) tools/mkfont.py $< $(K128)/sysfont.s SystemFont --room=$$(sed -n 's/^FONT128_ROOM = //p' $(K128)/fonts128.inc)
	$(CA65) -o $@ $(K128)/sysfont.s
$(K128)/sysicons.o: $(GEN)/sysicons.s
	sed 's/"RODATA"/"B0CODE"/' $< > $(K128)/sysicons.s
	$(CA65) -o $@ $(K128)/sysicons.s
$(K128)/font128.o: $(K128)/fonts128.inc
vpath %.s src/kernal src/drivers src/input
$(filter-out $(addprefix $(K128)/,jumptab.o sysfont.o sysicons.o),$(filter $(K128)/%,$(K128OBJS))): $(K128)/%.o: %.s $(INCS) $(GEN)/pointers.inc $(GEN)/texts.inc $(GEN)/sysfont_de.bin $(KOBJ)/.bypass Makefile
	@mkdir -p $(K128)
	$(CA65) -g -W0 -I src/inc -I $(GEN) -I $(K128) --bin-include-dir $(GEN) --bin-include-dir build/input128 $(BUILDDATE) $(KDEFS) $(FOR128) -D BUILD_ID=$(BUILD_ID) -o $@ $<
# (the build ID and the build's date: new with every kernal change, as the C64's)
$(K128)/hibernate.o $(K128)/hibresume.o $(K128)/info.o: $(PORT128SRCS) $(wildcard src/vdc/*.s) src/inc/vdc.inc
$(K128)/kernal128.cfg: src/kernal/kernal64.cfg src/kernal/kernal128.cfg tools/dev/mkcfg128.py
	@mkdir -p $(K128)
	$(PYTHON) tools/dev/mkcfg128.py src/kernal/kernal64.cfg src/kernal/kernal128.cfg $@
K128BINS = $(patsubst %,build/%128.bin,reudrv init kbf overlays) $(patsubst %,build/kernal128%.bin,lo hi ff b0 b0l low)
$(K128BINS) &: $(K128OBJS) $(K128)/kernal128.cfg tools/dev/chkblock0.py
	$(PYTHON) tools/dev/chkblock0.py $(PORT128SRCS)
	$(LD65) -C $(K128)/kernal128.cfg -m build/kernal128.map -Ln build/kernal128.lbl $(K128OBJS)
build/overlays128s.bin: build/overlays128.bin
	$(PYTHON) -c "import sys; d=open(sys.argv[1],'rb').read(); n=len(d)//0x1F0; assert len(d)==n*0x1F0; open(sys.argv[2],'wb').write(b''.join(d[i*0x1F0:(i+1)*0x1F0]+bytes(0x10) for i in range(n)))" $< $@
$(K128)/image128.bin $(K128)/image128.inc &: $(K128BINS) build/overlays128s.bin build/sysdrive128.dnp $(GEN)/texts128_en.bin $(GEN)/texts128_de.bin $(K128)/fonts128.bin $(K128)/splash40.bin tools/dev/mkimage.py
	$(PYTHON) tools/dev/mkimage.py $(K128)/image128.bin $(K128)/image128.inc build/overlays128s.bin@REU \
		build/kernal128lo.bin@C000 build/kernal128hi.bin@E000@END \
		build/reudrv128.bin@9000 build/kbf128.bin@BF80 build/init128.bin@4E80 build/kernal128ff.bin@FF05 build/kernal128b0l.bin@C100 build/kernal128b0.bin@E000 \
		build/sysdrive128.dnp@BANK4 $(GEN)/texts128_en.bin@BANKC $(GEN)/texts128_de.bin@BANKD $(K128)/fonts128.bin@BANKE \
		$(K128)/splash40.bin@A000 $(K128)/splash40_col.bin@8C00 build/kernal128low.bin@0200
# The start picture for the C128's 40 columns: the C64's (load128.s loads it).
$(K128)/splash40.bin $(K128)/splash40_col.bin &: tools/dev/splash/mksplash.py tools/dev/splash/idi8b-logo.png \
		tools/fonts/system9.py build/kernal128lo.bin build/gen/years.inc
	GU_KERNAL=build/kernal128lo.bin $(PYTHON) tools/dev/splash/mksplash.py $(K128)/splash40.bin $(K128)/splash40_col.bin \
		$(K128)/splash40.png "Starting GeoUltra ..."
$(K128)/load128.o: src/boot/load128.s $(K128)/image128.inc $(INCS)
	$(CA65) -g -I src/inc -I $(K128) $(FOR128) -o $@ $<
build/load128.bin: build/boot128.o $(K128)/load128.o src/boot/boot128.cfg
	$(LD65) -C src/boot/boot128.cfg -m build/load128.map -Ln build/load128.lbl -o $@ build/boot128.o $(K128)/load128.o
# The cartridge: the same start-up, and the loader that copies the image from
# ROM banks 1 and up into the REU first.
SPLASH128 = $(K128)/splash128.bin $(K128)/splash128.inc $(K128)/splash128.raw
$(SPLASH128) &: tools/dev/splash/mksplash128.py tools/dev/splash/mksplash.py tools/dev/splash/idi8b-logo.png \
		tools/fonts/system9.py tools/fonts/system9w.py build/kernal128lo.bin build/gen/years.inc
	GU_KERNAL=build/kernal128lo.bin $(PYTHON) tools/dev/splash/mksplash128.py $(SPLASH128) build/k128/splash
$(K128)/loadrom128.o: src/boot/load128.s src/boot/screens128.inc $(K128)/image128.inc $(SPLASH128) $(INCS)
	$(CA65) -g -I src/inc -I $(K128) $(FOR128) --bin-include-dir $(K128) -D LOAD_ROM=1 -o $@ $<
build/loadrom128.bin: build/boot128.o $(K128)/loadrom128.o src/boot/boot128.cfg
	$(LD65) -C src/boot/boot128.cfg -m build/loadrom128.map -Ln build/loadrom128.lbl -o $@ build/boot128.o $(K128)/loadrom128.o
build/geoultra128.crt: build/loadrom128.bin $(K128)/image128.bin tools/dev/mkcrt.py tools/dev/mkimage.py
	$(PYTHON) tools/dev/mkcrt.py --c128 $@ "GEOULTRA128" $< --image $(K128)/image128.bin
build/system128.reu: $(K128)/image128.bin
	$(PYTHON) -c "import sys; d=open(sys.argv[1],'rb').read(); f=open(sys.argv[2],'wb'); f.truncate(1<<24); f.seek(0x20000); f.write(d)" $< $@
system128: build/load128.bin build/system128.reu
.PHONY: system128

vice128: build/boot128.bin
	$(X128) -default +sound -cartfrom $< -reu -reusize 16384

# The same unattended: both screens, 40 and 80 columns, with and without
# an REU (tests/smoke/c128.py), and the .crt's layout; then the memory map
# (switch128.s).
# The C128's desktop for 80 columns and its printing, in x128 (no GEOS disk
# needed; build/samples/geoultra-samples*.d81 from "make samples" first).
# The file engine's U64 tests on an emulated Ultimate (tests/uci/standin.py:
# VICE with a UCI, VICE_UCI_BIN), for GeoUltra and for GeoUltra128 in 40 and
# 80 columns; GeoUltra128's hibernation. Best with make regression
# SUITES=test-uci: one after the other they take half an hour.
test-uci: build/geoultra64.crt build/NETWORK.DNP system128 packs
	$(PYTHON) tests/uci/devices.py
	$(PYTHON) tests/uci/devices128.py 40
	$(PYTHON) tests/uci/devices128.py 80
	$(PYTHON) tests/uci/devices128.py 80 many
	$(PYTHON) tests/uci/system128.py 40
	$(PYTHON) tests/uci/system128.py 80
	$(PYTHON) tests/uci/system128.py 40 de
	$(PYTHON) tests/uci/homes.py 64
	$(PYTHON) tests/uci/homes.py 128
	$(PYTHON) tests/uci/homes.py ask
	$(PYTHON) tests/uci/homes.py settings
	$(PYTHON) tests/uci/startscreen.py 40 80
	$(PYTHON) tests/uci/startscreen.py 80 40
	$(PYTHON) tests/uci/startscreen.py 40 click
	$(PYTHON) tests/uci/startscreen.py 40 safe
	$(PYTHON) tests/uci/startscreen.py 80 hold
	$(PYTHON) tests/uci/startscreen.py 80 bad
	$(PYTHON) tests/uci/startscreen.py 80 both
	$(PYTHON) tests/uci/startscreen.py 80 empty
	$(PYTHON) tests/uci/gushdevices.py
	$(PYTHON) tests/uci/programs.py 64
	$(PYTHON) tests/uci/programs.py 40
	$(PYTHON) tests/uci/programs.py 80
	$(PYTHON) tests/uci/programs.py 64 none
	$(PYTHON) tests/uci/programs.py 80 two
	$(PYTHON) tests/uci/drivee.py 64
	$(PYTHON) tests/uci/drivee.py 80
	$(PYTHON) tests/uci/approot.py 64
	$(PYTHON) tests/uci/approot.py 40
	$(PYTHON) tests/uci/approot.py 80 two
	$(PYTHON) tests/uci/folding.py 64
	$(PYTHON) tests/uci/folding.py 40
	$(PYTHON) tests/uci/folding.py 80
	$(PYTHON) tests/uci/pdftext.py
	$(PYTHON) tests/uci/pdftext.py de
	$(PYTHON) tests/uci/pdftext.py long
	$(PYTHON) tests/uci/pdftext.py 128
	$(PYTHON) tests/uci/basic128.py
	$(PYTHON) tests/uci/basicapp128.py
	$(PYTHON) tests/uci/photodrv128.py
	$(PYTHON) tests/uci/standin.py engine-e3 tests/engine/e3u64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-e4 tests/engine/e4u64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-long tests/engine/longu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-size tests/engine/sizeu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-img tests/engine/imgu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-mnt tests/engine/mntu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-keep tests/engine/keepu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-imgcopy tests/engine/imgcopyu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-resizemove tests/engine/resizemoveu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-hidden tests/engine/hiddenu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py engine-auto tests/engine/autou64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-e3--40 tests/engine/e3u64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-e4--40 tests/engine/e4u64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-long--40 tests/engine/longu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-size--40 tests/engine/sizeu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-img--40 tests/engine/imgu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-mnt--40 tests/engine/mntu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-keep--40 tests/engine/keepu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-imgcopy--40 tests/engine/imgcopyu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-resizemove--40 tests/engine/resizemoveu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-hidden--40 tests/engine/hiddenu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 engine-auto--40 tests/engine/autou64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-e3--80 tests/engine/e3u64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-e4--80 tests/engine/e4u64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-long--80 tests/engine/longu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-size--80 tests/engine/sizeu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-img--80 tests/engine/imgu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-mnt--80 tests/engine/mntu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-keep--80 tests/engine/keepu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-imgcopy--80 tests/engine/imgcopyu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-resizemove--80 tests/engine/resizemoveu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-hidden--80 tests/engine/hiddenu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 engine-auto--80 tests/engine/autou64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --real engine-home tests/engine/homeu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --real hibtask tests/desktop/hibtasku64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py hibmove tests/desktop/hibmoveu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --40 hibmove--40 tests/desktop/hibmoveu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/standin.py --80 hibmove--80 tests/desktop/hibmoveu64.py build/geoultra64.crt
	$(PYTHON) tests/uci/serial128.py GEOS128.D64
	$(PYTHON) tests/uci/serial128.py GEOS64.D64
	$(PYTHON) tests/uci/drvlist128.py 40
	$(PYTHON) tests/uci/drvlist128.py 80
	$(PYTHON) tests/uci/save128.py save
	$(PYTHON) tests/uci/save128.py up
	$(PYTHON) tests/uci/save128.py down
	$(PYTHON) tests/uci/example.py 40 A
	$(PYTHON) tests/uci/example.py 40 B
	$(PYTHON) tests/uci/example.py 80 A
	$(PYTHON) tests/uci/example.py 80 B
	$(PYTHON) tests/uci/openfile.py 40
	$(PYTHON) tests/uci/openfile.py 80
	$(PYTHON) tests/uci/langpack.py 64 nl
	$(PYTHON) tests/uci/langpack.py 64 capitals
	$(PYTHON) tests/uci/langpack.py 64 missing
	$(PYTHON) tests/uci/langpack.py 64 damaged
	$(PYTHON) tests/uci/langpack.py 64 cut
	$(PYTHON) tests/uci/langpack.py 64 part
	$(PYTHON) tests/uci/langpack.py 64 layout
	$(PYTHON) tests/uci/langpack.py 64 de
	$(PYTHON) tests/uci/langpack.py 64 folder
	$(PYTHON) tests/uci/langpack.py 64 long
	$(PYTHON) tests/uci/langpack.py 40 nl
	$(PYTHON) tests/uci/langpack.py 80 nl
	$(PYTHON) tests/uci/langpack.py 80 missing
	$(PYTHON) tests/uci/langlist.py
	$(PYTHON) tests/uci/example64.py A
	$(PYTHON) tests/uci/example64.py B
	$(PYTHON) tests/uci/wheelshib.py geopublish
	$(PYTHON) tests/uci/wheelshib.py postprint
	$(PYTHON) tests/uci/cvtread.py
	$(PYTHON) tests/uci/vdcregs128.py
	$(PYTHON) tests/uci/redraw.py 80
	$(PYTHON) tests/uci/redraw.py 40
	$(PYTHON) tests/uci/start.py 64
	$(PYTHON) tests/uci/start.py 40
	$(PYTHON) tests/uci/start.py 80
	$(PYTHON) tests/uci/view.py 40
	$(PYTHON) tests/uci/view.py 80
	$(PYTHON) tests/uci/h1.py 40
	$(PYTHON) tests/uci/h1.py 80
	$(PYTHON) tests/uci/h1.py 40 --ntsc
	$(PYTHON) tests/uci/h1.py 80 --ntsc
	$(PYTHON) tests/uci/ntsc128.py 40 64
	$(PYTHON) tests/uci/ntsc128.py 80 16
	$(PYTHON) tests/uci/ntsc128.py 80 64 2
	$(PYTHON) tests/uci/hibmode.py 40 now
	$(PYTHON) tests/uci/hibmode.py 40 idle
	$(PYTHON) tests/uci/hibmode.py 80 now
	$(PYTHON) tests/uci/hibmode.py 80 idle
	$(PYTHON) tests/uci/drives128.py en "Office 128/GeoWrite 128" 21
	$(PYTHON) tests/uci/drives128.py en "Office 128/GeoSpell 128" 23
	$(PYTHON) tests/uci/drives128.py en "Office 128/GeoCalc 128" 23
	$(PYTHON) tests/uci/drives128.py en "Office 128/GeoFile 128" 23
	$(PYTHON) tests/uci/drives128.py en "Office 128/GeoMerge" 23
	$(PYTHON) tests/uci/drives128.py en "Graphics 128/GeoPaint 128" 255
	$(PYTHON) tests/uci/drives128.py en64 "GEOS 64/GEOPUBLISH" 23
	$(PYTHON) tests/uci/drives128.py en64 "GEOS 64/GEOPUBLISH" 23 create
	$(PYTHON) tests/uci/drives128.py de "Buero 128/GEOPUBLISH" 23
	$(PYTHON) tests/uci/drives128.py de "Buero 128/GEOPUBLISH" 23 create
	$(PYTHON) tests/uci/drives128.py de "Grafik 128/GEOPAINT" 255
	$(PYTHON) tests/uci/drives128.py de "Schreiben 128/GEOWRITE 128" 21
	$(PYTHON) tests/uci/side128.py
	$(PYTHON) tests/uci/gwwheel128.py
	$(PYTHON) tests/uci/namebox.py 40
	$(PYTHON) tests/uci/namebox.py 80
	$(PYTHON) tests/uci/namebox.py 40 empty
	$(PYTHON) tests/uci/ps128.py 80 real
	$(PYTHON) tests/uci/ps128.py 80 c64
	$(PYTHON) tests/uci/ps128.py 40 real

# The input drivers: the call, the key at the start, tasks; the desktop's
# box (C= I). VICE with the emulated Ultimate, C64 and C128.
test-inputdrv: all system128
	$(PYTHON) tests/uci/inputdrv.py ini1 40
	$(PYTHON) tests/uci/inputdrv.py ini1 80
	$(PYTHON) tests/uci/inputdrv.py ini2 40
	$(PYTHON) tests/uci/inputdrv.py ini3 40
	$(PYTHON) tests/uci/inputdrv.py tasks 40
	$(PYTHON) tests/uci/inputdrv.py tasks 80
	$(PYTHON) tests/uci/inputbox.py 64
	$(PYTHON) tests/uci/inputbox.py 40
	$(PYTHON) tests/uci/inputbox.py 80

test-desktop80: system128
	$(PYTHON) tests/kernal/keys128.py
	$(PYTHON) tests/uci/keypointer128.py 40
	$(PYTHON) tests/uci/keypointer128.py 80
	$(PYTHON) tests/kernal/inline128.py 80
	$(PYTHON) tests/kernal/inline128.py 40
	$(PYTHON) tests/kernal/kcall128.py 40
	$(PYTHON) tests/kernal/kcall128.py 80
	$(PYTHON) tests/desktop80/w1.py
	$(PYTHON) tests/desktop80/n1.py
	$(PYTHON) tests/desktop80/c1.py
	$(PYTHON) tests/desktop80/g1.py
	$(PYTHON) tests/desktop80/w2.py wide
	$(PYTHON) tests/desktop80/w2.py panel
	$(PYTHON) tests/desktop80/w2.py panes
	$(PYTHON) tests/desktop80/t1.py 40 switch
	$(PYTHON) tests/desktop80/t1.py 40 close
	$(PYTHON) tests/desktop80/t1.py 80 switch
	$(PYTHON) tests/desktop80/t1.py 80 close
	$(PYTHON) tests/desktop80/h1.py 40
	$(PYTHON) tests/desktop80/h1.py 80
	$(PYTHON) tests/desktop80/r1.py 40
	$(PYTHON) tests/desktop80/r1.py 80
	$(PYTHON) tests/desktop80/p1.py 40
	$(PYTHON) tests/desktop80/p1.py 80
	$(PYTHON) tests/desktop80/w3.py 40
	$(PYTHON) tests/desktop80/w3.py 80
	$(PYTHON) tests/desktop80/i1.py
	$(PYTHON) tests/desktop80/a1.py 64
	$(PYTHON) tests/desktop80/a1.py 16
	$(PYTHON) tests/desktop80/b1.py 80
	$(PYTHON) tests/drives/tobasic128.py 80
	$(PYTHON) tests/drives/tobasic128.py 40
	$(PYTHON) tests/desktop80/b1.py 40
	$(PYTHON) tests/desktop80/b2.py 40
	$(PYTHON) tests/desktop80/b2.py 80
	$(PYTHON) tests/desktop80/s1.py
	$(PYTHON) tests/desktop80/gush40.py
	$(PYTHON) tests/desktop80/gufolder.py 40
	$(PYTHON) tests/desktop80/gufolder.py 80
	$(PYTHON) tests/desktop80/s4.py 40
	$(PYTHON) tests/desktop80/s4.py 80
	$(PYTHON) tests/desktop80/s2.py
	$(PYTHON) tests/desktop80/both.py 40
	$(PYTHON) tests/desktop80/both.py 80
	$(PYTHON) tests/desktop80/s3.py
	$(PYTHON) tests/desktop80/t2.py
	$(PYTHON) tests/print/ep128.py 80 epson
	$(PYTHON) tests/print/ep128.py 40 epson
	$(PYTHON) tests/print/ep128.py 80 mps
	$(PYTHON) tests/print/ep128.py 80 queue
	$(PYTHON) tests/print/ep128.py 40 queue
	$(PYTHON) tests/print/ep128.py 80 absent
	$(PYTHON) tests/print/pdf128.py 80 a4
	$(PYTHON) tests/print/pdf128.py 40 letter
	$(PYTHON) tests/print/pdf128.py 80 queue
	$(PYTHON) tests/desktop80/o1.py 40
	$(PYTHON) tests/desktop80/o1.py 80
	$(PYTHON) tests/desktop80/m1.py 40
	$(PYTHON) tests/desktop80/m1.py 80
	$(PYTHON) tests/desktop80/m2.py 40
	$(PYTHON) tests/desktop80/m2.py 80
	$(PYTHON) tests/desktop80/k1.py 40
	$(PYTHON) tests/desktop80/k1.py 80
	$(PYTHON) tests/desktop80/l1.py 40
	$(PYTHON) tests/desktop80/l1.py 80
	GEOULTRA_KERNAL=kernal128 $(PYTHON) tests/settings/s6.py
	GEOULTRA_KERNAL=kernal128 $(PYTHON) tests/gush/g34.py direct

test-c128: build/test128.crt build/geoultra64.crt build/geoultra128.crt build/switch128.bin port128
	$(PYTHON) tests/smoke/c128.py
	$(PYTHON) tests/smoke/load128.py
	$(PYTHON) tests/smoke/load64.py

vice: build/geoultra64.crt
	$(VICE) $(VICEOPTS) -moncommands build/kernal64.lbl

vice-shot: build/geoultra64.crt
	$(VICEHL) $(VICEOPTS) -sounddev dummy -warp -limitcycles 6000000 -exitscreenshot build/vice.png; true

conformance: build/geoultra64.crt
	$(PYTHON) tools/dev/harness/harness.py $(if $(CONF_REBUILD),--rebuild) tests/conformance/*.py

# The same against GEOS 2.0 on a 1581 (GEOS_ORACLE81, default
# $(GEOS_DEV)/GEOS64.D81): GeoUltra's 1581 image drive.
conformance81: build/geoultra64.crt
	$(PYTHON) tools/dev/harness/harness.py --set d81 $(if $(CONF_REBUILD),--rebuild) \
		tests/conformance81/*.py

# The same cases with the C128's kernal in x128 (40 columns), against GEOS
# 2.0 (docs/design/C128.md, "The kernal's gates").
conformance-c128k: system128
	$(PYTHON) tools/dev/harness/harness.py --c128 $(if $(CONF_REBUILD),--rebuild) tests/conformance/*.py
.PHONY: conformance-c128k

# The oracle for GeoUltra128: what GEOS 128 2.0's kernal does, in x128, 40
# and 80 columns (docs/design/C128.md, "The oracle"; your own GEOS 128 2.0
# disk: GEOS_ORACLE128, default $(GEOS_DEV)/GEOS128.D64; CONF_REBUILD=1
# boots again for new snapshots; CONF_RECORD=1 replaces the records;
# CONF_JOBS=2 or 4 VICEs at once, 4 by default).
conformance128:
	$(PYTHON) tools/dev/harness/harness128.py $(if $(CONF_REBUILD),--rebuild) \
		$(if $(CONF_RECORD),--record) --jobs $(or $(CONF_JOBS),4) tests/conformance128/*.py

# --- Smoke tests ------------------------------------------------------

smoke: $(SMOKE)/gusmoke.crt $(SMOKE)/guseek.prg $(SMOKE)/gud64.prg

$(SMOKE)/gusmoke.o: tests/smoke/gusmoke.s
	@mkdir -p $(SMOKE)
	$(CA65) -o $@ $<

$(SMOKE)/bank0.bin: $(SMOKE)/gusmoke.o tests/smoke/smoke.cfg
	$(LD65) -C tests/smoke/smoke.cfg -o $@ $<

$(SMOKE)/gusmoke.crt: $(SMOKE)/bank0.bin tools/dev/mkcrt.py
	$(PYTHON) tools/dev/mkcrt.py $@ "GEOULTRA SMOKE" $< --pattern 7

$(SMOKE)/guseek.prg: tests/smoke/guseek.c $(UCILIB)/ultimate_common_lib.c \
                     $(UCILIB)/ultimate_common_lib.h \
                     $(UCILIB)/ultimate_dos_lib.c $(UCILIB)/ultimate_dos_lib.h
	@mkdir -p $(SMOKE)
	$(OSCAR64) -i=$(UCILIB) -tm=c64 -tf=prg -O2 -dNOFLOAT -n -o=$@ $<

$(SMOKE)/gud64.prg: tests/smoke/gud64.c $(UCILIB)/ultimate_common_lib.c \
                    $(UCILIB)/ultimate_common_lib.h \
                    $(UCILIB)/ultimate_dos_lib.c $(UCILIB)/ultimate_dos_lib.h
	@mkdir -p $(SMOKE)
	$(OSCAR64) -i=$(UCILIB) -tm=c64 -tf=prg -O2 -dNOFLOAT -n -o=$@ $<

smoke-vice: $(SMOKE)/gusmoke.crt
	$(VICEHL) -default -sounddev dummy -warp +sound -cartcrt $< -reu -reusize 16384 \
		-limitcycles 4000000 -exitscreenshot $(SMOKE)/vice.png; true

# The cartridge where the user starts it from (user, 2026-11-11).
# Drive C for testing (the user, 2026-11-11): the user's own GEOS software
# sorted into folders, private/geoultra-apps.dnp from private/apps.toml
# (tools/mkappsdnp.py; private, never committed), as a native REU drive:
# a copy in the test folder (MOUNTS.INI C=). A running session writes its
# own copy back over it, so a new one counts from the next boot.
APPS_DNP := $(if $(wildcard private/apps.toml),private/geoultra-apps.dnp)
private/geoultra-apps.dnp: private/apps.toml tools/mkappsdnp.py
	$(PYTHON) tools/mkappsdnp.py private/apps.toml

# make deploy: the release as a user installs it (the manual's
# "Installing"): every file of the release archive, in its folders, into
# DEPLOYDIR on the Ultimate (the cartridge and its .cfg, the manuals,
# READ_ME_FIRST.txt, the samples).
deploy: check-deploy release
	@if [ -z "$(DEPLOY_FORCE)" ] && $(PYTHON) tools/dev/geosup.py $(ULTIP1); then \
	  echo "deploy: GEOS (GeoUltra) runs on the U64: a disk image mounted there would get"; \
	  echo "        the old copy's changed blocks written into the new file (the samples"; \
	  echo "        D81, 2026-11-25). Switch the U64 off and on without starting GeoUltra,"; \
	  echo "        then deploy again (DEPLOY_FORCE=1 to deploy anyway)."; \
	  exit 1; fi
	cd build/release/$(RELEASE_NAME) && for f in $$(find . -type f | sed 's|^\./||' | sort); do \
		echo "  $(DEPLOYDIR)$$f"; \
		curl -sS --max-time 120 --ftp-create-dirs -T "$$f" "ftp://$(ULTIP1)$(DEPLOYDIR)$$f" || exit 1; \
	done

# The release archive (make release): what a user needs, nothing of the
# design record; the PC tools are used from the repository (tools
# manual). RELEASE_TAG names a pre-release (beta4); empty for a release.
# "-crt": GitHub names its own source archive of every release
# geoultra-<tag>.zip (and its folder geoultra-<tag>), so ours needs
# another name or a browser saves one over the other (#31).
RELEASE_TAG ?= rc1
RELEASE_NAME = geoultra-$(VERSION_MAJOR).$(VERSION_MINOR).$(VERSION_PATCH)$(if $(RELEASE_TAG),-$(RELEASE_TAG))-crt
release: build/geoultra64.crt build/geoultra64.cfg build/NETWORK.DNP docs samples packs
	rm -rf build/release && mkdir -p build/release/$(RELEASE_NAME)/samples
	cp build/geoultra64.crt build/geoultra64.cfg LICENSE README.pdf \
	   docs/manuals/GEOULTRA_MANUAL.pdf docs/manuals/GEOULTRA_REFERENCE.pdf docs/manuals/TOOLS_MANUAL.pdf \
	   docs/manuals/COMPANION_MANUAL.pdf build/release/$(RELEASE_NAME)/
	mkdir -p build/release/$(RELEASE_NAME)/de && cp $(filter-out %128_HANDBUCH.pdf %GURU_HANDBUCH.pdf,$(DOCPDFS_DE)) build/release/$(RELEASE_NAME)/de/
	sed 's/$$/\r/' docs/release/READ_ME_FIRST.txt > build/release/$(RELEASE_NAME)/READ_ME_FIRST.txt
	cp build/samples/geoultra-samples.d81 build/samples/brochure.pdf build/samples/quickstart.pdf \
	   build/release/$(RELEASE_NAME)/samples/
	mkdir -p build/release/$(RELEASE_NAME)/samples/de
	cp build/samples/geoultra-samples-de.d81 build/samples/brochure-de.pdf build/samples/quickstart-de.pdf \
	   build/release/$(RELEASE_NAME)/samples/de/
	mkdir -p build/release/$(RELEASE_NAME)/lang && cp $(PACKS64) build/samples/geoultra-fonts.d81 build/release/$(RELEASE_NAME)/lang/
	mkdir -p build/release/$(RELEASE_NAME)/ultimate2 && cp src/cfg/ultimate2/geoultra64.cfg build/release/$(RELEASE_NAME)/ultimate2/
	mkdir -p build/release/$(RELEASE_NAME)/network && cp build/NETWORK.DNP docs/manuals/GULLIVER_GURU_MANUAL.pdf docs/manuals/de/GULLIVER_GURU_HANDBUCH.pdf build/release/$(RELEASE_NAME)/network/
	cd build/release && zip -qr ../../$(RELEASE_NAME).zip $(RELEASE_NAME)
	@echo "$(RELEASE_NAME).zip"; unzip -l $(RELEASE_NAME).zip

# GeoUltra128, an archive of its own (the user, 2026-12-25; a beta as the
# C64 version since 2026-12-26, a preview before):
# make release128. The Companion refuses it: it upgrades the C64 version.
RELEASE128_NAME = geoultra128-$(VERSION_MAJOR).$(VERSION_MINOR).$(VERSION_PATCH)$(if $(RELEASE_TAG),-$(RELEASE_TAG))
RELEASE128 = build/release128/$(RELEASE128_NAME)
release128: build/geoultra128.crt build/geoultra128.cfg build/NETWORK.DNP docs samples packs
	rm -rf build/release128 && mkdir -p $(RELEASE128)/samples/de $(RELEASE128)/de
	cp build/geoultra128.crt build/geoultra128.cfg LICENSE README.pdf docs/manuals/GEOULTRA128_MANUAL.pdf \
	   docs/manuals/GEOULTRA_MANUAL.pdf docs/manuals/GEOULTRA_REFERENCE.pdf $(RELEASE128)/
	cp docs/manuals/de/GEOULTRA128_HANDBUCH.pdf docs/manuals/de/GEOULTRA_HANDBUCH.pdf \
	   docs/manuals/de/GEOULTRA_REFERENZ.pdf $(RELEASE128)/de/
	sed 's/$$/\r/' docs/release/READ_ME_FIRST_128.txt > $(RELEASE128)/READ_ME_FIRST.txt
	cp build/samples/geoultra128-samples.d81 build/samples/brochure128.pdf build/samples/quickstart128.pdf \
	   $(RELEASE128)/samples/
	cp build/samples/geoultra128-samples-de.d81 build/samples/brochure128-de.pdf build/samples/quickstart128-de.pdf \
	   $(RELEASE128)/samples/de/
	mkdir -p $(RELEASE128)/lang && cp $(PACKS128) build/samples/geoultra-fonts.d81 $(RELEASE128)/lang/
	mkdir -p $(RELEASE128)/network && cp build/NETWORK.DNP docs/manuals/GULLIVER_GURU_MANUAL.pdf docs/manuals/de/GULLIVER_GURU_HANDBUCH.pdf $(RELEASE128)/network/
	cd build/release128 && zip -qr ../../$(RELEASE128_NAME).zip $(RELEASE128_NAME)
	@echo "$(RELEASE128_NAME).zip"; unzip -l $(RELEASE128_NAME).zip
.PHONY: release128

# The PDFs of the README and the user documents (pandoc with XeLaTeX;
# ~/.claude/makefile_conventions.md); committed, so they ship in releases.
DOCPDFS = README.pdf docs/manuals/GEOULTRA_MANUAL.pdf docs/manuals/GEOULTRA_REFERENCE.pdf \
          docs/manuals/TOOLS_MANUAL.pdf docs/manuals/COMPANION_MANUAL.pdf \
          docs/manuals/GEOULTRA128_MANUAL.pdf docs/manuals/GULLIVER_GURU_MANUAL.pdf $(DOCPDFS_DE)
# The manuals in German (translated from the English ones, which stay the
# source); in the release archive's de/, but for the C128's.
DOCPDFS_DE = docs/manuals/de/GEOULTRA_HANDBUCH.pdf docs/manuals/de/GEOULTRA_REFERENZ.pdf \
             docs/manuals/de/WERKZEUGE_HANDBUCH.pdf \
             docs/manuals/de/COMPANION_HANDBUCH.pdf docs/manuals/de/GEOULTRA128_HANDBUCH.pdf \
             docs/manuals/de/GULLIVER_GURU_HANDBUCH.pdf
docs: doctoc $(DOCPDFS)

# doctoc: the contents lists in the Markdown files (tools/dev/mdtoc.py: raw
# HTML for GitHub; the PDFs have pandoc's own). The long design and
# reference documents get one too, so a reader (or Claude) can read the
# list and one section instead of the whole file.
DOCTOC_MORE = $(addprefix docs/design/,DESIGN.md DECISIONS_DETAIL.md PHASES.md \
              VERIFIED.md SWEEPS.md HANDTESTS.md DESKTOP.md FILE_ENGINE.md \
              GUSH.md SETTINGS.md) docs/reference/ARCHITECTURE.md docs/reference/FILE_FORMATS.md docs/reference/DIFFERENCES.md docs/reference/PRINTER_DRIVERS.md docs/reference/DEBUGGING.md \
              docs/reference/DEVELOPER_GUIDE.md docs/reference/TECHNICAL_REFERENCE.md
doctoc:
	$(PYTHON) tools/dev/mdtoc.py $(DOCPDFS:.pdf=.md) $(DOCTOC_MORE)

# (the German manuals' pictures: ../../images, a folder deeper)
$(DOCPDFS_DE): PANDOC_MORE = --resource-path=.:docs/manuals/de
%.pdf: %.md pandoc-defaults.yaml pandoc-header.tex $(wildcard docs/images/*.png)
	@if which pandoc >/dev/null 2>&1; then \
		pandoc --defaults=pandoc-defaults.yaml $(PANDOC_MORE) $< -o $@; \
	else \
		echo "WARNING: pandoc not found -- $@ not updated (install: sudo apt install pandoc texlive-xetex)"; \
	fi

# The sample documents (samples/build.py): brochure, quick start guide,
# letter and logo on build/samples/geoultra-samples.d81, and the PDFs;
# the same in German (samples/de, with the GE fonts) on
# geoultra-samples-de.d81.
samples: build/geoultra64.crt fonts
	$(PYTHON) samples/build.py

# Disk images for hand tests, with GeoUltra's own files (build/testimages).
test-images: samples all
	$(PYTHON) tools/dev/mktestimages.py

# The private applications image to the test folder, only on request: it
# is drive C there, and a new copy replaces what was written to it (the
# user's test files) at the next boot (2026-11-13: deploy did it each time).
deploy-apps: check-deploy $(APPS_DNP)
	$(if $(APPS_DNP),curl -s -T $(APPS_DNP) ftp://$(ULTIP1)/USB0/GEOULTRA/test/geoultra-apps.dnp)

check-deploy:
	@curl -s --connect-timeout 3 --max-time 5 $(REST)/info >/dev/null 2>&1 || \
		(echo "ERROR: The Ultimate at $(ULTIP1) does not answer (ULTIP1 in .env; a network stuck after long use: reboot it)" && false)

# Results: $C000 block, see the comments at the top of both sources.
smoke-u64: check-deploy smoke
	curl -s -X PUT "$(CARTCFG)/RAM%20Expansion%20Unit?value=Enabled" >/dev/null
	curl -s -X PUT "$(CARTCFG)/Command%20Interface?value=Enabled" >/dev/null
	curl -s -X POST --data-binary @$(SMOKE)/gusmoke.crt "$(REST)/runners:run_crt" >/dev/null
	sleep 4
	@echo "cartridge, first start:"; curl -s "$(REST)/machine:readmem?address=C000&length=16" | xxd
	curl -s -X PUT "$(REST)/machine:reset" >/dev/null
	sleep 4
	@echo "cartridge, after reset:"; curl -s "$(REST)/machine:readmem?address=C000&length=16" | xxd
	curl -s -X POST --data-binary @$(SMOKE)/guseek.prg "$(REST)/runners:run_prg" >/dev/null
	sleep 8
	@echo "seek test:"; curl -s "$(REST)/machine:readmem?address=C000&length=48" | xxd

# Disk image into the REU: a copy of GEOS_ORACLE in /Temp (results: $C000
# block, see tests/smoke/gud64.c); then REU and Command Interface off.
smoke-u64-d64: check-deploy $(SMOKE)/gud64.prg
	curl -s -T "$(GEOS_ORACLE)" "ftp://$(ULTIP1)/Temp/probe.d64"
	curl -s -X PUT "$(CARTCFG)/RAM%20Expansion%20Unit?value=Enabled" >/dev/null
	curl -s -X PUT "$(CARTCFG)/Command%20Interface?value=Enabled" >/dev/null
	curl -s -X POST --data-binary @$(SMOKE)/gud64.prg "$(REST)/runners:run_prg" >/dev/null
	sleep 10
	@echo "d64 probe:"; curl -s "$(REST)/machine:readmem?address=C000&length=112" | xxd
	curl -s -Q "DELE /Temp/probe.d64" "ftp://$(ULTIP1)/" -o /dev/null; true
	$(MAKE) smoke-u64-restore

smoke-u64-restore: check-deploy
	curl -s -X PUT "$(CARTCFG)/RAM%20Expansion%20Unit?value=Disabled" >/dev/null
	curl -s -X PUT "$(CARTCFG)/Command%20Interface?value=Disabled" >/dev/null
	curl -s -Q "DELE /Temp/gutest.bin" "ftp://$(ULTIP1)/" -o /dev/null; true
	curl -s -X PUT "$(REST)/machine:reset" >/dev/null

# Writing to a native (DNP) drive (tests/drives/write.py native; GEOS_NATIVE_DISK,
# default $(GEOS_DEV)/ramapps.DNP, is only read).
test-native: all
	$(PYTHON) tests/drives/write.py native

# Folders on a native drive (tests/drives/folders.py, on a copy of the
# same DNP).
test-folders: all
	$(PYTHON) tests/drives/folders.py

# Folders in geoWrite 2.0's Open dialog (tests/drives/filedialog.py, on a
# copy of the same DNP), and MegaPatch 3's DBGETFILES flags in geoWrite
# 2.1 from a folder (tests/drives/mpdialog.py, the private apps DNP), its name box
# (mpnamebox.py),
# the file box (filebox.py), and drive letters for Berkeley's geoWrite and
# geoPaint (drvletters.py, the user's GEOS 2.0 and German disks).
test-filedialog: all
	$(PYTHON) tests/drives/filedialog.py
	$(PYTHON) tests/drives/mpdialog.py
	$(PYTHON) tests/drives/mpnamebox.py
	$(PYTHON) tests/drives/filebox.py
	$(PYTHON) tests/drives/drvletters.py

# ToBASIC with programs on a GeoUltra drive (tests/drives/tobasic.py, a D64
# made by geosdisk): LOAD "name",9 loaded from the drive, boot files of
# other GEOS systems refused.
test-tobasic: all
	$(PYTHON) tests/drives/tobasic.py

# 1581 partitions as folders, against a D81 made and read back by the real
# 1581 DOS (VICE true drive emulation; no private files).
test-part81: all
	$(PYTHON) tests/drives/part81.py

# The Companion's pictures and icons, from the start screen's drawing; kept
# in git (Pillow is only needed for this).
companion-pictures:
	$(PYTHON) tools/dev/splash/mkcompanion.py

# GeoUltra Companion, the PC program (tools/companion/, docs/design/COMPANION.md):
# against fake Ultimates on localhost, no real device and no VICE. The
# window's test is skipped without a display or tkinter; COMPANION_SHOTS=
# a folder for screenshots of it. test_psread.py compares its PDFs with
# Ghostscript's drawing (skipped without gs; the words' places need mutool;
# `make fonts` first, so that the GU fonts are in the test documents).
# The templates for Weblate and new languages (docs/design/LOCALISATION.md).
pot:
	$(PYTHON) tools/dev/mktexts.py pot lang/texts.txt lang/geoultra.pot
	$(PYTHON) tools/dev/mktexts.py strip lang/companion-de.po lang/companion.pot

# The standard box for a place and a name (docs/design/PLACEBOX.md), and a program that asks
# with it (tests/uci/placebox.py).
build/placebox/placebox.cvt: src/placebox/placebox.s src/placebox/placebox.cfg src/placebox/placebox.toml src/inc/placebox.inc src/inc/geos.inc src/inc/engine.inc $(APPICONS)
	@mkdir -p build/placebox
	$(CA65) -g -I src/inc -o build/placebox/placebox.o $<
	$(LD65) -C src/placebox/placebox.cfg -m build/placebox/placebox.map -Ln build/placebox/placebox.lbl -o build/placebox/placebox.bin build/placebox/placebox.o
	$(PYTHON) $(GEOSAPP) src/placebox/placebox.toml build/placebox/placebox.bin $@

build/placebox/pbtest.cvt: tests/placebox/pbtest.s tests/placebox/pbtest.cfg tests/placebox/pbtest.toml src/inc/placebox.inc src/inc/geos.inc
	@mkdir -p build/placebox
	$(CA65) -g -I src/inc -o build/placebox/pbtest.o $<
	$(LD65) -C tests/placebox/pbtest.cfg -Ln build/placebox/pbtest.lbl -o build/placebox/pbtest.bin build/placebox/pbtest.o
	$(PYTHON) $(GEOSAPP) tests/placebox/pbtest.toml build/placebox/pbtest.bin $@

placebox: build/placebox/placebox.cvt build/placebox/pbtest.cvt
.PHONY: placebox

# GUlliver, one program for both machines; not in the cartridges (docs/design/
# PROGRAMS.md).
GULLIVEROBJS = $(patsubst src/gulliver/%.s,build/gulliver/%.o,src/gulliver/gulliver.s $(filter-out src/gulliver/gulliver.s,$(wildcard src/gulliver/*.s))) build/net/tcp.o

# The connection of GUlliver and GUru.
build/net/tcp.o: src/net/tcp.s src/inc/net.inc src/inc/geos.inc
	@mkdir -p build/net
	$(CA65) -g -I src/inc -o $@ $<

build/gen/gulfixed.inc: tools/fonts/narrow4.py tools/fonts/gush6.py tools/fonts/system9.py tools/fonts/system9w.py tools/mkfont.py
	@mkdir -p build/gen
	$(PYTHON) $< $@

build/gulliver/%.o: src/gulliver/%.s src/inc/net.inc $(wildcard src/gulliver/*.inc) src/inc/geos.inc src/inc/books.inc src/inc/boards.inc build/gen/gulfixed.inc
	@mkdir -p build/gulliver
	$(CA65) -g -I src/inc -I src/gulliver -I build/gen -o $@ $<

build/gulliver/gulliver.cvt: $(GULLIVEROBJS) tools/dev/vlircvt.py src/gulliver/gulliver.cfg src/gulliver/gulliver.toml build/icons/gulliver.icon
	$(LD65) -C src/gulliver/gulliver.cfg -m build/gulliver/gulliver.map -Ln build/gulliver/gulliver.lbl -o build/gulliver/gulliver.bin $(GULLIVEROBJS)
	$(PYTHON) $(GEOSAPP) src/gulliver/gulliver.toml build/gulliver/gulliver.bin build/gulliver/gulliver-seq.cvt
	$(PYTHON) tools/dev/vlircvt.py build/gulliver/gulliver-seq.cvt $@ build/gulliver/gulliver.bin.1 build/gulliver/gulliver.bin.2 build/gulliver/gulliver.bin.3

gulliver: build/gulliver/gulliver.cvt build/placebox/placebox.cvt

# GUru, the terminal; not in the cartridges yet (docs/design/GURU.md).
build/guru/%.o: src/guru/%.s src/guru/guru.inc src/inc/net.inc src/inc/geos.inc src/inc/engine.inc src/inc/ini.inc src/inc/inifile.inc src/inc/books.inc src/inc/boards.inc src/inc/placebox.inc
	@mkdir -p build/guru
	$(CA65) -g -I src/inc -I src/guru -o $@ $<

GURUOBJS = $(patsubst %,build/guru/%.o,guru pet ansi telnet draw draw48 draw80 cp437 boards log xmodem punter far list books look menu) build/net/tcp.o
build/guru/guru.cvt: $(GURUOBJS) src/guru/guru.cfg src/guru/guru.toml build/icons/guru.icon
	$(LD65) -C src/guru/guru.cfg -m build/guru/guru.map -Ln build/guru/guru.lbl -o build/guru/guru.bin $(GURUOBJS)
	$(PYTHON) $(GEOSAPP) src/guru/guru.toml build/guru/guru.bin $@

build/guru/cp437.s: tools/dev/mkcp437.py tools/fonts/src/4x6.bdf
	@mkdir -p build/guru
	$(PYTHON) tools/dev/mkcp437.py $@
build/guru/cp437.o: build/guru/cp437.s
	$(CA65) -g -o $@ $<
guru: build/guru/guru.cvt

# The programs' disk, for both machines (GUru first: after a VLIR file c1541 writes only a
# sequential one's first block). GU Place Box is on the system drive.
build/gulliver.d81: build/gulliver/gulliver.cvt build/guru/guru.cvt
	rm -f $@
	$(C1541) -format "gulliver,gu" d81 $@ -geoswrite build/guru/guru.cvt -geoswrite build/gulliver/gulliver.cvt
# The same as an image for GEOULTRA/apps (docs/design/PROGRAMS.md): the desktop's Programs.
# 2 tracks: 128 KB in the REU while it is looked into.
build/NETWORK.DNP: build/gulliver/gulliver.cvt build/guru/guru.cvt tools/geosdisk.py
	rm -f $@
	$(PYTHON) tools/geosdisk.py new $@ --name=network --tracks=2
	$(PYTHON) tools/geosdisk.py add $@ build/gulliver/gulliver.cvt build/guru/guru.cvt
.PHONY: guru

# GUlliver itself, in x128 with an emulated Ultimate (system128 and the cartridge first).
test-gulliver-vice: gulliver guru
	$(PYTHON) tests/uci/gulliver.py 64
	$(PYTHON) tests/uci/gulliver.py 40
	$(PYTHON) tests/uci/gulliver.py 80

# GUlliver, GUru and the place box: their parts on a 6502 emulator, then in VICE with an
# emulated Ultimate (a suite of make regression).
test-network: gulliver guru placebox build/geoultra64.crt system128
	$(PYTHON) tests/gulliver/read.py
	$(PYTHON) tests/gulliver/lay.py
	$(PYTHON) tests/gulliver/web.py
	$(PYTHON) tests/guru/pet.py
	$(PYTHON) tests/guru/ansi.py
	$(PYTHON) tests/guru/xmodem.py
	$(PYTHON) tests/guru/punter.py
	$(PYTHON) tests/uci/gulliver.py 64
	$(PYTHON) tests/uci/gulliver.py 40
	$(PYTHON) tests/uci/gulliver.py 80
	$(PYTHON) tests/uci/guru.py 64
	$(PYTHON) tests/uci/guru.py 40
	$(PYTHON) tests/uci/guru.py 80
	$(PYTHON) tests/uci/guru.py 64 new
	$(PYTHON) tests/uci/guru.py 80 new
	$(PYTHON) tests/uci/guru.py 64 look
	$(PYTHON) tests/uci/guru.py 80 look
	$(PYTHON) tests/uci/guru.py 64 books
	$(PYTHON) tests/uci/guru.py 80 books
	$(PYTHON) tests/uci/guru.py 64 lost
	$(PYTHON) tests/uci/guru.py 40 lost2
	$(PYTHON) tests/uci/placebox.py 64
	$(PYTHON) tests/uci/placebox.py 40
	$(PYTHON) tests/uci/placebox.py 80

# GUru's PETSCII screen and telnet, on an emulator (docs/design/GURU.md)
test-guru:
	$(PYTHON) tests/guru/pet.py
	$(PYTHON) tests/guru/ansi.py
	$(PYTHON) tests/guru/xmodem.py
	$(PYTHON) tests/guru/punter.py

# GUlliver's parts on a 6502 emulator, without VICE (docs/design/GULLIVER.md).
test-gulliver:
	$(PYTHON) tests/gulliver/read.py
	$(PYTHON) tests/gulliver/lay.py
	$(PYTHON) tests/gulliver/web.py

test-companion:
	$(PYTHON) tests/companion/test_parts.py
	$(PYTHON) tests/companion/test_upgrade.py
	$(PYTHON) tests/companion/test_webgate.py
	$(PYTHON) tests/companion/test_prints.py
	$(PYTHON) tests/companion/test_psread.py
	$(PYTHON) tests/companion/test_documents.py
	$(PYTHON) tests/companion/test_diskimage.py
	$(PYTHON) tests/companion/test_viewer.py
	$(PYTHON) tests/companion/test_geosdoc.py
	$(PYTHON) tests/companion/test_pointers.py
	$(PYTHON) tests/companion/test_window.py $(COMPANION_SHOTS)

# The file engine, steps E1 (tests/engine/e1.py: paths, stat, listings,
# folders, rename, delete), E2 (e2.py: copy, move, streams) and L
# (long.py: long names) on the
# part81 reference D81 as drive B (the GEOS 2.0 disk as drive A, only
# read); the real 1581 DOS reads it back.
test-engine: all
	$(PYTHON) tests/smoke/reu64.py
	$(PYTHON) tests/engine/inline.py
	$(PYTHON) tests/engine/e1.py
	$(PYTHON) tests/engine/e2.py
	$(PYTHON) tests/engine/long.py
	$(PYTHON) tests/engine/dst.py
	$(PYTHON) tests/engine/validate.py
	$(PYTHON) tests/engine/wblong.py
	$(PYTHON) tests/engine/rdloads.py
	$(PYTHON) tests/engine/compact.py
	$(PYTHON) tests/engine/taskbam.py
	$(PYTHON) tests/engine/romfiles.py
	$(PYTHON) tests/tools/resize.py
	$(PYTHON) tests/tools/calls.py

# gush, the GeoUltra shell (tests/gush/g*.py, docs/design/GUSH.md): started from a
# test D81 in VICE, keys through keyVector and GEOS's key queue, its screen
# read from its text shadow.
test-gush: all build/gush/docpeek.cvt
	$(PYTHON) tests/gush/gtables.py
	$(PYTHON) tests/gush/g1.py
	$(PYTHON) tests/gush/g2.py
	$(PYTHON) tests/gush/g3.py
	$(PYTHON) tests/gush/g4.py
	$(PYTHON) tests/gush/g5.py
	$(PYTHON) tests/gush/g6.py
	$(PYTHON) tests/gush/g7.py
	$(PYTHON) tests/gush/g8.py
	$(PYTHON) tests/gush/g9.py
	$(PYTHON) tests/gush/g10.py
	$(PYTHON) tests/gush/g11.py
	$(PYTHON) tests/gush/g12.py
	$(PYTHON) tests/gush/g13.py
	$(PYTHON) tests/gush/g14.py
	$(PYTHON) tests/gush/g15.py
	$(PYTHON) tests/gush/g16.py
	$(PYTHON) tests/gush/g17.py
	$(PYTHON) tests/gush/g18.py
	$(PYTHON) tests/gush/g19.py
	$(PYTHON) tests/gush/g20.py
	$(PYTHON) tests/gush/g21.py
	$(PYTHON) tests/gush/g22.py
	$(PYTHON) tests/gush/g23.py
	$(PYTHON) tests/gush/g24.py
	$(PYTHON) tests/gush/g25.py
	$(PYTHON) tests/gush/g26.py
	$(PYTHON) tests/gush/g27.py
	$(PYTHON) tests/gush/g28.py
	$(PYTHON) tests/gush/g29.py
	$(PYTHON) tests/gush/g29.py de
	$(PYTHON) tests/gush/g30.py
	$(PYTHON) tests/gush/g31.py
	$(PYTHON) tests/gush/g32.py
	$(PYTHON) tests/gush/g33.py
	$(PYTHON) tests/gush/g34.py direct
	$(PYTHON) tests/gush/g34.py queue
	$(PYTHON) tests/gush/g34.py errors
	$(PYTHON) tests/gush/g34.py pdf
	$(PYTHON) tests/gush/g35.py

# gush on the U64 (tests/gush/gu64.py): the Ultimate's file system, a desk
# accessory; gush written onto drive A's test copy first.
test-gush-u64: check-deploy all
	$(PYTHON) tests/gush/gu64.py build/geoultra64.crt

# The file engine on the Ultimate (tests/engine/e3u64.py): the
# cartridge into the U64's flash and a reboot, then the Ultimate's file
# system and raw copies; only in /USB0/GEOULTRA/test and on the test
# images (MOUNTS.INI pointing at them), everything removed again.
test-engine-u64: check-deploy all build/uciprobe.bin
	$(PYTHON) tests/engine/e3u64.py build/geoultra64.crt
	$(PYTHON) tests/engine/e4u64.py build/geoultra64.crt
	$(PYTHON) tests/engine/mntu64.py build/geoultra64.crt
	$(PYTHON) tests/engine/imgu64.py build/geoultra64.crt
	$(PYTHON) tests/engine/longu64.py build/geoultra64.crt
	$(PYTHON) tests/engine/sizeu64.py build/geoultra64.crt
	$(PYTHON) tests/engine/autou64.py build/geoultra64.crt
	$(PYTHON) tests/engine/imgcopyu64.py build/geoultra64.crt

# A UCI probe run inside GeoUltra on the U64 (feu64.py, U64.uci): raw
# commands while developing.
build/uciprobe.bin: tests/engine/uciprobe.s tests/engine/uciprobe.cfg src/inc/uci.inc
	$(CA65) -I src/inc -o build/uciprobe.o $<
	$(LD65) -C tests/engine/uciprobe.cfg -o $@ build/uciprobe.o

# A font on drive E in geoWrite (the user's own disks: SYSFONT_DISK,
# GEOS_APPS_DISK); screens in build/harness/sysfont-*.png.
# The sample documents in geoWrite 2.1 (your own GEOS 2.0 disk:
# GEOS_ORACLE81), and the refusal question without the serial.
test-samples: all samples
	$(PYTHON) tests/apps/samples.py

test-sysfont: all
	$(PYTHON) tests/drives/sysfont.py

# The whole VICE regression set with short output (tools/dev/regression.py):
# per suite ok/FAILED, counts and FAIL lines; full logs in build/regression/.
# SUITES="test-gush test-keys" runs only those, JOBS=N so many test programs
# at a time (half the processors without it).
regression:
	$(PYTHON) tools/dev/regression.py $(if $(JOBS),--jobs $(JOBS)) $(SUITES)

# build/xref.txt: every symbol with address, defining file:line, segment
# and callers (tools/dev/xref.py), for reading instead of searching src/.
xref: all
	$(PYTHON) tools/dev/xref.py
# Code that nothing uses, for the code sweeps (the skill geoultra-dead-code).
.PHONY: deadcode
deadcode: all
	$(PYTHON) tools/dev/deadcode.py

# The keyboard against GEOS 2.0's (tests/kernal/keys.py) and the German one
# against German GEOS 2.0's (keysde.py, #32): need the GEOS 2.0 snapshot of
# `make conformance` (build/harness/geos.vsf) and a RAM image of German GEOS
# 2.0 (GEOS_DE_RAM, default ~/geos-dev/german/oracle/de20.ram; the user's own).
# Also the system's hourglass and backup=off (busy.py, #17).
test-keys: all
	$(PYTHON) tests/kernal/keys.py
	$(PYTHON) tests/kernal/rollover.py
	$(PYTHON) tests/kernal/keypointer.py
	$(PYTHON) tests/input/drivers.py
	$(PYTHON) tests/kernal/keysde.py
	$(PYTHON) tests/kernal/busy.py
	$(PYTHON) tests/kernal/initmp.py

# GeoUltra's printer drivers (docs/design/DESIGN.md "Printing"): PRINTER files
# for drive E, assembled at $7900 (src/printer/printer.cfg; their own
# folder: the kernal links every file in src/drivers); their file icon
# drawn by tools/dev/mkprnicon.py (a letter for the printer).
build/printer/%.icon: tools/dev/mkprnicon.py
	@mkdir -p build/printer
	$(PYTHON) tools/dev/mkprnicon.py $(PRNLETTER_$*) $@
PRNLETTER_epson = E
PRNLETTER_mps = C
PRNLETTER_pdf = P

# GU PDF A4 and GU PDF Letter: one source (pdf.s, LETTER for Letter), and
# their scripts (pdfdata.s, assembled at 0) as the data files "GU PDF A4 data"
# and "GU PDF Ltr data".
PDF_DEF_a4 =
PDF_DEF_letter = -D LETTER
build/printer/pdfa4.cvt build/printer/pdfletter.cvt: build/printer/pdf%.cvt: src/printer/pdf.s src/printer/pdfscript.inc src/printer/prnserial.inc src/printer/pdf%.toml src/printer/printer.cfg build/printer/pdf.icon src/inc/geos.inc src/inc/machine.inc
	@mkdir -p build/printer
	$(CA65) -I src/inc -I src/printer $(PDF_DEF_$*) -o build/printer/pdf$*.o $<
	$(LD65) -C src/printer/printer.cfg -o build/printer/pdf$*.bin -m build/printer/pdf$*.map build/printer/pdf$*.o
	$(PYTHON) $(GEOSAPP) src/printer/pdf$*.toml build/printer/pdf$*.bin $@
build/printer/pdfa4data.cvt build/printer/pdfletterdata.cvt: build/printer/pdf%data.cvt: src/printer/pdfdata.s src/printer/pdfscript.inc src/printer/pdfdata.cfg src/printer/pdf%data.toml build/icons/pdfdata.icon
	@mkdir -p build/printer
	$(CA65) -I src/inc -I src/printer $(PDF_DEF_$*) -o build/printer/pdf$*data.o $<
	$(LD65) -C src/printer/pdfdata.cfg -o build/printer/pdf$*data.bin build/printer/pdf$*data.o
	$(PYTHON) $(GEOSAPP) src/printer/pdf$*data.toml build/printer/pdf$*data.bin $@

build/printer/%.cvt: src/printer/%.s src/printer/prnserial.inc src/printer/%.toml src/printer/printer.cfg build/printer/%.icon src/inc/geos.inc src/inc/machine.inc
	@mkdir -p build/printer
	$(CA65) -I src/inc -I src/printer -o build/printer/$*.o $<
	$(LD65) -C src/printer/printer.cfg -o build/printer/$*.bin -m build/printer/$*.map build/printer/$*.o
	$(PYTHON) $(GEOSAPP) src/printer/$*.toml build/printer/$*.bin $@

# GeoUltra's own GEOS fonts (docs/design/DESIGN.md "Fonts"): build/fonts/*.cvt
# from the copies in tools/fonts/src (TeX Gyre, Adobe 75-dpi bitmaps).
FONTSRCS = $(wildcard tools/fonts/src/*/*) $(wildcard tools/fonts/gu*_fix.py)
fonts: build/fonts/.done
build/fonts/.done: tools/dev/mkgufonts.py tools/mkgeosfont.py $(FONTSRCS)
	$(PYTHON) tools/dev/mkgufonts.py build/fonts
	@touch $@

# Texts by number (docs/design/LOCALISATION.md) in VICE: GetText, the
# desktop's menus in English and German.
test-lang: all packs
	$(PYTHON) tests/lang/texts.py
	$(PYTHON) tests/lang/menus.py en
	$(PYTHON) tests/lang/menus.py de
	$(PYTHON) tests/lang/menus.py nl
	$(PYTHON) tests/desktop/d64.py en
	$(PYTHON) tests/desktop/d64.py de
	$(PYTHON) tests/lang/boxes.py en
	$(PYTHON) tests/lang/boxes.py de
	$(PYTHON) tests/lang/boxes.py nl
	$(PYTHON) tests/lang/buttons.py en
	$(PYTHON) tests/lang/buttons.py de
	$(PYTHON) tests/lang/buttons.py nl
	$(PYTHON) tests/lang/tools.py en
	$(PYTHON) tests/lang/tools.py de
	$(PYTHON) tests/lang/tools.py nl
	$(PYTHON) tests/lang/settings.py en
	$(PYTHON) tests/lang/settings.py de
	$(PYTHON) tests/lang/settings.py nl
	$(PYTHON) tests/lang/gush.py en
	$(PYTHON) tests/lang/gush.py de
	$(PYTHON) tests/lang/gush.py nl

test-fonts: all
	$(PYTHON) tests/fonts/mkgeosfont_test.py
	$(PYTHON) tests/fonts/fontlist.py

# GeoUltra's printer drivers in VICE (docs/design/DESIGN.md "Printing"): their
# bytes caught at the ROM's serial routines and checked dot for dot.
test-print: all
	$(PYTHON) tests/print/ep1.py
	$(PYTHON) tests/print/mp1.py
	$(PYTHON) tests/print/pdfsim.py
	$(PYTHON) tests/print/pdf1.py
	$(PYTHON) tests/print/gwcross.py
	$(PYTHON) tests/print/gwcross.py draft
	$(PYTHON) tests/print/gwcross.py nlq
	$(PYTHON) tests/print/gwbroch.py
	$(PYTHON) tests/print/psref.py
	$(PYTHON) tests/print/psc64.py
	$(PYTHON) tests/print/psc64.py --doc=features
	$(PYTHON) tests/print/psc64.py --doc=features --norec
	$(PYTHON) tests/print/psent.py

# The GEOS 2.0 deskTop with a 1581 drive A (the driver called between
# InitForIO and DoneWithIO, the KERNAL ROM in; tests/drives/desktop81.py).
test-desktop81: all
	$(PYTHON) tests/drives/desktop81.py

# GeoUltra Settings (docs/design/SETTINGS.md): the shared INI module and the
# application's frame and Desktop page in VICE.
test-settings: all
	$(PYTHON) tests/settings/ini.py
	$(PYTHON) tests/settings/s1.py
	$(PYTHON) tests/settings/pointers.py
	$(PYTHON) tests/settings/s1g.py
	$(PYTHON) tests/settings/s2.py
	$(PYTHON) tests/settings/s3.py
	$(PYTHON) tests/settings/s3b.py
	$(PYTHON) tests/settings/s4.py
	$(PYTHON) tests/settings/s6.py
	$(PYTHON) tests/settings/s7.py
	$(PYTHON) tests/settings/s8.py
	$(PYTHON) tests/settings/s10.py
	$(PYTHON) tests/settings/wheel.py

# GeoUltra's own desktop (docs/design/DESKTOP.md): VICE; test-desktop-u64 on the
# U64 (SETTINGS.INI desktop=geoultra, made and deleted again).
test-desktop: all
	$(PYTHON) tests/desktop/d1.py
	$(PYTHON) tests/desktop/d2.py
	$(PYTHON) tests/desktop/d3.py
	$(PYTHON) tests/desktop/d3doc.py
	$(PYTHON) tests/desktop/d4.py
	$(PYTHON) tests/desktop/d5.py
	$(PYTHON) tests/desktop/d8.py
	$(PYTHON) tests/desktop/d9.py
	$(PYTHON) tests/desktop/d11.py
	$(PYTHON) tests/desktop/d12.py
	$(PYTHON) tests/desktop/d13.py
	$(PYTHON) tests/desktop/d16.py
	$(PYTHON) tests/desktop/d17.py
	$(PYTHON) tests/desktop/d18.py
	$(PYTHON) tests/desktop/d20.py
	$(PYTHON) tests/desktop/d21.py
	$(PYTHON) tests/desktop/d22.py
	$(PYTHON) tests/desktop/d23.py
	$(PYTHON) tests/desktop/d24.py
	$(PYTHON) tests/desktop/d25.py
	$(PYTHON) tests/desktop/starterr.py
	$(PYTHON) tests/desktop/d26.py
	$(PYTHON) tests/desktop/d27.py
	$(PYTHON) tests/desktop/d28.py
	$(PYTHON) tests/desktop/d30.py
	$(PYTHON) tests/desktop/d56.py
	$(PYTHON) tests/desktop/d56.py root
	$(PYTHON) tests/desktop/d57.py
	$(PYTHON) tests/desktop/photodrv.py
	$(PYTHON) tests/desktop/d58.py
	$(PYTHON) tests/desktop/d59.py
	$(PYTHON) tests/desktop/d60.py
	$(PYTHON) tests/desktop/d62.py
	$(PYTHON) tests/desktop/d63.py
	$(PYTHON) tests/desktop/d65.py
	$(PYTHON) tests/desktop/d68.py
	$(PYTHON) tests/desktop/d69.py
	$(PYTHON) tests/desktop/d70.py en
	$(PYTHON) tests/desktop/d70.py de
	$(PYTHON) tests/desktop/d66.py
	$(PYTHON) tests/desktop/d67.py
	$(PYTHON) tests/desktop/d31.py
	$(PYTHON) tests/desktop/d33.py
	$(PYTHON) tests/desktop/d35.py
	$(PYTHON) tests/desktop/d38.py
	$(PYTHON) tests/desktop/d39.py
	$(PYTHON) tests/desktop/d40.py
	$(PYTHON) tests/desktop/d41.py
	$(PYTHON) tests/desktop/d42.py
	$(PYTHON) tests/desktop/d43.py
	$(PYTHON) tests/desktop/d44.py
	$(PYTHON) tests/desktop/d44.py --palette
	$(PYTHON) tests/desktop/d45.py
	$(PYTHON) tests/desktop/d46.py
	$(PYTHON) tests/desktop/d47.py
	$(PYTHON) tests/desktop/d48.py
	$(PYTHON) tests/desktop/d49.py
	$(PYTHON) tests/desktop/d50.py
	$(PYTHON) tests/desktop/d51.py
	$(PYTHON) tests/desktop/d52.py
	$(PYTHON) tests/desktop/d53.py
	$(PYTHON) tests/desktop/d54.py
	$(PYTHON) tests/spool/sp1.py
	$(PYTHON) tests/kernal/lend.py
	$(PYTHON) tests/kernal/lendcold.py
	$(PYTHON) tests/spool/sp2.py
	$(PYTHON) tests/spool/sp3.py
	$(PYTHON) tests/spool/sp4.py
	$(PYTHON) tests/spool/sp5.py
	$(PYTHON) tests/spool/sp7.py text
	$(PYTHON) tests/spool/sp7.py slots
	$(PYTHON) tests/apps/geoludo.py
	$(PYTHON) tests/apps/geowrite.py
	$(PYTHON) tests/apps/wheels.py
	$(PYTHON) tests/apps/clipboard.py
	$(PYTHON) tests/apps/pastepic.py
	$(PYTHON) tests/apps/pastegull.py text
	$(PYTHON) tests/apps/pastegull.py picture
	$(PYTHON) tests/apps/y2k.py
	$(PYTHON) tests/apps/germanapps.py
	$(PYTHON) tests/apps/gwwheel.py
	$(PYTHON) tests/apps/installde.py

test-desktop-u64: check-deploy all
	$(PYTHON) tests/desktop/du64.py build/geoultra64.crt
	$(PYTHON) tests/desktop/d16u64.py build/geoultra64.crt
	$(PYTHON) tests/desktop/d19u64.py build/geoultra64.crt
	$(PYTHON) tests/settings/s5u64.py build/geoultra64.crt
	$(PYTHON) tests/desktop/tasku64.py build/geoultra64.crt
	$(PYTHON) tests/desktop/hibtasku64.py build/geoultra64.crt
	$(PYTHON) tests/desktop/hibsplitu64.py build/geoultra64.crt
	$(PYTHON) tests/kernal/lendu64.py build/geoultra64.crt
	$(PYTHON) tests/drives/fileboxu64.py build/geoultra64.crt
	$(PYTHON) tests/spool/hibspoolu64.py build/geoultra64.crt
	$(PYTHON) tests/apps/geoludou64.py build/geoultra64.crt
	$(PYTHON) tests/apps/themeu64.py build/geoultra64.crt
	$(PYTHON) tests/spool/spu64.py build/geoultra64.crt
	$(PYTHON) tests/settings/s3cu64.py build/geoultra64.crt

# Upgrades (issues #23, #24; before every Beta and release): SETTINGS.INI
# files a stick could hold, then a round trip from the previous release's
# cartridge (BETA_CRT in .env: its geoultra64.crt from the GitHub release).
test-upgrade-u64: check-deploy all
	$(PYTHON) tests/settings/s12u64.py build/geoultra64.crt
	$(PYTHON) tests/desktop/d55u64.py build/geoultra64.crt $(BETA_CRT)

# Writing to a 1571 drive, on a D71 the test formats itself.
test-d71: all
	$(PYTHON) tests/drives/write.py d71

# The answer to an application's first-run disk check (tests/bypass/hook.py).
# test-bypass also builds without the module (BYPASS=0: every key,
# import and store outside it still assembles; the nineteenth sweep), then
# the normal build again for the suites after it.
test-bypass: all
	$(PYTHON) tests/bypass/hook.py
	@$(MAKE) -s BYPASS=0 build/geoultra64.crt && echo "pass BYPASS=0 builds" || { echo "FAIL BYPASS=0 does not build"; $(MAKE) -s; exit 1; }
	@$(MAKE) -s

clean:
	rm -rf build
