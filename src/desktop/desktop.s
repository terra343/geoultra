; GeoUltra Desktop (docs/design/DESKTOP.md): GeoUltra's own desktop, milestone
; 1. This file: the start, the menus (geos with the desk accessories,
; drive E's merged in by the kernal; file with the actions; view with
; the themes; disk), the sidebar (drives A-D that are there, drive E,
; the Ultimate's roots; favourites and recent documents from side.s),
; the mouse and key routines that hand on to the list (list.s), opening
; (open.s) and the actions (actions.s). Drawn in the theme's look
; (theme.s) on both screens; RecoverVector = Recover (theme.s),
; so menus and dialogs give back the bitmap and the colours under them.
; Own design and code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"
        .import Text, TextR0, textBuf

        .import Boot
        .import MRemove, HomeNote
        .import InputBox, InputSave, About, GeosMenu, ThemeMenu, MHibernate, MReboot, MFresh, MBasic, Dialog
        .import PutWhole, FullSpan
        .import ListRead, ListDraw, ListPress, ListKey, Drive, Open, Back, StartR6
        .import OvlInit, clipCount
        .import Copy, Cut, Paste, Delete, Rename, NewFolder, path
        .import SideLoad, SideLists, SidePress, FavAdd, ThemeSave, ClockSave
        .import ViewSave, ToolbarSave, ToolDraw, ToolPress, tbMode, topY, Derive
        .import HistAdd, BigInit, Frame, Info, SelAll, HistBack, HistForward
.if COLS80
        .import MouseUnits, ColourMode
.endif
        .import Refresh, TaskPress, TaskOpen, OpenTask, ClipShow, ClipSave, ClipClear, fontDue, StartNote
        .import SpoolPress, QueueWin
        .import ListAgain, PaneInit, DrawPanes, PaneSwitch, TwoPanes, PaneAt, panes, active
        .import CopyOther, MoveOther, CdPath, DrawOther
        .export SideAt
        .exportzp rootPool
        .export dropReq, dropPath, sideCount, sideTops, sideLetters
        .export dname
        .import appsThere
        .import text
dropPath = text + 1024           ; a drop's target folder (listin.s; text's
                                ; start is Paste's "full"; 256 bytes)
        .export openReq, verNew, oldVer, SSys, KVersion, VerText, SGeo, KFormat
        .import TaskOrMount
        .import Root, Home, Top, ListEnd, Up, Fonts
        .import Eject, HasImage, IconUp
.if COLS80 = 0
        .import EjectIcon
.endif
        .import ThemeName, Paint, px0, px1, py0, py1, pcol
        .import ThemeUse, themeNames, themeCount, curName, PalAway
        .import PaintAll, PaintSide, Neutral, MenuNeutral, Recover
        .import lastMin, ClockDraw, ClockTick, TextWidth, boldOn, clockMode, viewMode
        .import tHead, tIcons, cHeadP, cSide, cSideIconP
        .import sideW, ejectCard, sideTx, rowH, bottom
        .export FileEngine, Redraw, SideRedraw, SideHeading, SideItem, SideGap
        .export SideArrows, View, Gush, Settings, Leave
        .import Validate
        .import PanesKeep
        .export itemText, itemName, itemIcon, itemEject

FE_ENTRY        = 30            ; the file engine: guExtTable + 30
SIDE_MAX        = 16            ; sidebar lines a click can choose
HEAD_STEP       = 10            ; a heading's lines and the gap after it
HEAD_IN         = 8             ; a heading's box: a cell in from both edges
SECTION_GAP     = 3             ; between the sidebar's sections
NAME_DX         = 10            ; a drive's disk name after its letter
GEOS_FIXED      = 1             ; its items before them: "GeoUltra" (the
                                ; submenu: info, settings, gush, print
                                ; queue, hibernate, reboots, BASIC)
GO_N            = 9             ; the go menu's items (GoTexts, GoDo)
THEME_ITEM      = 16            ; a view menu theme item: "* " and a name
THEME_NAME      = 15            ; a theme's name (themefile.s NAME_MAX)
THEMES_MAX      = 10            ; theme files the menu lists (themefile.s and
                                ; Settings' settings.inc the same; the user,
                                ; 2026-11-13)
MENU_ITEMS      = 7             ; a menu table's first item (after its frame)

ROOT_POOL       = 56            ; usb0-usb2, four behind a hub, SD: 50 bytes
        .segment "ZEROPAGE"

mp:             .res 2          ; a menu table (FitMenu, MoveMenu, Marks)
fitN:           .res 1          ; FitMenu, MenuLefts, Marks: a count
fitY:           .res 1          ; and a place
; The Ultimate's devices in the sidebar (Ultimate): anew with each drawing of
; it, so also after a program or desk accessory that used this memory (Back)
rootPool:       .res ROOT_POOL
rootEnd:        .res 1          ; where the next goes; 0: none
rootAt:         .res 1          ; OpenCode's place

        .segment "CODE"

; Start: the theme (the built-in default, or SETTINGS.INI's, side.s),
; the screen drawn, the menu installed, the clock ticking (appMain);
; back to MainLoop. What needs no other overlay is Boot's (overlay 5);
; the steps that load overlays stay here, in turn.
Start:
.if COLS80
        jsr ColourMode
.endif
        jsr OvlInit             ; (ovl.s: the overlays into the REU, while
        jsr BigInit             ; dirEntryBuf still holds our entry; the
                                ; icon view's icons, tooldraw.s)
        jsr Boot                ; (overlay 5: vectors, variables, the
                                ; menus' places)
        jsr Derive              ; the default theme (theme.s's record starts
                                ; as GeoUltra's), then SETTINGS.INI's
        jsr SideLoad            ; favourites, recent documents, the theme
        jsr DrawBar             ; (the menu at once: the notes below and a
        lda #<mainMenu          ; slow folder show the bar without it else)
        sta r0L
        lda #>mainMenu
        sta r0H
        lda #0
        jsr DoMenu
        jsr DrawRest
        jsr HistAdd             ; (the first place in the history)
        jsr HomeNote            ; (home.s: no GEOULTRA folder found)
        jsr StartNote           ; (note.s: updated, a session set aside)
        jsr TaskOpen            ; (a new task's path: opened, side.s)
        lda #$80                ; (theme.s ClockTick: CVT files dropped
        sta fontDue             ; into GEOULTRA/fonts installed, once the
                                ; desktop is on the screen)
        rts

; Press (otherPressVec): a press (not a release) in the list, else on a
; sidebar line (its drive's root; on a drive's eject icon its unmount).
Press:
.if COLS80
        jsr MouseUnits
.endif
        lda mouseData
        bmi @out
        jsr SpoolPress          ; (C clear: on the print queue's indicator)
        bcs :+
@out:   rts
:       jsr TaskPress           ; (C clear: on the tasks, list.s)
        bcc @end
        jsr ToolPress           ; (C clear: it was on the toolbar)
        bcc @end
        lda panes               ; two panes: the pane clicked made active
        beq @list
.if COLS80
        jsr InSide
        bcc @list
.endif
        jsr PaneAt
        cmp active
        beq @list
        jsr PaneSwitch
@list:  jsr ListPress           ; (overlay 8, listin.s)
        bcs :+
        jsr DropDo              ; (its drag: dropped here)
        jmp OpenReq             ; (its double click: opened here)
:       NOSIDE_BNE @end         ; (two panes: no sidebar)
        jsr SideAt              ; (the sidebar's line there)
        bcs @end
        tax
        bmi @lists
        cmp #'e'                ; A-D: on the eject icon (mount.s; a
        bcs @drive              ; drive without an image: entered)
        cmp #'a'
        bcc @drive
        pha
        lda ejectCard
        asl a
        asl a
        asl a
        sta tmp
        pla
        ldy mouseXPos
        cpy tmp
        bcc @drive
        jmp Eject
@drive: jmp Drive
@lists: jmp SidePress           ; (a favourite or recent document)
@end:   rts

; SideAt: C clear and A = the code of the sidebar's line under the pointer
; (sideLetters: a drive's letter, an Ultimate device's code (RootOf),
; CODE_FAV, CODE_REC + the slot); C set: none there, or no sidebar.
; Destroys A, X, tmp.
SideAt: lda mouseXPos+1         ; x left of its line
.if COLS80 = 0
        ora panes               ; (two panes: no sidebar)
.endif
        bne @none
        lda sideW
        sec
        sbc #1
        sta tmp
        lda mouseXPos
        cmp tmp
        bcs @none
        ldx #0                  ; the line whose rows hold the pointer (as
@line:  cpx sideCount           ; listin.s's SideLine for drops)
        bcs @none
        lda mouseYPos
        sec
        sbc sideTops,x
        bcc @next
        cmp rowH
        bcs @next
        lda sideLetters,x
        clc
        rts
@next:  inx
        bne @line
@none:  sec
        rts

; Key (keyVector): the actions' keys (KeyActs: C= + a letter or 8; DEL),
; else the list's.
        .byte WHEEL_MARK        ; (filebox.s OvWheel: the wheel's clicks as keys)
Key:
.if COLS80
        jsr MouseUnits
.endif
        lda keyData
        ldx #KeyActs_n - 1
@k:     cmp KeyActs,x
        beq @act
        dex
        bpl @k
        jsr ListKey             ; (overlay 8, listin.s; then RETURN's open)
        jmp OpenReq
@act:   txa
        asl a
        tax
        lda ActDo+1,x
        pha
        lda ActDo,x
        pha
        rts

; DropDo: a drop listin.s asked for (dropReq, DROP_*): into the other
; pane (panes.s), or into the folder dropPath: the selection copied or
; cut, path and dropPath exchanged for the paste, then back and read
; again.
DropDo: lda dropReq
        beq @end
        ldx #0
        stx dropReq
        cmp #DROP_TRASH         ; onto the delete button: as a press on it
        bne :+
        jmp Delete
:       cmp #DROP_PATH_COPY
        bcs @path
        lsr a                   ; (bit 0: a move)
        bcs :+
        jmp CopyOther
:       jmp MoveOther
@path:  lsr a
        bcs @cut
        jsr Copy
        jmp @in
@cut:   jsr Cut
@in:    jsr SwapPath
        jsr CdPath
        jsr Paste
        jsr SwapPath            ; back
        jsr CdPath
        jsr ListRead
        jmp ListDraw
@end:   rts

; SwapPath: path and dropPath exchanged (256 bytes each).
SwapPath:
        ldx #0
@b:     lda path,x
        ldy dropPath,x
        sta dropPath,x
        tya
        sta path,x
        inx
        bne @b
        rts

; OpenReq: the entry under the cursor opened when listin.s asked for it
; (openReq: an overlay must not open, Open may start a program or mount),
; or mounted (OPEN_MOUNT: a click on a disk image's mount icon).
OpenReq:
        lda openReq
        beq :+
        ldx #0
        stx openReq
        cmp #OPEN_MOUNT         ; (listin.s IconHit: the mount icon)
        bne @open
        jmp TaskOrMount         ; (list.s: a disk image mounted)
@open:  jmp Open
:       rts

KeyActs:
        .byte SHORTCUT | 'c', SHORTCUT | 'x', SHORTCUT | 'v'
        .byte SHORTCUT | 'r', SHORTCUT | 'n', KEY_DELETE, SHORTCUT | 'o'
        .byte SHORTCUT | 'f', SHORTCUT | 'i', SHORTCUT | 'a', SHORTCUT | 'g'
        .byte SHORTCUT | KEY_LEFT, SHORTCUT | KEY_RIGHT
        .byte SHORTCUT | 'p', SHORTCUT | ' ', SHORTCUT | 't', SHORTCUT | 'm'
        .byte SHORTCUT | 'w', SHORTCUT | '8', SHORTCUT | 'q'
KeyActs_n = * - KeyActs
ActDo:  .word Copy-1, Cut-1, Paste-1, Rename-1, NewFolder-1, Delete-1, Open-1
        .word FavAdd-1, InputKey-1, SelAll-1, Gush-1, HistBack-1, HistForward-1
        .word TwoPanes-1, PaneSwitch-1, CopyOther-1, MoveOther-1
        .word OpenTask-1, ModeKey-1, Info-1
        .assert (* - ActDo) / 2 = KeyActs_n, error, "an action per key"

; InputKey (C= I, as in GEOS 2.0's deskTop): the input driver chosen,
; kept in SETTINGS.INI (C set: none was; r1 its name).
InputKey:
        jsr InputBox
        bcs :+
        jmp InputSave           ; (not kept: it is in use all the same, until the next start)
:       rts

; The file menu's items: the menus closed, then the action.
MOpen:  jsr GotoFirstMenu
        jmp Open
MOpenTask:
        jsr GotoFirstMenu
        jmp OpenTask
MQueue: jsr GotoFirstMenu       ; (geos > print queue: spool.s)
        jmp QueueWin

; The clipboard menu (clip.s, overlay 3): the desktop drawn anew after show
; and save (they use the background screen for the scraps' data).
MClipShow:
        jsr GotoFirstMenu
        jsr ClipShow
        jmp Back
MClipSave:
        jsr GotoFirstMenu
        jsr ClipSave
        jsr ListRead
        jmp Back
MClipClear:
        jsr GotoFirstMenu
        jmp ClipClear           ; (its question gives back what was under it)
MCopy:  jsr GotoFirstMenu
        jmp Copy
MCut:   jsr GotoFirstMenu
        jmp Cut
MPaste: jsr GotoFirstMenu
        jmp Paste
MDelete:
        jsr GotoFirstMenu
        jmp Delete
MRename:
        jsr GotoFirstMenu
        jmp Rename
MNew:   jsr GotoFirstMenu
        jmp NewFolder
MFav:   jsr GotoFirstMenu
        jmp FavAdd
MCopyOther:
        jsr GotoFirstMenu
        jmp CopyOther
MMoveOther:
        jsr GotoFirstMenu
        jmp MoveOther
MInfo:  jsr GotoFirstMenu
        jmp Info                ; (infobox.s, overlay 10)
MAll:   jsr GotoFirstMenu
        jmp SelAll

; GoItem (the go menu: A = the item): the menus closed, then back,
; forward, up, root, home (as the toolbar's buttons), the system fonts
; (/f; the user, 2026-11-19), top or end.
GoItem: asl a
        tax
        lda GoDo+1,x
        pha
        lda GoDo,x
        pha
        jmp GotoFirstMenu       ; (its rts: the action)
GoDo:   .word HistBack-1, HistForward-1, Up-1, Root-1, Home-1, Apps-1, Fonts-1, Top-1, ListEnd-1
        .assert (* - GoDo) / 2 = GO_N, error, "an action per go item"
Apps:   lda #CODE_APPS          ; (programs: as the sidebar's line)
        jmp Drive

; FileEngine: A = function, Y = handle, r0-r4 (FILE_ENGINE.md).
FileEngine:
        jmp (feVec)

; Redraw: the whole screen in the theme, the menu too: DrawBar, the menu
; as it was (ReDoMenu; Start: DoMenu), DrawRest.
Redraw: jsr DrawBar
        jsr ReDoMenu
        ; (falls into DrawRest)

; DrawRest: the clock, the toolbar, the list read again (first: the
; sidebar's arrow follows its path), the sidebar, the list drawn.
DrawRest:
        jsr ClockDraw
        jsr ToolDraw            ; (toolbar.s; nothing when it is off)
        lda panes               ; two panes: panes.s
        beq :+
.if COLS80
        jsr DrawPanes
        jsr Sidebar
        jmp Frame
.else
        jmp DrawPanes
.endif
:       jsr ListAgain
        jsr Sidebar
        jmp ListDraw

; DrawBar: the screen cleared in the theme's colours, the line under the
; menu bar's row.
DrawBar:
        jsr PaintAll            ; (theme.s: the bitmap cleared too)
        lda #MENU_BOTTOM
        sta r11L
        jsr FullSpan
        lda #$FF
        sta lastMin             ; (ClockDraw: the date too)
        jmp HorizontalLine

; Sidebar: its colours and its line (x sideW - 1), "DRIVES" with a line
; per drive (A-D that are there, then E, the system drive), the
; Ultimate's roots, favourites and recent documents.
Sidebar:
.if COLS80 = 0
        lda panes               ; (two panes: no sidebar)
        beq :+
        rts
:
.endif
        jsr PaintSide
        ldx topY                ; (from the line above the content: under
        dex                     ; the menu bar's, or the toolbar's)
        stx r3L
        lda bottom
        sta r3H
        lda sideW
        sec
        sbc #1
        sta r4L
        lda #0
        sta r4H
        lda #$FF
        jsr VerticalLine
        jsr OpenCode
        lda topY
        sta sideY
        lda #0
        sta sideCount
        lda #T_SIDE_DRIVES
        jsr SideHeading
        lda curDrive            ; (DiskName opens each drive)
        sta homeDrive
        ldx #0
@drive: stx drv
        lda driveType,x
        beq @next
        jsr DiskName            ; its disk's name after the letter
        lda drv
        clc
        adc #'A'
        sta driveLine
        lda #<driveLine
        sta itemText
        lda #>driveLine
        sta itemText+1
        lda #<dname
        sta itemName
        lda #>dname
        sta itemName+1
        ldx drv                 ; a native drive: its own icon
        lda driveType,x
        and #$0F
        cmp #DRV_NATIVE
        lda #IC_DRIVE
        bcc :+
        lda #IC_RAM
:       sta itemIcon
        lda drv                 ; an image there: the eject icon
        jsr HasImage
        lda #0
        bcs :+
        lda #1
:       sta itemEject
        lda drv
        clc
        adc #'a'
        jsr SideItem
@next:  ldx drv
        inx
        cpx #4
        bcc @drive
        lda homeDrive           ; the current drive again
        jsr SetDevice
        jsr OpenDisk
        lda #<ELetter           ; drive E, as the others
        sta itemText
        lda #>ELetter
        sta itemText+1
        lda #<SystemText
        sta itemName
        lda #>SystemText
        sta itemName+1
        lda #IC_DRIVE
        sta itemIcon
        lda #0
        sta itemEject
        lda #'e'
        jsr SideItem
        lda appsThere           ; "Programs": GEOULTRA/apps (apps.s)
        beq :+
        lda #T_SIDE_PROGRAMS
        ldx #0
        stx itemName+1
        jsr Text
        lda #<textBuf
        sta itemText
        lda #>textBuf
        sta itemText+1
        lda #IC_APP
        sta itemIcon
        lda #CODE_APPS
        jsr SideItem
:       jmp Ultimate

; OpenCode: openCode = the sidebar code of the drive or Ultimate device
; the list is in ('a'-'e', or RootOf's code of a device; 0: neither), for
; its arrow. Destroys A, X, Y.
OpenCode:
        lda #0
        sta openCode
        lda path + 1
        beq @end
        ldx path + 2
        beq @set                ; "/b" or "/b/...": the letter
        cpx #'/'
        beq @set
        ldx #0                  ; from each place in rootPool: a name there
@from:  stx rootAt              ; ("/usb0": only at its start) that is the
        ldy #0                  ; path's first part
@ch:    lda rootPool,x
        beq @zero
        cmp path,y
        bne @next
        inx
        iny
        bne @ch
@zero:  tya                     ; (no name starts with its zero)
        beq @next
        lda path,y
        beq @is
        cmp #'/'
        beq @is
@next:  ldx rootAt
        inx
        cpx rootEnd
        bcc @from
@end:   rts
@is:    ldx rootAt
        inx
        txa
@set:   sta openCode
        rts

; Ultimate: "ULTIMATE" and a line for each of the Ultimate's devices that
; is there (the root listing's Ultimate folders: none without a Command
; Interface); their paths ("/usb0", "/usb12", "/sd") one after another in
; rootPool, a line's code its path's place there + 1 (RootOf, open.s).
Ultimate:
        lda #<rootPath
        sta r0L
        lda #>rootPath
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        lda #0
        sta rootEnd
        txa
        beq @entry
        jmp SideLists
@entry: lda #<uInfo
        sta r1L
        lda #>uInfo
        sta r1H
        lda #<dname
        sta r2L
        lda #>dname
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @close
        lda uInfo               ; (FI_KIND)
        cmp #K_UDIR
        bne @entry
        ldx rootEnd             ; the heading before the first
        bne @line
        jsr SideGap
        lda #T_SIDE_ULTIMATE
        jsr SideHeading
@line:  ldx rootEnd             ; its path into rootPool
        lda #'/'
        sta rootPool,x
        ldy #0
@copy:  inx
        cpx #ROOT_POOL          ; (full: no more lines; the path line's
        bcs @close              ; list and typed paths still have them)
        lda dname,y
        sta rootPool,x
        beq @in
        iny
        bne @copy
@in:    inx
        ldy rootEnd
        iny
        sty code
        stx rootEnd
        jsr OpenCode            ; (the open one is known only now)
        lda #<dname
        sta itemText
        lda #>dname
        sta itemText+1
        lda #0
        sta itemName+1
        sta itemEject
        lda dname
        ldx #IC_SD
        cmp #'s'
        beq :+
        ldx #IC_USB
:       stx itemIcon
        lda code
        jsr SideItem
        jmp @entry
@close: ldy handle
        lda #FE_CLOSE
        jsr FileEngine
        jmp SideLists           ; favourites, recent documents (side.s)

; SideRedraw: the sidebar cleared and drawn again (side.s, mount.s); the
; current drive put back.
SideRedraw:
        NOSIDE_BNE SideNone     ; (two panes: no sidebar)
        lda #0
        jsr SetPattern
        lda topY
        sta r2L
        lda bottom
        sta r2H
        lda #0
        sta r3L
        sta r3H
        sta r4H
        lda sideW
        sta r4L
        dec r4L
        jsr Rectangle
        jsr Sidebar
        jmp Frame               ; (list.s: the lines round the areas)

; SideNone: nothing (Sidebar's neighbours with two panes: no sidebar).
SideNone:
        rts

; SideArrows: the open drive's arrow moved to the line of the drive or
; root the list is in now (open.s, Into; side.s): column 0 of each
; sidebar line cleared, the arrow drawn on the one that matches.
SideArrows:
        NOSIDE_BNE SideNone     ; (two panes: no sidebar)
        jsr OpenCode
        ldx #0
@line:  cpx sideCount
        bcs @end
        stx at
        lda sideTops,x
        sta sideY
        lda #0
        jsr SetPattern
        lda sideY
        sta r2L
        clc
        adc #7
        sta r2H
        lda #0
        sta r3L
        sta r3H
        sta r4H
        lda #7
        sta r4L
        jsr Rectangle
        ldx at
        lda sideLetters,x
        cmp openCode
        bne @next
        lda #IC_ARROW           ; (in the sidebar's ink, as the line at the
                                ; left edge is in its cell; #137)
        ldx #0
        ldy sideY
        jsr IconUp
@next:  ldx at
        inx
        bne @line
@end:   rts

; SideGap: a few lines between the sidebar's sections.
SideGap:
        lda sideY
        clc
        adc #SECTION_GAP
        sta sideY
        rts

; SideHeading: the heading, text A (T_SIDE_*; plain, no style codes) on the
; next cell row, in the theme's heading style: inverted (a box around
; the text), band (the sidebar's width), underlined, plain (bold). Its
; colours leave out the first and the last cell: the lines at the sidebar's
; edges are in them and keep their ink (#137). C set when there is no room left.
SideHeading:
        sta hText
        lda sideY               ; on a cell row
        clc
        adc #7
        and #$F8
        sta sideY
        clc
        adc #7
        cmp bottom
        bcc :+
        beq :+
        sec
        rts
:       lda hText
        ldx #0
        jsr Text                ; (errors.s: to textBuf)
        lda tHead
        cmp #ST_PLAIN
        beq @text               ; (plain: no colours of its own)
        lda #1                  ; the heading colours on its cells
        sta px0
        lda sideW
        sec
        sbc #HEAD_IN + 1
        lsr a
        lsr a
        lsr a
        sta px1
        lda sideY
        lsr a
        lsr a
        lsr a
        sta py0
        sta py1
        lda cHeadP
        sta pcol
        jsr Paint
@text:  lda tHead               ; bold when underlined or plain
        cmp #ST_UNDERLINED
        bcc :+
        lda #SET_BOLD
        sta currentMode
        lda #1
        sta boldOn
:       lda #HEAD_IN + 2
        sta tx
        lda sideY
        clc
        adc #6
        tay
        lda sideW
        sec
        sbc #HEAD_IN + 1
        sta clip
        lda #<textBuf
        ldx #>textBuf
        jsr SideText
        lda #0
        sta currentMode
        sta boldOn
        lda tHead
        cmp #ST_UNDERLINED
        beq @under
        bcs @done               ; (plain)
        lda sideY               ; inverted or band: the box inverted
        sta r2L
        clc
        adc #7
        sta r2H
        lda #0
        sta r3H
        sta r4H
        lda tHead
        bne @band
        lda #HEAD_IN            ; inverted: from there to the text's end + 6
        sta r3L
        lda #<textBuf
        sta r0L
        lda #>textBuf
        sta r0H
        jsr TextWidth
        lda r2L
        clc
        adc #HEAD_IN + 2 + 6
        sta r4L
        lda sideY               ; (TextWidth used r2)
        sta r2L
        clc
        adc #7
        sta r2H
        jmp @inv
@band:  lda #HEAD_IN
        sta r3L
        lda sideW
        sec
        sbc #HEAD_IN + 1
        sta r4L
@inv:   jsr InvertRectangle
        jmp @done
@under: lda sideY               ; underlined: a line under it
        clc
        adc #7
        sta r11L
        lda #HEAD_IN + 2
        sta r3L
        lda #0
        sta r3H
        sta r4H
        lda sideW
        sec
        sbc #HEAD_IN + 3
        sta r4L
        lda #$FF
        jsr HorizontalLine
@done:  lda sideY
        clc
        adc #HEAD_STEP
        sta sideY
        clc
        rts

; SideItem: a sidebar line with code A at sideY: the open drive's arrow
; (openCode), its icon (itemIcon, when the theme has icons), itemText
; and, when itemName+1 is not 0, itemName after it (a drive's disk
; name), the eject icon when itemEject. C set when there is no room
; left (nothing drawn).
SideItem:
        sta code
        lda sideY
        clc
        adc #7
        cmp bottom
        bcc :+
        beq :+
        sec
        rts
:       lda code
        jsr SideLine
        lda code                ; the open drive or root: an arrow
        cmp openCode
        bne @icon
        lda #IC_ARROW
        ldx #0
        ldy sideY
        jsr IconUp
@icon:  lda tIcons
        bne @text
        lda #1
        sta px0
        sta px1
        lda cSideIconP
        jsr ItemCells
        lda itemIcon
        ldx #1
        ldy sideY
        jsr IconUp
@text:  lda sideW               ; clipped at the edge, or before the eject
        sec                     ; icon
        sbc #3
        ldx itemEject
        beq :+
        lda ejectCard
        asl a
        asl a
        asl a
        sec
        sbc #2
:       sta clip
        lda sideTx
        sta tx
        lda sideY
        clc
        adc #BASELINE
        tay
        lda itemText
        ldx itemText+1
        jsr SideText
        lda itemName+1
        beq @eject
        lda sideTx
        clc
        adc #NAME_DX
        sta tx
        lda sideY
        clc
        adc #BASELINE
        tay
        lda itemName
        ldx itemName+1
        jsr SideText
@eject: lda itemEject
        beq @next
        jsr EjectUp
@next:  lda sideY
        clc
        adc rowH
        sta sideY
        clc
        rts

; ItemCells: cells px0-px1, the rows of the line at sideY, get colour A.
ItemCells:
        sta pcol
        lda sideY
        lsr a
        lsr a
        lsr a
        sta py0
        lda sideY
        clc
        adc #7
        lsr a
        lsr a
        lsr a
        sta py1
        jmp Paint

; SideLine: a sidebar line for a click: code A (a drive letter, or an
; Ultimate root's code, open.s, Drive; with bit 7 a favourite or recent
; document, side.s), its top row sideY.
SideLine:
        ldy sideCount
        cpy #SIDE_MAX
        bcs @end
        sta sideLetters,y
        lda sideY
        sta sideTops,y
        inc sideCount
@end:   rts

; EjectUp: the eject icon on the sidebar line at sideY.
EjectUp:
.if COLS80
        lda #IC_EJECT80
        ldx ejectCard
        ldy sideY
        jmp IconUp
.else
        lda #<EjectIcon
        sta r0L
        lda #>EjectIcon
        sta r0H
        lda ejectCard
        sta r1L
        lda sideY
        sta r1H
        lda #1
        sta r2L
        lda #8
        sta r2H
        jmp BitmapUp
.endif

; SideText: the text at A/X at x tx, baseline Y, clipped at clip.
SideText:
        sta r0L
        stx r0H
        sty r1H
        lda tx
        sta r11L
        lda #0
        sta r11H
        sta rightMargin+1
        lda clip
        sta rightMargin
        jmp PutWhole            ; (list.s: and the whole width again)

; DiskName: dname = drive drv's disk name (OpenDisk gives r5 = it,
; padded with $A0); empty when the disk cannot be opened. Sidebar puts
; the current drive back.
DiskName:
        lda #0
        sta dname
        lda drv
        clc
        adc #8
        jsr SetDevice
        jsr OpenDisk
        txa
        bne @end
        ldy #0
@ch:    lda (r5),y
        cmp #$A0
        beq @zero
        sta dname,y
        iny
        cpy #DA_NAME_LEN - 1
        bcc @ch
@zero:  lda #0
        sta dname,y
@end:   rts

; --- Menus --------------------------------------------------------------
; Every submenu is a DYN_SUB_MENU: its routine paints the menu bar's
; colours under it (MenuNeutral) before GEOS draws it.

; A menu's text is a number (lang/texts.txt; TX_BASE + it, as PutString
; takes it), so the tables below fit every language. An item's key, at
; the menu's right edge, is part of its text ({right}; gettext.s Numbered):
; the C= sign and the letter in bold, as Berkeley's programs show theirs
; (issue #29).
                                ; the menus' right edges in their tables:
FILE_R          = 163           ; the least, FitMenu makes a menu wider
VIEW_R          = 129           ; for longer texts
SYS_R           = GEOS_R + 92     ; geos > GeoUltra
SUB_BACK        = 19            ; a submenu's left before its menu's right
KEY_GAP         = 6             ; between a text and its key
; FileMenu, ViewMenu, ClipMenu, SysMenu: r0 = their tables, the menu bar's
; colours under them. ViewMenu marks the theme in use with "*".
FileMenu:
        lda #<fileMenu
        ldx #>fileMenu
        bne MenuR0
GoMenu: lda #<goMenu
        ldx #>goMenu
        bne MenuR0
ClipMenu:
        lda #<clipMenu
        ldx #>clipMenu
        bne MenuR0
SysMenu:                        ; (geos > GeoUltra)
        lda #<sysMenu
        ldx #>sysMenu
        bne MenuR0
ViewMenu:
        lda #<viewMenu          ; theme, view, clock, toolbar: submenus,
        ldx #>viewMenu          ; moved along with its right edge
        jsr MenuR0
        ldx #SUBS_N - 1
@sub:   lda SubLo,x
        sta mp
        lda SubHi,x
        sta mp+1
        lda viewMenu + 4
        sec
        sbc #SUB_BACK
        jsr MoveMenu
        dex
        bpl @sub
        rts                     ; (r0: the view menu)
MenuR0: sta r0L
        stx r0H
        jsr FitMenu
        jmp MenuNeutral

; MoveMenu: the menu table at mp to left x A, its right edge along.
; Keeps X, r0.
MoveMenu:
        ldy #2
        sec
        sbc (mp),y
        pha
        jsr @add
        pla
        ldy #4
@add:   clc
        adc (mp),y
        sta (mp),y
        rts

; FitMenu: the vertical menu table at r0 made as wide as its widest text
; needs, never narrower than it is (x below 256). Keeps r0; destroys A,
; X, Y, r2, mp, textBuf.
FitMenu:
        lda r0L
        sta mp
        pha
        lda r0H
        sta mp+1
        pha
        ldy #6
        lda (mp),y
        and #$1F
        sta fitN
        ldy #MENU_ITEMS
@item:  sty fitY
        lda (mp),y              ; its text: a string, or a number
        sta r0L
        iny
        lda (mp),y
        sta r0H
        jsr ItemWidth
        clc                     ; 4 pixels before it and 4 after
        adc #8
        ldy #2
        adc (mp),y
        bcs @next
        ldy #4
        cmp (mp),y
        bcc @next
        sta (mp),y
@next:  lda fitY
        clc
        adc #5
        tay
        dec fitN
        bne @item
        pla
        sta r0H
        pla
        sta r0L
        rts

; ItemWidth: A = the pixels of the menu text at r0 (a string or TX_BASE
; + a number), with its key's gap. Destroys X, Y, r0, r2, textBuf.
ItemWidth:
        lda r0H
        and #$F8
        cmp #>TX_BASE
        bne @string
        lda r0H
        and #7
        tax
        lda r0L
        jsr Text                ; (r0: textBuf)
@string:
        jsr TextWidth
.if COLS80                      ; (menus are not doubled: pixels again)
        asl r2L
.endif
        ldy #$FF
@key:   iny
        lda (r0),y
        beq @plain
        cmp #TX_RIGHT
        bne @key
        lda #KEY_GAP + 1        ; (one more: the bold letter, not counted
@plain: clc                     ; by TextWidth; @plain: A = 0)
        adc r2L
        rts

SubLo:  .byte <themeMenu, <viewsMenu, <clockMenu, <toolbarMenu
SubHi:  .byte >themeMenu, >viewsMenu, >clockMenu, >toolbarMenu
SUBS_N  = * - SubHi

.if COLS80                      ; (80 columns: overlay 9, for the core's room)
        .segment "OV9"
        .export Ov_ViewsMenu, Ov_ToolbarMenu, Ov_ClockMenu
.define ViewsMenu Ov_ViewsMenu
.define ToolbarMenu Ov_ToolbarMenu
.define ClockMenu Ov_ClockMenu
.endif
; ViewsMenu (view > view), ClockMenu (view > clock): "*" before the
; choice in use.
ViewsMenu:
        ldy viewMode
        ldx #0
        beq Marks
ToolbarMenu:
        ldy tbMode
        ldx #1
        bne Marks
ClockMenu:
        ldy clockMode
        ldx #2
; Marks: menu X of MarkLo (MarkN items, their texts from MarkText on):
; each text with "* " before it for item Y, "  " for the others, in
; themeItems (the theme menu's names, made anew by ThemeMenu each time:
; only one of these submenus is open); then r0 = the menu, its colours
; under it.
MARK_ROOM       = 2 * THEME_ITEM        ; a text's bytes there
        .assert 3 * MARK_ROOM <= THEMES_MAX * THEME_ITEM, error, "Marks: themeItems"
Marks:  sty at
        lda MarkN,x
        sta markN
        lda MarkLo,x
        sta mp
        lda MarkHi,x
        sta mp+1
        lda MarkText,x
        sta fitN
        ldy #MENU_ITEMS
        ldx #0
@item:  lda MarkAt,x
        sta (mp),y              ; the item's text: there
        sta r0L
        iny
        lda MarkAtHi,x
        sta r0H
        sta (mp),y
        tya
        pha
        txa
        pha
        lda #' '
        cpx at
        bne :+
        lda #'*'
:       ldy #0
        sta (r0),y
        iny
        lda #' '
        sta (r0),y
        lda r0L
        clc
        adc #2
        sta r0L
        bcc :+
        inc r0H
:
        lda fitN
        inc fitN
        ldx #0
.if COLS80
        cmp #T_VIEWS_LIST       ; (the plain list's place: the panel)
        bne :+
        lda #<T_VIEWS_PANEL
        ldx #>T_VIEWS_PANEL
:
.endif
        ldy #MARK_ROOM - 2
        jsr TextR0
        pla
        tax
        pla
        clc
        adc #4
        tay
        inx
        cpx markN
        bcc @item
        lda mp
        ldx mp+1
        jmp MenuR0
MarkLo:   .byte <viewsMenu, <toolbarMenu, <clockMenu
MarkHi:   .byte >viewsMenu, >toolbarMenu, >clockMenu
MarkText: .byte T_VIEWS_LIST, T_TOOLBAR_TWO, T_CLOCK_ON
MarkN:    .byte 3, 3, 2
markN:    .byte 0
        .assert T_VIEWS_DETAILED = T_VIEWS_LIST + 2 && T_TOOLBAR_OFF = T_TOOLBAR_TWO + 2 && T_CLOCK_OFF = T_CLOCK_ON + 1, error, "Marks: numbers in a row"
MarkAt:   .lobytes themeItems, themeItems + MARK_ROOM, themeItems + 2 * MARK_ROOM
MarkAtHi: .hibytes themeItems, themeItems + MARK_ROOM, themeItems + 2 * MARK_ROOM
.if COLS80
.undefine ViewsMenu
.undefine ToolbarMenu
.undefine ClockMenu
        .import ViewsMenu, ToolbarMenu, ClockMenu
        .segment "CODE"
.endif

; RunDA (geos > an accessory; A = the item: 1 the first accessory): in
; GEOS's colours; the desktop drawn again when it ends.
RunDA:  sec                     ; (item A: the accessory A - GEOS_FIXED)
        sbc #GEOS_FIXED
        sta tmp
        jsr GotoFirstMenu
        ldx tmp
        lda DaLo,x
        sta r6L
        lda DaHi,x
        sta r6H
        jmp StartR6             ; (open.s: GetFile, then the desktop again)

; Theme (view > theme > a theme; A = the item, 0 the first): in use
; (themefile.s: its file over the built-in theme) with its view, saved
; (side.s, SETTINGS.INI [desktop]), the screen drawn in it.
Theme:  sta tmp
        jsr GotoFirstMenu
        lda tmp
        jsr ThemeAt
        lda r1L
        sta r0L
        lda r1H
        sta r0H
        jsr ThemeUse
        jsr ThemeSave           ; (ThemeUse sent its palette, or the
                                ; Ultimate's own for one without)
        jmp Back

; ThemeAt: r1 = the name of the theme menu's item A (a file's, or a
; built-in theme's without files). Keeps nothing.
ThemeAt:
        ldx themeCount
        beq @built
        tax                     ; themeNames + A * THEME_NAME
        lda #<themeNames
        sta r1L
        lda #>themeNames
        sta r1H
@add:   dex
        bmi @end
        lda r1L
        clc
        adc #THEME_NAME
        sta r1L
        bcc @add
        inc r1H
        bne @add
@end:   rts
@built: jmp ThemeName

; View (view > view > list, icons, detailed; A = the item): the list
; drawn that way (the icon view: iconview.s), saved.
View:   sta tmp
        jsr GotoFirstMenu
        lda tmp
        ldx panes               ; (two panes: no detailed view, its columns
        beq :+                  ; do not fit; the list instead)
        cmp #VIEW_DETAILED
        bne :+
        lda #VIEW_LIST
:       sta viewMode
        jsr Derive              ; (the icon view: its grid)
        jsr ViewSave
        lda panes               ; two panes: one view for both, the other
        beq :+                  ; drawn too (#77)
        jsr DrawOther
:       jmp ListDraw

; Toolbar (view > toolbar > two lines, one line, off; A = the item):
; the layout derived anew, saved, the screen and the menu drawn again
; (Back, as after a theme).
Toolbar:
        sta tmp
        jsr GotoFirstMenu
        lda tmp
        sta tbMode
        jsr Derive
        jsr ToolbarSave
        jmp Back                ; (open.s: drawn again, the menu too)

; Clock (view > clock > on, off; A = the item): saved,
; drawn again.
Clock:  sta tmp
        jsr GotoFirstMenu
        lda tmp
        sta clockMode
        jsr ClockSave
        jmp ClockDraw

; Gush (file > gush): GeoUltra's shell in the desktop's place.
Gush:   lda #<GushName
        ldx #>GushName
        bne RunSys              ; (always)
; Settings (geos > settings, the toolbar): GeoUltra Settings
; (docs/design/SETTINGS.md) from drive E, as gush.
Settings:
        lda #<SettingsName
        ldx #>SettingsName
; RunSys: the program on drive E named at A/X started in the desktop's
; place (FE_RUNSYS); back here only when it cannot start.
RunSys: pha                     ; (the name kept: GotoFirstMenu, with a
        txa                     ; menu open, and Leave change r0; the
        pha                     ; user's test 2026-11-13: geos > gush and
        jsr GotoFirstMenu       ; settings did nothing)
        jsr Leave
        pla
        sta r0H
        pla
        sta r0L
        lda #FE_RUNSYS
        jsr FileEngine
        jmp Back

; Leave: before a program or a desk accessory takes the screen: the
; other pane's folder kept (inifile.s, overlay 4), GEOS's colours
; (theme.s Neutral) and the Ultimate's own palette (themefile.s
; PalAway). From the
; core only (the overlay call). Destroys A, X, Y, r0-r3 (PalAway's call
; to the Ultimate): a caller sets r0-r3 for GetFile after it (open.s
; Launch; the user's hand test 2026-12-05).
Leave:  jsr PanesKeep
        jsr PalAway
        jmp Neutral

; ModeSwitch (geos > switch to 40 or 80 columns, on the C128): the other
; screen, and the desktop made for it (EnterDeskTop, by graphMode), with the
; panes as they are. Core: Leave loads other overlays.
; ModeGo (open.s Get): the same, not from the menu.
C128_FLAG       = $C013         ; (info.s c128Flag; GEOS's own)
SetNewMode      = $C2DD         ; GEOS 128's jump table
        .export ModeGo
; ModeKey (C=8): the same by the keyboard; nothing on the C64.
ModeKey:
        bit C128_FLAG
        bmi ModeGo
        rts
ModeSwitch:
        jsr GotoFirstMenu
ModeGo: jsr Leave
        lda graphMode
        eor #GR_80
        sta graphMode
        jsr SetNewMode
        jmp EnterDeskTop

; The accessories' names in daNames, DA_NAME_LEN apart.
DaLo:   .repeat DA_MAX, i
        .byte <(daNames + i * DA_NAME_LEN)
        .endrepeat
DaHi:   .repeat DA_MAX, i
        .byte >(daNames + i * DA_NAME_LEN)
        .endrepeat

rootPath:       .byte "/", 0
ELetter:        .byte "E", 0
SystemText:     .byte "System", 0
GushName:       .byte "gush", 0
SettingsName:   .byte "GU Settings", 0

        .segment "DATA"

        .export mainMenu, geosMenu, viewMenu
mainMenu:
        .byte 0, MENU_BOTTOM
        .word 0, 150
        .byte HORIZONTAL | UN_CONSTRAINED | 5
        .word GeosText
        .byte DYN_SUB_MENU
        .word GeosMenu
        .word TX_BASE + T_MENU_FILE
        .byte DYN_SUB_MENU
        .word FileMenu
        .word TX_BASE + T_MENU_VIEW
        .byte DYN_SUB_MENU
        .word ViewMenu
        .word TX_BASE + T_MENU_GO
        .byte DYN_SUB_MENU
        .word GoMenu
        .word TX_BASE + T_MENU_CLIP
        .byte DYN_SUB_MENU
        .word ClipMenu

geosMenu:
        .byte MENU_BOTTOM, MENU_BOTTOM + 2 * 14
        .word 0, GEOS_R
        .byte VERTICAL | UN_CONSTRAINED | GEOS_FIXED
geosItems:
        .word GeoUltraItem      ; (one fixed line, the rest in its submenu:
        .byte DYN_SUB_MENU      ; the user, 2026-11-20)
        .word SysMenu
        .res DA_MAX * 5         ; (the accessories, GeosMenu)
        .res 5                  ; (the C128: to the other screen)

; geos > GeoUltra: info, settings, gush, validate disk (ctxmenu.s, issue
; #11), the print queue, hibernate now, remove stick,
; reboot (the session kept), reboot fresh, BASIC.
SYS_N           = 10
sysMenu:
        .byte MENU_BOTTOM, MENU_BOTTOM + SYS_N * 14
        .word SYS_L, SYS_R
        .byte VERTICAL | UN_CONSTRAINED | SYS_N
        .word TX_BASE + T_SYS_INFO
        .byte MENU_ACTION
        .word About
        .word TX_BASE + T_SYS_SETTINGS
        .byte MENU_ACTION
        .word Settings
        .word TX_BASE + T_SYS_GUSH
        .byte MENU_ACTION
        .word Gush
        .word TX_BASE + T_SYS_VALID
        .byte MENU_ACTION
        .word Validate
        .word TX_BASE + T_SYS_QUEUE         ; (the print spooler, spool.s)
        .byte MENU_ACTION
        .word MQueue
        .word TX_BASE + T_SYS_HIB
        .byte MENU_ACTION
        .word MHibernate
        .word TX_BASE + T_SYS_REMOVE
        .byte MENU_ACTION
        .word MRemove
        .word TX_BASE + T_SYS_REBOOT
        .byte MENU_ACTION
        .word MReboot
        .word TX_BASE + T_SYS_FRESH
        .byte MENU_ACTION
        .word MFresh
        .word TX_BASE + T_SYS_BASIC
        .byte MENU_ACTION
        .word MBasic

fileMenu:
        .byte MENU_BOTTOM, MENU_BOTTOM + 13 * 14
        .word 30, FILE_R
        .byte VERTICAL | UN_CONSTRAINED | 13
        .word TX_BASE + T_FILE_OPEN
        .byte MENU_ACTION
        .word MOpen
        .word TX_BASE + T_FILE_TASK
        .byte MENU_ACTION
        .word MOpenTask
        .word TX_BASE + T_FILE_INFO
        .byte MENU_ACTION
        .word MInfo
        .word TX_BASE + T_FILE_COPY
        .byte MENU_ACTION
        .word MCopy
        .word TX_BASE + T_FILE_CUT
        .byte MENU_ACTION
        .word MCut
        .word TX_BASE + T_FILE_PASTE
        .byte MENU_ACTION
        .word MPaste
        .word TX_BASE + T_FILE_COPYOTHER
        .byte MENU_ACTION
        .word MCopyOther
        .word TX_BASE + T_FILE_MOVEOTHER
        .byte MENU_ACTION
        .word MMoveOther
        .word TX_BASE + T_FILE_DELETE
        .byte MENU_ACTION
        .word MDelete
        .word TX_BASE + T_FILE_RENAME
        .byte MENU_ACTION
        .word MRename
        .word TX_BASE + T_FILE_NEW
        .byte MENU_ACTION
        .word MNew
        .word TX_BASE + T_FILE_ALL
        .byte MENU_ACTION
        .word MAll
        .word TX_BASE + T_FILE_FAV
        .byte MENU_ACTION
        .word MFav

viewMenu:
        .byte MENU_BOTTOM, MENU_BOTTOM + 6 * 14
        .word 58, VIEW_R
        .byte VERTICAL | UN_CONSTRAINED | 6
        .word TX_BASE + T_VIEW_THEME
        .byte DYN_SUB_MENU
        .word ThemeMenu
        .word TX_BASE + T_VIEW_VIEW
        .byte DYN_SUB_MENU
        .word ViewsMenu
        .word TX_BASE + T_VIEW_CLOCK
        .byte DYN_SUB_MENU
        .word ClockMenu
        .word TX_BASE + T_VIEW_TOOLBAR
        .byte DYN_SUB_MENU
        .word ToolbarMenu
        .word TX_BASE + T_VIEW_PANES
        .byte MENU_ACTION
        .word TwoPanes
        .word TX_BASE + T_VIEW_REFRESH
        .byte MENU_ACTION
        .word Refresh

themeMenu:                              ; (beside the view menu's items;
        .byte MENU_BOTTOM, MENU_BOTTOM + THEMES_N * 14  ; ThemeMenu sets the
        .word 110, 199                                  ; bottom and count)
        .byte VERTICAL | UN_CONSTRAINED | THEMES_N
        .repeat THEMES_MAX, i
        .word themeItems + i * THEME_ITEM
        .byte MENU_ACTION
        .word Theme
        .endrepeat

viewsMenu:
        .byte MENU_BOTTOM + 14, MENU_BOTTOM + 14 + 3 * 14
        .word 110, 179
        .byte VERTICAL | UN_CONSTRAINED | 3
        .word TX_BASE + T_VIEWS_LIST
        .byte MENU_ACTION
        .word View
        .word TX_BASE + T_VIEWS_ICONS
        .byte MENU_ACTION
        .word View
        .word TX_BASE + T_VIEWS_DETAILED
        .byte MENU_ACTION
        .word View

clockMenu:
        .byte MENU_BOTTOM + 28, MENU_BOTTOM + 28 + 2 * 14
        .word 110, 179
        .byte VERTICAL | UN_CONSTRAINED | 2
        .word TX_BASE + T_CLOCK_ON
        .byte MENU_ACTION
        .word Clock
        .word TX_BASE + T_CLOCK_OFF
        .byte MENU_ACTION
        .word Clock

toolbarMenu:
        .byte MENU_BOTTOM + 42, MENU_BOTTOM + 42 + 3 * 14
        .word 110, 179
        .byte VERTICAL | UN_CONSTRAINED | 3
        .word TX_BASE + T_TOOLBAR_TWO
        .byte MENU_ACTION
        .word Toolbar
        .word TX_BASE + T_TOOLBAR_ONE
        .byte MENU_ACTION
        .word Toolbar
        .word TX_BASE + T_TOOLBAR_OFF
        .byte MENU_ACTION
        .word Toolbar

goMenu:
        .byte MENU_BOTTOM, MENU_BOTTOM + GO_N * 14
        .word 80, 159
        .byte VERTICAL | UN_CONSTRAINED | GO_N
        .word TX_BASE + T_GO_BACK
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_FORWARD
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_UP
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_ROOT
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_HOME
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_PROGRAMS
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_FONTS
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_TOP
        .byte MENU_ACTION
        .word GoItem
        .word TX_BASE + T_GO_END
        .byte MENU_ACTION
        .word GoItem

clipMenu:                               ; (was "disk", refresh only; the
        .byte MENU_BOTTOM, MENU_BOTTOM + 3 * 14 ; user, 2026-11-15: refresh
        .word 98, 165                   ; stays in view, the clipboard here)
        .byte VERTICAL | UN_CONSTRAINED | 3
        .word TX_BASE + T_CLIP_SHOW
        .byte MENU_ACTION
        .word MClipShow
        .word TX_BASE + T_CLIP_SAVE
        .byte MENU_ACTION
        .word MClipSave
        .word TX_BASE + T_CLIP_CLEAR
        .byte MENU_ACTION
        .word MClipClear


GeosText:       .byte "geos", 0
GeoUltraItem:   .byte "GeoUltra", 0
driveLine:      .byte "A", 0

dropReq:        .byte 0         ; listin.s: a drop (DROP_*), done by DropDo
openReq:        .byte 0         ; listin.s: open the entry under the cursor
        .export feVec
feVec:          .word 0
sideY:          .byte 0         ; the next sidebar line's top
drv:            .byte 0
homeDrive:      .byte 0
sideCount:      .byte 0
sideLetters:    .res SIDE_MAX   ; each sidebar line's code (Drive)
sideTops:       .res SIDE_MAX   ; and its top pixel row
handle:         .byte 0
tmp:            .byte 0
at:             .byte 0
daCount:        .byte 0
nThemes:        .byte 0         ; the theme menu's items
openCode:       .byte 0         ; the drive or root the list is in
code:           .byte 0
tx:             .byte 0         ; SideText's x
clip:           .byte 0         ; and right edge
hText:          .byte 0         ; its text's number
itemText:       .word 0         ; SideItem's line
itemName:       .word 0
itemIcon:       .byte 0
itemEject:      .byte 0

        .segment "DATA"

; SETTINGS.INI's [system] version= (inifile.s VerCheck, in the core for
; overlay 4's room; issue #24).
SSys:           .byte "system", 0
KVersion:       .byte "version", 0
SGeo:           .byte "geoultra", 0 ; (inifile.s VerCheck: [geoultra]
KFormat:        .byte "format", 0   ; format=, issue #24)
VerText:        .byte VERSION_TEXT, 0
verNew:         .byte 0         ; inifile.s VerCheck: $80 GeoUltra updated
                                ; (DATA: 0 at each start; BSS is not cleared)

        .segment "BSS"

oldVer:         .res VER_MAX + 1 ; (note.s StartNote; the old version)
dname:          .res 64         ; (also inifile.s SortSave's value)
uInfo:          .res 16
        .export daNames         ; (actions.s OtherAsk)
daNames:        .res DA_MAX * DA_NAME_LEN
themeItems:     .res THEMES_MAX * THEME_ITEM    ; (Marks too)

; --- Overlay 9: the geos menu's parts (the core is full) ---------------

        .segment "OV5"
        .export Ov_Boot

; Ov_Boot (Start, once; overlay 5 beside BigInit: start-up only, and no
; other overlay called): the other pane's state, the clipboard empty,
; FileEngine's vector, the system font, the menus under their titles
; (MenuLefts), both screens written (the background holds what menus
; and accessories give back), Recover, and the vectors for presses,
; keys and the clock (only MainLoop calls them, after Start).
Ov_Boot:
        jsr PaneInit            ; (list.s: the other pane's state)
        lda guMouse2            ; (a right press from before the desktop:
        and #$FF - $40          ; not ours)
        sta guMouse2
        lda #0
        sta clipCount           ; (actions.s: an empty clipboard)
        sta clipCount+1
        lda guExtTable          ; FileEngine: the extension table + 30
        clc
        adc #FE_ENTRY
        sta feVec
        lda guExtTable+1
        adc #0
        sta feVec+1
        jsr UseSystemFont
        jsr MenuLefts
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
        lda #<Recover           ; menus and dialogs give back what was
        sta RecoverVector       ; under them, colours too (theme.s)
        lda #>Recover
        sta RecoverVector+1
        lda #<Press             ; mouse presses outside menus and keys
        sta otherPressVec
        lda #>Press
        sta otherPressVec+1
        lda #<Key
        sta keyVector
        lda #>Key
        sta keyVector+1
        lda #<ClockTick
        sta appMain
        lda #>ClockTick
        sta appMain+1
        rts

; MenuLefts: each menu under its title: its left x from the titles'
; widths (a title has 4 pixels before it and 4 after), the bar as wide
; as they are (spool.s Place keeps the print queue's indicator off it).
MenuLefts:
        lda #0
        sta fitY
        tax
@menu:  stx fitN
        lda BarLo,x
        sta mp
        lda BarHi,x
        sta mp+1
        lda fitY
        jsr MoveMenu
        lda TitleLo,x
        sta r0L
        lda TitleHi,x
        sta r0H
        jsr ItemWidth
        clc
        adc #8
        adc fitY
        sta fitY
        ldx fitN
        inx
        cpx #BAR_N
        bcc @menu
        lda fitY                ; the bar's frame: right of the last title,
        cmp mainMenu + 4        ; never left of its place in the table
        bcc :+
        sta mainMenu + 4
:       rts
BarLo:  .byte <geosMenu, <fileMenu, <viewMenu, <goMenu, <clipMenu
BarHi:  .byte >geosMenu, >fileMenu, >viewMenu, >goMenu, >clipMenu
BAR_N   = * - BarHi
TitleLo: .byte <GeosText, <(TX_BASE + T_MENU_FILE), <(TX_BASE + T_MENU_VIEW), <(TX_BASE + T_MENU_GO), <(TX_BASE + T_MENU_CLIP)
TitleHi: .byte >GeosText, >(TX_BASE + T_MENU_FILE), >(TX_BASE + T_MENU_VIEW), >(TX_BASE + T_MENU_GO), >(TX_BASE + T_MENU_CLIP)

        .segment "OV9"
        .export Ov_GeosMenu, Ov_ThemeMenu, Ov_MHibernate, Ov_MReboot, Ov_MFresh, Ov_MBasic
        .export Ov_RunPrg
        .import SelShort, docShort, InImage, entryInfo, entryName, EntryR0

; (MenuBottom and IsCurrent: here since 2026-12-16, for room in the core
; for the folder count, list.s ReadList; overlay 9 is their only user.)

; MenuBottom: A = MENU_BOTTOM + 14 * A (a menu of A items).
MenuBottom:
        asl a
        sta tmp
        asl a
        asl a
        asl a
        sec
        sbc tmp                 ; (* 14)
        clc
        adc #MENU_BOTTOM
        rts

; IsCurrent: A = "*" when the name at r1 is curName (any case), else
; " ". Keeps X.
IsCurrent:
        ldy #0
@ch:    lda (r1),y
        beq @end
        ora #$20
        sta tmp
        lda curName,y
        ora #$20
        cmp tmp
        bne @no
        iny
        bne @ch
@end:   lda curName,y           ; (both end here)
        bne @no
        lda #'*'
        rts
@no:    lda #' '
        rts


; Ov_GeosMenu (overlay 9: the core is full): "GeoUltra" and the desk accessories (FindFTypes; drive
; E's added by the kernal) into geosMenu. r0 = it.
Ov_GeosMenu:
        lda #<daNames
        sta r6L
        lda #>daNames
        sta r6H
        lda #DESK_ACC
        sta r7L
        lda #DA_MAX
        sta r7H
        lda #0
        sta r10L
        sta r10H
        jsr FindFTypes
        lda #DA_MAX             ; found: DA_MAX - what was left
        sec
        sbc r7H
        sta daCount
        clc                     ; items: info, gush and the accessories, on
        adc #GEOS_FIXED         ; the C128 one more
        bit C128_FLAG
        bpl :+
        adc #1
:       pha
        ora #VERTICAL | UN_CONSTRAINED
        sta geosMenu + 6
        pla                     ; its bottom: MENU_BOTTOM + 14 per item
        jsr MenuBottom
        sta geosMenu + 1
        ldx #0                  ; the accessories' items
        ldy #0
@item:  cpx daCount
        bcs @done
        lda DaLo,x
        sta geosItems + GEOS_FIXED * 5 + 0,y
        lda DaHi,x
        sta geosItems + GEOS_FIXED * 5 + 1,y
        lda #MENU_ACTION
        sta geosItems + GEOS_FIXED * 5 + 2,y
        lda #<RunDA
        sta geosItems + GEOS_FIXED * 5 + 3,y
        lda #>RunDA
        sta geosItems + GEOS_FIXED * 5 + 4,y
        tya
        clc
        adc #5
        tay
        inx
        bne @item
@done:  ldx #0                  ; (on the C64 past the menu's end)
@mode:  lda modeItem,x
        sta geosItems + GEOS_FIXED * 5,y
        iny
        inx
        cpx #5
        bcc @mode
        lda #<geosMenu
        ldx #>geosMenu
        jmp MenuR0

modeItem:                       ; this program runs on the C128 in 40 columns
.if COLS80                      ; too, the other one only in 80
        .word TX_BASE + T_GEOS_TO40
.else
        .word TX_BASE + T_GEOS_TO80
.endif
        .byte MENU_ACTION
        .word ModeSwitch

; Ov_ThemeMenu (overlay 9; view > theme): the theme files in THEMES (themefile.s), or
; the built-in themes without them; each item "* " (the one in use,
; curName) or "  " and its name.
Ov_ThemeMenu:
        lda themeCount
        bne :+
        lda #THEMES_N
:       sta nThemes
        jsr MenuBottom
        sta themeMenu + 1
        lda nThemes
        ora #VERTICAL | UN_CONSTRAINED
        sta themeMenu + 6
        ldx #0
@theme: stx at
        txa
        jsr ThemeAt             ; r1 = its name
        lda at
        asl a                   ; its item: themeItems + at * THEME_ITEM
        asl a
        asl a
        asl a
        tax
        jsr IsCurrent           ; (A: "*" or " "; keeps X)
        sta themeItems,x
        lda #' '
        sta themeItems + 1,x
        ldy #0
@ch:    lda (r1),y
        sta themeItems + 2,x
        beq :+
        inx
        iny
        cpy #THEME_ITEM - 3
        bcc @ch
        lda #0
        sta themeItems + 2,x
:       ldx at
        inx
        cpx nThemes
        bcc @theme
        lda #<themeMenu
        ldx #>themeMenu
        jmp MenuR0


; Ov_MHibernate (geos > GeoUltra > hibernate now): the session saved
; (FE_REBOOT Y = 2: the drives written back, HIBERNAT.BIN), then "you can
; switch off now"; OK carries on. A resume of that session comes back
; here with A = 1: nothing to show then (the user, 2026-11-20).
Ov_MHibernate:
        jsr GotoFirstMenu
        ldy #2
        lda #FE_REBOOT
        jsr FileEngine
        cpx #0
        bne SysFail
        tax                     ; (A = 1: resumed)
        bne SysEnd
        lda #<SavedDlg
        ldx #>SavedDlg
        bne SysDlg              ; (always)

; Ov_MReboot (geos > GeoUltra > reboot): the session kept (FE_REBOOT
; Y = 1); back here only after its resume, or when it failed.
Ov_MReboot:
        jsr GotoFirstMenu
        ldy #1
SysReboot:
        lda #FE_REBOOT
        jsr FileEngine
        txa
        beq SysEnd
SysFail:
        lda #<FailDlg
        ldx #>FailDlg
SysDlg: sta r0L
        stx r0H
        jmp Dialog
SysEnd: rts

; Ov_MFresh (geos > GeoUltra > reboot fresh): asked first (the programs
; in other tasks and the saved session go), then FE_REBOOT Y = 0.
Ov_MFresh:
        jsr GotoFirstMenu
        lda #<FreshDlg
        ldx #>FreshDlg
        jsr SysAsk
        bne SysEnd
        ldy #0
        beq SysReboot           ; (always)

; Ov_MBasic (geos > GeoUltra > BASIC): asked first, then ToBASIC (no
; file, no command): the drives written back, the cartridge off, BASIC
; as after a power-on; a reset starts GeoUltra again.
Ov_MBasic:
        jsr GotoFirstMenu
        lda #<BasicDlg
        ldx #>BasicDlg
        jsr SysAsk
        bne SysEnd
        lda #<NoCmd
        sta r0L
        lda #>NoCmd
        sta r0H
        lda #0
        sta r5L
        sta r5H
        lda #<$0803             ; (no BASIC program in memory)
        sta r7L
        lda #>$0803
        sta r7H
        jmp ToBasic

; Ov_RunPrg (Open on a plain file of a GEOS drive): a PRG is run in
; BASIC, asked first: its drive and folder made current (FE_SELECT, its
; short name in docShort), then ToBASIC with LOAD "name",dev,1, which the kernal
; loads from the drive and starts (RUN for a program at $0801;
; prgrun.inc). Other plain files: nothing, as before. Inside a disk
; image gone into: InImage's message (it must be mounted).
Ov_RunPrg:
        lda entryInfo + FI_CBM
        and #$07
        cmp #2                  ; (PRG)
        bne @end
        lda #<PrgDlg
        ldx #>PrgDlg
        jsr SysAsk
        bne @end
        jsr SelShort            ; (open.s)
        txa
        beq :+
        jmp InImage
:       lda #<docShort
        sta r6L
        lda #>docShort
        sta r6H
        jsr PrgCommand
        jmp ToBasic
@end:   rts

        .include "prgrun.inc"
prgCmd: .res 32

; SysAsk: the yes/no dialog at A/X; Z set when YES was chosen.
SysAsk: sta r0L
        stx r0H
        jsr Dialog
        lda r0L
        cmp #YES
        rts

SavedDlg:       .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_SAVED_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_SAVED_2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
FailDlg:        .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_NOT_SAVED_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_NOT_SAVED_2
                .byte OK, DBI_X_2, DBI_Y_2
                .byte 0
FreshDlg:       .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_FRESH_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_FRESH_2
                .byte YES, DBI_X_0, DBI_Y_2
                .byte NO, DBI_X_2, DBI_Y_2
                .byte 0
PrgDlg:         .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_PRG_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_PRG_2
                .byte YES, DBI_X_0, DBI_Y_2
                .byte NO, DBI_X_2, DBI_Y_2
                .byte 0
BasicDlg:       .byte DEF_DB_POS | 1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_1_Y + 6
                .word TX_BASE + T_BASIC_1
                .byte DBTXTSTR, TXT_LN_X, TXT_LN_2_Y + 6
                .word TX_BASE + T_BASIC_2
                .byte YES, DBI_X_0, DBI_Y_2
                .byte NO, DBI_X_2, DBI_Y_2
                .byte 0
NoCmd:          .byte 0
