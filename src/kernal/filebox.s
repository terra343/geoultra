; Programs' file boxes (DBGETFILES), the list in the REU (issue #62;
; docs/design/FILEBOX.md, the user's decisions of 2026-12-16): overlay
; modules 152-162 (the set-up, the reading, the rows, presses, the sorted
; index, the settings, the taller box, the arrows, the keys). The box's frame, rows and selection rules stay as
; GEOS 2.0's (dialog.s's notes; mist64/geos dlgbox1h/1j read as behaviour
; reference only), but the names no longer stop at 15: the current
; folder is read into REU bank 17 (32 bytes an entry, up to GF_CAP), the
; rows show a window of it, and the 15 names from the first row on are
; copied to fileTrScTab after every move, where GEOS 2.0 kept the list.
; Folders (native drives, 1581 partitions) come first: ".." and "/name"
; rows. For DESK_ACC, FONT and APPLICATION the kernal's FindFTypes is
; still used (15 names), as it adds the parent folders' and drive E's
; (rootmerge.s, sysdrive.s); a program's own in the jump table goes first. The arrows: six parts (top, page up, up,
; down, page down, the end), the moves repeat while the button is held. A generation byte
; in bank 17 tells a box that another task's box read meanwhile. Own
; code; Wheels' file box (mist64/geos dlgbox1h/1j, the names in
; expansion RAM, four arrow parts) read as behaviour reference only.
;
; Rules (overlay.s): no vector points into a module (the resident stubs
; in dialog.s are the vectors); everything kept between calls is
; resident (dialog.s, IODATA: gfFound ... gfEnt).

        .include "geos.inc"
.if MACHINE = 128
        .import CallOut
        .import gfW, gfArX, BoxX
.endif
        .include "texts.inc"
        .include "kcalls.inc"

        .import TextNum                 ; (textnum.s)
        .import SysRAMOp, OvlCall, IsMseInRegion, InvertRectangle
        .import PutString, PutDecimal, SetPattern, Rectangle, FrameRectangle
.if MACHINE = 128
        .import ImprintRectangle, RecoverRectangle
.endif
        .import HorizontalLine, CopyString, CmpString, FindFTypes, ClassMatch
        .import folderT, folderS, frameCount, KGlass, IconAt
        .import gfLeft, gfTop, gfName, dbIndex, gfDrvOn, gfDrvPick
        .import gfFound, gfFirst, gfSel, gfDirs, gfUp, gfType, gfCls
        .import gfRows, gfGen, gfEnt, gfN, gfRow, gfHold
        .import GfRead, GfDraw, GfInvert, GfCopy, GfFindSel
        .import GfPress, GfArrow, GfKeys, DlgRect
.if MACHINE = 64
        .import arrowPic, wheelsMod
.endif
        .import GfFetch, GfStash, GfBoxRect, GfRowRect, GenRegs, Fresh
        .import GfCount, NewGen, GfInsert, gfKey, gfLo, gfHi, gfC, gfSmall
        .import boxOpts, dbGrow, sStamp, DlgRect, GetCharWidth, infoBuf
        .import DbGetFiles
        .import BitmapUp, gfArrows, gfTyped, gfTypeN, gfTypeT, GfOpen, DbKey

        .include "filebox.inc"

OFF_FNAME       = 3             ; the name in a directory entry
OFF_DATE        = 23            ; year, month, day, hour, minute
SCRATCH         = $9F70         ; the modules' scratch (overlay.s)
NO_MODULE       = $FF           ; (overlay.s)
ARROW_CARD      = 7             ; the arrows' card from the box's left card
ARROW_PARTS     = 6             ; top, page up, up, down, page down, end
ARROW_PART      = 10            ; a part's width in pixels

; --- Module 152: the box set up (DbGetFiles) ------------------------------

        .segment "OVL152"

        jmp OvGetFiles          ; entry 0
        jmp OvGfOpen            ; entry 3 (also from module 162's keys)

; OvGetFiles (DbGetFiles; DBGETFILES: .byte x, y; r7L = GEOS file type,
; r10 = permanent name prefix (0: any), r5 = the name buffer, a name in it
; starts selected): the frame, the drive letters (module 87), the list
; read, the arrows, the vectors, the selection and the rows.
OvGetFiles:
        lda #0
        jsr DlgRect
        ldy dbIndex
.if MACHINE = 64
        clc
        lda (DBoxDesc),y
        adc r3L
        sta gfLeft
        lda #0
        adc r3H
        sta gfLeft+1
.else
        lda #124                ; twice as wide when the box is, as GEOS
        jsr BoxX                ; 128's (observed: its x and its width)
        sta gfW
        lda (DBoxDesc),y
        jsr BoxX
        clc
        adc r3L
        sta gfLeft
        txa
        adc r3H
        sta gfLeft+1
.endif
        iny
        clc
        lda (DBoxDesc),y
        adc r2L
        sta gfTop
        inc dbIndex
        inc dbIndex
        lda r5L
        sta gfName
        lda r5H
        sta gfName+1
        lda r10L
        sta gfCls
        lda r10H
        sta gfCls+1
        ldx r7L
.if MACHINE = 64
        bpl @type               ; Wheels mode, bit 7: r5 is the program's own search, kept in gfCls
        cpx #$FF                ; (the folders' list alone: NameFolder)
        beq @type
        lda wheelsMod           ; (module 193 calls it, and gets the name buffer from it)
        cmp #NO_MODULE
        beq @type
        lda r5L
        sta gfCls
        lda r5H
        sta gfCls+1
        ldx #OWN_SEARCH
@type:
.endif
        stx gfType
        lda #0                  ; (no arrows until they are drawn)
        sta gfArrows
        ldx #GF_ROWS            ; the rows: 8 in the taller box (the
        lda dbGrow              ; dialog grown for it, module 158)
        beq :+
        ldx #GF_TALL_ROWS
:       stx gfRows
        jsr GfBoxRect
        lda #$FF
        jsr FrameRectangle
        sec                     ; the line above the arrows
        lda r2H
        sbc #16
        sta r11L
        lda #$FF
        jsr HorizontalLine
        lda dbGrow              ; the taller box: the line above the info
        beq :+                  ; line
        jsr GfBoxRect
        lda gfTop
        clc
        adc #GF_TALL_ROWS * GF_ROW
        sta r11L
        lda #$FF
        jsr HorizontalLine
