; GeoUltra Desktop: the context menu (overlay 7, ovl.s; docs/design/
; DESKTOP.md, "Toolbar and right-click": the user's decisions of
; 2026-11-11). The right mouse button (guMouse2, the 1351 driver) opens
; a menu at the pointer: open, open in new task, copy, cut, paste,
; rename, delete, info, favourite, new folder, copy and move to the
; other pane, and "disk >" with its submenu (2026-12-17). Popup draws it
; (in the menu bar's colours, a frame round it), follows the pointer
; (the item under it inverted; the cursor keys and RETURN do it too;
; inputbox.s uses the same routines) and returns the item clicked; the core
; does it (most actions are overlay 2's: an overlay calls no other).
; SidePop is the same for a line of the sidebar (#75): the items that
; apply to a drive, a root, a favourite or a recent document; side.s
; SideMenu does them. Info and validate disk: infobox.s (overlay 10). Own design and code.

        .include "geos.inc"
        .include "desktop.inc"
.if COLS80
        .import LoopMouse
.define Recover RecoverUnits
.define MenuNeutral MenuUnits
.endif
        .include "texts.inc"

        .import MenuNeutral, Recover, Dialog, FileEngine, entryInfo, entryName
        .import EntryR0, MenuCells, ShadowCells, BusyPause, BusyResume
        .import px0, px1, py0, py1
        .import cur, count, Fetch, IsDotDot, IsImage, path, panes
        .import RunE, appName, docShort, docDrive, Busy, Idle, Refresh
        .import HasImage, counts        ; (mount.s, side.s)
        .import InputText               ; (inputbox.s: the same menu for the input drivers)
        .export Ov_Popup, Ov_SidePop
        .export PlaceAt, Run, Close, x0, tmpY, base, nItems, bufSave, boxAt
Ov_Popup = Popup

ITEMS_N         = 12            ; the menu's own (CTX_* in desktop.inc: the
                                ; codes Popup returns, the submenus' too)
PANE_MAIN       = 10            ; "other pane >": copy, move (PANE_ITEM on)
DISK_MAIN       = 11            ; "disk >": validate, fit, size (DISK_ITEM on)
ITEM_H          = 14            ; as GEOS's menus
BOX_W           = 112           ; ("install as system font", 2026-11-19)
BOX_H           = ITEMS_N * ITEM_H + 2
TEXT_DX         = 6             ; an item's text: from the box's left edge
TEXT_DY         = 10            ; its baseline below the item's top
NONE            = $FF

O_CLASS         = $4D           ; a file header's class (permanent name)
APPL_DATA       = 7             ; GEOS file type

        .segment "OV7"

; Popup (list.s, RightPress): the context menu at the pointer; A = the
; item clicked (0 to CTX_N - 1), NONE when it was closed without one
; (a click outside it, RUN/STOP, ESC or the right button again). Its
; last item, "disk >", opens a submenu beside it when clicked (as GEOS's
; own submenus do; the user, 2026-12-17): validate, and on a DNP drive
; "fit to files" and "+16 tracks"; their numbers follow the menu's
; (DISK_ITEM + 0 to 2; DISK_PATH holds the drive's path for them). Runs
; its own loop (MainLoop waits meanwhile). Destroys A, X, Y, r0-r11.
Popup:  jsr IsPrinter
        lda dispBufferOn         ; (drawn on the foreground only: the
        sta bufSave             ; background keeps the desktop, which
        lda #ST_WR_FORE         ; Recover gives back)
        sta dispBufferOn
        jsr Place
        jsr Run
        sta pos                 ; (its place: the submenu's top)
        cmp #PANE_MAIN          ; one pane: "other pane >" left out, the
        bcc :+                  ; items after it one place up (hand test
        cmp #NONE               ; 8, the user, 2026-12-19)
        beq :+
        clc
        adc skip
:       ldx #SUBS_N - 1         ; an item with a submenu?
@find:  cmp SubMain,x
        beq @sub
        dex
        bpl @find
        bmi Close               ; (no: A the item, or NONE)
@sub:   stx subIdx
        lda pos
        jsr ItemTop             ; (its top: the submenu's)
        sta tmpY
        dec tmpY
        ldx subIdx
        lda SubCount,x          ; its items (0: SubItems tells)
        bne :+
        jsr SubItems
:       pha
        jsr Swap                ; the menu's box kept in alt meanwhile
        pla
        ldx subIdx
        ldy SubText,x
        jsr PlaceSub
        jsr Run
        sta hover
        jsr BoxRegs             ; the submenu away, the menu's box back
        jsr Recover
        jsr Swap
        lda hover
        cmp #NONE
        beq Close
        ldx subIdx              ; its code: the submenu's first + A
        adc SubCode,x           ; (C clear: A < NONE)
Close:  sta hover
        jsr BoxRegs             ; the screen and its colours back
        jsr Recover
        lda bufSave
        sta dispBufferOn
        lda hover
        rts

; SidePop (side.s SideMenu): the sidebar's menu at the pointer (#75) for
; the line with code A (SideAt): the items that go with it, each only
; where it does something. A = the action chosen (SA_*), NONE without
; one. DISK_PATH holds a drive's path for resize.s. Destroys A, X, Y,
; r0-r11.
Ov_SidePop:
        sta sideCode
        ldx #SG_FAV             ; its group: a favourite, a recent
        cmp #CODE_REC           ; document, a drive, an Ultimate root
        bcc :+
        ldx #SG_REC
        bne @group
:       cmp #CODE_FAV
        bcs @group
        ldx #SG_SYS
        cmp #'e'                ; (E, "Programs")
        bcs @group
        ldx #SG_ROOT
        cmp #'a'
        bcc @group
        jsr DriveHas            ; (a drive: hasImage, isNative, isImg)
        ldx #SG_DRIVE
@group: lda #0
        sta nItems
@item:  lda SideGroups,x        ; the group's actions, those that apply
        bmi @show               ; (NONE ends it)
        jsr Applies
        bcs @next
        ldy nItems
        sta sideItems,y
        inc nItems
@next:  inx
        bne @item
@show:  lda dispBufferOn
        sta bufSave
        lda #ST_WR_FORE
        sta dispBufferOn
        lda mouseXPos           ; (in the sidebar: the box fits right of it)
        sta x0
        lda mouseYPos
        sta tmpY
        lda #$80
        sta base
        jsr PlaceAt
        jsr Run
        cmp #NONE
        beq :+
        tax
        lda sideItems,x
:       jmp Close

; DriveHas: for drive sideCode ('a'-'d'): hasImage $80 when it holds a
; disk image, isNative $80 when that is a DNP; isImg $80 when the list's
; cursor is on a disk image on the Ultimate; DISK_PATH its path.
DriveHas:
        jsr IsPrinter           ; (isImg)
        lda #0
        sta hasImage
        sta isNative
        lda #'/'
        sta DISK_PATH
        lda sideCode
        sta DISK_PATH + 1
        lda #0
        sta DISK_PATH + 2
        lda sideCode
        sec
        sbc #'a'
        jsr HasImage            ; (mount.s; r2L: the image's type)
        bcs @end
        lda #$80
        sta hasImage
        ldx r2L
        cpx #DRV_NATIVE
        bne @end
        sta isNative
@end:   rts

; Applies: C clear when action A goes with the line. Keeps A, X.
Applies:
        sta tmpY
        ldy #$80
        cmp #SA_INFO            ; (a drive without an image: neither)
        beq :+
        cmp #SA_UNMOUNT
        bne :++
:        ldy hasImage
:       cmp #SA_MOUNT
        bne :+
        ldy isImg
:       cmp #SA_FIT
        beq :+
        cmp #SA_SIZE
        bne :++
:       ldy isNative
:       cmp #SA_UP              ; the first up, the last down: nothing
        bne :+
        lda sideCode
        and #$0F
        tay
        beq @no
        bne @yes
:       cmp #SA_DOWN
        bne @flag
        lda sideCode
        and #$0F
        clc
        adc #1
        cmp counts + L_FAV
        bcs @no
        bcc @yes
@flag:  tya
        bpl @no
@yes:   lda tmpY
        clc
        rts
@no:    lda tmpY
        sec
        rts

SideGroups:
SG_FAV          = * - SideGroups
        .byte SA_OPEN, SA_OTHER, SA_UP, SA_DOWN, SA_DROP, NONE
SG_REC          = * - SideGroups
        .byte SA_OPEN, SA_GOTO, SA_DROP, SA_CLEAR, NONE
SG_DRIVE        = * - SideGroups
        .byte SA_OPEN, SA_OTHER, SA_INFO, SA_MOUNT, SA_UNMOUNT, SA_VALIDATE, SA_FIT, SA_SIZE, NONE
SG_SYS          = * - SideGroups
        .byte SA_OPEN, SA_OTHER, NONE
SG_ROOT         = * - SideGroups
        .byte SA_OPEN, SA_OTHER, SA_STICK, NONE
SIDE_MAX        = 8             ; the longest group

.define SIDE_TEXTS TX_BASE + T_CTX_OPEN, TX_BASE + T_SM_OTHER, TX_BASE + T_SM_DROP, TX_BASE + T_SM_UP, TX_BASE + T_SM_DOWN, TX_BASE + T_SM_GOTO, TX_BASE + T_SM_CLEAR, TX_BASE + T_CTX_VALIDATE, TX_BASE + T_SM_UNMOUNT, TX_BASE + T_SM_MOUNT, TX_BASE + T_CTX_FIT, TX_BASE + T_CTX_SIZE, TX_BASE + T_SM_STICK, TX_BASE + T_CTX_INFO
SideTextLo:     .lobytes SIDE_TEXTS
SideTextHi:     .hibytes SIDE_TEXTS
        .assert SideTextHi - SideTextLo = SA_N, error, "a text per SA_ action"

; The items with a submenu: the menu's item, the submenu's items (0:
; SubItems counts them), their first text and their first code.
SUBS_N          = 2
SubMain:        .byte PANE_MAIN, DISK_MAIN
SubCount:       .byte 2, 0
SubText:        .byte ITEMS_N, ITEMS_N + 2
SubCode:        .byte PANE_ITEM, DISK_ITEM

; Run: the box (x0-y1, nItems items from text base) drawn and followed:
; A = the item clicked, NONE when closed without one. The box stays on
; the screen.
Run:    lda #<hdr               ; the menu bar's colours under it
        sta r0L
        lda #>hdr
        sta r0H
        jsr MenuNeutral
        jsr BoxRegs             ; cleared, framed
        lda #0
        jsr SetPattern
        jsr Rectangle
        jsr BoxRegs
        lda #$FF
        jsr FrameRectangle
        lda #0
        sta at
@item:  jsr ItemText            ; each item's text
        inc at
        lda at
        cmp nItems
        bcc @item
        lda #NONE
        sta hover
        php                     ; (a press before the menu: not ours)
        sei
        lda pressFlag
        and #$FF - MOUSE_BIT
        sta pressFlag
        plp
@loop:  jsr Under               ; the item under the pointer inverted
        cmp hover
        beq @input
        pha
        lda hover
        jsr Invert              ; (the old one back; NONE: nothing)
        pla
        sta hover
        jsr Invert
@input: lda guMouse2            ; the right button again: closed
        and #$40
        beq :+
        php
        sei
        lda guMouse2
        and #$FF - $40
        sta guMouse2
        plp
        lda #NONE
        rts
:       jsr GetNextChar         ; RUN/STOP or ESC: closed
        cmp #KEY_STOP
        beq @none
        cmp #KEY_ESC
        beq @none
        cmp #CR                 ; RETURN: as a click
        beq @take
        ldx hover
        cmp #KEY_DOWN           ; the cursor keys: the pointer to the next
        beq @down               ; item or the one before, round at the ends
        cmp #KEY_UP
        bne @mouse
        dex                     ; (NONE: $FE, the last)
        bpl @to
        ldx nItems
        dex
        bpl @to                 ; (always)
@down:  inx                     ; (NONE: 0)
        cpx nItems
        bcc @to
        ldx #0
@to:    jsr Point
        jmp @loop
@take:  lda hover
        cmp #NONE
        beq @loop
        jsr Invert
        jmp Under
@mouse:
        lda pressFlag           ; the left button: pressed?
        and #MOUSE_BIT
        beq @loop
        php
        sei
        lda pressFlag
        and #$FF - MOUSE_BIT
        sta pressFlag
        plp
        lda mouseData
        bmi @loop               ; (a release: on)
        lda hover               ; pressed: the item where the pointer is
        jsr Invert              ; now (NONE outside), not the one last
        jmp Under               ; shown under it
@none:  lda #NONE
        rts

; Point: the pointer on item X (not near an edge: a small movement of
; the mouse keeps the item). Destroys A, X, Y.
Point:  txa
        jsr ItemTop
        clc
        adc #ITEM_H / 2
        tay
        lda x0
        clc
        adc #TEXT_DX
        ldx #0
.if COLS80
        asl a                   ; (the page's units are two pixels)
        bcc :+
        inx
:
.endif
        php
        sei                     ; (the mouse driver writes them too)
        sta $3A                 ; (mouseXPos: a name for the units in
        stx $3B                 ; 80 columns, wide.s)
        sty mouseYPos
        plp
        rts

; Place: the menu's box at the pointer, kept on the screen: x0, y0,
; ITEMS_N items from text 0; then Corners.
Place:  lda mouseXPos+1         ; x0 = min(pointer x, 319 - BOX_W)
        bne @right
        lda mouseXPos
        cmp #<(SCREEN_RIGHT - BOX_W)
        bcc :+
@right: lda #<(SCREEN_RIGHT - BOX_W)
:       sta x0
        lda mouseYPos           ; y0 = min(pointer y, 199 - BOX_H)
        cmp #199 - BOX_H
        bcc :+
        lda #199 - BOX_H
:       sta y0
        lda panes               ; one pane: "other pane >" left out
        eor #1
        sta skip
        lda #ITEMS_N
        sec
        sbc skip
        sta nItems
        lda #0
        sta base
        ; (on into Corners)

; Corners: x1 = x0 + BOX_W, y1 below nItems items (ItemTop), and hdr
; (a menu table's first 6 bytes) for MenuNeutral.
Corners:
        lda x0
        clc
        adc #BOX_W
        sta x1
        lda #0
        adc #0
        sta x1+1
        lda nItems
        jsr ItemTop
        clc
        adc #1
        sta y1
        sta hdr+1
        lda y0
        sta hdr
        lda x0
        sta hdr+2
        lda #0
        sta hdr+3
        lda x1
        sta hdr+4
        lda x1+1
        sta hdr+5
        rts
        .assert BOX_H = ITEMS_N * ITEM_H + 2, error, "Corners: the menu's height from ItemTop"

; PlaceSub (the menu's box in alt): A items of the submenu, their texts
; from Y (ItemTexts) beside the menu, at row tmpY: right of it, else left of it
; (at the screen's left edge at least); moved up to stay on the screen.
PlaceSub:
        sta nItems
        sty base
        lda alt + 2             ; (alt: x0, x1 (2), y0, y1, nItems, base)
        bne @left               ; (its right edge past 255)
        lda alt + 1
        cmp #SCREEN_RIGHT - BOX_W + 1
        bcc @x
@left:  lda alt
        sec
        sbc #BOX_W
        bcs @x
        lda #0
@x:     sta x0
PlaceAt:                        ; (SidePop: x0 set)
        lda tmpY
        sta y0
        jsr Corners
        lda y1                  ; below the screen: up by as much
        sec
        sbc #199
        bcc PlacedAt
        beq PlacedAt
        eor #$FF                ; y0 -= y1 - 199
        sec
        adc y0
        sta y0
        jmp Corners
PlacedAt:
        rts

; DiskPath: the drive a disk action is for: r0 = the list's folder
; (path), DISK_PATH = "/" and its drive's letter ("/" alone in "/"); in
; "/" with the cursor on a drive's entry, that drive: r0 = DISK_PATH =
; "/" and its letter. Destroys A, X, Y.
DiskPath:
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda path + 1            ; (0 in "/")
        bne @set
        lda count
        ora count+1
        beq @set                ; (A = 0)
        lda cur
        ldx cur+1
        jsr Fetch
        lda entryInfo + FI_KIND
        cmp #K_DRIVE
        bne @root
        lda #<DISK_PATH
        sta r0L
        lda #>DISK_PATH
        sta r0H
        lda entryName
        .byte $2C               ; (bit abs: skips the next lda)
@root:  lda #0
@set:   sta DISK_PATH + 1
        lda #'/'
        sta DISK_PATH
        lda #0
        sta DISK_PATH + 2
        rts

; Swap: the box (x0-base) and alt exchanged.
Swap:   ldx #BOX_VARS - 1
@x:     lda x0,x
        ldy alt,x
        sta alt,x
        tya
        sta x0,x
        dex
        bpl @x
        rts

; SubItems: A = the submenu's items: 3 when the drive (DISK_PATH: the
; cursor's drive in "/", else the list's drive) holds a DNP image (FE_
; MOUNTINFO), else 1 (validate only).
SubItems:
        jsr DiskPath
        lda #<DISK_PATH
        sta r0L
        lda #>DISK_PATH
        sta r0H
        lda #<(DISK_PATH + 3)   ; (its 64-byte buffer)
        sta r1L
        lda #>(DISK_PATH + 3)
        sta r1H
        lda #FE_MOUNTINFO
        jsr FileEngine
        lda #1
        cpx #0
        bne @end
        ldx r2L
        cpx #DRV_NATIVE
        bne @end
        lda #3
@end:   rts

; BoxRegs: r2-r4 = the box.
BoxRegs:
        lda y0
        sta r2L
        lda y1
        sta r2H
        lda x0
        sta r3L
        lda #0
        sta r3H
        lda x1
        sta r4L
        lda x1+1
        sta r4H
        rts

; IsPrinter: isPrn $80 when the cursor's entry is a printer driver
; (its "open" item reads "use as printer"), else 0; isImg $80 when it is
; a disk image on the Ultimate (its "open in new task" item reads
; "mount": opening goes into it, the user, 2026-11-16), else 0.
IsPrinter:
        lda #0
        sta isPrn
        sta isImg
        sta isFont
        sta isWrite
        lda count
        ora count+1
        beq @end
        lda cur
        ldx cur+1
        jsr Fetch
        lda entryInfo + FI_KIND
        cmp #K_UFILE
        bne @geos
        jsr IsImage             ; (mount.s)
        bcs @end
        lda #$80
        sta isImg
        rts
@geos:  cmp #K_GEOS
        bne @end
        lda entryInfo + FI_GTYPE
        cmp #FONT_TYPE
        beq @font
        cmp #APPL_DATA          ; a geoWrite 2.x document: "make PostScript"
        bne :+
        jsr IsWrite
        bcs @end
        lda #$80
        sta isWrite
        rts
:       cmp #PRINTER_FILE
        bne @end
        lda #$80
        sta isPrn
@end:   rts
@font:  lda #$80                ; a font: $C0 when in /f (installed)
        ldx path + 1
        cpx #'f'
        bne :+
        ldx path + 2
        bne :+
        lda #$C0
:       sta isFont
        rts

; IsWrite: C clear when the entry fetched (entryName in the current
; folder) is a geoWrite 2.x document: its header's class "Write Image
; V2" (FE_STAT reads the header into fileHeader).
IsWrite:
        jsr EntryR0             ; (a "/" in the name: #26)
        lda #<statBuf
        sta r1L
        lda #>statBuf
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        bne @no
        ldx #WRITE_LEN - 1
:       lda fileHeader + O_CLASS,x
        cmp WriteClass,x
        bne @no
        dex
        bpl :-
        clc
        rts
@no:    sec
        rts

WriteClass:     .byte "Write Image V2"
WRITE_LEN       = * - WriteClass

; ItemText: item `at`'s text in its place.
ItemText:
        lda at
        jsr ItemTop
        clc
        adc #TEXT_DY
        sta r1H
        lda x0
        clc
        adc #TEXT_DX
        sta r11L
        lda #0
        sta r11H
        lda base                ; (the sidebar's menu: its own list; $81:
        cmp #$81                ; the input drivers' box, inputbox.s)
        bne :+
        jmp InputText
:       tax
        bmi SideText
        lda at
        ldx base                ; (the menu itself, one pane: from "other
        bne :+                  ; pane >"'s place on, the next item's text)
        cmp #PANE_MAIN
        bcc :+
        adc skip                ; (C set: one more)
        sbc #0                  ; (and back: + skip only)
:       clc
        adc base
        tax
        asl a
        tay
        lda ItemTexts,y
        sta r0L
        lda ItemTexts+1,y
        sta r0H
        txa                     ; a printer driver's "open": "use as
        bne @img                ; printer" (what Open does with it)
        bit isPrn
        bpl @put
        lda #<(TX_BASE + T_CTX_PRINTER)
        sta r0L
        lda #>(TX_BASE + T_CTX_PRINTER)
        sta r0H
        bne @put                ; (always)
@img:   cpx #1                  ; a disk image's "open in new task":
        bne @put                ; "mount" (list.s TaskOrMount); a font's:
        bit isWrite             ; "install as system font", in /f
        bpl :+                  ; "uninstall" (fontact.s); a geoWrite
        lda #<(TX_BASE + T_CTX_PS)             ; document's: "make PostScript" (the
        sta r0L                 ; user, 2026-11-19: a new task is for
        lda #>(TX_BASE + T_CTX_PS)             ; applications)
        sta r0H
        bne @put                ; (always)
:       bit isFont
        bpl @mnt
        lda #<(TX_BASE + T_CTX_INSTALL)
        ldx #>(TX_BASE + T_CTX_INSTALL)
        bvc :+
        lda #<(TX_BASE + T_CTX_UNINSTALL)
        ldx #>(TX_BASE + T_CTX_UNINSTALL)
:       sta r0L
        stx r0H
        bne @put                ; (always)
@mnt:   bit isImg
        bpl @put
        lda #<(TX_BASE + T_CTX_MOUNT)
        sta r0L
        lda #>(TX_BASE + T_CTX_MOUNT)
        sta r0H
@put:   jmp PutString

; SideText: item `at` of the sidebar's menu.
SideText:
        ldx at
        ldy sideItems,x
        lda SideTextLo,y
        sta r0L
        lda SideTextHi,y
        sta r0H
        jmp PutString

; ItemTop: A = item A's top pixel row (y0 + 1 + A * ITEM_H).
ItemTop:
        tax
        lda y0
        clc
        adc #1
@add:   dex
        bmi @end
        clc
        adc #ITEM_H
        bne @add
@end:   rts

; Under: A = the item under the pointer, NONE when it is outside.
Under:
.if COLS80
        jsr LoopMouse           ; (a loop of its own: the pointer drawn, in units)
.endif
        lda mouseXPos+1
        cmp x1+1                ; x0 <= x < x1 (x0 < 256)
        bcc :+
        bne @none
        lda mouseXPos
        cmp x1
        bcs @none
:       lda mouseXPos+1
        bne @y
        lda mouseXPos
        cmp x0
        bcc @none
@y:     lda mouseYPos           ; y0 < y < y1: (y - y0 - 1) / ITEM_H
        sec
        sbc y0
        beq @none
        bcc @none
        sbc #1
        ldx #0
@row:   cmp #ITEM_H
        bcc @got
        sbc #ITEM_H
        inx
        bne @row
@got:   txa
        cmp nItems
        bcs @none
        rts
@none:  lda #NONE
        rts

; Invert: item A's row inverted (NONE: nothing).
Invert: cmp #NONE
        beq @end
        jsr ItemTop
        sta r2L
        clc
        adc #ITEM_H - 1
        sta r2H
        lda x0
        clc
        adc #1
        sta r3L
        lda #0
        sta r3H
        lda x1
        sec
        sbc #1
        sta r4L
        lda x1+1
        sbc #0
        sta r4H
        jmp InvertRectangle
@end:   rts

; The menu's items (sentence case, the desktop's menus' words), then
; the submenus' (SubText): "other pane >"'s, "disk >"'s.
ItemTexts:
        .word TX_BASE + T_CTX_OPEN, TX_BASE + T_CTX_TASK, TX_BASE + T_CTX_COPY, TX_BASE + T_CTX_CUT
        .word TX_BASE + T_CTX_PASTE, TX_BASE + T_CTX_RENAME, TX_BASE + T_CTX_DELETE, TX_BASE + T_CTX_INFO
        .word TX_BASE + T_CTX_FAV, TX_BASE + T_CTX_NEW, TX_BASE + T_CTX_PANE, TX_BASE + T_CTX_DISK
        .word TX_BASE + T_CTX_COPY_OTHER, TX_BASE + T_CTX_MOVE_OTHER, TX_BASE + T_CTX_VALIDATE, TX_BASE + T_CTX_FIT, TX_BASE + T_CTX_SIZE
        .assert ITEMS_N + 3 = CTX_N && PANE_ITEM = PANE_MAIN && DISK_ITEM = DISK_MAIN + 1, error, "an item per CTX_ code"



; Scratch (overlay data: fetched anew with the overlay; Info's dialog
; runs while it is in)
hdr:    .res 6
x0:     .res 1
x1:     .res 2
y0:     .res 1
y1:     .res 1
nItems: .res 1                  ; the box's items
base:   .res 1                  ; its first item's text (ItemTexts)
BOX_VARS        = * - x0
alt:    .res BOX_VARS           ; the menu's box while its submenu runs
at:
boxAt:  .res 1
hover:  .res 1
subIdx: .res 1                  ; Popup: the submenu open (SubMain's index)
pos:    .res 1                  ; Popup: the place clicked in the menu
skip:   .res 1                  ; Place: 1 with one pane ("other pane >" out)
which:  .res 1
bufSave:        .res 1
isPrn:  .res 1                  ; IsPrinter: $80 a printer driver
isImg:  .res 1                  ; IsPrinter: $80 a disk image
isFont: .res 1                  ; IsPrinter: $80 a font, $C0 one in /f
isWrite: .res 1                 ; IsPrinter: $80 a geoWrite 2.x document
statBuf: .res 16                ; (IsWrite: FE_STAT's info)
tmpY:   .res 1                  ; (PlaceSub: the submenu's row)
sideCode:       .res 1          ; SidePop: the line's code
sideItems:      .res SIDE_MAX   ; its menu's actions
hasImage:       .res 1          ; DriveHas
isNative:       .res 1
