# GeoUltra: code sweeps

> **Design record.** This document records how a part of GeoUltra was
> decided and planned; parts describe plans that changed later. The
> manuals (docs/manuals/) describe GeoUltra as it is.

The log of the code-quality sweeps (CLAUDE.md, "Code-quality sweeps"; moved out of DESIGN.md on 2026-12-09).

<!-- toc -->
<ul>
<li><a href="#code-sweeps">Code sweeps</a>
</li>
</ul>
<!-- /toc -->

## Code sweeps

Full code-quality reviews at fixed moments (CLAUDE.md "Code-quality
sweeps": end of each phase step, before each release, at the latest
after about ten feature commits). Criteria: overflows, leaks, error
handling, the GEOS contract, clarity, and since 2026-11-04 (user)
maintainability: short single-purpose routines with header comments,
named constants, no undocumented coupling across modules, overlay
modules split by function, shared code in includes, tests per routine.
Done 2026-11-14 (the user's request): every "step" and "phase" of the
plan taken out of the code, the UI and the tests (gush's welcome line
said "step 3"; Settings' unused "This page comes in a later step." and
its Later routine removed; comments and test titles point to the docs
without a stage). The plan's stages stay in the docs only; the turbo's
speed steps (0-15) are a setting, not a stage, and keep their name.

Planned (the user, 2026-12-02): a speed sweep at 1 MHz (the Ultimate
II+ target; issues #7 and #12 showed that a click took 0.6 s there),
separate from the quality sweeps and logged below:
1. Measure first: a profile harness in VICE at real speed (`+warp`, as
   tests/desktop/d42.py) with PC sampling and counters on the drawing
   routines, over a fixed set of actions: the desktop (open a folder,
   scroll, select, open and close a window, a menu, a dialog, the file
   box), geoWrite typing and scrolling, geoPaint scrolling (#5); time and
   draw calls per action.
2. Redraw audit: per action, the calls of ListDraw, DrawRow, Rectangle,
   the status line and whole-screen redraws; whatever redraws what did
   not change goes. Each fix gets a test with a redraw budget (as d42).
3. Hot kernal routines: the text fast path (plain text, glyphs up to 8
   pixels wide; prepared 2026-12-02), byte-wise fills in Rectangle,
   HorizontalLine and InvertRectangle, BitmapUp, GetCharWidth, and the
   screen kept under dialogs and menus by REU DMA instead of CPU copies
   (only where applications cannot tell the difference).
4. The desktop: cache what is fetched again and again from the REU
   (entries, widths); the status line drawn only when its text changes.
5. Timing: double-click and other timeouts stay counted in frames, so
   they mean the same at every speed; speed-dependent only if the
   measurements still call for it.

Log:

| Date | Scope | Findings | Fixed | Open |
| --- | --- | --- | --- | --- |
| 2026-12-10 | Nineteenth sweep, scoped to the new code since the eighteenth (103acbe..81795bc plus the uncommitted #17 work): the pointer copy (irq.s PtrPic), the keyboard (KeyPost, locale.s, the German font's DMA), the safe start (safe.s), the upgrade note (note.s), Settings' defaults (psys.s KeepOnly) and the drives list (pdrives.s), the desktop's palette and list changes, FE_PDFCOL's colour scan (module 138), GU PostScript's records and keywords (emit.s, keyword.s, kwinit.s), the PC tools (gwps, gwgen, mkgeosfont, cbmarc) | (1) enginepdf.s OvScan: its 24-bit offset did not carry into the third byte (the copy in module 137 does; a scan past 64 KB, not reached by a page's colours); first also noted: a failed SEEK or READ going on with the previous piece's length, but checked again it does not: Close keeps the first error and OvScan returns with it; (2) mount.s: the keys and imports of every build (y2k=, legacy=, pointer=, charset=, backup= ...) lay inside .ifdef BYPASS: a BYPASS=0 build did not assemble (noted open at the eighteenth as a quirk); (3) VER_MAX defined in note.s, repeated in inifile.s ("the same") and as a bare 16 in desktop.s oldVer; note.s upBuf's room for the version text a bare 12; (4) pdrives.s: a folder of exactly 128 entries showed the "more here" note in place of the 128th | (1) the carry added; (2) only the bypass's own key and import inside .ifdef BYPASS (mount.s, and safe.s's store to bypassOn); test-bypass builds BYPASS=0 too; (3) VER_MAX once, in desktop.inc beside VERSION_TEXT, oldVer VER_MAX + 1, upBuf sized with .strlen(VERSION_TEXT); d49 shows the longest old version; (4) all NAMES_MAX places filled, the note only for an entry after them; s11u64 lists a folder of exactly 128 entries | IOCODE 0 bytes free, KCODE 2, CODE 5, overlay module 1 4 bytes: the next resident or write-back code needs room made first; gush.inc duplicates the FE numbers (engine.inc); g18's wc stalled once in the full run (#40) |
| 2026-12-10 | Twentieth sweep, before Beta 3, scoped to the new code since the nineteenth (601918e..): FE_VALIDATE (enginevalid.s, fevsect.inc, modules 143-148), gush validate (valid.s), the desktop's Validate (ctxmenu.s Ov_Validate), About moved to overlay 3 (about.s, digits.inc), FE_PALETTE and the task switch (palette.s, task.s modules 96, 149), ifconfig (net.s), gufetch (src/cmds/gufetch.s), names with "/" (enginepath.s Part and Top, list.s EntryR0/EscCh/EntryBack, errors.s, tree.s, open.s, gush parse.s, complete.s, console.s), the format numbers (settings.s Stamp, psys.s KeepOnly, inifile.s VerCheck, enginemount.s Head, hibernate.s header), autoexec.s, the harness hook (germanhook.py) | (1) autoexec.s skipped a line with an 8-bit index: a SETTINGS.INI line of 256 bytes or more hung the cold start (#41, found by s12u64); (2) enginepath.s Part: the first NAME_SLASH translation put its compare between the copy and the zero test, so every part ran to its length limit (g25); (3) the desktop still passed entryName as a path in tree.s DeleteItem and its folder case (d54); (4) FE_RENAME refused a "/" in a new name on GEOS drives, which GEOS allows; (5) a palette call from module 96 refetched the module and lost target and base (d53); (6) FE_VALIDATE on /e with A-D in use said "a disk error" (no slot to show E in); (7) gufetch's drive line was 39 columns with a native drive (the user's U64 screenshot); (8) tests: e1 had FE_COUNT as a fixed 40, gu64 shadowed its out() helper and took "netmask" for an interface, g25 left rm's question open, d52 read one byte too many | (1) r0 moved on per byte; (2) the zero test first; (3) EntryR0 there too; (4) the check dropped (the Ultimate's rename is another module); (5) PalLeave first, the switch's variables after it; (6) SysPath: WR_PR_ON for /e and /f; (7) NAME_W 10; (8) all four tests fixed | The resident kernal is full: KEXT 0 bytes free (taskPal took its last byte), IOCODE 0, KCODE 2, CODE 5; overlay modules 0, 9, 24, 102, 141 full, 95 and 109 2 bytes: the next kernal feature needs room made first (a module split, resident code moved out). The desktop core 8 bytes free and its INI overlay 4 full (it made room with one temporary-name rule): the Settings Compatibility page and further desktop INI keys need a module split. FindBank (enginevalid.s) uses a bank no drive uses without allocating it (the spooler's limit, drives, an image gone into checked; tasks, scrap and the desk accessory swap lie below FE_FIRST_BANK): fine while FE calls do not overlap |
| 2026-12-12 | Twenty-first sweep, before the Beta 3 release, scoped to the new code since the twentieth (d737405..f4042fc): Settings in groups with tabs (settings.s DrawTabs/PressTab/SetPage, chrome.s), the Compatibility and Language pages (pcompat.s), the rows moved from System and Serials (psys.s, pser.s), install mode (bypass.s InstNewDisk/InstDrive/FE_INSTALL, misc.s without the module, reudrv.s NewDisk), the backup choice (drvflags.inc BACKUP_LARGE, mount.s, enginesize.s Then, engineimg.s Show, busy.s backupAll), a document's folder (docfold.s module 150, sysdrive.s AppGate, y2k.s AppLoaded, rootmerge.s Up, appfind.s AppGo), BitmapLine and HorizontalLine's card count (graphics.s, load.s RepairJumpTab, #50, #51), engine.s Setup, the harness hook (installhook.py), docshots.py, gen_collage.py | (1) pcompat.s InstBoxes: in a build without the bypass module (BYPASS=0) FE_INSTALL answers DEV_NOT_FOUND and leaves r0L at $FF, which showed install mode as on; (2) dead after the rows moved to the new pages: pser.s LBypass, TOff, TOn, VBypass; psys.s CHAR_Y; (3) installhook.py had FE_INSTALL as a bare 41 | (1) an error from FE_INSTALL counts as off; (2) removed; (3) read from engine.inc; test-bypass, test-settings and tests/apps/installde.py pass | Budgets as at the twentieth, the resident kernal full: KDRV, KINIT, KIO, KVEC and overlay modules 0, 9, 24, 102, 141 0 bytes free, KLO 3, KBF 1; CODE about 30 bytes (the three docfold.s bytes and BitmapLine took their share); the desktop's APP 8 bytes, its overlay 4 full. GroupCount (settings.s) has no assert against TABS_MAX (a group of five tabs would overrun tabX); FE_DOCFOLD's armed folder is also swapped in when LdApplic only loads a program (bit 0 of r0L, the conformance case's CONFIGURE), harmless there |
| 2026-12-16 | Twenty-second sweep, after about ten feature commits, scoped to the new code since the twenty-first (f4042fc..c69601b; the user, 2026-12-16: new code only): the file box (filebox.s modules 152-162, dialog.s DBGETFILES, drvlist.s), the drive letters for listed programs (y2k.s module 163: Berkeley's and Werner Weicht's drive code), REU lending (lend.s, reu.s, task.s Free, init.s LendClear, spool.s IsEmpty/Fit, hibernate.s/hibresume.s the split check), [system] reu= and reumax= (mount.s), the serials from disk (module 139), bold and wide glyphs by bytes (text.s WideSetup/WideRows, DrawLine to module 135), the engine's plain-drive listing (enginedir.s, enginelong.s, engine.s Reopen), the desktop's count and sorting status (list.s, sort.s, panes.s Pwd, spool.s, note.s), Settings' Tasks, REU and File boxes pages (preu.s, pdesk.s, settings.s), safe.s, tools (geosdisk.py resize, apprun.py, mkimage.py) | (1) filebox.s Hold waited with `cmp frameCount / bne` for an exact frame: a step that took longer than the delay waited a whole wrap of the counter (about 5 s with the button held); (2) OvGetFiles checked keyVector twice; (3) dead `rts` after a `jmp` in filebox.s Date and safe.s; (4) comments that no longer matched: filebox.s header (modules, arrow parts), dialog.s DBGETFILES/GfDraw/GfPress/GfArrow; (5) the twenty-first's open point: GroupCount had no check against TABS_MAX; (6) docs/reference/ARCHITECTURE.md's module table ended at 150 (151-163 missing); (7) tests/drives/drvlettersu64.py read FE_TASK's X from a result area the started program loads over (94, 85, 8; once no return at all) | (1) wrap-safe: the frames since the start compared signed; (2)-(4) removed or rewritten; (5) settings.s Counts macro asserts every count <= TABS_MAX; (6) rows 151-164 added; (7) checks taskCur after the start; test-filedialog and test-settings pass (190 checks), drvlettersu64 passes on the U64 (all six Weicht programs) | Budgets: the resident KDRV and KVEC full, KBF 1 byte free, KLO 9; overlay modules 0, 9, 22, 24, 102, 141, 163 full (22 by one byte saved for FE_RMHIDDEN, #53), 114 1 byte, 90, 95, 109 2 bytes; the desktop's APP 6 bytes, OV6 613, OV9 214. #63 point 5 (Shift Lock): no mechanism found in the keyboard scan or the 1351 driver (Shift Lock only reads as Shift held); left for a hand test on the reporter's kind of machine |
| 2026-12-17 | Twenty-third sweep, before Beta 4, scoped to the new code since the twenty-second (3f9e359..cf92d56): hidden files on the stick (engineult.s module 164, FE_RMHIDDEN), gush rm -r, mkdir -p, cd -, echo -n, history (cmds.s, edit.s, files.s, tree.s, treewalk.inc), geosdisk.py's "/" (#48), italic and outline (text.s module 165, #52), the copy into an entered image (enginexfer.s, #49), Settings' folder choice, scroll bar and serial list (pdrives.s, sbar.s, pser.s; #64, #68, #58), the panes' disk names (pnames.s, #59), the disk's own order (sort.s, listin.s, list.s SortArrow, inifile.s, pdesk.s; #54), the full Info box (ctxmenu.s, #60), the room made in the desktop's core (PutWhole, FullSpan shared; the lsr flag clears), the test helpers (harness.py key_event, gushvice keys/until/taken) | (1) listin.s SortFlip took sortPrev from the BSS, which the desktop does not clear: the arrow from the disk's order (sort=off read at the start) could set a junk sort key, and SortSave then wrote a word from past SortWords into sort=; (2) couplings commented at one end only: ClockTick's `lsr` clears rely on taskRedraw only ever $80 (actions.s, list.s) and sortDue only 1 (listin.s); pnames.s Clip counts the letters as listin.s BuildSet; (3) pdrives.s comments still named the browser's scroll buttons; (4) checked, no change: pnames.s's OpenDisk on a pane's drive keeps the engine's folders (the engine keeps each drive's folder itself, folderT/folderS, and opens the caller's drive at the end of every call); the gush tree walk's error paths leave nothing open; (5) found and fixed during the day: gushvice's fallback for a first key not taken (AttributeError, 90d03dc) and the Info box after a failed FE_STAT (fileHeader another file's: the small box) | (1) masked to 0-3 (listin.s), the BSS comment in side.s; (2) comments at the writers and in BuildSet; (3) rewritten; full regression on the final code running | Budgets: the desktop's APP 20 bytes free, OV4 1, OV7 full, OV8 6, OV6 129, OV9 214 (the next desktop feature needs room made first); Settings' core about 1.2 KB, OV2 621, OV7 538; kernal module 165 3 bytes. Open: the Info box shows the comment, not yet editable; a word longer than a comment line loses the character at its break; #37/#38 closed after a few full runs |
| 2026-12-18 | Twenty-fifth sweep, the first by the code-sweep agent (a trial of the new setup; report build/sweep/2026-12-18.md), scoped to 355d272..720f7fc: the home device switch (mount.s module 166), Settings' bOwner and AskName (#76), the icon grid per pane and DrawOther (#77) | (1) mount.s Switch: a failed Read back to FindHome's device would leave `drive` on the other one; (2) panes.s SetGeom: one gridMargin for both panes relies on equal widths, unwritten; gridMargin BSS not cleared; (3) DrawOther draws without Sorted; (4) settings.cfg named %O.1 to %O.6 | (1) not changed: FindHome found that folder moments before in the same start; (2) comment added (harmless: only read after IconLayout set it); (3) not a bug: the other pane was sorted when read (DrawPanes); (4) fixed. The agent's report checked against the code: no confirmed bug, two comment fixes | Desktop OV7 and OV9 full, OV4 1 byte, OV8 2, core 38; kernal overlays 0, 9, 22, 24, 102, 141 full, INIT 44 |
| 2026-12-19 | Twenty-sixth sweep, by the code-sweep agent (report build/sweep/sweep-dnp-resize.md), scoped to the DNP resize before its merge: 3599a0f as merged in 727d2ba (engineresize.s module 167, desktop resize.s, infobox.s, tree.s Grow, gush files.s resize and Grow) and bd0c90c | (1) gush Number: value*10+digit wrapped above 255 (`resize -t 256` = fit, -t 300 = 44); (2) OvResize: the retry at the old size ignores its own error and drops the long-names setting; (3) Grow remounts in the middle of a copy (same-drive copy, the other pane not redrawn); (4) Grow repeats in 16-track steps without a question under gush -f/a; (5) the desktop has no own-drive guard; APP_SPARE ($7F40) shared by Info, DISK_PATH and Grow without an owner flag; duplicates DiskPath, IsWrite, GROW_TRACKS | (1) fixed (e8897fe, g10 checks it); (4) gush -f grows once, then asks (8a37c7d, the user's decision); (5) the desktop needs no own-drive guard (its overlays come from drive E, never a copy target), APP_SPARE's one-action rule written at both ends (8a37c7d); (3) not changed: copies go by path, so a remount between files is safe, and the copy's end redraws as before (hand tests 9-10 look at it); (2) open: module 167 has 2 bytes left, room first | Kernal module 167 2 bytes; desktop OV4 1, OV8 2, OV9 6, core 28, OV1 19; gush OV1 25; SPARE 3 |
| 2026-12-18 | Twenty-fourth sweep, before Beta 4, scoped to the code changed since the twenty-third (053daf7 plus the uncommitted fixes of the hand tests): the print hang (init.s, #71), the mouse driver's held release (mouse1351.s, #72), the left pane's line (listin.s RowRedraw, #73), Settings' choice rows (choice.s, #74), RETURN and the cursor keys in programs' file boxes (dialog.s DbKey, filebox.s OvGetFiles and module 162 Prev/Next/Show/Typed), the drive switch patch for geoMerge and geoSpell (y2k.s Caller, DrvClasses) | (1) init.s cleared the ROM's ENABL as a bare $02A1; (2) module 162's Show inverts the old selected row back without checking it is in the window: it relies on the scroll arrows keeping the selection in view (filebox.s @keep), commented at Show only; (3) checked, no change: DbKey's icon search returns Z clear past the last icon (bmi to the rts); Caller's subtraction uses the carry of the cmp #$20 before it and checks the high byte apart; ChoicePress's IniFind leaves tp (the row) alone; the held release resets relWait on every path that takes it; (4) found with the U64 test of hand test 2c: the apps DNP's geoWrite is a MegaPatch 3 version with no drive switch of its own (its Disk button), which GeoUltra leaves alone by design | (1) ROM_ENABL in hw.inc; (2) the comment at @keep too; (4) drvbtnu64.py checks that behaviour, the manual says so | Budgets: kernal module 163 1 byte free, INIT 44, the input driver 18, module 162 128; the desktop's OV8 2 bytes (RowRedraw's 4). Open: full regression on the final code before the release |
| 2026-12-03 | Eighteenth sweep, scoped to the new code of 2026-12-02/03 (f6b2e8f..f6545c7): the text fast path and FullCards (text.s, graphics.s), the menu in module 133, the 1351 driver's release, direction and edges, the file box's empty list (dialog.s), y2k.s (modules 134), mount.s's Match, rootmerge.s's parent search, BitmapClip in module 135, FE_PDFCOL (enginepdf.s, modules 136-137), GU PDF's driver and scripts | (1) FE_PDFCOL's OpenPdf returned an error with the PDF still open when the OPEN worked and the SEEK failed (the Ultimate's one open file blocked); (2) the parent folder search followed parent links without a limit: a damaged image with links in a loop would hang every font and desk accessory search; (3) Y2K: y2kOn is cleared only in LdApplic, checked: the desktop starts through FE_RUNSYS/GetFile/LdApplic, so no scan stays on | (1) the caller closes (f6545c7); (2) UP_MAX 16 levels (upLeft, KCODE) | U64 suites: e3u64's names with : and * (error 13) and gu64's mkimg mounted on /d fail on the build before 2026-12-02 too; gu64's cp failures were drive A not being test/GEOS64.D81 (the guard now checks the image) |
| 2026-11-14 (2) | Thirteenth sweep, about a dozen feature commits after the twelfth (0f7c5e6..d0ad3c0): disk images as folders (engineimg.s, modules 88-90; sysenter.s HideE, HDrive, HMark, Usable), the DNP size at mount (enginesize.s, module 91), long names off per drive (enginelong.s OvShort, enginemount.s OvInfo now module 69, Line; mount.s SizeOption), [system] legacy= (mount.s), the desktop's open.s and errors, menu shortcuts (desktop.s Shortcuts), the hidden inactive selection (list.s IsSelected), icon colours by type (iconview.s Tint, gridTop; themefile.s, theme.s, themedef.inc), Settings' Theme page part (ptheme.s), the REU page (preu.s), the Drives page (pdrives.s), the splash's version (mksplash.py). Scans: unused imports over src/kernal, src/desktop, src/settings, now with the included files read too (the old scan missed symbols used only in .inc files and so could not check the kernal), the assembler's warnings, budgets, buffers against their longest input, the U64 tests' defaults | (1) FE_MOUNT accepted an image another drive already had (older; the Drives page's browser made it easy): two REU copies of one file would write over each other. (2) 22 unused imports in ten kernal files (most older; enginesize.s and sysenter.s from this round). (3) The older U64 tests (e3u64, e4u64, mntu64) booted whatever cartridge the U64's flash held unless given one: a test of today's build ran an older one (as gu64.py did before). Checked without findings: the Drives page's paths (bpath 128 for FE_HOME's 32 and Join's bound, tpath 146 for 63 + ',tracks=255', names cut at 47 or left out), ReadDir closes its handle on every path, the image's REU copy (the path at $01:1A00, feInfo kept at $1A40 around every nested call, dropped by a writing call, a mount and a resume), Shortcuts run again at every start (the x found anew), Tint's colour for a type not set | (1) module 65 Twice: refused with FE_MOUNTED (the drive being mounted again, a resize, not counted); mntu64.py checks it (A's image onto /d), the Drives page says 'Another drive has that image.'; (2) removed (the kernal builds the same); (3) the cartridge defaults to build/geoultra64.crt | Budgets: kernal modules 22 (2 free), 69 (4), 90 (4), 24 (14), 81 (15), 70 (29), 65 (38), INIT 38, KEXT 26; the desktop core 363, overlay 4 199; Settings' overlays 5 348, 6 2.6 KB, 7 771. The nested overlay depth of an image path is about four calls deeper (24, 88, 90, 68 and the Ultimate's folder change): not measured on the U64 yet. d9 still occasionally slow in the full suite. Not re-read: the kernal outside the files named, gush, tools/dev/video |
| 2026-11-14 | Twelfth sweep, scoped to what changed since the eleventh (01503ac..04da09d): kernal module 77/79's reading of SETTINGS.INI in parts (enginentp.s), Settings in the theme (src/settings/chrome.s, settings.s, settings.inc; the Dialog calls in psys.s and ptime.s), the theme delete (ptheme.s DeleteIt, chrome.s InUse, DeleteTheme), the desktop's reversed sort and column headings (sort.s Keys and Lead, inifile.s DeskRead and SortSave, theme.s ClockTick's sortDue, list.s Header, HeadBold, SortArrow, listin.s SortUnder, SortCol, SortFlip, NewSort, the arrow among the letters), the places' list for two panes (listin.s PlaceMenu, MenuGo, MenuRun, NewItem, PutItem). Scans: unused imports and exports over all of src/desktop and src/settings (a script), buffers against their longest input, the assembler's warnings on a full rebuild, budgets | (1) Deleting a copied theme that was never saved did nothing: it has no file yet, FE_DELETE gives FILE_NOT_FOUND, and DeleteIt kept the name in the list. (2) Unused imports and exports: 14 in ptheme.s and 14 in chrome.s left by the move to chrome.s; in the desktop, 11 imports and 15 exports (some older than the eleventh sweep, whose scan missed them), and inifile.s's header still named side.s's Store. (3) listin.s's warning "Didn't use zeropage addressing for ROOT_LEN" (used before its definition; older). Checked without findings: module 77's Part and Whole (the tail kept, a later read's error taken as the end, a line longer than TEXT_MAX ends the reading), module 79's Keep; chrome.s's buffers (buf 48 for the 32-byte home path plus THEMES, name 64 for FE_READDIR's 61, the delete question at most 36 of buf's 48), Colours' interrupt state and CPU port; DeskRead's "-" (the flag kept on the stack around Pick); SortSave's sortVal (6: "-" and four letters and the zero); PlaceMenu's items (ITEMS_MAX 12: up to 5 drives, 4 roots, favourites cut off), rpath (ROOT_LEN + 2 for "/", 7 characters and the zero) | (1) DeleteIt takes FILE_NOT_FOUND as deleted: the name goes from the list; U64 test s46u64.py gained the case (an unsaved name put into the list, delete, Yes), all 9 checks pass. (2) removed; the desktop and Settings binaries are byte for byte as before. (3) ROOTS_MAX and ROOT_LEN defined before ReadRoots | Budgets: the desktop core 806 bytes free (BSS to $4CD9), overlays 4 (inifile) 238, 8 (listin) 546; Settings' core CODE to $1AA3, overlay 5 827 bytes free, 4 842; kernal modules 77 438 and 79 477 of 496. d9 still timing-flaky in the full desktop suite (passes alone). Not re-read: the kernal and gush outside enginentp.s, tools/dev/video (tools for the video only) |
| 2026-11-13 | Eleventh sweep, scoped to what changed since the tenth (the user agreed to keep the budget for the video): GeoUltra Settings (all of src/settings), the desktop's INI code on ini.inc (inifile.s), the pane letters and roots list (listin.s), the error texts (errors.s), the image refusal (tree.s), kernal module 87 (drvlist.s) and the dialog (dialog.s), the root merge and E's desk accessories first (rootmerge.s, sysdrive.s), the clock (enginesys.s, hibernate.s, info.s, src/inc/clock.inc), ini.inc's segment and iniSkip. Scans: imports and exports no longer used (a script over all modules), files and handles closed on every path, interrupt state, flags shared across modules commented at both ends, budgets | (1) The desktop core had 0 bytes left. (2) The kernal's NTP module reads only SETTINGS.INI's first 511 bytes (enginentp.s TEXT_MAX): a longer file can hide [time] from it (the server at boot silently not asked). (3) Unused imports and exports left from the changes (drvlist.s, dialog.s, listin.s, inifile.s, ptheme.s, psys.s). Checked without findings: ReadRoots closes its directory on every path; clock.inc restores the interrupt state; iniSkip set before the first lookup in both programs; lettersDue and gfDrvPick commented at both ends; module 87's reading of the dialog table (command at dbIndex - 3) | (1) the INI limit 2048 instead of 3072 in the desktop, Settings and gush (the files are about 130 bytes): the core has 1024 bytes free; (3) removed | (2) fixed 2026-11-14: modules 77/79 read the file in parts of 511 bytes, whole lines parsed, the unfinished last line carried into the next part; module 79's line skip also passes lines over 255 characters (it looped on them); U64 test gu64.py ntp_long (1125 bytes with ntp= across byte 511, exactly 511 bytes); modules 77 438 and 79 477 of 496 bytes. Budgets: kernal CODE 0 bytes free, IOCODE 0, KCODE 2, KEXT 31; module 15 ~100, 17 ~100, 87 ~260; the desktop core 1024, overlays 4 (inifile) 353 and 8 (listin) ~1.2 KB; Settings' overlay 5 28 bytes. Not re-read this time: the kernal and gush outside the files named, tools/ |
| 2026-11-12 (2) | Tenth sweep, at the end of the two-pane step (12 feature commits after the ninth): the context menu and Info (ctxmenu.s, overlay 7), the menus and keys, overlay 8 (listin.s: list input, drag and drop, the drop marker, ListEnd and SelAll), two panes (panes.s, list.s's pane state and split status line, desktop.s DropDo), panes= in SETTINGS.INI (inifile.s), the tests d13 and d14u64. Only src/desktop changed since the ninth; kernal, drivers and tools carried over. Scans: the overlay rule over every overlay's code and the core routines it reaches (a script over the sources: no overlay reaches another overlay's stub), interrupt and CPU-port state, buffer bounds (Info's lines, EntryPath into dropPath, the favourite's copy), header comments, budgets | (1) The drag sprite had no colour set (the kernal sets sprites 0 and 1 only). (2) A click in one pane and a quick click on the same row number in the other counted as a double click. (3) A drop into the folder it came from (its own drive's sidebar line, the other pane on the same folder) pasted onto itself. (4) Clarity: SelAll's comments on the old 256-byte selection, dropAt in the core though only overlay 8 used it, panes.s's header, the sidebar search duplicated in desktop.s Press and listin.s SideLine. Checked without findings: ctxmenu.s's sei sections all end in plp, Info's lines bounded (name 26, class 20, lines 40); SwapPane's parts within their pages; EntryPath bounded at 255; the paste path uses only text's first 256 bytes (dropPath at text + 1024) | (1) blue as the pointer; (2) PaneSwitch ends a pending double click; (3) SamePath, the other pane's whole path fetched; (4) comments and the assert on SEL_LEN, dropAt into overlay 8, a cross-reference at both ends of the sidebar search (one routine would need an overlay call from Press or room in the core) | C=T and C=M with both panes on the same folder still paste onto themselves (a FILE_EXISTS question; the guard would need core room). The icon view has no drop marker. Budgets: the desktop's core ends at `$4FCF` (48 bytes free); overlays 1-8: 3.0, 2.8, 0.9, 1.4, 1.4, 1.7, 2.0, 1.7 KB of 4 KB; REU bank 6 as in P1 (overlays `$0000-$7FFF`, history `$8000`, icon cache `$9000-$FDFF`, generic icons `$FE00`); kernal modules as in the eighth sweep |
| 2026-11-12 | Ninth sweep, about ten feature commits after the eighth: the right button (mouse1351.s, info.s), the toolbar (toolbar.s, tooldraw.s, overlay 5), the history (history.s), the toolbar's theme colour, the icon view (iconview.s, tools/dev/mkbigicons.py), menus and dialogs in the theme and the frame (theme.s, list.s Frame), Ultimate files (tree.s OneCopy, mount.s's dialog, list.s SizeKB), the sort (sort.s, overlay 6), the moves of the built-in themes and scratch into overlays 1 and 4, the boot ROM's trigger write; the new tests (d9, d10u64, d11, the d-tests' sorted positions). Scans: the overlay rule (no overlay calls another overlay's stub or a core routine that loads one: Draw, Redraw, Back, View, FavAdd, Theme, Toolbar, SideLoad, SortNow are only reached from MainLoop code), the sort run from appMain (safe: DoDlgBox clears appMain while a dialog runs, dialog.s), header comments, budgets | (1) Found and fixed during the period, in their own commits: the boot ROM's REU trigger wrote $30 into the input driver at $FF00 (7475801); d8u64 refused to run with a user's SETTINGS.INI and now keeps and restores it. (2) Clarity: the toolbar's action routines had no header comments. (3) A considered guard (sort only at the top-level MainLoop's stack) turned out not needed (dialogs clear appMain) and was not kept; the reason is a comment in ClockTick | (2) headers added | Budgets: the desktop's core ends at `$4FDC` of `$4FFF` (35 bytes): the context menu needs room made first (candidates: open.s's program and document starting, the sidebar's list drawing, desktop.s's menu building, as overlays where no overlay calls them); overlays 3.0, 2.8, 0.9, 1.3, 1.0 and 1.7 KB of 4 KB; REU bank 6: overlays `$0000-$5FFF`, generic icons `$7000`, history `$8000`, icon cache `$9000-$FFBF`. Kernal modules as in the eighth sweep (61: 3 bytes, 22: 4, 27: 6, 49: 8); the input driver `$109` of `$17A` |
| 2026-11-11 (3) | Eighth sweep, part 2: the D7a code read again line by line against the checklist: theme.s, themefile.s, icons.s, list.s's progress line and RUN/STOP check, the desktop's ovl.s, errors.s, src/inc/ovlcore.inc, tools/dev/mkicons.py; buffers measured against their longest text from the link map (build/desktop/desktop.lbl) | (1) Overflow: clockText 24 bytes, the 12-hour text at 10-12 o'clock 26 with its zero: the theme's name (curName, right after it) became "m". (2) The clock's clear started at x 200, the right-aligned text further left: pixels of a wider text stayed. (3) Overflow: stBuf 48 bytes, the progress line with a 5-digit block count 49. (4) A theme file the desktop writes can reach ~900 bytes, ThemeLoad read 600 (a palette at the end cut off). (5) Clarity: a magic 1 for the solid title bar, ovl.s's header (records 1 to 3), a dead `ldy`; mkicons.py drew broken or clipped icons for a bad width or a long label without a word | (1) CLOCK_TEXT_LEN 26, d5.py checks curName after the 12-hour clock at 12:42 (fails with the old buffer); (2) cleared from the last text's left edge; (3) ST_BUF_LEN from its parts; (4) FILE_MAX 1024, asserted to fit the INI text it reads into; (5) ST_SOLID, header, removed; mkicons.py refuses both | Tests: test-desktop 57 (VICE), d7u64.py 12 (U64). The eighth sweep is complete |
| 2026-11-11 (2) | Eighth sweep, part 1, after D7a (themes, theme files and palettes, busy pointer and progress line, the desktop's VLIR overlays, recursive copy/move/delete, Ultimate-to-Ultimate copy and move, library 1.4.5/1.4.6). The user's four extras (DESKTOP.md): (1) one folder walk for gush and the desktop, (2) FE_NTP tried twice, (3) Ultimate copies within one folder, (4) room in the desktop's core. Scans over src/desktop, src/gush and the engine modules: FE_OPEN/FE_OPENDIR handles stored before `txa`; `sei` only after `php` with its `plp` (or a deliberate `cli`), the CPU port saved and restored; budgets from build/*.map | (1) Maintainability: gush's tree.s and the desktop's tree.s held two copies of the same walk, grown apart (the desktop's own error and progress handling, gush's path checks). (2) FE_NTP gave up after one lost UDP answer. (3) A copy within one Ultimate folder, or under another name into a folder holding the source's name, was refused (FE_NOT_SUPPORTED). (4) The desktop's core had about 110 bytes left, too few for the toolbar, the right button and the history. Scans: no findings | (1) src/inc/treewalk.inc with hooks (WalkFile, WalkFail, WalkFailDst, WalkSkip); a folder that cannot be made is now reported about the target (cec1c4a). (2) two tries (27ae7ae). (3) module 85 through GU.TMP at the volume's top (4faa66f). (4) the INI files into desktop overlay 4 (650d930): the core ends at $4B3A, 1221 bytes free | Budgets: kernal modules 61 (3), 22 (4), 27 (6), 49 (8), 10 (13), 2 (14); 84 at 421 and 85 at 437 of 496; desktop overlays 2.2, 2.7, 0.8, 1.2 KB of 4 KB; gush's core to $4A38, HIGHBSS to $7E72. Tests on one build: VICE engine 128, desktop 55, gush 188, conformance 301 and 28 (1581); U64 engine 113, gush 48, du64 12, d6u64 9, d7u64 12, d8u64 5. Part 2: the row above |
| 2026-11-11 | Seventh sweep, after desktop D6 (ten feature commits since the sixth: D5a, D5b, the themes design, gush's handle fix, the desktop's fixes of 2026-11-06, D6, the default switch and the cold start without the banner, the REU driver's empty drive). Read again: all of src/desktop (desktop.s, list.s, open.s, actions.s, side.s, mount.s), the changed kernal parts (init.s, mount.s's settings, sysdrive.s, reudrv.s's Locate), gush's hist.s, redir.s, sysset.s. Scans: every FE_OPEN/FE_OPENDIR handle stored before `txa` (all of src); every opened file or folder closed on each path (desktop); buffers against their longest input (path 256, entryName 63, the favourites' 64-byte slots, iniPath 48, the INI text 3073, the mount dialog's lines 12, ejectName 64; FE_MOUNT itself refuses a path over 63); the CPU port and interrupts (list.s Modifiers: saved, restored); the desktop's zero page ($80-$87, 8 bytes); coupling commented at both ends (REU banks 1-4 entries and 5 clipboard; mount.s on actions.s's full and Append); budgets | (1) Maintainability: the six desktop modules defined their own copies of 68 constants (entry points, engine functions and kinds, layout), two names with different values (INFO_LEN 16/64, NAME_LEN 61/17). (2) list.s: an unused label; ListRead ignored FE_PWD's error without a comment. (3) The kernal: a stale "instead of the banner" comment, MainLoop imported by init.s and no longer used. Found and fixed before, in their own commits: the mount dialog's lines (Y lost in NamePart), the REU driver's empty drive (the desktop could not start without an image) | (1) src/desktop/desktop.inc, the clashing names renamed; the desktop byte for byte the same; (2), (3) fixed | Budgets: vectors 0, BFCODE 1, the driver area 1 (DRIVER and DRVEXT 5 below KEXT), KLO 3, IOCODE 8, CODE 18; modules 61 (3), 22 (4), 27 (6), 49 (8), 43 (12), 10 (13), 2 (14); the desktop to $360F of $5FFF. Open: the desktop's progress line and recursive delete (D4); the dispatcher's room for new engine functions (2 more); the writer that damaged GU Folder on the test D81 (DESKTOP.md "Open bugs"); the mount dialog has no VICE test (no Ultimate files there) |
| 2026-11-06 (2) | Sixth sweep, after 13 feature commits since the fifth: drive E as a native image and `/e` (module 81, the engine's path, handles, root listing), the driver's ROM window guard and module 82, gush's keys, history recall and drive switch, the desktop D1-D4, `tools/dev/sysreloc.py`'s DNP mode, `mkappsdnp.py`'s strict option. Scans: CPU port and interrupts in the new code, FE_OPEN/FE_OPENDIR with their FE_CLOSE, buffers against their longest input (the desktop's paths, names, clipboard; drives.s's slots), coupling commented at both ends (H_DRIVE's bit 7 for E; the desktop's REU banks 1-4 entries, 5 clipboard; ownDesk between mount.s, sysdrive.s and load.s), budgets | (1) The desktop's path join (srcPath, "/", a name) had no bound on a 256-byte buffer. (2) desktop.s kept constants of code that moved to list.s, and its header described D1 only. Found and fixed before, in their own commits: the driver's ROM window (the deskTop hang), the overlay slot as a string's home (EnterDeskTop's name), the matrix read without I/O (the desktop's clicks), `dir2Head` across E's header load | (1) bounded at 255 characters (an over-long path fails in the engine with an error shown); (2) removed, header rewritten | Budgets: the dispatcher (module 22) 4 bytes, KCODE 3, CODE 19, the driver area 11, INIT 43, module 81 97; gush's core to `$4A0C`, high area to `$7E72` (205 bytes); the desktop to `$18C9`. Open: the desktop's progress line and recursive delete (D4); the dispatcher's room for new engine functions (2 more) |
| 2026-11-06 | Fifth sweep, end of gush step 3: what changed since the fourth (gush step 3: variables, redirection, scripts, control flow, pipes, the history file, the VLIR overlays, completion, external commands, wget and ifconfig; `src/cmds` and wc; engine module 80 `FE_UCI`; `tools/dev/vlircvt.py`; the gush tests). The kernal outside enginenet.s and the dispatcher's table is unchanged since the fourth and was not re-read. Scans: interrupts and the CPU port (php/sei/plp, `$01` saved and restored), every FE_OPEN/FE_OPENDIR with its FE_CLOSE on each path, buffers against their longest input (wget's host, name, request and status line; the module's 4 KB; completion's names; `.cvt` names), overlay data set before use (it survives while the overlay stays), no call from one overlay into another (`gtables.py`), budgets | (1) The `sta`/`bne` trap in the statement and stage scanners (3.5, fixed then). (2) A pipe read's limit compared the low byte only (3.5). (3) gush's test helper took the last of two labels of one name (a module's own `lineLen` over the editor's). (4) wget: the socket's close reported errors after a finished download; a status line shorter than 12 characters was read past its end. (5) Maintainability: the info-block, kind and open-mode constants and the transient area defined again in up to eight files. (6) GUSH.md's memory section described two overlays | (1)-(4) fixed (3.5, 3.7, 3.9); (5) one definition each in gush.inc; (6) rewritten | Budgets: gush's core to `$480E` (2 KB below the transient area), overlays 3.3, 2.4, 0.9 and 2.9 KB of 4 KB; zero page to `$9F` of `$DF`; HIGHBSS to `$7D72` of `$7F3F`; all eight application REU banks in use (bank 7: the overlays, 16 of 64 KB). Kernal: module 22 12 bytes (6 functions), module 80 162 of 496; the others as in the fourth sweep. Drive E is not reachable by path yet (`/e/bin` in PATH finds nothing): modules there need that engine step. `ping`/`host`: not possible with the Ultimate's network target |
| 2026-11-05 (2) | Fourth sweep, end of gush step 2: what changed since the third (engine E4: CVT, Ultimate streams, mount/umount/FE_MOUNTINFO, mkimg; FE_TURBO, FE_HOME, FE_SETTIME, FE_REBOOT, FE_NTP; the boot's turbo=N and NTP step; gush sys.s, sysset.s, the mouse; the U64 tests). Scans: carry kept in multi-byte loops (after FE_NTP's cpx find), self-modifying code in overlay modules (after FE_READ/FE_WRITE's), header comments; every Ultimate file opened in modules 56-79 checked for a close on each path; stack measured on the U64 (mount, write-back, mkimg, ntp, CVT: nothing below $0190, at least 144 bytes free); gush's buffers (imgPath, diskName, iniPath, the SETTINGS.INI text) bounded | (1) gush mkimg's type table read "6788" for "678n": dnp unknown. (2) turbo -s: the [system] match turned "[" into "{" (a second [system] added), and a file without a final line end got the new lines glued on. (3) Module 67 had its own copy of the home-folder code. (4) The dispatcher (module 22) had 8 bytes left, 2 per function, and an unused entry. (5) Five routines without a header comment | (1)-(5) fixed in their own commits, with U64 checks for (1) and (2) | A shared send-without-data helper (copied as Send/Exec in modules 45, 56-58, 67, 70, 71) does not fit feult.inc: module 61 has 3 bytes free. The dispatcher: 14 bytes, room for 7 functions; step 3 moves its table out when it needs more. Budgets: BFCODE 1, KCODE 3, DRVEXT 8, IOCODE 8, CODE 23, INIT 81; modules 61 (3), 15 (5), 27 (6), 49 (8), 43 (12), 10 (13), 22 (14), 2 (14), 37 (16), 57 (18), 66 (20), 75 (22); 80 modules. gush: 10.3 KB code, BSS to $4C1D |
| 2026-11-05 | Third sweep, end of gush step 1.6: what changed since the second (file engine E3 and L, `src/gush`, GU Folder's gush button, the U64 and gush test drivers); stack depth measured in VICE (`cp -r` five folders deep with a long name: 164 bytes of stack left below MainLoop's); segment budgets from `build/*.map` | (1) Rename on the Ultimate (module 43) built the RENAME command in `uCmd` first and checked its length after: two long names ran into `dirEntryBuf`. (2) gush's program start copied a word longer than a name into its path without a bound. (3) Dead symbols `FE_UNAME_MAX`, `KEY_BS`, `firstPath`. (4) `gu64.py` never removed the old gush from drive A's test image (c1541's `-delete` does not match GEOS's lower-case names) and fetched the image while a write-back was pending, so the U64 ran an old gush | (1) both names measured before the command is built (`Fits`); (2) a word longer than a name is not looked for on the drives' roots, the copy bounded by the check; (3) removed; (4) old copies deleted through GeoUltra, the test waits for `wbPending` 0 before it touches the image | Budgets tight: BFCODE 1 byte free, KCODE 3, DRVEXT 8, IOCODE 8, CODE 23; overlay modules 15 (5 free), 27 (6), 49 (8), 43 (12): new kernal work needs new modules, not growth of these |
| 2026-11-04 | Second sweep, the first with the maintainability criterion: everything changed since the first (folders and 1581 partitions, root merge, DNP resizing, write-back retry, overlay addressing, `tools/dev/sysreloc.py`, `tools/mkappsdnp.py`) read in full; the rest of `src/` checked for duplicated constants and drive-type logic and for segment budgets | (1) RemoveDir on a 1581 freed any CBM partition at sector 0, also one that is no sub-directory or not formatted as one. (2) GetCurDir on a drive without folders returned X = the device number instead of 0. (3) SetGEOSDisk inside a 1581 partition searched for the border block from track 40, not from the partition. (4) `tracks=` in MOUNTS.INI wrapped above 255 and accepted 0-1. (5) Maintainability: the drive-type check written out in five places, the 1581 helpers (sizes, validity, BAM entry) in three copies, the drive flags in four files and `SLOW_BANK` in two; a comment naming the wrong module; two deliberately ignored errors without a comment; the folder file's header described native folders only. (6) Budgets: `CODE` 6 bytes free, `KCODE` 3, `IOCODE` 8, `KEXT` 1, `DRVEXT` 2, module 15 5, module 2 14. (7) `sysreloc.py` looped forever on a directory chain that loops | (1) RemoveDir checks as SetCurDir (whole tracks, track 40 outside, header "D" linked to t/3), new test case. (2) X = 0 with r1 = 0/0. (3) from the directory track. (4) bounded (2-255, else no resize). (5) `IsType`/`Is1581`/`Native` in `foldershared.inc`, `part81.inc` and `bam81.inc`, `drvflags.inc`; comments fixed. (6) The dialog box drawing and recovery moved into module 11: `CODE` 105 bytes free. (7) refused with a message | (6) the other resident segments stay nearly full: the file engine (phase 3) must cost almost no resident bytes (one dispatcher entry, not a stub per call), and moving more rarely used routines out of `KCODE`/`IOCODE` stays open. The rest of `src/` (unchanged since the first sweep) was not re-read line by line |
| 2026-10-30 | All of `src/kernal`, `src/drivers` (buffers, UCI open/close and error paths, interrupt state, overlay rules, stack use, segment budgets); `tools/` read for the same | (1) The write-back ignored SEEK/SAVE_REU errors and cleared the change map and flag anyway: a failed write (stick removed, file write-protected, stick full) lost the changes silently. (2) `UciData` copied any reply in full: into `SCRATCH` (one page before the mount table being built) a long reply (control `$50`'s log) could overwrite the table. (3) Menus with more than 15 items or 4 levels, more than 20 processes or sleepers overrun their tables, as in GEOS 2.0 (the application's responsibility there too). (4) Segment room: `CODE` 1 byte, `KCODE` 3, `IOCODE` 12, overlay module 15: 5. (5) Stack: an application start uses about 104 bytes (the gate's saved r0-r15 and the speed list) plus overlay frames. (6) `irq.s` imported `WbCheck` unused. Checked without findings: every UCI file opened in mount, write-back and hibernation is closed on every path; `sei` always with `plp` or a deliberate `cli`; nested overlay calls keep their values resident | (1) a failed write keeps map and flag and is tried again after 5 s (`RETRY_DELAY`); (2) `UciData` stops at `dataLimit`; (6) removed | (1) verified on the U64 the same day (see "Verified on hardware"). (3) clamps once there is room. (4) partly done the same day: module addresses computed instead of tables, 55 bytes of `CODE` freed and new modules free of resident cost; moving rarely used `CODE` routines into modules stays open. (5) watch with new stack users |
| 2026-11-19 | Fifteenth sweep, 67 commits after the fourteenth (092d615..136e47d, about 12,800 lines in src/ and tools/): printing (src/printer: epson.s, mps.s, pdf.s, prnserial.inc; the desktop's prnult.s), the spooler since part 4 (spool.s modules 105-120), the drive swap (drvswap.s), document and image handling in the desktop (appfind.s, imgpath.s, open.s), system fonts (sysdrive.s modules 116, 123-125, mount.s modules 121-122, fontblk.inc, enginepath.s `/f`, hibernate.s cold keys, enginesys.s FE_REBOOT Y = 1; the desktop's fontact.s, ctxmenu.s, list.s; Settings' pprint.s), and the PC tools (geosdisk.py, gwtool.py, gwdocx.py, docxgw.py, gwmd.py, mdgw.py, gptool.py, mkgeosfont.py). Scans: budgets from the maps against the configs (areas under 64 bytes free), engine calls whose X is not looked at, added sei/cli/php/plp and CPU port writes, every FE_OPEN/FE_OPENDIR/FE_MOUNT with its close or unmount on each path, buffers against their longest input in the new code, routine headers, unused Python imports (pyflakes could not be installed: a short ast check instead), the tools' tests | (1) fontact.s ignored FE_UMOUNT's error: an install or uninstall whose FONTS.DNP could not be written back still said "Done", and the import asked to restart. (2) fontact.s's fPath (48 bytes) was shorter than its longest use (home up to 31, "fonts/", a 16-character name, ".cvt": 58). (3) The PDF driver dropped FE_CLOSE's error (a file not completed on the Ultimate went unnoticed). (4) Desktop overlay 3 was full (2 bytes) with the font code. (5) Unused imports: e5noslot.py harness, docxgw.py re, gwtool.py read_cvt. Found during the font work and fixed then: prnult.s made a "print" folder in the current folder without a home folder (d2, d11 failing since db83bab); a cold start kept an earlier session's print queue (spool.s module 105) | (1) Fin and the import take the unmount's error (no question when FONTS.DNP was not written); (2) 64 bytes; (3) End keeps the first error, a failed close included; (4) fontact.s moved to overlay 7 (with ctxmenu.s, where install and uninstall start): overlay 3 1.3 KB free, overlay 7 34 bytes; the room for (1) from dropping Join's and Cvt's 16-character limits (a GEOS directory's names are never longer); (5) removed | Budgets: kernal modules 24, 102 (0 free), 114 (1), 109 (2), 61, 90, 113 (3), 22, 69 (4), KDRV 1, KINIT 9, KBF 1 (the kernal's areas are packed by design; KIO, KLO, KVEC fixed); the desktop core 59, overlay 7 34; gush's zero page 60. Many labels in the menu tables and the desktop's menu handlers share one comment (older code, not changed). Not re-read line by line: epson.s's Build chain beyond its tests (epsonspeed, epsondirect, ep1 compare dot for dot), the spooler modules 107-114 (tests sp1-sp6, hibspoolu64, hibprintu64), tools/fonts, the TeX Gyre font sources (third-party, their own licence) |
| 2026-11-20 | Sixteenth sweep, before Beta 1, scoped to the 25 commits after the fifteenth (99156d6..a205c0d): the serial numbers (serials.s modules 126-127, the Settings Serials page pser.s, the desktop's refusal question and geoLaser pickup in pickup.s), GU PostScript (src/psw: out.s error paths and buffers in full; layout, emit, font, picture and realtext by their tests), the samples and gwgen, the moves of docs/ and tools/ (paths). Scans: registers against HG2G for the new jump table work, buffers against their longest input (pickup.s, pser.s, psw out.s), every FE_OPEN/FE_OPENDIR with its close, errors not looked at, budgets from the maps; and a full regression in VICE (16 suites) after the moves | (1) GetSerialNumber destroyed r1-r3L (serials.s Lookup's REU fetches; HG2G: A only). (2) pser.s NextLine ended a class at CR but not LF, and read past the text's end on a last line without a newline: a SETTINGS.INI saved on a PC with LF endings showed garbled rows and "remove" missed its line. (3) pickup.s: a failed delete after the copy was ignored without a comment; MoveAll changed `found` to reuse NameAt. (4) Test suites broken by the portability commit (localcfg used before its import in 19 scripts) and stale since drive E grew (d3: gush below the visible rows; g20: ls /e no longer fits the screen; sysfont: the font no longer fits E's stored tracks) | (1) kept in the module scratch and put back (module 127: 6 bytes free), serials.py checks it; (2) LF ends a class too, both loops bounded by the bytes left (Rest), s9.py has an LF text case; (3) a comment, NameAt takes X; (4) imports at module level, d3 by cursor keys, g20 by test -f and ls | wc, sysfont's test drive leaves out GU PostScript and the PDF data files | Open then, done the same day: GU PostScript's partial .ps after a failed run (deleted now, OutDelete); the geoLaser pickup on the U64 (pickupu64.py all passed, after the cold start's fix of the refusal note); a conformance case for GetSerialNumber's registers (302 cases). Budgets: kernal module 127 6 bytes; desktop overlays OV6 87, OV4 92; Settings OV5 348 |
| 2026-11-25 | Seventeenth sweep, scoped to the 31 commits after the sixteenth (928db47..d6a9dde): the hand-test fixes (reboot through the cartridge, hibernate now, the GeoUltra submenu, the print band clamp, pictures at 144 lines, SetNextFree's owner, close task, the delete-button drop, two panes, GU PostScript's progress), the clean-room rewrites (twelve routines, NextDay, the 1571 BAM), the PC tools fixed after trying the tools manual, the test and deploy safeguards. Scans: budgets from the maps, hidden couplings across modules, registers left behind against GEOS 2.0 (conformance), comments and documents against the moved code, which tests the suites run | (1) Budgets: the resident kernal is full (KLO 2 bytes, KIO 1, KHI 4, KDRV 1, KBF 1, KINIT 9); modules 0, 22, 102 have none, 97 3, 15 6, 95 10; desktop core 82, psw 16. (2) Hidden couplings: FindFTypes left r6 three bytes low and three places added it back (sysdrive.s twice, rootmerge.s); new couplings since: InitTextPrompt's code in module 100 after dialog.s (link order), bamDrive between DirHead and SnfOwner, the desktop's task name kept empty by its class prefix "GU D". (3) The rewrites changed registers GEOS 2.0 leaves (OpenRecordFile, InsertRecord, SetRecordTS). (4) ARCHITECTURE.md's module table ended at 80 (modules 81-127 undocumented). (5) Six VICE desktop tests existed but were not in test-desktop; d30 compared through dithering. (6) U64 tests that write onto drive A trusted MOUNTS.INI (they wrote into the samples D81 on the SD). (7) The deploy could replace mounted images under a running session | (1) room made where needed (InitTextPrompt into module 100, NextRecord into CODE, Dsdiv's end a branch); (2) FindFTypes leaves r6 at the next free name, the three compensations gone, documented at both ends; the new couplings commented at both ends; (3) the registers as GEOS 2.0 (conformance 304/304); (4) rows 81-127 added; (5) d28, d30, d31, d33, d35 in the suite, d30 compares RGB; (6) feu64 require_test_drives; (7) make deploy stops while GEOS runs (tools/dev/geosup.py) | Open then, done the same day: room in the resident kernal (InitGEOEnv, InitMachine into module 100, GetFreeDirBlk and AddDirBlock into module 82, UpdateRecordFile into CODE: KCODE 156 bytes free, IOCODE 77, CODE 32, the driver 160); e3u64's pattern cases (now on files of their own; and engineimg.s Probe no longer goes into a pattern such as *.d64, a real bug they had found). The short code pieces still the same as GEOS 2.0's byte for byte: looked at one by one on 2026-11-26, each the plain form of a documented variable or format (docs/reference/CLEAN_ROOM.md, for the user to review). Open: DrawRow's clamp also stops a wrap past x 319 in screen lines 152-159 drawn into both screens (GEOS 2.0 wraps there; no program known to rely on it) |
| 2026-11-15 | Fourteenth sweep, about 25 feature commits after the thirteenth (97c6382..a073389, about 6000 lines in src/ and tools/): auto-exec (autoexec.s), Settings' Start and REU pages (pstart.s, preu.s), task switching (task.s, modules 95-99), the clipboard store (scrap.s, modules 100-104; clip.s), the print spooler (spool.s, modules 105-114, spoolring.inc, spoolput.inc, spooljob.inc; the desktop's spool.s), apprun.py. Scans: the assembler's warnings (none), unused imports over all of src/ (gush now too), budgets, buffers against their longest input, the overlay stub rule (every inline `jsr OvlCall` a tail call), plan stages in code and tests, the full desktop suite | (1) The desktop's indicator text buffer was one byte short for "printing 255/255" (totals grow while the queue never empties). (2) Unused imports: load.s SysFindFile (left from the clipboard's FindFile change), 19 in gush. (3) spool.s's header still described the spooler by plan part and the old T_ASCII record (no length byte); "part n" also in the spooler's and task tests' titles. (4) TaskCheck's comment did not name the spooler's request bit. (5) d12 had failed since "open in new task" joined the context menu (89f7376): it clicked paste for info. (6) d16 failed about every other run: it waited a fixed 5 s for the desktop, and its call stub could be overwritten by the desktop's own start | (1) 17 bytes; (2) removed (the binaries the same); (3) the header rewritten by function, the titles without parts (hibshared.inc's "part 1" is the file's part: kept); (4) fixed; (5) the items' places; (6) it waits for the desktop's appMain and calls again until a marker shows the routine ran (14 of 15 runs pass, was about half). New asserts: the playback's state areas in bank 27 apart and below the ring | Budgets: kernal modules 22 (1 free), 102 (2), 61, 90 (3), 69, 9 (4); KEXT 3; the desktop core 175, overlay 5 450. spool= is read as its first and fourth characters without looking for the line's end (a short value takes the next line's character: harmless: module 105 takes digits only and clamps the size; SETTINGS.INI lines start with letters). Stack depth of a print call waiting on a full queue: SpoolEnt, modules 107, 112, 109, 113, 110, 111 and the driver: not measured on the U64. d16 still fails rarely. Not re-read: the kernal outside the files named, gush beyond its imports, tools/dev/video |

**Twenty-seventh sweep (2026-12-23, before Beta 5):** the code-sweep agent
over 5e65470..HEAD and the fixes for #88, #90 and #92, each finding
checked in the code before it was fixed. No release has the first two.
- **Fixed, critical:** FE_RESIZE to a larger size could move other drives
  over the drive's banks before its changes were written back: the image
  on the stick got another drive's blocks. The check now only counts
  (enginecompact.s Room); the moving happens in the mount, after the
  write-back. Test: tests/engine/resizemoveu64.py, compact.py.
- **Fixed, high:** a drive unmounted in one task stayed mounted in the
  others, on banks in use by then (Resync now takes empty entries over).
- **Fixed, high:** gush `turbo -s` replaced SETTINGS.INI even when the new
  file was not written whole.
- **Fixed:** gush and Settings finish a save that was cut short, as the
  desktop does (#92); the backup and failure marks of a write-back are in
  the mount table before the first block is written; FE_RESIZE and moving
  drives drop the kept copy of an image gone into.
- **Fixed, from the text inventory:** the Theme page called the palette
  part "icons-apps".
- **Open:** the native BAM working copy (REU bank 1) is shared by all
  tasks while its owner mark is a task's own; MOUNTS.INI and theme files
  have no recovery after a save cut short between delete and rename; the
  kernal's cold start reads SETTINGS.INI before the desktop's recovery,
  so that one start runs with the defaults; gush scripts use what was
  read when a read fails halfway (issues #94, #95, #96).
- Documentation (doc-sync agent): 37 stale statements, corrected.

**Twenty-eighth sweep (2026-12-23, after German, the sidebar's menu, the
Companion's prints and the C128 groundwork came together):** the code-sweep
agent over v0.9.4-beta5..ca8a5b7, each finding checked in the code or in
VICE before it was fixed. None of them was in a release.
- **Fixed:** in German, Settings' Start page moved the click areas of
  remove, up and down 20 dots further at every click (the drawn buttons
  stayed): pstart.s Place changes records that stay in memory while its
  overlay does. Test: tests/lang/settings.py reads the areas.
- **Fixed:** "System error near" had no text, and odd colours, when the BRK
  came with the I/O area mapped: the text routine lies under it (load.s
  PanicMsg). Test: d45, which now breaks that way.
- **Fixed, the Companion:** a second upgrade stopped by the user after one
  that broke off between its last renames left a folder no third one
  accepted; "Delete from the Ultimate" also worked without a copy on the PC,
  although the question says that one stays.
- **Fixed, for later languages:** the word for a free drive is cut to its
  line in the mount dialog.
- **Budgets:** full are the kernal's KOVL9, 22, 24, 102, 141 and KVEC, the
  desktop's OV4 (OV8 9 bytes) and Settings' SPARE.
- **Not looked at:** the Companion's github.py, info.py, i18n.py and
  psmetrics.py; psread.py and window.py only in parts; boot128.s.

**Twenty-ninth sweep (2026-12-24, before the Beta 6 candidate):** two faults
found while the manuals' screenshots were taken on the U64, then the
code-sweep agent over c5a2c6b..718b7eb with these two in mind; each finding
checked in the code before it was fixed. VICE has no Ultimate and starts with
an empty REU: neither fault can show there.
- **Fixed, new that night:** the start hung without a time server: FE_NTP
  called the Ultimate's clock inline and without the I/O area.
  `tests/engine/inline.py` finds such calls, s3bu64.py starts without a server.
- **Fixed, since the file engine:** a fresh start without a power-off opened
  the last session's folder, on a drive no longer mounted, with that
  session's files still open: the engine's state in the REU is cleared at
  the cold start (init.s LendClear), and again when a resume breaks off.
- **Fixed, gush:** a pattern of many files as the target of cp or mv is
  refused; a folder whose listing breaks off gives an error, not half of it.
- **Fixed, Settings:** the time zone's buttons started from UTC again after
  Save's question (a variable in an overlay); "Reboot fresh now?" says so
  when a drive could not be written back.
- **Fixed, the Companion:** Fetch brought back only the newest print's copy
  when that line was the one the Companion had chosen itself.
- **Open, not seen to happen:** without a GEOULTRA folder the last session's
  home path, mount table and serials may still be in the REU (`$0300`,
  `$0100` in bank 1, bank 17 `$F000`); the task request `$E600` is not
  cleared.
  Closed 2026-12-25: the home path and `$E600` were seen to happen after all
  and are fixed (#109, #55); a leftover or random `[serials]` table is only
  searched for an application's class, and `NoNote` clears the refusal note.
- Documentation (doc-sync agent): 21 stale statements, corrected.

**Thirtieth sweep, 2026-12-24** (branch c128-80, 69af7f6..5d93915: the
80-column desktop; first pass by the code-sweep agent, each finding checked
in the code before it was fixed). No accidental change for the C64 found.
Fixed: the DMA that relocates the fonts ran at 2 MHz at a cold start in 80
columns (fontblk.inc); a program refused for the screen mode left its name on
the desktop's task (load.s); in 80 columns: the print queue's columns at half
their place (spool.s), the photo scrap's preview over the box's text
(clip.s), the "splash" button of GeoUltra info showing nothing (left out
there: a VIC-II picture), the dots of the one-line toolbar (tooldraw.s), and
the vertical line's wrapper doubling its bottom line (wide.s; no caller was
hit). Open, low: `CallOut`'s own variables are shared with an interrupt
routine that calls CallRoutine (gate128.s; the kernal has no room for a clean
fix yet); the information panel's Sleep may wake in a desk accessory started
within half a second of a cursor move (wide.s PanelTick; not traced through);
the C64's cartridge carries the C128's fonts, 8 KB nothing reads there.
The file box in 80 columns, which the agent had left out, was checked after
it: the list was 124 pixels wide in the doubled dialogue (GEOS 128 doubles it:
now the same frame, a case in tests/conformance128/ui128.py), and its arrows
were garbled (the picture lies at `$D000`, where the VDC's routines see the
I/O; filebox.s). The comparison had not told: known.py excused every file box
case for the taller box. Not looked at: programs not made for 80 columns.

**Thirty-first sweep, 2026-12-25** (the C128 port, main...3089a26, `src/` and
`tools/`; first pass by the code-sweep agent, each finding checked in the code
before it was fixed; the documentation by the doc-sync agent, about 20 stale
statements corrected).
- **Fixed, serious:** GetString with an empty text and a doubled x coordinate:
  the prompt's first blink, from the interrupt in 40 columns, jumped into the
  code under the I/O area (getstring.s `NormR11`; a case in inline128.py).
- **Fixed, found by using it that night, not by the sweep:** the VDC's
  polarity and colour variables GEOS 128 keeps at `$88BC` and `$88BD` were
  missing (GeoLudo's filled areas came out inverted); the pointer stayed an
  hourglass after two panes (panes.s; the C64 too); gush's questions and
  progress went into a redirected file.
- **Comments put right:** what BRKVector's handler finds (irq.s); a tail call
  (task.s).
- **Open, rare:** the inline routines' gate keeps one return configuration
  (`inlPort`, `inlSP`, gate128.s): an `i_` routine called from an interrupt
  vector or a fault handler while another one runs gives the program back with
  the I/O area hidden. Fixed the same night, with the thirtieth sweep's
  `CallOut` item: `IrqMain` keeps the pair, `CallOut` works with interrupts
  off, and the room came from seven stubs that only one module calls and that
  now lie in that module (C128 only). ToVdc's scratch bytes in draw80.s are also
  used without `sei` by the normalising of coordinates (theoretical).
- **Full:** the C128's block 0 `$E000-$FEFF`, VDCLODATA (1 byte), CODE (7),
  KCODE (22).
- **Not looked at:** the loader and the build tools changed during the sweep.

**Thirty-third sweep, 2026-12-25** (b041029..d9f3c98: gush and Settings in 80
columns, the C64's kernal fixes of that morning; first pass by the code-sweep
agent, the documents since Beta 5 by doc-sync; each finding checked in the
source and, the first three, shown by a failing test first). All fixed:
- **Settings 80, a name typed in a dialogue went elsewhere in memory:** the
  box's cells were coloured with ColorRectangle just before DoDlgBox, and that
  takes r5, the buffer of DBGETSTRING and DBGETFILES (GEOS 128's does too; HG2G
  does not list it). r5 kept (wide.s BoxColours).
- **The Time page's server list, in 80 columns:** a loop of its own without
  MainLoop, so neither the soft pointer nor the pointer's x in units went on;
  a click beside the list chose a line. Both done there now (ptime.s Under).
- **The help panel stood still after Save:** the overlays asked at Save
  replaced the page's; the page is drawn again (settings.s DoSave).
- `scale` after a click on the open page's own tab; console.s's comments.
- Documents: the C128 still "planned" or "not there yet" in three manuals and
  the roadmap, a PostScript driver that does not exist, the German reference's
  `turbo -s`, the module files' figures.
Test: tests/desktop80/s2.py (23 checks). A second look at high effort is still
to come before Beta 6.
Read afterwards (2026-12-26): draw80.s and tobasic128.s, left over from the
sweep; no faults found. probe128.s is a test cartridge and does not ship.

**Thirty-second sweep, 2026-12-25** (3089a26..52f3bca, the rest of that
night: BASIC 7.0, the taller file box in 80 columns, CAPS LOCK, the gates and
moved stubs, gush's lp, the order arrow; the same two agents; each finding
checked in the code or in x128 before it was fixed). No overrun, leak or
unbalanced stack found.
- **Fixed:** a folder's row in a program's file box made it count as
  GeoUltra's own box: ENTER and ESC changed their meaning (filebox.s Info,
  C128); gush's questions took no capitals, which CAPS LOCK gives.
- **Fixed, found while checking that:** folders listed again as files for a
  program that asks for files that are not GEOS's (filebox.s OvGfRead, C64
  too; tests/desktop80/b2.py). Settings offered eight tasks on a C128.
- **Open, rare:** ToBASIC with a program's file (r5) that cannot be staged on
  the C128 (it loads below `$1300`): BASIC starts and runs the command
  without it, and nothing is said (tobasic.s Load).
- Documentation: 14 stale statements, corrected.
- **The carry on return**, after BlackJack's hang (#9: PosSprite gave the
  caller's carry back, GEOS 2.0's clears it): compared for every conformance
  case that returns at once and does not write. It differs for GetBlock and
  the disk routines built on it, PutChar, GetScanLine, the inline (i_)
  graphics routines, FindFTypes and some of the arithmetic, where GEOS 2.0's
  is a leftover that HG2G does not document. Not matched (resident room).
  409 programs on 64 disks searched for a BCS or BCC straight after a kernal
  call: besides BlackJack only CallRoutine, TestPoint, Ddec, CmpString and
  CmpFString, whose carry is GEOS 2.0's. (A branch later on, or in packed
  code, is not found this way.)
- **Third part** (main..abaca57: the boot code, src/vdc, draw80.s, screen80.s,
  tools/, the Makefile's rules for the C128). No change found that the C64
  build did not ask for.
  - **Fixed:** the C128's hibernate.o and hibresume.o kept their build ID when
    another kernal file changed (Makefile), so a session of an older build
    could have been resumed; the VDC's colour mode 1 lost its last 96 cells
    over a task switch or hibernation (task128.s, tests/desktop80/t2.py); an
    REU smaller than 16 MB is refused by the C128's loader, with a message
    (load128.s ReuSize); apprun.py's REU image told the machines not apart.
  - **As GEOS 128 2.0:** a program that leaves bit 7 of VDC register 24 (copy)
    set turns the kernal's fills into copies; GEOS 128 sets that register only
    when the screen is switched, too.
  - **Was open, done the same day:** the C64's start says it too when the REU is
    smaller than 16 MB (89087eb).
- **geoDex 2.1**, tried after BlackJack: GEOS 128's entries `$C2D7`-`$C2E3`
  called on a C64 (data.s, Entries128).
- **Registers kept**, after LogiTron filled all memory at its start (its loop
  counts with X over FillRam): for every conformance case that returns at
  once, which of A, X, Y and r0-r15 GEOS 2.0 leaves as they were and ours does
  not. Documented as kept but lost, and fixed: X in FillRam, ClearRam and
  CalcBlksFree. Documented as destroyed (a few programs could still count on
  it), not matched: Y in FindBAMBit, AllocateBlock and FreeBlock, r7 in
  InvertLine and InvertRectangle, r0L in CRC, r0H in GetFile, r10L in DoMenu,
  r8H in BMult and DMult.
- **Random use of old programs** (tools/dev/harness/apprandom.py: icons, menus,
  clicks and keys, 45 steps, two runs each): 112 programs and desk accessories
  from the GEOS disks here. Two runs ended in a system error, both LogiTron,
  now fixed. The 13 that did not come back to MainLoop within 25 seconds were
  loops of the program's own as far as their screens show (geoDebugger loading,
  a game's demonstration, no CMD hard drive), except GeoDOS 64:
- **The ROM's KERNAL as GEOS 2.0 leaves it** (GeoDOS 64 jumped through OPEN's
  vector into nothing). GEOS 2.0 starts from BASIC; ours starts from the
  cartridge, whose loader lies in pages 2 and 3. Fixed: the cold start clears
  them and sets the vectors `$0314`-`$0333` (init.s; before, only ENABL, #32),
  and StartAppl sets `$90`-`$AF`, where our desktop has variables (load.s
  RomFiles). **Open:** BASIC's vectors `$0300`-`$030B` and the screen editor's
  bytes `$0281`-`$0291` stay 0; the C128's pages 2 and 3 are not compared with
  GEOS 128's; INIT has 6 bytes free on the C64.
- **Not looked at:** probe128.s, draw.s's lines and points, module 178 in full.

**Redraws, above all in 80 columns (the user, 2026-12-26).** Every place that
draws a whole page or list was read, the drawing timed in VICE (x128 at 2 MHz
in 80 columns, 1 MHz in 40; the desktop with one file in its folder):

| Drawn | 80 columns | 40 columns |
| --- | --- | --- |
| Settings, a page (with its help panel in 80) | 0.7-2.1 s | 0.6-1.5 s |
| Desktop, everything (`Back`) | 1.2 s | 0.9 s |
| Desktop, the list with its headers (`ListDraw`) | 0.4-0.5 s | 0.3 s |
| Desktop, the sidebar (`SideRedraw`) | 0.2 s | 0.3 s |

- **Fixed (#141):** scrolling the icon view and Settings' lists.
- **Fixed (#142):** in Settings a click on a list line, a drop-down list closed
  without another choice (what was under it comes from the background screen),
  a page up or down in Start's browser.
- **Fixed after that:** a folder entered in Settings' browsers (its path and the
  list only); the icon view's cursor and selection (only the cells that look
  otherwise, as the list's rows: listshow.s Cells); a task opened from the
  sidebar (the list once, not twice); the clipboard cleared (nothing drawn
  anew). Checked against the whole page drawn afterwards, pixel for pixel:
  tests/uci/redraw.py (80 and 40 columns), tests/desktop/d65.py.
- **Left:** a drag that starts on an unselected entry, and a path or drive menu
  closed without a choice, draw the desktop's list (0.3-0.5 s, seldom); an
  option in Settings that changes others beside it draws its page.
- **Looked at, nothing to gain:** the information panel (half a second after the
  cursor stops, once), the file boxes, the task list.
- **Needed as they are:** another folder, view, theme or pane layout, and the
  way back from a program.

Thirty-fourth, first pass only (2026-12-26, a22c626..1cbaa07: what moved from
Beta 7 to Beta 6): gush's lines kept, the wheel in geoWrite, Settings' notes, the
Companion's disk images. No crash or data loss found in the 6502 code; gush's use
of REU bank 1 from `$8900` overlaps nothing. Fixed: the Companion refused a whole
image for one file it could not read; an image whose files share blocks, or a
folder in itself, could keep it reading for hours; a "/" in a GEOS name cut the
PDF's name; "only on an Ultimate 64" in Settings was wrong on one with its turbo
registers off (now "not available here"). Left as they are: `OvOldWheel` puts the
pointer's bit back even if a process of geoWrite had cleared it (none does). The
second look, at high effort, is still to come before the release.

Thirty-fifth, first pass (2026-12-29, v0.9.5-beta6..4781ae1, for Beta 7). In the
kernal, desktop, gush and Settings nothing that harms files or crashes. In the
Companion's tab Disk images two ways to lose a file, both fixed: added files were
renamed to their shown name, in which other bytes are "?", so "replace" could
delete another file; and a folder deleted or undone from one side stayed open on
the other, where a file copied into it was lost. Fixed too: two files with one name
on the PC, and "Save as..." with an ending added after the question to replace. Not
a fault: the drive picked in Photo Manager's box stays after Cancel, but the box
comes only after file > close, with no album open. Open, not serious: `ROOT_POOL`
(desktop.s, 48 bytes) is two bytes short with four hub devices beside usb0-usb2, and
the SD card's line in the sidebar is then missing; `daDrive` (drvlist.s) is not
cleared when an accessory ends through EnterDeskTop; ctxmenu.s:127 is dead code
(all three fixed 2026-12-29, fd2ba88).

Thirty-sixth, first pass (2026-12-30, v0.9.6-beta7..237503b). Nothing that crashes
or harms files. Fixed: the built Companion carried the texts of German and Dutch
only (`.github/workflows/companion.yml`; a test now compares the list with the languages
offered); a pack of a later version with more letters than this one has room for would
have run over the code behind gush's 80-column font; on the C128 the KERNAL's `$C6` and
`$C7` (the RAM blocks of LOAD and of a file's name) held leftovers at a program's
start, now 1 and 0 as GEOS 128 2.0 leaves them; `columns=80` and `columns=40` both in SETTINGS.INI: the
last counts; mktexts.py and mkimage.py refuse a text PutString would cut and an image
that ends in an empty bank. Also fixed, the same day: a line `columns=` without a
value took the next line with it in a file with Linux line ends; a string of 256 characters
or more to GU PDF outside the queue was cut (no program known). No room is left in KB0, KDRV, modules
22, 102, 113, 141, 157, 171, the desktop's OVL4 in 80 columns and Settings' SPARE.

Thirty-seventh, first pass (2026-12-31, 6e936a5..accef27: GUlliver, GUru, the place box, the
Companion's gateway; never swept before; fifteen findings, by reading). Fixed, with tests where marked (t):
a run of letters without a space ran out of the page's buffer into save.s's own code while a page was
saved for geoWrite (t); GUru's "keep this board" wrote an address book it could not read, so all
favourites were gone (t); the place box answered "chosen" with an empty path for one over 127 bytes, and
cut a long name that was clicked; a download that comes in pieces and breaks off counted as whole (the
Companion now has all of it before it sends the length) (t); a favourite's `%26` became `&` (t); `"`, `<`
and `>` in an address could end a link on GUlliver's own pages; bytes from $7F on in the address
line; a redirect to `mailto:` or to an address over 254 bytes asked the old address again (t); a replaced
download whose rename fails is no longer deleted too; an address such as `http://[` got no answer from the gateway (t); a picture wider than 40 columns; a line of the address
book without an end; without the place box a document of that name is no longer replaced unasked.
Open: the Companion's gateway takes requests from any page in a browser on the home network (they can
use up a search key's quota, not read the answer); `tidy`
may be slow with a page of very many open tags.

Dead code (2026-12-29, `make deadcode`): of 43 candidates nine were unused and are
out (about.s PutStr, graphics.s ImprintLine, text.s EraseLast, out.s PutNL, five
variables or names). Of the 33 left most are places in the code with a name,
published addresses or programs' starts. `gStamp` in filebox80.s only seems dead: its place in a
block that Block copies counts.

Thirty-eighth, first pass (2026-12-31, 8332d22..8841ab7: GUru's ANSI, 80 columns, XMODEM and Punter,
drive E's accessories). All fixed: (1) Punter: RUN/STOP in the two seconds after a whole file
deleted it; (2) XMODEM's last ACK went out only when the note was gone, 3 s later; (3) what was said
about a file at a hang-up was wiped at once; (4) the progress line was drawn over until the first 3 KB;
(5) a board that never paused after RUN/STOP kept the screen and the keys (RUN/STOP again ends it);
(6) a byte 4 in a board's text before the file counted as an empty file; (7) comments. Tests for (1), (5)
and (6). No overflow by what a board sends was found. Full or nearly so: the kernals' CODE, KCODE, BFCODE,
KEXT (0 to 8 bytes free).

Thirty-ninth, first pass (2026-12-31, 9660a86..14e7837: GUru's list and address books, GUlliver's start page,
the name box (#70), the input drivers, CTRL as a pointer). All fixed: (1) GUru: "copy the screen" or "save the
session" while a board's entry was being changed used the memory of the address book's text, and the change then
wrote that over ADDRESS.INI, GUlliver's favourites with it; (2) a key with CTRL took the print queue's next pass
away, so the queue stood still; (3) "Open" in a name box's list without folders ended the program's box with an
answer it does not know; (4) the wheel in a name box could draw an earlier file list's rows; (5) GUlliver wrote
its first links over a START.INI that it could not read; (6) with 45 boards "new" opened another board's entry;
(7) the standard book's text had 100 bytes left and no check (now 292, and tests/gulliver/read.py looks);
(8) after a change of books cut short no other book could be taken, now the lost one is taken back;
(9) BOOK.TXT with a line's end, a .gud length that wraps (C128). Tests for (1), (3), (5), (7) and (8); (2), (4) and
(6) by reading. Left: after a change of task with another input driver the pointer may jump once.
Full or nearly so: KDRV, KLO, KHI and KIO of both kernals (0 to 6 bytes), desktop80's overlay 4 (0),
the desktop's core (2).

Fortieth, first pass, before 0.9.7 RC 1 (2027-01-01, 231fb42..ee422eb: Programs from images, the folding
sidebar, drive E with four drives, the name box, GUlliver and GUru). Fixed: (1) the mark "came here through
Programs" stayed set when a recent document, another task's path or "other pane" changed the folder without
open.s Into, so that ".." could be missing there; (2) NoSlot copied a path of any length into entryName
(63 bytes). By reading; the Programs, sidebar and drive E tests still pass, neither case has a test of its own.
Left, low: APP_PATH is not cleared at a cold start (only a program that names a file which is not on drive E
would notice); SlotBack twice after a program from an image (harmless); drvlist.s entry 9 does not set boxIdx
(no known program reads it there). Nearly full: KCODE of the 128 (0), of the 64 (1).
