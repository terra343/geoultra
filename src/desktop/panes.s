; GeoUltra Desktop: two panes (docs/design/DESKTOP.md, "Two panes": the
; user's decisions of 2026-11-12). Side by side, 160 pixels
; each, the sidebar hidden; each pane its own folder, list and
; selection (list.s keeps the active pane's state, SwapPane exchanges it
; with the other's in the REU). The panes show the list view (the
; detailed columns do not fit; the view chosen before comes back when
; two panes go off) and no title bars (the user, 2026-11-12): the path
; lines name the folders, the active pane's inverted. view > two panes,
; C=P and the toolbar
; switch them on and off (SETTINGS.INI's panes= keeps it: PanesSave,
; PanesOn at the start); a click in a pane or C=SPACE makes it the
; active one. CopyOther and MoveOther (C=T, C=M, the menus and a drop on
; the other pane, desktop.s DropDo) paste into the other pane's folder.
; Core code: Draw, Press, Key and the menus call it. Own design and code.

        .include "geos.inc"
        .include "desktop.inc"

        .import SwapPane, ListRead, ListDraw, FileEngine, path, sortPending
        .import Busy, Idle
        .import SortList, Derive, viewMode, tTitle, listL, stripL, listR
        .import paneR, iconCard, nameX, tIcons, Back, FreeRead
        .export SetGeom, DrawPanes, Reread, PaneSwitch, TwoPanes, PaneAt, panes, active
        .export paneDim, CopyOther, MoveOther, CdPath, PanesOn, DrawOther
        .import PanesSave, PaneFlip, ListAgain, keepList
        .export Other, Pwd
        .import Copy, Cut, Paste
.if COLS80
        .import SideArrows, statR, colShift, noCols
.endif
        .import gridCard, gridMargin ; (iconview.s: the icon grid, #77)


        .segment "CODE"

; TwoPanes (view > two panes, C=P, the toolbar): two panes on or off;
; the screen drawn again (Back: and the menus).
TwoPanes:
        jsr GotoFirstMenu
        lda panes
        bne @off
        jsr PanesOn
        beq @draw               ; (PanesOn ends with A = 0)
@off:   lda #0
        sta panes
        lda viewSave            ; the view and the title bar from before
        sta viewMode
        lda titleSave
        sta tTitle
@draw:  jsr PanesSave           ; (SETTINGS.INI's panes=; overlay 4)
        jsr Derive
        lda sortPending         ; the active pane's list is in memory: not
        eor #1                  ; read again (ListAgain; unless it is still
        sta keepList            ; to be sorted: DrawPanes sorts the other)
        jmp Back

; PanesOn (TwoPanes; side.s SideLoad for "panes=2"): two panes on, not
; drawn: the list view in the panes, no title bars (the path lines name
; the folders; the active one's inverted), the left pane active; the
; caller runs Derive.
PanesOn:
        inc panes               ; on: the list view in the panes, no title
        lda viewMode            ; bars (the path lines name the folders;
        sta viewSave            ; the active one's inverted)
        lda #VIEW_LIST
        sta viewMode
        lda tTitle
        sta titleSave
        lda #ST_NONE
        sta tTitle
        lda #0
        sta active
        rts

; PaneSwitch (C=SPACE; Press, a click in the other pane): the other pane
; made the active one (its folder the file engine's current one), both
; drawn again.
PaneSwitch:
        lda panes
        beq @end
        lda #0                  ; (no double click across the panes: the
        sta dblClickCount       ; entry numbers are the other pane's)
        jsr PaneFlip            ; (listshow.s, overlay 10: only what
.if COLS80
        bcc @side               ; changes drawn; C set: all of it, here)
.else
        bcc @end                ; changes drawn; C set: all of it, here)
.endif
        jsr Other
        jsr CdPath
        jsr FreeRead            ; (list.s: the status line's free space is
                                ; the active pane's drive's)
        jsr Other               ; the one that was active: drawn plainly
        jsr Plain
        jsr Other
.if COLS80
        jsr ListDraw
@side:  jmp SideArrows          ; (the sidebar's arrow: the active pane's
.else                           ; drive)
        jmp ListDraw
.endif
@end:   rts

; DrawPanes (desktop.s, Draw): both panes read and drawn: the active
; one's folder taken from the file engine first (Pwd; a desk accessory
; such as GU Folder may have chosen another; the user's test
; 2026-11-13), then the other one (read, sorted, drawn plainly), then
; the active one (read; list.s sorts and draws it from MainLoop,
; SortNow). Until 2026-12-13 the first step read the active folder
; whole (ListRead) only for its path, and read it again at the end: at
; 1 MHz 1.3 s more with 43 entries (issue #28).
DrawPanes:
        jsr Pwd
        jsr Other
        jsr CdPath
        jsr ListRead
        jsr Sorted
        jsr Plain
        jsr Other
        jsr CdPath
        jsr ListAgain
        jmp ListDraw            ; (waits for the sort: SortNow draws it)

; Reread (actions.s, after a change in the current folder: paste,
; delete, rename, new folder): the list read and drawn again; with two
; panes both (the other may show the same folder: the user's hand test,
; 2026-11-21, a new folder not in it; tests/desktop/d38.py). It may
; fetch overlay 6 (SortList through Sorted): an overlay calls it last
; (jmp), never to return into its own code.
Reread: lda panes
        beq :+
        jmp DrawPanes
:       jsr ListRead
        jmp ListDraw

; Sorted: the pane in list.s sorted now if it was read since (SortNow,
; from MainLoop, only sorts the active pane; this one is about to be the
; other).
Sorted: lda sortPending
        beq @end
        lda #0
        sta sortPending
        jsr Busy
        jsr SortList
        jmp Idle                ; (and ListRead's hourglass, IdleKeep: it
@end:   rts                     ; stayed after two panes, 2026-12-25)

; Plain: the pane in list.s drawn as the inactive one (its path line
; not inverted: list.s, PaneMark).
Plain:  inc paneDim
        jsr ListDraw
        dec paneDim
        rts

; DrawOther (desktop.s View): the other pane drawn again (plainly), from
; its entries in memory; the active one's state back after. The view is
; one setting for both panes: a change must reach the other too (#77).
DrawOther:
        jsr Other
        jsr Plain
        jmp Other

; Other: the other pane's state into list.s (SwapPane), its geometry.
Other:  jsr SwapPane
        lda active
        eor #1
        sta active
        jmp SetGeom

; Pwd: path = the file engine's current folder; CdPath: the file
; engine's current folder = path (the pane's).
; Pwd keeps path + APPS_ROOT, which the engine's 256 bytes run over.
Pwd:    lda path + APPS_ROOT
        pha
        lda #FE_PWD
        jsr PathFn
        pla
        sta path + APPS_ROOT
        rts
CdPath: lda #FE_CD
PathFn: ldx #<path
        stx r0L
        ldx #>path
        stx r0H
        jmp FileEngine

; SetGeom (theme.s, Derive; Other): with two panes, the list's edges
; for the active pane (listL, stripL, listR, paneR, the icon column, the
; icon view's first card and the names' x); with one list, the strip's and edges' full-width
; values (listL is Derive's: beside the sidebar).
SetGeom:
        ldx #2                  ; (one list: entry 2)
        lda panes
.if COLS80
        sta noCols              ; (two panes: no columns)
        bne @two
        sta colShift            ; (0)
        ldy viewMode
        bne @wide
        inx                     ; (with the information panel: entry 3)
        lda #PANEL_SHIFT
        sta colShift
        bne :+                  ; (always)
@wide:  dey                     ; (the icon view: no columns)
        bne :+
        inc noCols
        bne :+                  ; (always)
@two:
.else
        beq :+
.endif
        ldx active
        lda PaneL,x
        sta listL
:       lda StripLo,x
        sta stripL
        lda StripHi,x
        sta stripL+1
        lda stripL              ; listR = stripL - 3, paneR = stripL + 7
        sec
        sbc #3
        sta listR
        lda stripL+1
        sbc #0
        sta listR+1
        lda stripL
        clc
        adc #7
        sta paneR
        lda stripL+1
        adc #0
        sta paneR+1
.if COLS80
        ldx panes               ; the status line's right end: the pane's, or
        bne :+                  ; the screen's
        lda #>SCREEN_RIGHT
:       sta statR+1
        lda paneR
        cpx #0
        bne :+
        lda #<SCREEN_RIGHT
:       sta statR
.endif
        lda listL               ; the icon column and the names (as Derive)
        lsr a
        lsr a
        lsr a
        tax                     ; the icon view's grid in this pane: its
        clc                     ; margin from IconLayout (Derive runs it
        adc gridMargin          ; after this, for the pane active then;
        sta gridCard            ; Other only comes here, #77). One margin
                                ; for both: the panes are equally wide
                                ; (PANE_W); gridMargin is only set (BSS,
                                ; not cleared) once the icon view's
                                ; Derive ran, and only read in it
        txa
        clc
        adc #1
        sta iconCard
        ldy #5
        lda tIcons
        bne :+
        ldy #18
:       tya
        clc
        adc listL
        sta nameX
        rts

; CopyOther, MoveOther (file menu, context menu, C=T, C=M): the
; selection copied or moved into the other pane's folder: copied or cut
; to the clipboard, pasted with the other pane active, then back and
; this pane read again (a move took the entries away). Nothing with one
; list.
CopyOther:
        lda #0
        beq ToOther
MoveOther:
        lda #1
ToOther:
        ldx panes
        beq @end
        tax
        bne @cut
        jsr Copy
        jmp @paste
@cut:   jsr Cut
@paste: jsr PaneSwitch          ; (the other pane active: pasted there)
        jsr Paste
        jsr Sorted              ; (it stays in view: sorted now)
        jsr PaneSwitch          ; (back)
        jsr ListRead
        jmp ListDraw
@end:   rts

; PaneAt: A = the pane under the pointer (0 left, 1 right).
PaneAt: lda mouseXPos+1
        bne @right
        lda mouseXPos
        cmp #PANE_LEFT + PANE_W
        bcs @right
        lda #0
        rts
@right: lda #1
        rts

PaneL:  .byte PANE_LEFT, PANE_LEFT + PANE_W
StripLo:.byte <(PANE_LEFT + PANE_W - 8), <(PANE_LEFT + 2 * PANE_W - 8), <STRIP_LEFT
.if COLS80
        .byte PANEL_STRIP
.endif
StripHi:.byte >(PANE_LEFT + PANE_W - 8), >(PANE_LEFT + 2 * PANE_W - 8), >STRIP_LEFT
.if COLS80
        .byte 0
.endif

        .segment "DATA"

panes:          .byte 0         ; 1: two panes
active:         .byte 0         ; the active pane: 0 left, 1 right
viewSave:       .byte 0         ; the view before two panes
titleSave:      .byte 0         ; the title bar's style before two panes
paneDim:        .byte 0         ; 1 while the inactive pane is drawn
