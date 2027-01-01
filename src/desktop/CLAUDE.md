# Desktop (src/desktop/)

Module context; the project rules are in the root CLAUDE.md. Design: `docs/design/DESKTOP.md` (decisions, "Structure", "Tests"); layout and REU map: `docs/reference/ARCHITECTURE.md`. Before changing buffers, BSS, overlay variables or pane state, load the skill `geoultra-memory-reuse`. Grep `build/xref.txt` (`make xref`) before searching the source.

## What it is
- GeoUltra's own desktop: a GEOS application as a VLIR file (`desktop.cfg`): record 0 the core at $0400-$4FFF, records 1-10 overlays at $5000, $1000 bytes each. $6000-$7F3F, GEOS's background screen, is used by the desktop. ZEROPAGE is $80-$DF.
- `Start` (desktop.s) builds the screen; `Boot` (OV5, start-up only) sets the vectors: Press (otherPressVec), Key (keyVector) and `ClockTick` (appMain). MainLoop runs ClockTick: clock, deferred work such as `sortPending` (list read, not yet sorted: `SortNow`), `lettersDue`, `sortDue`, `fontDue`, `taskRedraw`, `RightPress`, `SpoolTick`.
- A program or desk accessory is started through `Leave` (core only: saves the other pane's folder, `PalAway`, `Neutral`) and then GetFile/FE_RUNSYS (open.s). When it ends, `Back` (open.s) restores palette and border (`PalBack`, `ThemeBorder`), calls `Redraw` and `ReDoMenu`. A failed start comes back to `ErrBack`: the error in a box, then `Back` (tests/desktop/starterr.py).
- Overlay stubs are in `ovl.s` (`Stub Name, n`); the overlay source exports `Ov_Name`.

## Segments
| Segment | Contents |
|---|---|
| core CODE/DATA/BSS | desktop.s, list.s, dates.s, panes.s, iconview.s (drawing), icons.s, side.s, toolbar.s, open.s, history.s, errors.s, spool.s, theme.s (not Derive), wide.s (80 columns only), ovl.s, mount.s (resident parts), actions.s/tree.s BSS |
| OV1 | themefile.s, theme.s `Derive`, iconview.s `IconLayout`, makeps.s |
| OV2 | actions.s, tree.s (Copy, Cut, Paste, Delete, Rename, NewFolder, Ask, Grow, tasks) |
| OV3 | mount.s (Mount, Eject), clip.s, note.s, about.s, fold.s (the sidebar's headings and folding: so SideRedraw fetches OV3; from another overlay only as the last jump) |
| OV4 | inifile.s (all INI reads and writes) |
| OV5 | tooldraw.s, spool.s drawing, desktop.s `Ov_Boot` |
| OV6 | sort.s, appfind.s, imgpath.s, pnames.s |
| OV7 | ctxmenu.s (Popup; SidePop, the sidebar's menu, its actions in side.s SideDo), inputbox.s (C= I, the input drivers, drawn by ctxmenu.s), resize.s, remove.s (remove stick), themetmp.s (a theme's save cut short), apps.s (Programs: `GEOULTRA/apps`, sidebar code CODE_APPS, its path by `RootOf`; also FavAdd) |
| OV8 | listin.s (ListPress, ListKey, ListEnd, SelAll, PaneLetters) |
| OV9 | fontact.s, home.s, pickup.s, prnult.s, desktop.s geos-menu parts; in 80 columns also the view, toolbar and clock menus |
| OV10 | infobox.s (Info, Validate; `Panel` in 80 columns), listshow.s (ListShow, PaneFlip: only the list's changes drawn) |

Free bytes (build/desktop/desktop.map, 2027-01-01; recheck after every build before adding code): core 92; OV1 28, OV2 405, OV3 320, OV4 12, OV5 316, OV6 144, OV7 71, OV8 130, OV9 390, OV10 789. build/desktop80: core 102; OV1 23, OV2 405, OV3 79, OV4 5, OV5 85, OV6 142, OV7 57, OV8 69, OV9 237, OV10 261. A new routine usually means moving another one out; say so in the commit.

## Texts by number (docs/design/LOCALISATION.md)
- The menus' texts are numbers in the tables (`TX_BASE + T_NAME`, lang/texts.txt), not strings; `Text` (errors.s) fetches one into `textBuf`, `TextR0` into a buffer at r0 (never one in $D000-$DFFF).
- `FitMenu` widens a menu before it opens (`MenuR0`), `MenuLefts` (OV5, at the start) places the five and sets the bar's right edge; their right edges in the tables are the least.
- `Marks` uses `themeItems` for the "* " texts: the theme menu fills it anew at every opening, only one of them is open.

## Overlay rules (ovlcore.inc, ovl.s)
- An overlay may call the core and the stubs of its own overlay, never another overlay's stub: the return would land in other code. Core code that an overlay calls must not call an overlay either.
- An overlay's DATA is rebuilt with each fetch: scratch only. Lasting variables go in the core's BSS.
- A routine that may fetch another overlay is the last call (`jmp`), never one to return into the caller's overlay. Example: `Reread` (panes.s) can fetch OV6 (`SortList`); actions.s ends with `jmp Reread`.
- Overlays are read once at the start into REU bank 6; they must fit in $A000 (assert in ovl.s). Without the overlays `OvlFail` makes every stub a no-op.

## List and views
- list.s (core) reads a folder through FE_OPENDIR/FE_READDIR into the REU entry table (bank ENTRY_BANK, or ENTRY_BANK2 for the other pane), `Fetch` gets an entry; listin.s (OV8) handles mouse and keys. An entry is opened by setting `openReq`; the core's Press/Key open it after the overlay call.
- `viewMode`: VIEW_LIST 0, VIEW_ICONS 1, VIEW_DETAILED 2 (in 80 columns VIEW_LIST is VIEW_PANEL, the list with the information panel; test for columns with `COLS_Q`); one setting for both panes. A change must redraw both (`DrawOther`, #77). Switching two panes on sets the list view (the view menu still offers list or icons then) and switching off restores the earlier view (`viewSave`, `titleSave`).
- `Derive` (theme.s, OV1) computes the geometry from the theme (sidebar, row height, `rows`, edges); in the icon view `IconLayout` (iconview.s) sets `rows` and `step`. `IconLayout` keeps `gridMargin`; `SetGeom` sets `gridCard` per pane (#77). Cells are CELL_W x CELL_H; icons are cached in REU bank 6 from $B000.
- Drawing (#12, #20): `ListDraw` draws the whole list and records what is on the screen: `listSeen` (per pane), `shownTop`, `rowLook` (a row's selection and cursor; written by `DrawRow`), `selShown` (the status line's count). After a cursor, selection or scroll change end with `ldx #0`, `jmp ListShow` (listshow.s, OV10, the last call): it moves the rows on the screen by REU DMA and draws only the rows that differ. Whatever paints over the list, or changes entries or geometry, must call `ListDraw` (or clear `listSeen`); another text on the status line goes through `StatusShow`. A name's last two lines lie in the next row's band (`Tail`). tests/desktop/d65.py compares each step with a whole new drawing.
- `Blank` (theme.s) clears bitmap cells in both screens by REU DMA through the application's bank 0; `PaintList` and `PaintAll` call it, so no Rectangle is needed after them. In 80 columns wide.s has its own `Blank` (a Rectangle), `Paint` (the VDC's attributes) and `WideStrip`.

## Two panes (panes.s)
- list.s keeps the active pane's state; `PANE_VARS` (count to entryBank in list.s BSS) is exchanged with the other pane's copy in the REU by `SwapPane`. `PaneInit` (overlay 5, with Boot) sets the other pane to "/". `hasUp` (a pane's too) says whether the first entry is "..": not in "/", nor in `apps/` reached through "Programs" (`path + APPS_ROOT`, open.s `TopHere`); never test `path + 1` for that.
- Per pane: path, count, top, cur, selection, entry bank, free space. Shared: `viewMode`, theme, sort mode, clipboard.
- `SetGeom` sets the active pane's edges (listL, stripL, listR, paneR, icon column, `gridCard`, nameX). `Other` swaps and sets the geometry; `Plain` draws the pane as inactive (`paneDim`); `DrawPanes` redraws both; `PaneSwitch` (C=SPACE or a click) changes the active pane (`PaneFlip`, listshow.s, when both are on the screen as recorded); `TwoPanes` does not read the active pane's folder again (`keepList`, `ListAgain`); `PaneAt` finds the pane for an x. `Reread` reads both panes. Geometry used while drawing a pane must be in PANE_VARS or set by SetGeom; only `textClip` is not: call `NameClip` before drawing rows (ListDraw does).

## INI keys (inifile.s, OV4)
- SETTINGS.INI `[desktop]`: theme, view, clock, toolbar, panes, pane2, sort, copy, delete, icols, printer; `[system]` version; `[time]` adjust; `[favourites]`; RECENT.INI `[recent]`. Index constants KEY_* in inifile.s. Key writes read the file anew and replace or add the line, other lines stay. The `*Save` stubs (ThemeSave, ViewSave, PanesSave, SortSave ...) are called from the core. Without an Ultimate (VICE) nothing is read or written. ini.inc is shared with Settings.

## File engine
- `FileEngine` (desktop.s): A = FE_* function, Y = handle, r0-r4. The vector is set in `Boot` from `guExtTable` + `FE_ENTRY` (30); the kernal's extension table is the interface. FE_* numbers are in `src/inc/engine.inc`; docs/design/FILE_ENGINE.md has the semantics. Open a program through FE_SELECT + GetFile; drive E applications through FE_RUNSYS or FE_RUNDOC.

## Tests (tests/desktop/)
- `d*.py` run in headless VICE through `tests/gush/gushvice.py` (class `Gush`): a call is made by setting appMain ($849B) to the stub at `KEY_STUB` ($C0A0); clicks and keys go through `Gush.click` and the mouse variables; state is read back from memory (symbols from `build/desktop/desktop.lbl`). Screens go to `build/harness/gush/`.
- `d*u64.py` run on the Ultimate 64 (ask the user first; never `timeout` them).
- A check made late in a test must not change state later checks rely on (selection, path, view, sort, pane, INI keys): restore it or put the check last. Add a case to the nearest existing test where one fits; `make regression` runs all suites.
- **A text with a number or a name in it** (#33): list.s `Phrase` (`Phrase0` from the start of stBuf): A = T_*, num1 and num2 for `%1` and `%2`, TextAt for `%3`; it uses errors.s's textBuf. `%4` = textAt4 (a second name), `%%` a percent sign; `LetterAt` (A = a drive's letter) makes it the `%3`, in capitals. A box that shows several filled texts at once gives each a line of PHRASE_LINE bytes and calls `PhraseTo` (A = T_*, X/Y = the line). Text numbers for Phrase are below 256. Never glue pieces of a sentence: other languages have another order (docs/design/LOCALISATION.md).
- Dates: dates.s `DateText` (dDay, dMon, dYear) into dateBuf, in the format of `guDates`; nothing else writes a date.
- Tests of texts: tests/lang/langvice.py (class `Lang`), menus.py, boxes.py, `en` and `de`.

## 80 columns (C128, `COLS80`, wide.s)
- The same sources, built twice (one file on the C128's drive E: src/start128/start.s loads the core for the screen in use; both cores and overlay sets keep their own budgets); x is in units of two pixels, `mouseXPos` is `mouseUnits`, which `MouseUnits` refreshes at a press, a key and in ClockTick. A loop of its own (context menu, dragging, the path list, the splash) must call `LoopMouse` each round: it has the kernal draw the pointer and sprites (extension table + 35), which only MainLoop does otherwise, and refreshes `mouseUnits` (found by tests/desktop80/w1.py, 2026-12-24).
- `Recover` and `MenuNeutral` take the kernal's pixels; the desktop's own boxes use `RecoverUnits` and `MenuUnits`.
- Test: `make test-desktop80` (x128; pictures before and after must be equal). Rules and to-do: docs/design/C128.md.