:
        jsr GfLetters           ; (module 87: the drive letters)
        jsr GfRead
        lda gfFound
        ora gfFound+1
        bne @list
        lda gfDrvOn             ; nothing listed: with drive letters the
        beq @none               ; press routine still, for them (issue #3)
        lda #<GfPress
        sta otherPressVec
        lda #>GfPress
        sta otherPressVec+1
@none:  jmp GfDraw              ; (empty rows; fileTrScTab cleared)
@list:  lda gfFound+1           ; the arrows: more names than rows, or
        bne @arrows             ; folders (the list can grow)
        lda gfRows
        cmp gfFound
        bcc @arrows
        lda gfDirs
        ora gfDirs+1
        beq @press
@arrows:
        jsr GfBoxRect           ; x card: left / 8 + ARROW_CARD; y bottom - 14
.if MACHINE = 64
        lda r3H                 ; (a picture, not an icon: an icon flashes
        lsr                     ; whole, the user's U64 2026-12-16; the
        lda r3L                 ; press routine finds the part, module 161)
        ror
        lsr
        lsr
        clc
        adc #ARROW_CARD
        sta r1L
.else
        jsr Shifts              ; (doubled: cards of 16 pixels)
        lda r3H
@card:  lsr a
        ror r3L
        dex
        bne @card
        lda r3L
        clc
        adc #ARROW_CARD
        sta r1L
        sta gfArX               ; and its pixel, for module 161
        jsr Shifts
        lda #0
@pixel: asl gfArX
        rol a
        dex
        bne @pixel
        sta gfArX+1
        lda gfW
        and #$80                ; (DOUBLE_B: place and width)
        pha
        ora r1L
        sta r1L
.endif
        sec
        lda r2H
        sbc #14
        sta r1H
.if MACHINE = 128
        jsr Arrows              ; (arrowPic to the modules' scratch)
        lda #<SCRATCH
        sta r0L
        lda #>SCRATCH
        sta r0H
.else
        lda #<arrowPic
        sta r0L
        lda #>arrowPic
        sta r0H
.endif
.if MACHINE = 64
        lda #8                  ; (64 pixels: six parts and 4 blank)
.else
        pla
        ora #8
.endif
        sta r2L
        lda #12
        sta r2H
        jsr BitmapUp
        inc gfArrows
@press: lda #<GfPress
        sta otherPressVec
        lda #>GfPress
        sta otherPressVec+1
        lda keyVector           ; no key routine of the dialog's own:
        ora keyVector+1         ; DbKey (dialog.s: the list's keys, module
        bne @sel                ; 162, then RETURN presses OK, else OPEN)
        lda #<DbKey
        sta keyVector
        lda #>DbKey
        sta keyVector+1
@sel:   jsr GfFindSel
        jsr GfCopy
        jmp GfDraw

.if MACHINE = 128
; Shifts: X = 3, or 4 when the list is doubled. Destroys A.
Shifts: lda gfW
        asl a                   ; (C: doubled)
        lda #3
        adc #0
        tax
        rts
.endif

; OvGfOpen (DbCommand on OPEN, RETURN, DEL): with a file list on the
; screen and a folder row selected, into that folder (".." up) and the
; list read anew. C set when done, else C clear; A kept.
OvGfOpen:
        pha
        lda otherPressVec       ; a file list: its press routine is set
        cmp #<GfPress
        bne @not
        lda otherPressVec+1
        cmp #>GfPress
        bne @not
        lda gfSel+1             ; a folder row: gfSel < gfDirs
        cmp gfDirs+1
        bcc @row
        bne @file
        lda gfSel
        cmp gfDirs
        bcc @row
@file:  ldx gfType              ; a name box's list of folders (NameFolder) without
        inx                     ; one: the program does not know OPEN there
        cpx #1                  ; (C clear: that list: the box stays)
        pla
        rol a                   ; (C turned round, A kept)
        eor #1
        ror a
        rts
@not:   pla
        clc
        rts
@row:   lda gfSel
        ldx gfSel+1
        jsr GfFetch
        lda gfEnt + E_KIND
        cmp #K_UP
        bne @into
        lda curDirHead+$22      ; ".." : the parent's header
        ldy curDirHead+$23
        jmp @set
@into:  lda gfEnt + E_HDR       ; the folder's header
        ldy gfEnt + E_HDR + 1
@set:   ldx curDrive
        sta folderT-8,x
        tya
        sta folderS-8,x
        jsr GetDirHead
        lda gfType
        sta r7L
        lda gfCls
        sta r10L
        lda gfCls+1
        sta r10H
        jsr GfRead
        lda #0
        sta gfSel
        sta gfSel+1
        sta gfFirst
        sta gfFirst+1
        jsr GfCopy
        jsr GfDraw
        pla
        sec
        rts

GfLetters:                              ; (module 87: a stub in the module
        jsr OvlCall                     ; that calls it, no room in KEXT)
        .byte 87, 0
.if MACHINE = 128
Arrows: jsr OvlCall             ; (sidenote.s)
        .byte 182, 3
.endif

; --- Module 153: the list read into the REU (GfRead) ----------------------

        .segment "OVL153"

        jmp OvGfRead            ; entry 0

; OvGfRead: the current folder of the current drive into REU bank 17:
; ".." and the folders first (native drives, 1581 partitions), then the
; files of GEOS type gfType (and permanent name gfCls), in directory
; order. gfFound, gfDirs, gfUp set; a new generation. The hourglass, and
; from the 33rd name on a count in the first row. Destroys r0-r11.
OvGfRead:
        jsr KGlass
        lda #0
        sta gfSmall
        sta gfFound
        sta gfFound+1
        sta gfDirs
        sta gfDirs+1
        sta gfUp
        jsr NewGen
        ldx curDrive
        lda driveType-8,x
        and #$0F
        cmp #DRV_1581           ; native folders, 1581 partitions
        bcc @files
        lda folderT-8,x
        cmp #1
        bne @up
        lda folderS-8,x
        cmp #1
        beq @dirs
@up:    inc gfUp
        jsr ClearEnt
        lda #'.'
        sta gfEnt
        sta gfEnt+1
        lda #K_UP
        sta gfEnt + E_KIND
        jsr Add
@dirs:  jsr Get1stDirEntry
        txa
        bne @dirsDone
@dir:   ldy #0
        lda (r5),y
        and #$07
        cmp #6                  ; DIR (native), CBM (1581 partition)
        beq @isDir
        cmp #5
        bne @nextDir
@isDir: jsr ClearEnt
        lda #'/'
        sta gfEnt
        ldx #1                  ; "/" and up to 15 letters (17 bytes a row)
        jsr Name
        lda #K_DIR
        sta gfEnt + E_KIND
        ldy #1
        lda (r5),y
        sta gfEnt + E_HDR
        iny
        lda (r5),y
        sta gfEnt + E_HDR + 1
        jsr Add
@nextDir:
        jsr GetNxtDirEntry
        txa
        bne @dirsDone
        tya
        beq @dir
@dirsDone:
        lda gfFound
        sta gfDirs
        lda gfFound+1
        sta gfDirs+1
@files:
.if MACHINE = 64
        lda gfType
        cmp #OWN_SEARCH
        beq OwnList
.endif
        jsr OwnFTypes           ; the program's own list
        bne Merged
        lda gfType              ; the kinds FindFTypes adds to: its list
        cmp #DESK_ACC
        beq Merged
        cmp #APPLICATION
        beq Merged
        cmp #FONT_TYPE
        beq Merged
        jsr Get1stDirEntry
        txa
        bne @end
@file:  ldy #0
        lda (r5),y
        beq @next
        and #$07                ; (a folder's entry has GEOS type 0: listed
        cmp #5                  ; again as a file by a program that asks for
        bcs @next               ; files that are not GEOS's, until 2026-12-25)
        ldy #OFF_GFILE_TYPE
        lda (r5),y
        cmp gfType
        bne @next
        lda gfCls
        sta r10L
        lda gfCls+1
        sta r10H
        jsr ClassMatch          ; (r10: the permanent name, if any)
        txa
        bne @end
        tya
        bne @next
        jsr ClearEnt
        ldx #0
        jsr Name
        ldy #OFF_GFILE_TYPE
        lda (r5),y
        sta gfEnt + E_TYPE
        ldx #0
        ldy #OFF_DATE           ; date, then the size
@date:  lda (r5),y
        sta gfEnt + E_DATE,x
        iny
        inx
        cpx #7
        bne @date
        jsr Add
        bcs @end                ; (the list is full)
@next:  jsr GetNxtDirEntry
        txa
        bne @end
        tya
        beq @file
@end:   rts

.if MACHINE = 64
OwnList:                        ; the program's own search (wheels.s)
        jsr OvlCall
        .byte 193, 0
.endif

; OwnFTypes: Z clear when the program has put a FindFTypes of its own in the
; jump table: geoBASIC, P/S-Editor, Silben and Checksummer do so while their
; box is up, to have other files in it, as GEOS 2.0's box calls the entry
; (#147; their code read for this, 2026-12-27). Destroys A.
OwnFTypes:
        lda JtFindFTypes + 1
        cmp #<StdFTypes
        bne :+
        lda JtFindFTypes + 2
        cmp #>StdFTypes
:       rts
JtFindFTypes    = $C23B
.if MACHINE = 64
        .import AppFTypes
StdFTypes       = AppFTypes     ; (jumptab.txt)
.else
        .import FindFTypesGate
StdFTypes       = FindFTypesGate
.endif
CallFTypes:
        CALLOUT JtFindFTypes + 1

; Merged: DESK_ACC, APPLICATION, FONT: FindFTypes' 15 names (with the
; parent folders' and drive E's) after the folders; or those of the
; program's own routine.
Merged: inc gfSmall             ; (the index shifted through gfEnt:
        lda #<fileTrScTab       ; the names are in fileTrScTab)
        sta r6L
        lda #>fileTrScTab
        sta r6H
        lda #15
        sta r7H
        lda gfType
        sta r7L
        lda gfCls
        sta r10L
        lda gfCls+1
        sta r10H
        jsr OwnFTypes
        beq @std
        jsr CallFTypes
        clv
        bvc @got                ; (always)
@std:   jsr FindFTypes
@got:   lda #0
        sta gfRow
@one:   lda gfRow
        cmp #15
        beq @end
        asl                     ; its slot: row * 17
        asl
        asl
        asl
        clc
        adc gfRow
        tax
        lda fileTrScTab,x
        beq @end
        txa                     ; (ClearEnt destroys X)
        pha
        jsr ClearEnt
        pla
        tax
        ldy #0
@copy:  lda fileTrScTab,x
        sta gfEnt,y
        inx
        iny
        cpy #17
        bne @copy
        lda gfType
        sta gfEnt + E_TYPE
        jsr Add
        inc gfRow
        bne @one
@end:   rts

; Name: the entry's name (from r5 + OFF_FNAME, up to $A0) into gfEnt from
; X on, as long as the row's 16 letters allow.
Name:   ldy #OFF_FNAME
@char:  cpx #16
        beq @end
        lda (r5),y
        cmp #$A0
        beq @end
        sta gfEnt,x
        iny
        inx
        bne @char
@end:   rts

; ClearEnt: gfEnt zeroed. Destroys A, X.
ClearEnt:
        lda #0
        ldx #GF_ELEN - 1
@zero:  sta gfEnt,x
        dex
        bpl @zero
        rts

; Add: gfEnt as entry gfFound, gfFound + 1; C set when the list is full.
; From the 33rd on, every 8th: the count. Keeps r5.
Add:    lda gfFound+1
        cmp #>GF_CAP
        bcc @room
        bne @full
        lda gfFound
        cmp #<GF_CAP
        bcc @room
@full:  sec
        rts
@room:  jsr GfInsert            ; (module 156: stashed, its place in
        inc gfFound             ; the index)
        bne @shown
        inc gfFound+1
@shown: lda gfFound+1
        bne @check
        lda gfFound
        cmp #33
        bcc @done
@check: lda gfFound
        and #$07
        bne @done
        jsr GfCount
@done:  clc
        rts

; --- Module 154: the rows (GfDraw, GfInvert, GfCopy, GfFindSel) -----------

        .segment "OVL154"

        jmp OvGfDraw            ; entry 0
        jmp OvGfInvert          ; entry 3
        jmp OvGfCopy            ; entry 6
        jmp OvGfFindSel         ; entry 9

; OvGfDraw: the rows (bold names) from gfFirst, the selection inverted;
; then the 15 names from gfFirst on to fileTrScTab (GEOS 2.0's list).
OvGfDraw:
        lda rightMargin
        pha
        lda rightMargin+1
        pha
        lda #0
        jsr GfRowRect
        lda r4L
        sta rightMargin
        lda r4H
        sta rightMargin+1
        lda #0
        jsr SetPattern
        lda #SET_BOLD
        sta currentMode
        lda #0
        sta gfRow
@row:   jsr RowN                ; gfN = gfFirst + gfRow; C set past the end
        php
        bcs @blank
        lda gfN
        ldx gfN+1
        jsr GfFetch
@blank: lda gfRow
        jsr GfRowRect
        jsr Rectangle
        plp
        bcs @skip
        lda #<gfEnt
        sta r0L
        lda #>gfEnt
        sta r0H
        lda r3L
        sta r11L
        lda r3H
        sta r11H
        lda r2L                 ; baseline 9 below the row's top
        clc
        adc #9
        sta r1H
        jsr PutString
@skip:  inc gfRow
        lda gfRow
        cmp gfRows
        bne @row
        jsr OvGfInvert
        lda #0
        sta currentMode
        pla
        sta rightMargin+1
        pla
        sta rightMargin
        ; (falls into Window)

; Window: the names of rows gfFirst ... + 14 to fileTrScTab, 17 bytes
; each, zero past the end (programs that look there after the box).
; Destroys r4L (not gfHold: OvGfArrow keeps the arrow's part there).
Window: lda #0
        sta gfRow
@one:   lda gfRow
        asl
        asl
        asl
        asl
        clc
        adc gfRow
        sta r4L                 ; (its slot; GfFetch keeps r4)
        jsr RowN
        bcs @zero
        lda gfN
        ldx gfN+1
        jsr GfFetch
        ldx r4L
        ldy #0
@copy:  lda gfEnt,y
        sta fileTrScTab,x
        inx
        iny
        cpy #17
        bne @copy
        beq @next
@zero:  ldx r4L
        ldy #17
        lda #0
@clr:   sta fileTrScTab,x
        inx
        dey
        bne @clr
@next:  inc gfRow
        lda gfRow
        cmp #15
        bne @one
        rts

; RowN: gfN = gfFirst + gfRow; C set when that is past the list.
RowN:   clc
        lda gfFirst
        adc gfRow
        sta gfN
        lda gfFirst+1
        adc #0
        sta gfN+1
        cmp gfFound+1
        bne @cmp
        lda gfN
        cmp gfFound
@cmp:   rts                     ; (C set: gfN >= gfFound)

; OvGfInvert: the selected row inverted (an empty list: none).
OvGfInvert:
        lda gfFound
        ora gfFound+1
        beq @end
        sec
        lda gfSel
        sbc gfFirst
        jsr GfRowRect
        jmp InvertRectangle
@end:   rts

; OvGfCopy: the selected name to the caller's buffer; a folder row (or
; an empty list) gives an empty name, so that a program never gets one.
OvGfCopy:
        lda gfName
        sta r1L
        lda gfName+1
        sta r1H
        lda gfFound
        ora gfFound+1
        beq @empty
        lda gfSel+1
        cmp gfDirs+1
        bne @cmp
        lda gfSel
        cmp gfDirs
@cmp:   bcs @file
@empty: lda #0
        tay
        sta (r1),y
        rts
@file:  lda gfSel
        ldx gfSel+1
        jsr GfFetch
        lda gfName              ; (GfFetch set r1)
        sta r1L
        lda gfName+1
        sta r1H
        lda #<gfEnt
        sta r0L
        lda #>gfEnt
        sta r0H
        ldx #r0
        ldy #r1
        jmp CopyString

; OvGfFindSel: the name in the caller's buffer selected (else the first
; row), the first row so that it shows (as GEOS 2.0: in the last row).
OvGfFindSel:
        lda #0
        sta gfSel
        sta gfSel+1
        lda gfFound
        sta gfN
        lda gfFound+1
        sta gfN+1
@find:  lda gfN                 ; from the end down to 1
        bne @dec
        lda gfN+1
        beq @sel
        dec gfN+1
@dec:   dec gfN
        lda gfN
        ora gfN+1
        beq @sel
        lda gfN
        ldx gfN+1
        jsr GfFetch
        lda #<gfEnt
        sta r0L
        lda #>gfEnt
        sta r0H
        lda gfName
        sta r1L
        lda gfName+1
        sta r1H
        ldx #r0
        ldy #r1
        jsr CmpString
        bne @find
        lda gfN
        sta gfSel
        lda gfN+1
        sta gfSel+1
@sel:   sec                     ; gfFirst = gfSel - (rows - 1), at least 0
        lda gfRows
        sbc #1
        sta gfN
        sec
        lda gfSel
        sbc gfN
        tax
        lda gfSel+1
        sbc #0
        bcs @first
        lda #0
        tax
@first: stx gfFirst
        sta gfFirst+1
        rts


; --- Module 155: presses, the arrows (GfPress, GfArrow) -------------------

        .segment "OVL155"

        jmp OvGfPress           ; entry 0
        jmp StripTake           ; entry 3 (module 159, the strip saved)
        jmp StripPut            ; entry 6 (module 159, the strip back)

; OvGfPress (otherPressVec, through GfPress): a press on a row selects its
; file; a second press on the same row in time is OPEN (a folder entered,
; a file opened; as GEOS 2.0's box). A = 0 (Z set), OPEN, or a drive
; letter's answer ($88-$8B, N set): GfPress ends the dialog with it.
OvGfPress:
        lda mouseData
        bpl @down
        jmp @end
@down:  lda gfDrvOn             ; (a name box: no list)
        and #DRV_NAMEBOX
        beq :+
        jmp NamePress
:       jsr Fresh
        jsr GfBoxRect           ; the rows' area
        ldx gfRows
        lda r2L
@h:     clc
        adc #GF_ROW
        dex
        bne @h
        sec
        sbc #1
        sta r2H
        jsr IsMseInRegion
        beq @strip
        sec
        lda mouseYPos
        sbc gfTop
        ldx #$FF
@div:   inx
        sec
        sbc #GF_ROW
        bcs @div
        stx gfRow
        clc                     ; gfN = gfFirst + the row
        txa
        adc gfFirst
        sta gfN
        lda gfFirst+1
        adc #0
        sta gfN+1
        cmp gfFound+1
        bne @cmp
        lda gfN
        cmp gfFound
@cmp:   bcs @end                ; (below the last name)
        lda dblClickCount       ; the same row again in time: OPEN
        beq @sel
        lda gfN
        cmp gfSel
        bne @sel
        lda gfN+1
        cmp gfSel+1
        beq @open
@sel:   jsr GfInvert
        lda gfN
        sta gfSel
        lda gfN+1
        sta gfSel+1
        jsr GfInvert
        lda #CLICK_COUNT
        sta dblClickCount
        jsr GfCopy
        lda #0
        rts
@open:  lda #0
        sta dblClickCount
        lda #OPEN
        rts
@strip: jsr GfArrow             ; (below the rows: the arrows? module
        bcs @end                ; 161, C set when it took the press)
        jsr GfLetterPress       ; (a drive letter? Its
        lda gfDrvPick           ; answer, MegaPatch's $88-$8B, or 0)
        rts
@end:   lda #0
        rts

; NamePress: a press in a program's name box (NameBox, #70): on a drive letter, its answer
; (A, as OvGfPress: the program switches and opens its box again, as after its own Drive
; button); on the folder row, the box becomes a list of the drive's folders. Its Drive
; button is OPEN then, its Cancel OK: that ends the box with the program's Drive answer and the
; same drive, so that it asks for the name again, in the folder that is current now.
; Destroys A, X, Y, r0-r11.
        .import FolderBox, PromptOff
NamePress:
        jsr GfLetterPress
        lda gfDrvPick
        bne @end
        jsr NameFolder          ; (C set: on a native drive's folder row)
        bcc @none
        jsr PromptOff
        lda #0
        sta alphaFlag           ; (no more blinking)
        sta keyVector
        sta keyVector+1
        sta infoBuf             ; no name selected, and none given back:
        sta r10L                ; the list has folders only
        sta r10H
        jsr SetPattern
        lda #0                  ; the box empty, but for its frame
        jsr DlgRect
        inc r2L
        dec r2H
        inc r3L                 ; (the default box: no carry, $40 to $FF; twice
        dec r4L                 ; as wide $80 to $1FF)
        jsr Rectangle
        lda #<FolderBox
        sta DBoxDesc
        lda #>FolderBox
        sta DBoxDesc+1
        lda #2                  ; (its DBGETFILES' place)
        sta dbIndex
        lda #<infoBuf
        sta r5L
        lda #>infoBuf
        sta r5H
        lda #NO_TYPE
        sta r7L
        jsr DbGetFiles
        jsr NameIcons
@none:  lda #0
@end:   rts
NO_TYPE = $FF                   ; a GEOS file type that no file has
GfLetterPress:                          ; (module 87, as GfLetters)
        jsr OvlCall
        .byte 87, 3
NameFolder:
        jsr OvlCall
        .byte 160, 6
NameIcons:
        jsr OvlCall
        .byte 87, 6

; The colours of the taller box's strip (#135, 40 columns). A program in
; colour that clears the colours under its dialog, such as GeoLudo, does so for
; the height it asked for; its own showed through in the rows we add.
; Take: the strip's cells kept in REU bank 17 (GF_STRIPCOL), then each of its
; card rows given the colours of the row above it, the box's last normal one.
; Put: the program's cells back. Destroy A, X, Y, r0-r4. Own code.
        .scope StripColour
Take:   lda #$90
        .byte $2C               ; (bit abs: the next lda skipped)
Put:    lda #$91
        sta cOp
.if ::MACHINE = 128
        bit graphMode           ; (80 columns: the VDC's, filebox80.s)
        bpl @cells
        lsr a                   ; ($90 take, $91 put)
        bcs @put
        jsr OvlCall
        .byte 183, 0
@put:   jsr OvlCall
        .byte 183, 3
@cells:
.endif
        jsr Block               ; (gRow0 to gStamp, module 158's)
        ldy #$91
        jsr SysRAMOp
        lda #0                  ; r0 = the first row's cells: row x 40 + card
        sta r0H
        lda gRow0
        asl a
        asl a
        asl a
        sta r0L
        asl a
        rol r0H
        asl a
        rol r0H                 ; (C clear)
        adc r0L
        bcc :+
        inc r0H
        clc
:       adc gCard0
        sta r0L
        lda r0H
        adc #>COLOR_MATRIX
        sta r0H
        .assert <COLOR_MATRIX = 0, error, "filebox.s: COLOR_MATRIX"
        lda #<GF_STRIPCOL
        sta r1L
        lda #>GF_STRIPCOL
        sta r1H
        lda gCards
        sta r2L
        lda #0
        sta r2H
@row:   lda #GF_BANK
        sta r3L
        ldy cOp
        jsr SysRAMOp            ; (keeps r0-r3)
        lda cOp                 ; ($90 take, $91 put)
        lsr a
        bcs @next
        sec                     ; r4 = the row above
        lda r0L
        sbc #40
        sta r4L
        lda r0H
        sbc #0
        sta r4H
        ldy gCards
@cell:  dey
        lda (r4),y
        sta (r0),y
        tya
        bne @cell
@next:  clc
        lda r1L
        adc gCards
        sta r1L
        bcc :+
        inc r1H
        clc
:       lda r0L
        adc #40
        sta r0L
        bcc :+
        inc r0H
:       dec gRows
        bne @row
@end:   rts

        .include "tallblk.inc"

cOp:    .byte 0
gRow0:  .byte 0                 ; (tallblk.inc's order)
gRows:  .byte 0
gCard0: .byte 0
gCards: .byte 0
gStamp: .byte 0
        .endscope
StripTake = StripColour::Take
StripPut  = StripColour::Put

; --- Module 156: the index kept sorted (GfInsert) -------------------------

        .segment "OVL156"

        jmp OvGfInsert          ; entry 0

; OvGfInsert (Add, module 153): gfEnt stashed as entry number gfFound,
; and that number put into the index at its place: folders first (".."
; on top), then the names with case ignored, an equal name after the
; ones before it (read order); with [system] boxsort=off at the end
; (read order). The place by a binary search over the index; the index
; above it moved up by one place, from its end, through fileTrScTab (240
; bytes a step) or gfEnt (32, gfSmall: FindFTypes' names are in
; fileTrScTab). Destroys A, X, Y, r0-r3, gfEnt, gfN; keeps r5.
OvGfInsert:
        sec                     ; the key: the rank (".." 0, a folder 1, a
        lda #K_UP               ; file 2), then the name folded
        sbc gfEnt + E_KIND
        sta gfKey
        ldx #0
@key:   lda gfEnt,x
        jsr Fold
        sta gfKey+1,x
        inx
        cpx #16
        bne @key
        lda gfFound
        ldx gfFound+1
        jsr GfStash
        lda #0                  ; the search in [lo, hi): 0, gfFound
        sta gfLo
        sta gfLo+1
        lda gfFound
        sta gfHi
        lda gfFound+1
        sta gfHi+1
        bit boxOpts             ; (bit 7: boxsort=off)
        bpl @search
        lda gfHi                ; (not sorted: the end)
        sta gfLo
        lda gfHi+1
        sta gfLo+1
@search:
        lda gfLo                ; lo < hi: the middle compared
        cmp gfHi
        lda gfLo+1
        sbc gfHi+1
        bcs Shift
        clc                     ; gfN = (lo + hi) / 2
        lda gfLo
        adc gfHi
        sta gfN
        lda gfLo+1
        adc gfHi+1
        ror
        sta gfN+1
        ror gfN
        lda gfN
        ldx gfN+1
        jsr GfFetch
        jsr Compare
        bcc @lower
        clc                     ; the key after it: lo = middle + 1
        lda gfN
        adc #1
        sta gfLo
        lda gfN+1
        adc #0
        sta gfLo+1
        jmp @search
@lower: lda gfN                 ; before it: hi = middle
        sta gfHi
        lda gfN+1
        sta gfHi+1
        jmp @search

; Shift: places gfLo ... gfFound - 1 of the index one place up, from the
; end down, then the new number at place gfLo.
Shift:  sec                     ; gfHi = the places to move
        lda gfFound
        sbc gfLo
        sta gfHi
        lda gfFound+1
        sbc gfLo+1
        sta gfHi+1
        lda gfFound             ; gfN = the end of what is still to move
        sta gfN
        lda gfFound+1
        sta gfN+1
@step:  lda gfHi
        ora gfHi+1
        beq @place
        ldx #SHIFT_BIG          ; a step: as many places as the buffer
        lda gfSmall             ; holds, at most what is left
        beq @big
        ldx #SHIFT_SMALL
@big:   lda gfHi+1
        bne @n
        cpx gfHi
        bcc @n
        ldx gfHi
@n:     stx gfC
        sec                     ; gfN -= the step, gfHi too
        lda gfN
        sbc gfC
        sta gfN
        bcs :+
        dec gfN+1
:       sec
        lda gfHi
        sbc gfC
        sta gfHi
        bcs :+
        dec gfHi+1
:       jsr IdxRegs
        ldy #$91
        jsr SysRAMOp
        jsr IdxRegs             ; (back one place higher)
        clc
        lda r1L
        adc #2
        sta r1L
        bcc :+
        inc r1H
:       ldy #$90
        jsr SysRAMOp
        jmp @step
@place: lda gfFound             ; place gfLo: the new entry's number
        sta gfEnt
        lda gfFound+1
        sta gfEnt+1
        lda gfLo
        sta gfN
        lda gfLo+1
        sta gfN+1
        lda #1
        sta gfC
        lda gfSmall             ; (through gfEnt)
        pha
        lda #1
        sta gfSmall
        jsr IdxRegs
        pla
        sta gfSmall
        ldy #$90
        jmp SysRAMOp

SHIFT_BIG       = 120           ; places a step through fileTrScTab (240)
SHIFT_SMALL     = 16            ; through gfEnt (32)

; IdxRegs: r0 = the buffer (gfEnt with gfSmall, else fileTrScTab), r1 =
; GF_IDX + 2 * gfN, r2 = 2 * gfC, r3L = GF_BANK.
IdxRegs:
        lda gfSmall
        beq @tab
        lda #<gfEnt
        ldx #>gfEnt
        bne @buf                ; (always)
@tab:   lda #<fileTrScTab
        ldx #>fileTrScTab
@buf:   sta r0L
        stx r0H
        lda gfN
        asl
        sta r1L
        lda gfN+1
        rol
        sta r1H
        clc
        lda r1L
        adc #<GF_IDX
        sta r1L
        lda r1H
        adc #>GF_IDX
        sta r1H
        lda gfC
        asl
        sta r2L
        lda #0
        rol
        sta r2H
        lda #GF_BANK
        sta r3L
        rts

; Compare: gfKey with the entry in gfEnt (rank, then the name folded). C
; set when the key goes after it (the key >= the entry).
Compare:
        sec
        lda #K_UP
        sbc gfEnt + E_KIND
        sta gfC
        lda gfKey
        cmp gfC
        bne @end
        ldx #0
@name:  lda gfEnt,x
        jsr Fold
        sta gfC
        lda gfKey+1,x
        cmp gfC
        bne @end
        inx
        cpx #16
        bne @name
        sec                     ; (equal: after it)
@end:   rts

; Fold: A in upper case when a lower case letter.
Fold:   cmp #'a'
        bcc @end
        cmp #'z' + 1
        bcs @end
        and #$DF
@end:   rts

; --- Module 157: the file boxes' settings at the start --------------------

        .segment "OVL157"

        .import SameMounts
        jmp BoxKeys             ; entry 0 (module 121's Keys)
        jmp SameMounts          ; entry 3 (hibmoved.s, linked after this file)

; BoxKeys: SETTINGS.INI's file box keys (the text in TEXT, as module 121
; reads its own: InText, letters in any case), into boxOpts:
; "boxsort=off" ([system]) bit 7, the lists in read order (else sorted);
; "boxrows=5" bit 6, GEOS 2.0's 5-row box (else the taller one); and
; "wheel=off" into guMouse2 (WHEEL_OFF).
BoxKeys:
        lda #0
        sta boxOpts
        ldx #sortKey - sortKey
        jsr Has
        bcc @rows
        lda #$80
        sta boxOpts
@rows:  ldx #rowsKey - sortKey
        jsr Has
        bcc @end
        lda boxOpts
        ora #$40
        sta boxOpts
@end:   ldx #wheelKey - sortKey ; (the mouse's wheel: OvWheel)
        jsr Has
        bcc :+
        lda guMouse2
        ora #WHEEL_OFF
        sta guMouse2
:       rts

; Has: C set when the key at sortKey + X is in the INI text. The key is
; copied to the overlay scratch first: InText runs in module 121, which
; then fills the slot, so a pointer into this module would find module
; 121's bytes there (boxsort= was never found on the U64 until
; 2026-12-16). Destroys A, X, Y, r1, r2.
Has:    ldy #0
@copy:  lda sortKey,x
        sta KEY_AT,y
        beq @call
        inx
        iny
        bne @copy
@call:  ldx #<KEY_AT
        ldy #>KEY_AT
        ; (falls into InText)
InText:                         ; (module 121, mount.s: C set when the key
        jsr OvlCall             ; at X/Y is in the INI text)
        .byte 121, 6

KEY_AT          = $9F70         ; the overlay scratch (overlay.s: loads
                                ; leave it alone; nothing else uses it
                                ; during the cold start's key reading)
sortKey:        .byte "BOXSORT=OFF", 0
rowsKey:        .byte "BOXROWS=5", 0
wheelKey:       .byte "WHEEL=OFF", 0

; --- Modules 158-160: the taller box ------------------------------------

; The taller box (#62, the user's decision 2026-12-16; FILEBOX.md "The
; taller box"): a dialog with a file list is drawn 56 pixels taller, the
; list 8 names and an info line (the selected file's size and date)
; instead of GEOS 2.0's 5 names. The program's items keep their places;
; the list's bottom strip (the drive letters, the arrows) moves down with
; the box's bottom. The screen under the grown part is saved to REU bank
; 17 first and put back after the program's own recovery, which covers
; only the dialog it declared. Module 158 decides and measures, 159
; saves and restores the strip, 160 draws the info line; the strip's
; block (rows, cards, stamp) passes from 158 to 159 through bank 17
; (tallblk.inc). Own design and code.

        .segment "OVL158"
.scope M158

        jmp Plan                ; entry 0 (module 11, at the dialog's drawing)

; Plan (DoDlgBox, before the box is drawn; DBoxDesc is the dialog's
; table): dbGrow = GF_GROW and the strip saved when the table has one
; file list, nothing of the program's lies left of the list's right edge
; and below its fifth row (it would be covered), the grown box with its
; shadow ends above line 200, and boxrows=5 is not set (80 columns: and
; the strip fits in its place in the REU). Else dbGrow = 0
; (GEOS 2.0's box). Destroys A, X, Y, r0-r4.
Plan:   lda #0
        sta dbGrow
        bit boxOpts             ; (bit 6: boxrows=5)
        bvs @end
        lda #0
        sta pPass
        sta pFound
        jsr Walk                ; pass 0: the list's place
        lda pFound
        cmp #1
        bne @end                ; (none, or two)
        clc                     ; the limits: x < list x + 124, y >= list
        lda pX                  ; y + 5 rows
        adc #124
        sta pXL
        lda #0
        adc #0
        sta pXH
        clc
        lda pY
        adc #GF_ROWS * GF_ROW
        bcs @fits               ; (nothing can be below)
        sta pYL
        inc pPass
        jsr Walk                ; pass 1: an item in the way?
        bcs @end
@fits:  lda #0
        jsr DlgRect
        lda r2H                 ; the bottom + 56 + the shadow's 8 < 200
        cmp #200 - GF_GROW - 8
        bcs @end
        lda #GF_GROW
        sta dbGrow
        jmp Save
@end:   rts

; Walk: through the dialog's commands (as DoDlgBox: from byte 1 or 7,
; MegaPatch 3's flagged DBGETFILES taken as one). Pass 0: pFound counts
; the lists, pX/pY the last one's place. Pass 1: C set when an item with
; a place (an icon, a text, a string input, a list) starts left of pXL/
; pXH and at or below pYL.
Walk:   ldy #0
        lda (DBoxDesc),y
        asl a
        ldy #7
        bcc @next
        ldy #1
@next:  lda (DBoxDesc),y
        beq @done
        cmp #DB_USR_ROUT + 1
        bcc @cmd
        and #$3F
        cmp #DBGETFILES
        bne @done
@cmd:   tax
        iny                     ; Y = its first data byte
        lda pPass
        bne @check
        cpx #DBGETFILES
        bne @skip
        inc pFound
        lda (DBoxDesc),y
        sta pX
        iny
        lda (DBoxDesc),y
        sta pY
        dey
        jmp @skip
@check: lda posKind-1,x         ; 0: no place, 1: x in cards, 2: pixels
        beq @skip
        sty pIdx
        lsr a                   ; (C set: cards)
        lda #0
        sta pTH
        lda (DBoxDesc),y
        bcc @pix
        asl a                   ; cards * 8
        rol pTH
        asl a
        rol pTH
        asl a
        rol pTH
@pix:   sta pTL
        iny
        lda (DBoxDesc),y        ; its y
        ldy pIdx
        cmp pYL
        bcc @skip               ; (above the limit)
        lda pTL                 ; x < the limit: in the way
        cmp pXL
        lda pTH
        sbc pXH
        bcs @skip
        sec                     ; (in the way)
        rts
@skip:  tya
        clc
        adc cmdLen-1,x
        tay
        jmp @next
@done:  clc
        rts

; Save: the strip's card rows (80 columns: its lines) and cards (the box's
; bottom + 1 to the grown shadow's bottom, its left to the shadow's right;
; 80 columns: dbGrow = 0 when that is too wide) and a new stamp into the block, the block to bank 17 (GF_SGEN - 4); module 159 then
; copies the rows (TallSave). Destroys A, X, Y, r0-r4.
Save:   jsr Block
        ldy #$91                ; (the old stamp)
        jsr SysRAMOp
        lda #0
        jsr DlgRect
        lda r2H                 ; rows: (bottom + 1) / 8 ...
        clc
        adc #1
        lsr a
        lsr a
        lsr a
        sta gRow0
        lda r2H                 ; ... to (bottom + 64) / 8
        clc
        adc #GF_GROW + 8
        lsr a
        lsr a
        lsr a
        sec
        sbc gRow0
        sta gRows
        inc gRows
.if ::MACHINE = 64
        lda r3H                 ; cards: left / 8 ...
        lsr a
        lda r3L
        ror a
        lsr a
        lsr a
        sta gCard0
        clc                     ; ... to (right + 8) / 8, at most 39
        lda r4L
        adc #8
        sta pTL
        lda r4H
        adc #0
        lsr a
        lda pTL
        ror a
        lsr a
        lsr a
        cmp #40
        bcc :+
        lda #39
:       sec
        sbc gCard0
        sta gCards
        inc gCards
.else
        ldx r3H                 ; cards: left / 8 ...
        lda r3L
        jsr Eighth
        sta gCard0
        ldy #40                 ; ... to (right + the shadow) / 8, at most
        lda #8                  ; the screen's last (80 columns: a doubled
        bit graphMode           ; box's shadow is 16 wide)
        bpl :+
        ldy #80
        asl a
:       sty pTH
        clc
        adc r4L
        ldx r4H
        bcc :+
        inx
:       jsr Eighth
        cmp pTH
        bcc :+
        lda pTH
        sbc #1                  ; (C set)
:       sec
        sbc gCard0
        sta gCards
        inc gCards
        bit graphMode
        bpl @fits
        ldx r2H                 ; 80 columns: gRow0 and gRows in lines, from
        inx                     ; the bottom + 1 on
        stx gRow0
        lda #GF_GROW + 8
        sta gRows
        lda gCards              ; too wide for its place: GEOS 2.0's box
        cmp #(GF_SGEN - 4 - GF_STRIP) / (GF_GROW + 8) + 1
        bcc @fits
        lda #0
        sta dbGrow
        rts
@fits:
.endif
        inc gStamp              ; a new stamp, never 0
        bne :+
        inc gStamp
:       lda gStamp
        sta sStamp
        jsr Block
        ldy #$90
        jmp SysRAMOp

.if ::MACHINE = 128
; Eighth: X/A = a pixel (0-655) -> A = its card.
Eighth: stx pTL
        lsr pTL
        ror a
        lsr pTL
        ror a
        lsr a
        rts
.endif

        .include "tallblk.inc"

posKind:                        ; commands 1-19: 0 no place, 1 x in cards,
        .byte 1, 1, 1, 1, 1, 1  ; 2 x in pixels (HG2G chapter 8)
        .byte 0, 0, 0, 0
        .byte 2, 2, 2, 0, 0
        .byte 2, 0, 1, 0
cmdLen:                         ; commands 1-19: their data bytes
        .byte 2, 2, 2, 2, 2, 2
        .byte 0, 0, 0, 0
        .byte 4, 3, 4, 0, 2
        .byte 2, 2, 4, 2
        .assert * - cmdLen = DB_USR_ROUT, error, "module 158: a length per command"
; The strip's block (with bank 17's, one transfer: tallblk.inc's order)
gRow0:  .byte 0
gRows:  .byte 0
gCard0: .byte 0
gCards: .byte 0
gStamp: .byte 0
pPass:  .byte 0                 ; Plan, Walk, Save: their work
pFound: .byte 0
pX:     .byte 0
pY:     .byte 0
pXL:    .byte 0
pXH:    .byte 0
pYL:    .byte 0
pIdx:   .byte 0
pTL:    .byte 0
pTH:    .byte 0

.endscope

        .segment "OVL159"
.scope M159

        jmp SaveRows            ; entry 0 (module 11, after Plan)
        jmp Strip               ; entry 3 (module 11, after the recovery)

; SaveRows (after module 158's Plan, before the box is drawn): when the
; dialog grows, the strip's rows (the block from bank 17) to GF_STRIP.
; Destroys A, X, Y, r0-r3L.
SaveRows:
        lda dbGrow
        beq @end
        jsr Block
        ldy #$91
        jsr SysRAMOp
        ldy #$90
        jsr Rows
        jsr OvlCall             ; (its colours)
        .byte 155, 3
@end:   rts

; Strip (RstrFrmDialogue, after the dialog's own area is recovered; only
; when dbGrow): the strip back from bank 17; when another dialog (another task's) saved
; its own there meanwhile, the strip's area recovered as the dialog's
; (RecoverVector, or pattern 0). Destroys A, X, Y, r0-r4.
Strip:  jsr Block
        ldy #$91
        jsr SysRAMOp
        lda gStamp
        cmp sStamp
        bne @other
        ldy #$91
        jsr Rows
        jsr OvlCall             ; (its colours)
        .byte 155, 6
@other: jsr Area
        lda RecoverVector
        ora RecoverVector+1
        bne @vector
        lda #0
        jsr SetPattern
        jmp Rectangle
@vector:
        CALLOUT RecoverVector

; Area: r2-r4 = the strip's lines and pixels. Destroys A, X.
Area:   lda gRow0               ; r2: the card rows' lines
        ldx gRows
.if ::MACHINE = 128
        bit graphMode           ; (80 columns: they are lines)
        bmi @lines
.endif
        asl a
        asl a
        asl a
        pha
        txa
        asl a
        asl a
        asl a
        tax
        pla
@lines: sta r2L
        txa
        clc
        adc r2L
        sec
        sbc #1
        sta r2H
        lda gCard0              ; r3/r4: the cards' columns
        jsr Card8
        sta r3L
        stx r3H
        clc
        lda gCard0
        adc gCards
        jsr Card8
        sec
        sbc #1
        sta r4L
        txa
        sbc #0
        sta r4H
        rts

; Card8: A = a card -> A/X = its x (A * 8).
Card8:  ldx #0
        stx pTH
        asl a
        rol pTH
        asl a
        rol pTH
        asl a
        rol pTH
        ldx pTH
        rts

; Rows: Y = the REU command ($90 stash, $91 fetch): the strip to or from
; GF_STRIP on: each of its card rows, cards * 8 bytes ($A000 + row * 320 +
; card * 8). Destroys A, X, Y, r0-r3L (80 columns: r0-r11).
Rows:
.if ::MACHINE = 128
        bit graphMode
        bpl :+
        jmp Rows80
:
.endif
        sty pOp
        lda gCards
        jsr Card8
        sta pLenL
        stx pLenH
        lda gCard0
        jsr Card8
        sta pTL
        txa
        clc
        adc #>SCREEN_BASE
        sta pTH
        lda #<320
        sta pStepL
        lda #>320
        sta pStepH
        lda gRow0
        sta pFirst
        clc
        adc gRows
        sta pEnd

; Copy: pieces pFirst to pEnd - 1, pLenL/H bytes each, of an area whose
; piece 0 is at pTL/H and the next pStepL/H further, one after the other
; to or from GF_STRIP on (pOp).
Copy:   lda #<GF_STRIP
        sta pXL
        lda #>GF_STRIP
        sta pXH
        lda #0
        sta pIdx
@piece: lda pIdx
        cmp pEnd
        bcs @end
        cmp pFirst
        bcc @next
        lda pTL
        sta r0L
        lda pTH
        sta r0H
        lda pXL
        sta r1L
        lda pXH
        sta r1H
        lda pLenL
        sta r2L
        lda pLenH
        sta r2H
        lda #GF_BANK
        sta r3L
        ldy pOp
        jsr SysRAMOp
        clc
        lda pXL
        adc pLenL
        sta pXL
        lda pXH
        adc pLenH
        sta pXH
@next:  clc
        lda pTL
        adc pStepL
        sta pTL
        lda pTH
        adc pStepH
        sta pTH
        inc pIdx
.if ::MACHINE = 128
        lda pIdx
        cmp #BACK_SPLIT         ; (never in 40 columns: 25 rows)
        bne @piece
        clc
        lda pTH
        adc #>BACK_GAP
        sta pTH
.endif
        jmp @piece
@end:   rts

.if ::MACHINE = 128
; Rows80 (80 columns): the strip through the program's background screen,
; with GEOS's own ways between it and the VDC: saving, the background's
; lines to GF_STRIP, the picture into the background (ImprintRectangle),
; the two exchanged; back again the other way round. The background is as
; it was afterwards; interrupts are off meanwhile (a program may have code
; of its own there).
Rows80: php
        sei
        cpy #$91
        beq @back
        jsr Lines
        jsr Area
        jsr ImprintRectangle
        ldy #$92
        jsr Lines
        plp
        rts
@back:  ldy #$92
        jsr Lines
        jsr Area
        jsr RecoverRectangle
        ldy #$91
        jsr Lines
        plp
        rts

; Lines: Y = the REU command ($90 stash, $91 fetch, $92 swap): the strip's
; lines of the background screen (80 bytes each: 0-99 from $6000, 100-199
; from $A040) to or from GF_STRIP on, gCards bytes of each.
BACK_LOW        = $6000
BACK_HIGH       = $A040
BACK_SPLIT      = 100
BACK_GAP        = BACK_HIGH - (BACK_LOW + BACK_SPLIT * 80)
        .assert <BACK_GAP = 0, error, "Copy: the background's two parts"
Lines:  sty pOp
        lda gCard0
        sta pTL
        lda #>BACK_LOW
        sta pTH
        lda gCards
        sta pLenL
        lda #80
        sta pStepL
        lda #0
        sta pLenH
        sta pStepH
        lda gRow0
        sta pFirst
        clc
        adc gRows
        sta pEnd
        jmp Copy
.endif

        .include "tallblk.inc"

; The strip's block (with bank 17's, one transfer: tallblk.inc's order)
gRow0:  .byte 0
gRows:  .byte 0
gCard0: .byte 0
gCards: .byte 0
gStamp: .byte 0
pXL:    .byte 0                 ; Rows: the REU address, the length
pXH:    .byte 0
pIdx:   .byte 0
pTL:    .byte 0                 ; Copy: the address in memory (pTH: Card8 too)
pTH:    .byte 0
pOp:    .byte 0
pLenL:  .byte 0
pLenH:  .byte 0
pStepL: .byte 0
pStepH: .byte 0
pFirst: .byte 0
pEnd:   .byte 0
.endscope

        .segment "OVL160"
.scope M160

        jmp Info                ; entry 0 (GfCopy, the taller box only)
        jmp NameDraw            ; entry 3 (module 175, IsNameBox)
        jmp NameFolder          ; entry 6 (module 155, NamePress)

.if ::MACHINE = 128
        .import boxState
.endif
; Info (GfCopy, the taller box): the info line below the 8 names: a
; file's size ("n blocks") on the left and its date ("12 Nov 26") on the
; right edge, measured; "folder" for a folder; nothing for "..", for an
; empty list and for names without a directory entry (FindFTypes').
; Destroys A, X, Y, r0-r11.
Info:   lda #0
        jsr SetPattern
        lda #GF_TALL_ROWS
        jsr GfRowRect
        jsr Rectangle
        lda gfFound
        ora gfFound+1
        beq @end
        lda gfSel
        ldx gfSel+1
        jsr GfFetch
        lda gfEnt + E_KIND
        beq @file
        cmp #K_DIR
        bne @end
        jsr Pos
        jmp Folder
@file:  lda gfEnt + E_SIZE
        ora gfEnt + E_SIZE + 1
        beq Date
        jsr Pos
        lda gfEnt + E_SIZE
        sta r0L
        lda gfEnt + E_SIZE + 1
        sta r0H
        ldy r0H                 ; a text for 1, one for more
        bne @pl
        lda #<T_BOX_BLOCK
        ldx #>T_BOX_BLOCK
        ldy r0L
        dey
        beq @put
@pl:    lda #<T_BOX_BLOCKS
        ldx #>T_BOX_BLOCKS
@put:   jsr TextNum             ; (textnum.s)
        jmp Date
@end:   rts

; Folder: the word "folder" at r11, r1H.
Folder:
.if ::MACHINE = 128
        lda boxState            ; (a text by number makes a box GeoUltra's
        pha                     ; own, irq.s BoxKey: a program's stays its own)
.endif
        lda #<(TX_BASE + T_BOX_FOLDER)
        sta r0L
        lda #>(TX_BASE + T_BOX_FOLDER)
        sta r0H
.if ::MACHINE = 128
        jsr PutString
        pla
        sta boxState
        rts
.else
        jmp PutString
.endif

; Pos: r11 = the info line's left + 2, r1H = its baseline. Keeps r0.
Pos:    lda r0L
        pha
        lda r0H
        pha
        lda #GF_TALL_ROWS
        jsr GfRowRect
        clc
        lda r3L
        adc #2
        sta r11L
        lda r3H
        adc #0
        sta r11H
        lda r2L
        clc
        adc #9
        sta r1H
        pla
        sta r0H
        pla
        sta r0L
        rts

.if ::MACHINE = 64
        .import FileDate
.else
FileDate:                               ; (textnum.s; a stub may lie in the
        jsr OvlCall                     ; module that calls it)
        .byte 175, 0
.endif

; Date: the date, in the format the user chose (FileDate) in
; infoBuf, drawn with its right end 2 pixels inside the row. Only for a
; month 1-12.
Date:   ldx gfEnt + E_DATE + 1
        dex
        cpx #12
        bcc :+
        rts
:       jsr FileDate            ; (textnum.s)
        lda #0                  ; its width
        sta pTH
        tay
@w:     lda infoBuf,y
        beq @x
        sty pIdx
        jsr GetCharWidth
        ldy pIdx
        clc
        adc pTH
        sta pTH
        iny
        bne @w
@x:     jsr Pos                 ; r11 = the row's right - 2 - width
        sec
        lda r4L
        sbc #2
        sta r11L
        lda r4H
        sbc #0
        sta r11H
        sec
        lda r11L
        sbc pTH
        sta r11L
        bcs :+
        dec r11H
:       lda #<infoBuf
        sta r0L
        lda #>infoBuf
        sta r0H
        jmp PutString

pIdx:   .byte 0                 ; Date's work
pTH:    .byte 0

; NameDraw (IsNameBox, textnum.s: the box in which a program asks for a new document's name): the
; drive letters, and on a native drive a "folder" button (the programs show the folder's own name
; as the disk's). Destroys A, X, Y, r0-r11.
        .import UseSystemFont
NameDraw:
        jsr UseSystemFont
        lda #0                  ; as a file list 4, 4 in the box
        jsr DlgRect
.if ::MACHINE = 64
        lda r3L
        clc
        adc #4
        sta gfLeft
        lda r3H
        sta gfLeft+1
.else
        lda #124
        jsr BoxX
        sta gfW
        lda #4
        jsr BoxX
        clc
        adc r3L
        sta gfLeft
        lda r3H
        adc #0
        sta gfLeft+1
.endif
        lda r2L
        sec
        sbc #NAME_TOP
        sta gfTop
        jsr NameLetters
        lda #<GfPress
        sta otherPressVec
        lda #>GfPress
        sta otherPressVec+1
        lda #0                  ; (no arrows for the wheel: an earlier list's)
        sta gfArrows
        jsr Native
        bcc @end
        lda #NAME_X + 3         ; the button
        jsr NameX
        sta r11L
        stx r11H
        jsr NameY
        clc
        adc #8
        sta r1H
        jsr Folder
        clc
        lda r11L
        adc #2
        sta r4L
        lda r11H
        adc #0
        sta r4H
        jsr NameRow
        lda #$FF
        jmp FrameRectangle
@end:   rts

NameLetters:
        jsr OvlCall
        .byte 87, 9

; NameFolder: C set when the pointer is on the folder button of a native drive's name box.
; Destroys A, X, Y, r2-r4.
NameFolder:
        jsr Native
        bcc @end
        lda #NAME_X + 50
        jsr NameX
        sta r4L
        stx r4H
        jsr NameRow
        jsr IsMseInRegion
        cmp #1
@end:   rts

; Native: C set: the current drive has folders. Destroys A, X.
Native: ldx curDrive
        lda driveType-8,x
        and #$0F
        cmp #DRV_NATIVE
        beq @end                ; (C set)
        clc
@end:   rts

; NameX: A dots (doubled in 80 columns) from the list's left: A, X = x. Keeps Y.
NameX:
.if ::MACHINE = 128
        jsr BoxX
        clc
        adc gfLeft
        pha
        txa
        adc gfLeft+1
        tax
        pla
.else
        ldx gfLeft+1
        clc
        adc gfLeft
        bcc :+
        inx
:
.endif
        rts

; NameRow: r2, r3 = the button's top, bottom and left. NameY: A = its top. Destroys A, X.
NameRow:
        lda #NAME_X
        jsr NameX
        sta r3L
        stx r3H
        jsr NameY
        sta r2L
        clc
        adc #NAME_ROW_H - 1
        sta r2H
        rts
NameY:  lda gfTop
        clc
        adc #NAME_ROW
        rts

.endscope

; --- Module 161: the list's arrows (OvGfArrow, Step, Last) ---------------

        .segment "OVL161"
.scope M161

        jmp OvGfArrow           ; entry 0 (GfArrow, from module 155's press)
        sta gfHold              ; entry 3 (OvWheel): A = the part whose move
        jsr Fresh               ; to make, 2 a row up, 3 a row down
        jmp Step

; OvGfArrow (a press in the list's bottom strip, from module 155): C clear
; when it is not on the arrows (none drawn, or beside them). Else the
; part under the pointer (the top, a page up, a row up, a row down, a
; page down, the end; a page is the rows shown) is
; inverted while it works, only that part (the arrows were one icon
; until 2026-12-16, which the kernal flashed whole); up and down again
; while the button is held (after 20 frames, then every 3: frames, so
; turbo does not change it). The selection stays in view. C set.
OvGfArrow:
        lda gfArrows
        beq @no
        jsr Left                ; r0 = the arrows' left, r2H = the box's bottom
        sec                     ; y: bottom - 14 to bottom - 3
        lda r2H
        sbc #14
        cmp mouseYPos
        beq :+
        bcs @no
:       lda r2H
        sbc #3                  ; (C set: no borrow above)
        cmp mouseYPos
        bcc @no
        sec                     ; x: the left to + 59
        lda mouseXPos
        sbc r0L
        tax
        lda mouseXPos+1
        sbc r0H
        bne @no
        txa
.if ::MACHINE = 128
        bit gfW
        bpl :+
        lsr a
:
.endif
        cmp #ARROW_PART * ARROW_PARTS
        bcs @no
        ldx #$FF
@part:  inx
        sec
        sbc #ARROW_PART
        bcs @part
        stx gfHold
        jsr Fresh
        jsr Invert
        jsr Hold
        jsr Invert
        sec
        rts
@no:    clc
        rts

; Hold: the part's move, repeated while the button is held (all but the
; top and the end).
Hold:   jsr Step
        lda gfHold              ; top and end: once
        beq @end
        cmp #ARROW_PARTS - 1
        beq @end
        lda frameCount
        clc
        adc #20
        sta gfRow               ; (the next step's frame)
@wait:  lda mouseData           ; released: done
        bmi @end
        lda frameCount          ; frameCount - the frame < 0: not yet (a
        sec                     ; step that took longer than the wait
        sbc gfRow               ; would otherwise miss its frame and wait
        bmi @wait               ; for the counter to wrap, 5 s; sweep
                                ; 2026-12-17)
        jsr Step
        lda frameCount
        clc
        adc #3
        sta gfRow
        jmp @wait
@end:   rts

; Left: r0 = the arrows' left x ((the box's left / 8 + ARROW_CARD) * 8),
; r2-r4 the box (GfBoxRect).
Left:   jsr GfBoxRect
.if ::MACHINE = 64
        lda r3H
        lsr
        lda r3L
        ror
        lsr
        lsr
        clc
        adc #ARROW_CARD
        sta r0L
        lda #0
        asl r0L
        rol
        asl r0L
        rol
        asl r0L
        rol
        sta r0H
.else
        lda gfArX               ; (module 152)
        sta r0L
        lda gfArX+1
        sta r0H
.endif
        rts

; Invert: the inside of part gfHold of the arrows inverted (9 x 10, its
; frame left as it is).
Invert: jsr Left
        sec
        lda r2H
        sbc #13
        sta r2L
        sec
        lda r2H
        sbc #4
        sta r2H
        ldx gfHold
        lda #0
@m:     dex
        bmi @x
        clc
        adc #ARROW_PART
        bne @m                  ; (always)
@x:
.if ::MACHINE = 64
        sec                     ; (+ 1: inside the part's left line)
        adc r0L
        sta r3L
        lda r0H
        adc #0
        sta r3H
        clc
        lda r3L
        adc #ARROW_PART - 2
.else
        tax                     ; (+ 1: inside the part's left line; twice
        inx                     ; as far and as wide when doubled)
        txa
        ldx #ARROW_PART - 2
        bit gfW
        bpl :+
        asl a
        ldx #2 * (ARROW_PART - 1) - 1
:       clc
        adc r0L
        sta r3L
        lda r0H
        adc #0
        sta r3H
        clc
        txa
        adc r3L
.endif
        sta r4L
        lda r3H
        adc #0
        sta r4H
        jmp InvertRectangle

; Step: the move of part gfHold (0 top, 1 page up, 2 up, 3 down, 4 page
; down, 5 end), the rows drawn again when the window moved.
Step:   lda gfHold
        beq @top
        cmp #2
        beq @up
        cmp #3
        beq @down
        cmp #ARROW_PARTS - 1
        bne @page
        jsr Last                ; the end: gfFirst = found - rows, at least 0
        jmp @keep
@top:   lda #0
        sta gfFirst
        sta gfFirst+1
        beq @keep
@up:    jsr Up
        jmp @keep
@down:  jsr Down
        jmp @keep
@page:  lda gfRows              ; a page: as many rows as are shown
@row:   pha
        lda gfHold
        cmp #1
        bne @pd
        jsr Up
        jmp @next
@pd:    jsr Down
@next:  pla
        sec
        sbc #1
        bne @row
@keep:  lda gfSel+1             ; the selection into the window (module
                                ; 162's Show relies on it: it inverts the
                                ; old selected row back, unchecked)
        cmp gfFirst+1
        bne @lo
        lda gfSel
        cmp gfFirst
@lo:    bcs @hi
        lda gfFirst
        sta gfSel
        lda gfFirst+1
        sta gfSel+1
@hi:    clc                     ; gfN = gfFirst + rows - 1
        lda gfRows
        adc #$FF
        clc
        adc gfFirst
        sta gfN
        lda gfFirst+1
        adc #0
        sta gfN+1
        cmp gfSel+1
        bne @hc
        lda gfN
        cmp gfSel
@hc:    bcs @draw
        lda gfN
        sta gfSel
        lda gfN+1
        sta gfSel+1
@draw:  jsr GfCopy
        jmp GfDraw

; Up: gfFirst one row back, not below 0.
Up:     lda gfFirst
        ora gfFirst+1
        beq @end
        lda gfFirst
        bne @dec
        dec gfFirst+1
@dec:   dec gfFirst
@end:   rts

; Down: gfFirst one row on, not past the row that shows the end (Last).
Down:   jsr Last
        lda gfFirst+1
        cmp gfN+1
        bne @cmp
        lda gfFirst
        cmp gfN
@cmp:   bcs @end
        inc gfFirst
        bne @end
        inc gfFirst+1
@end:   rts

; Last: gfN = gfFound - gfRows (the first row that shows the end), at
; least 0; also into gfFirst when called for the end (Step's caller sets
; it from gfN).
Last:   sec
        lda gfFound
        sbc gfRows
        sta gfN
        lda gfFound+1
        sbc #0
        sta gfN+1
        bcs @ok
        lda #0
        sta gfN
        sta gfN+1
@ok:    lda gfHold
        cmp #ARROW_PARTS - 1
        bne @end
        lda gfN
        sta gfFirst
        lda gfN+1
        sta gfFirst+1
@end:   rts


.endscope

; WheelCheck (MainLoop): the wheel clicked? Then OvWheel; on to TaskCheck.
        .segment "IOCODE"
        .export WheelCheck
        .import TaskCheck, guMouse2, QueueKey
WHEEL_BITS      = $0C           ; guMouse2: bit 2 a click up, bit 3 down
WheelCheck:
        lda guMouse2
        and #WHEEL_BITS
        beq :+
        jsr @wheel
:       jmp TaskCheck
@wheel: jsr OvlCall
        .byte 162, 3

; --- Module 162: the list's keys and the wheel (OvGfKeys, OvWheel) --------------------------------

        .segment "OVL162"
.scope M162

TYPE_MAX        = 3             ; letters typed that count together
TYPE_FRAMES     = 50            ; within a second (frames: turbo-proof)

        jmp OvGfKeys            ; entry 0 (GfKeys)

; OvWheel (entry 3, WheelCheck): the wheel's click taken (guMouse2, set by the
; mouse driver), and with a file list on the screen that has arrows, one row up
; or down; else for a screen of GeoUltra's that asks for it (WHEEL_MARK before
; its keyVector routine) as a key code, else module 123 (geoWrite). Clicks that came while the last one was drawn count as one.
; Destroys A, X, Y, r0-r15 (from MainLoop).
OvWheel:
        php
        sei
        lda guMouse2
        tax
        and #$FF - WHEEL_BITS
        sta guMouse2
        plp
        txa
        and #WHEEL_BITS | WHEEL_OFF
        cmp #WHEEL_BITS
        bcs @end                ; (both, or switched off: nothing)
        lsr a
        lsr a                   ; 1 up, 2 down
        tax
        lda otherPressVec
        cmp #<GfPress
        bne @keys
        lda otherPressVec+1
        cmp #>GfPress
        bne @keys
        lda gfArrows
        beq @end
        inx                     ; (the arrows' parts 2 and 3)
        txa
        jsr OvlCall
        .byte 161, 3
@keys:  lda menuNumber          ; (not under an open menu)
        bne @end
        sec                     ; a key routine that knows the wheel?
        lda keyVector
        sbc #2
        sta r0L
        lda keyVector+1
        beq @end                ; (none set)
        sbc #0
        sta r0H
        ldy #1
@mark:  lda (r0),y
        cmp mark,y
        bne @old
        dey
        bpl @mark
        txa                     ; its own key code into the queue
        clc
        adc #KEY_WHEEL_UP - 1
        php
        sei
        jsr QueueKey
        plp
@end:   rts
@old:   jsr OvlCall             ; (an old program: X = 1 up, 2 down)
        .byte 123, 6
mark:   .byte WHEEL_MARK

; OvGfKeys (DbKey's first call, the keyVector of a dialog with OK or a
; file list): with a file list on the screen, keyData taken:
; RETURN on a folder row enters it, DEL goes up a folder (".." row 0),
; cursor up and down move the selection a row, a letter or digit selects
; the first name that starts with the letters typed so far (up to three,
; each within a second of the one before; case ignored; a folder by its
; name after the "/"). The window follows the selection. C set when the
; key was taken (RETURN: when it entered a folder), else C clear.
OvGfKeys:
        lda otherPressVec       ; only with a file list on the screen
        cmp #<GfPress
        bne @no
        lda otherPressVec+1
        cmp #>GfPress
        bne @no
        jsr Fresh
        lda keyData
        cmp #CR
        beq @open
        cmp #KEY_DELETE
        beq @up
        cmp #KEY_UP
        beq Prev
        cmp #KEY_DOWN
        beq Next
        cmp #'0'
        bcc @no
        cmp #'z' + 1
        bcs @no
        jmp Typed
@up:    lda gfUp                ; DEL: ".." is row 0
        beq @no
        lda #0
        sta gfSel
        sta gfSel+1
@open:  jsr GfOpen              ; (C set when a folder was entered)
        rts
@no:    clc
        rts

; Prev, Next: the selection a row back or on, within the list.
Prev:   lda gfSel
        ora gfSel+1
        bne :+
        sec                     ; (at the top: taken, nothing moves)
        rts
:       ldx gfSel               ; X/Y = gfSel - 1
        ldy gfSel+1
        txa
        bne :+
        dey
:       dex
        jmp Show
Next:   clc                     ; gfSel + 1 < gfFound
        lda gfSel
        adc #1
        tax
        lda gfSel+1
        adc #0
        cmp gfFound+1
        bne :+
        cpx gfFound
:       bcs Done
        tay
        ; (on into Show)

; Show (X/Y: the new selection, low/high): the old selected row inverted
; back, then the window moved so that the new one shows (gfFirst = the
; selection when above it, selection - rows + 1 when below), the name to
; the caller's buffer (and the info line). The window unmoved: only the
; new row inverted (no rows drawn again: quicker at 1 MHz, the user's
; hand test of 2026-12-18); moved: the rows drawn. The selection is
; always in view (the arrows keep it there), so the old row is on the
; screen. C set.
Show:   tya
        pha
        txa
        pha
        jsr GfInvert            ; (the old row back)
        pla
        sta gfSel
        pla
        sta gfSel+1
        cmp gfFirst+1           ; above the window: it starts there
        bne :+
        lda gfSel
        cmp gfFirst
:       bcs @below
        lda gfSel
        sta gfFirst
        lda gfSel+1
        sta gfFirst+1
        jmp @draw
@below: clc                     ; gfN = gfFirst + rows (the first row under)
        lda gfFirst
        adc gfRows
        sta gfN
        lda gfFirst+1
        adc #0
        sta gfN+1
        lda gfSel+1
        cmp gfN+1
        bne :+
        lda gfSel
        cmp gfN
:       bcc Same
        sec                     ; gfFirst = gfSel - rows + 1
        lda gfSel
        sbc gfRows
        tax
        lda gfSel+1
        sbc #0
        tay
        inx
        bne :+
        iny
:       stx gfFirst
        sty gfFirst+1
@draw:  jsr GfCopy
        jsr GfDraw
Done:   sec
        rts
Same:   jsr GfInvert            ; (the new row)
        jsr GfCopy
        sec
        rts

; Typed: A (a letter or digit) added to the letters typed (a new start
; after a second or after TYPE_MAX), then the first name in the list's
; order that starts with them selected; none: nothing changes. C set.
Typed:  jsr Upper
        tax
        lda frameCount          ; a second since the last letter: anew
        sec
        sbc gfTypeT
        cmp #TYPE_FRAMES
        bcs @new
        ldy gfTypeN
        cpy #TYPE_MAX
        bcc @add
@new:   ldy #0
@add:   txa
        sta gfTyped,y
        iny
        sty gfTypeN
        lda frameCount
        sta gfTypeT
        lda #0                  ; gfN: the place looked at, from 0
        sta gfN
        sta gfN+1
@look:  lda gfN+1               ; past the end: not found
        cmp gfFound+1
        bne :+
        lda gfN
        cmp gfFound
:       bcs Done
        lda gfN
        ldx gfN+1
        jsr GfFetch
        ldx #0                  ; X: the name's first letter in gfEnt
        lda gfEnt + E_KIND
        cmp #K_UP
        beq @next
        cmp #K_DIR
        bne :+
        inx                     ; (after a folder's "/")
:       ldy #0
@cmp:   lda gfEnt,x
        jsr Upper
        cmp gfTyped,y
        bne @next
        inx
        iny
        cpy gfTypeN
        bcc @cmp
        ldx gfN                 ; found
        ldy gfN+1
        jmp Show
@next:  inc gfN
        bne @look
        inc gfN+1
        bne @look               ; (always)

; Upper: A in upper case when it is a lower case letter (else as it is).
Upper:  cmp #'a'
        bcc :+
        cmp #'z' + 1
        bcs :+
        and #$DF
:       rts

.endscope
