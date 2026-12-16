; Programs' file boxes (DBGETFILES), the list in the REU (issue #62;
; docs/design/FILEBOX.md, the user's decisions of 2026-12-16): overlay
; modules 152-155. The box's frame, rows and selection rules stay as
; GEOS 2.0's (dialog.s's notes; mist64/geos dlgbox1h/1j read as behaviour
; reference only), but the names no longer stop at 15: the current
; folder is read into REU bank 17 (32 bytes an entry, up to GF_CAP), the
; rows show a window of it, and the 15 names from the first row on are
; copied to fileTrScTab after every move, where GEOS 2.0 kept the list.
; Folders (native drives, 1581 partitions) come first: ".." and "/name"
; rows. For DESK_ACC, FONT and APPLICATION the kernal's FindFTypes is
; still used (15 names), as it adds the parent folders' and drive E's
; (rootmerge.s, sysdrive.s). The arrows: four parts (top, up, down, the
; end), up and down repeat while the button is held. A generation byte
; in bank 17 tells a box that another task's box read meanwhile. Own
; code; Wheels' file box (mist64/geos dlgbox1h/1j, the names in
; expansion RAM, four arrow parts) read as behaviour reference only.
;
; Rules (overlay.s): no vector points into a module (the resident stubs
; in dialog.s are the vectors); everything kept between calls is
; resident (dialog.s, IODATA: gfFound ... gfEnt).

        .include "geos.inc"
        .include "kcalls.inc"

        .import SysRAMOp, OvlCall, IsMseInRegion, InvertRectangle
        .import PutString, PutDecimal, SetPattern, Rectangle, FrameRectangle
        .import HorizontalLine, CopyString, CmpString, FindFTypes, ClassMatch
        .import folderT, folderS, frameCount, KGlass, IconAt
        .import gfLeft, gfTop, gfName, dbIndex, gfDrvOn, gfDrvPick
        .import gfFound, gfFirst, gfSel, gfDirs, gfUp, gfType, gfCls
        .import gfRows, gfGen, gfEnt, gfN, gfRow, gfHold
        .import GfRead, GfDraw, GfInvert, GfCopy, GfFindSel, GfLetters
        .import GfLetterPress, GfPress, GfArrow, GfKeys, DlgRect, arrowPic
        .import GfFetch, GfStash, GfBoxRect, GfRowRect, GenRegs, Fresh
        .import GfCount, NewGen, GfInsert, gfKey, gfLo, gfHi, gfC, gfSmall
        .import boxSortOff

        .include "filebox.inc"

OFF_FNAME       = 3             ; the name in a directory entry
OFF_DATE        = 23            ; year, month, day, hour, minute
ARROW_CARD      = 9             ; the arrows' card from the box's left card
ARROW_PART      = 12            ; a part's width in pixels

; --- Module 152: the box set up (DbGetFiles) ------------------------------

        .segment "OVL152"

        jmp OvGetFiles          ; entry 0
        jmp OvGfOpen            ; entry 3 (also from GfKeys)
        jmp OvGfKeys            ; entry 6

; OvGetFiles (DbGetFiles; DBGETFILES: .byte x, y; r7L = GEOS file type,
; r10 = permanent name prefix (0: any), r5 = the name buffer, a name in it
; starts selected): the frame, the drive letters (module 87), the list
; read, the arrows, the vectors, the selection and the rows.
OvGetFiles:
        lda #0
        jsr DlgRect
        ldy dbIndex
        clc
        lda (DBoxDesc),y
        adc r3L
        sta gfLeft
        lda #0
        adc r3H
        sta gfLeft+1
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
        lda r7L
        sta gfType
        lda r10L
        sta gfCls
        lda r10H
        sta gfCls+1
        lda #GF_ROWS
        sta gfRows
        jsr GfBoxRect
        lda #$FF
        jsr FrameRectangle
        sec                     ; the line above the arrows
        lda r2H
        sbc #16
        sta r11L
        lda #$FF
        jsr HorizontalLine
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
        lda r3H
        lsr
        lda r3L
        ror
        lsr
        lsr
        clc
        adc #ARROW_CARD
        sta r8L
        sec
        lda r2H
        sbc #14
        sta r8H
        lda #<arrowPic
        sta r5L
        lda #>arrowPic
        sta r5H
        lda #ARROW_PART * 4 / 8
        sta r6L
        lda #12
        sta r6H
        lda #<GfArrow
        sta r7L
        lda #>GfArrow
        sta r7H
        jsr IconAt
@press: lda #<GfPress
        sta otherPressVec
        lda #>GfPress
        sta otherPressVec+1
        lda gfDirs              ; folders listed and no key routine of the
        ora gfDirs+1            ; dialog's own: RETURN and DEL for them
        beq @sel
        lda keyVector
        ora keyVector+1
        bne @sel
        lda #<GfKeys
        sta keyVector
        lda #>GfKeys
        sta keyVector+1
