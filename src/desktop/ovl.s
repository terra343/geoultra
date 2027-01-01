; GeoUltra Desktop: overlays (docs/design/DESKTOP.md, "Structure"). The
; desktop is a VLIR file: record 0 the core at $0400-$4FFF, records 1
; to 10 overlays at TRANS ($5000-$5FFF): 1 the theme files
; (themefile.s), 2 the actions with the recursion into folders
; (actions.s, tree.s), 3 mounting (mount.s), the clipboard (clip.s), the version note and
; About (note.s, about.s), the sidebar's headings (fold.s), 4 the INI files
; (inifile.s), 5 the toolbar's drawing and the clock (tooldraw.s), 6
; sorting the list (sort.s) and the panes' disk names (pnames.s), 7 the
; context menu (ctxmenu.s, resize.s, remove.s, themetmp.s,
; taskback.s, inputbox.s, apps.s), 10 Info and validate
; disk (infobox.s) and the list's changes drawn (listshow.s), 8
; the list's mouse and key handling (listin.s), 9 the system fonts'
; install, uninstall and import (fontact.s), the geos menu's parts
; (desktop.s) and the Ultimate's printer set up (prnult.s, from overlay
; 6 since 2026-12-16: room for the sort's "sorting...")
; (sort.s). The loader and OvlGo are ovlcore.inc (shared with gush);
; this file names the bank and the stubs. Own code.

        .include "geos.inc"
        .include "desktop.inc"

TRANS           = $5000
TRANS_SIZE      = $1000
OVL_BANK        = 6             ; (1-4: the entry table, 5: the clipboard;
                                ; bank 6: the overlays $0000-$9FFF, the
                                ; history $A000 (history.s), icons $B000-
                                ; $FDFF (iconview.s), the big icons $FE00
                                ; (tooldraw.s))
OVL_N           = 10            ; (9 since 2026-11-19, 10 since 2026-12-17:
                                ; each time the icon cache gave 4 KB, the
                                ; user's choice)
        .assert OVL_N * TRANS_SIZE <= $A000, error, "overlays: into the history (history.s, $A000)"

        .segment "CODE"

        .include "ovlcore.inc"  ; (the loader, OvlGo, the Stub macro)

; OvlFail: a stub without the overlays (their records could not be read
; at the start): nothing happens.
OvlFail:
        rts

        Stub ThemeFiles, 1      ; overlay 1: themefile.s
        Stub ThemeUse, 1
        Stub PalAway, 1         ; (issue #19: programs in the
        Stub PalBack, 1         ; Ultimate's own palette)
        Stub Derive, 1          ; (theme.s: the layout from the theme)
        Stub Copy, 2            ; overlay 2: actions.s, tree.s
        Stub Cut, 2
        Stub Paste, 2
        Stub Delete, 2
        Stub Rename, 2
        Stub NewFolder, 2
        Stub Ask, 2
        Stub OpenTask, 2        ; (actions.s: task.s's FE_TASK)
        Stub TaskTake, 2
        Stub OtherAsk, 2        ; (a program for the C128's other screen)
        Stub Mount, 3           ; overlay 3: mount.s
        Stub Eject, 3
        Stub MountOn, 3         ; (the cursor's image on the drive given)
        Stub ClipShow, 3        ; (clip.s: the clipboard menu)
        Stub ClipSave, 3
        Stub ClipClear, 3
        Stub SideHeading, 3     ; (fold.s: the sidebar's headings)
        Stub Fold, 3
        Stub StartNote, 3       ; (note.s: after an upgrade, once)
        Stub About, 3           ; (about.s: geos > GeoUltra info)
        Stub LoadAll, 4         ; overlay 4: inifile.s
        Stub Save, 4
        Stub ThemeSave, 4
        Stub ViewSave, 4
        Stub ClockSave, 4
        Stub ToolbarSave, 4
        Stub PanesSave, 4
        Stub PanesKeep, 4
        Stub SortSave, 4
        Stub InputSave, 4
        Stub FoldSave, 4
        Stub UsePrinter, 4      ; (a printer driver opened: the printer)
        Stub ToolDraw, 5        ; overlay 5: tooldraw.s
        Stub BigInit, 5
        Stub Boot, 5            ; (desktop.s: Start's steps that need no
                                ; other overlay)
        Stub ClockDraw, 5
        Stub SpoolDraw, 5       ; (spool.s: the print queue)
        Stub QueueWin, 5
        Stub WbWarn, 5          ; (spool.s: a write-back that failed)
        Stub SortList, 6        ; overlay 6: sort.s
        Stub PrnUlt, 9          ; (prnult.s: the Ultimate's printer set up)
        Stub AppFind, 6         ; (appfind.s: a document's application)
        Stub AppGo, 6
        Stub ImgPath, 6         ; (imgpath.s: paths through disk images)
        Stub ImgLocal, 6
        Stub NameImg, 6
        Stub AfterMount, 6
        Stub Popup, 7           ; overlay 7: ctxmenu.s
        Stub InputBox, 7        ; (inputbox.s: the input drivers)
        Stub SidePop, 7         ; (the sidebar's menu, #75)
        Stub ResizeFit, 7       ; (resize.s: "disk >"'s fit and size)
        Stub ResizeSize, 7
        Stub ThemeTmp, 7        ; (themetmp.s: a theme's save cut short)
        Stub AppsThere, 7       ; (apps.s: GEOULTRA/apps)
        Stub AppsPath, 7
        Stub InApps, 7
        Stub FavAdd, 7          ; (add favourite)
        Stub TaskBack, 7        ; (taskback.s: back from another task)
.if COLS80
        Stub ViewsMenu, 9       ; (the view menu's: core code on the C64)
        Stub ToolbarMenu, 9
        Stub ClockMenu, 9
        Stub Panel, 10          ; (the information panel)
.endif
        Stub Info, 10           ; overlay 10: infobox.s
        Stub ListShow, 10       ; (listshow.s: the list's changes drawn)
        Stub PaneFlip, 10       ; (and the other pane made active)
        Stub DriveInfo, 10
        Stub Validate, 10       ; (validate disk: the menu, the context menu)
        Stub GeosMenu, 9        ; (the geos menu, view > theme, geos >
        Stub ThemeMenu, 9       ; GeoUltra's actions: desktop.s)
        Stub MHibernate, 9
        Stub MRemove, 7         ; (remove.s: remove stick)
        Stub HomeNote, 9        ; (home.s: no home folder at the start)
        Stub MReboot, 9
        Stub MFresh, 9
        Stub MBasic, 9
        Stub RunPrg, 9          ; (a PRG run in BASIC: open.s)
        Stub MakePS, 1          ; (a geoWrite document to GU PostScript; makeps.s)
        Stub FontAct, 9         ; overlay 9: fontact.s (a system font in
        Stub FontImport, 9      ; or out; GEOULTRA/fonts' CVT files)
        Stub ListPress, 8       ; overlay 8: listin.s
        Stub PaneLetters, 8     ; (two panes: the drive letters)
        Stub PaneNames, 6       ; (two panes: the disk names, pnames.s, #59)
        Stub ListKey, 8
        Stub ListEnd, 8
        Stub SelAll, 8