@sel:   jsr GfFindSel
        jsr GfCopy
        jmp GfDraw

; OvGfKeys (keyVector of a file list without a key routine of its own):
; RETURN on a folder row enters it, DEL goes up a folder.
OvGfKeys:
        lda otherPressVec       ; only with a file list on the screen
        cmp #<GfPress
        bne @end
        lda otherPressVec+1
        cmp #>GfPress
        bne @end
        jsr Fresh
        lda keyData
        cmp #CR
        beq OvGfOpen
        cmp #KEY_DELETE
        bne @end
        lda gfUp                ; DEL: ".." is row 0
        beq @end
        lda #0
        sta gfSel
        sta gfSel+1
        beq OvGfOpen            ; (always)
@end:   rts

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
        bne @not
        lda gfSel
        cmp gfDirs
        bcc @row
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
@files: lda gfType              ; the kinds FindFTypes adds to: its list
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

; Merged: DESK_ACC, APPLICATION, FONT: FindFTypes' 15 names (with the
; parent folders' and drive E's) after the folders.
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
        jsr FindFTypes
        lda #0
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
        jmp OvGfArrow           ; entry 3

; OvGfPress (otherPressVec, through GfPress): a press on a row selects its
; file; a second press on the same row in time is OPEN (a folder entered,
; a file opened; as GEOS 2.0's box). A = 0 (Z set), OPEN, or a drive
; letter's answer ($88-$8B, N set): GfPress ends the dialog with it.
OvGfPress:
        lda mouseData
        bpl @down
        jmp @end
@down:  jsr Fresh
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
@strip: jsr GfLetterPress       ; (below the rows: a drive letter? Its
        lda gfDrvPick           ; answer, MegaPatch's $88-$8B, or 0)
        rts
@end:   lda #0
        rts

; OvGfArrow (the arrows icon): the part under the pointer: the top, a row
; up, a row down, the end; up and down again while the button is held
; (after 20 frames, then every 3: frames, so turbo does not change it).
; The selection stays in view.
OvGfArrow:
        jsr Fresh
        jsr GfBoxRect           ; the icon's left: (left / 8 + ARROW_CARD) * 8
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
        sec                     ; the pointer's x in the icon
        lda mouseXPos
        sbc r0L
        ldx #$FF
@part:  inx
        sec
        sbc #ARROW_PART
        bcs @part
        cpx #4
        bcc @ok
        ldx #3
@ok:    stx gfHold
        jsr Step
        lda gfHold              ; top and end: once
        beq @end
        cmp #3
        beq @end
        lda frameCount
        clc
        adc #20
        sta gfRow               ; (the next step's frame)
@wait:  lda mouseData           ; released: done
        bmi @end
        lda frameCount
        cmp gfRow
        bne @wait
        jsr Step
        lda frameCount
        clc
        adc #3
        sta gfRow
        jmp @wait
@end:   rts

; Step: the move of part gfHold (0 top, 1 up, 2 down, 3 end), the rows
; drawn again when the window moved.
Step:   lda gfHold
        beq @top
        cmp #1
        beq @up
        cmp #2
        beq @down
        jsr Last                ; the end: gfFirst = found - rows, at least 0
        jmp @keep
@top:   lda #0
        sta gfFirst
        sta gfFirst+1
        beq @keep
@up:    lda gfFirst
        ora gfFirst+1
        beq @keep
        lda gfFirst
        bne @dec
        dec gfFirst+1
@dec:   dec gfFirst
        jmp @keep
@down:  jsr Last                ; gfN = the last first row possible
        lda gfFirst+1
        cmp gfN+1
        bne @cmp
        lda gfFirst
        cmp gfN
@cmp:   bcs @keep
        inc gfFirst
        bne @keep
        inc gfFirst+1
@keep:  lda gfSel+1             ; the selection into the window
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
        cmp #3
        bne @end
        lda gfN
        sta gfFirst
        lda gfN+1
        sta gfFirst+1
@end:   rts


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
        bit boxSortOff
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

        jmp BoxKeys             ; entry 0 (module 121's Keys)

; BoxKeys: SETTINGS.INI's file box keys (the text in TEXT, as module 121
; reads its own: InText, letters in any case): "boxsort=off" ([system]):
; boxSortOff = $80, the lists in read order; else sorted.
BoxKeys:
        lda #0
        sta boxSortOff
        ldx #<sortKey
        ldy #>sortKey
        jsr InText
        bcc @end
        lda #$80
        sta boxSortOff
@end:   rts

InText:                         ; (module 121, mount.s: C set when the key
        jsr OvlCall             ; at X/Y is in the INI text)
        .byte 121, 6

sortKey:        .byte "BOXSORT=OFF", 0
