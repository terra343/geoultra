; GeoUltra Desktop: Info and validate disk (overlay 10, ovl.s; moved out
; of overlay 7, ctxmenu.s, on 2026-12-17 when the context menu got its
; submenus: the user's choice, the icon cache gave the 4 KB). Info shows
; an entry's name, kind, size, date and GEOS class in a dialog (FE_STAT,
; so an Ultimate file's real size too); a GEOS file the full box (#60).
; Validate checks a disk (Super Validate 64/128's checks and reports, by
; Paul B. Murdaugh, with his permission). Own code.

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import Dialog, FileEngine, entryInfo, entryName
        .import EntryR0, MenuCells, ShadowCells, BusyPause, BusyResume
        .import px0, px1, py0, py1
        .import cur, count, Fetch, IsDotDot, path, hasUp
        .import Busy, Idle, Refresh
        .import Phrase0, TextAt, LetterAt, drivePath, num1, num2, stBuf      ; (list.s)
        .import DateText, DateCh, DateNum, DateNum2, DateEnd, TimeText, dDay, dMon, dYear, dateBuf ; (dates.s)
        .import diskGiven       ; (side.s)
        .import MountInfo, mountPath    ; (mount.s)
        .export Ov_Info, Ov_Validate, Ov_DriveInfo
.if COLS80
        .import KindIcon, icon, Paint, Blank, pcol, cDesk, topY, bottom, titleEnd, Frame, boldOn, TextWidth
        .import TitleName, EntryBack
        .export Ov_Panel
.endif
Ov_Info = Info

LINE_LEN        = 40            ; an Info line, at most
FIELD_LEN       = 20            ; a name in the file header, at most
FULL_T          = 24
FULL_B          = 175
FULL_L          = 32
FULL_R          = 287
COM_TOP         = 90
COM_DY          = 11
COM_LINES       = 3
COM_W           = FULL_R - FULL_L - 24 ; a comment line's pixels
HDR_ICON        = 4             ; the header: its icon (a $BF packet),
HDR_AUTHOR      = $61           ; an application's author, a document's
HDR_PARENT      = $75           ; program (20 bytes each)
VR_WHAT         = 0             ; FE_VALIDATE's report (engine.inc)
VR_WHY          = 1
VR_T            = 2
VR_PT           = 4
VR_REC          = 6
VR_PAGE         = 7
VR_NAME         = 8
VR_FILES        = 25
VR_BLOCKS       = 27
VR_FREED        = 29
VR_ALLOC        = 31
VR_LEN          = 33
VE_OPEN         = 1
VE_BORDER       = 2             ; the parts, in the order of their texts (to 8)
VE_RECORD       = 6
NAME_SHOWN      = 26            ; Info's name: its first characters (bold,
                                ; within the dialog's 176 pixels)
O_CLASS         = $4D           ; a file header's class (permanent name)
APPL_DATA       = 7             ; GEOS file types
FONT_FILE       = 8
line1           = infoLine1     ; the dialog's lines, in APP_SPARE (desktop.inc;
line2           = infoLine2     ; the segment SPARE, desktop.cfg; line6 is the
line3           = infoLine3     ; overlay's); their labels named apart from
line4           = infoLine4     ; other files' line1-4 for the tests
line5           = infoLine5

        .segment "OV10"

; --- Info ----------------------------------------------------------------

; Info (the context menu, the toolbar's info button): the entry under
; the cursor in a dialog: its name, kind, size, date and GEOS class
; (FE_STAT: the size an Ultimate listing leaves out too). A GEOS file:
; the full box (#60) with its icon, author or program and comment, from
; the header FE_STAT left in fileHeader. Nothing for ".." or an empty
; folder.
Info:   jsr Gather
        bcs @end
        lda info + FI_KIND
        cmp #K_GEOS
        bne :+
        lda vErr                ; (FE_STAT failed: fileHeader is another
        beq Full                ; file's, the small box)
:       lda #<infoDlg
        sta r0L
        lda #>infoDlg
        sta r0H
        jmp Dialog
@end:   rts

; Gather: the entry under the cursor: info, vErr (0: info and, for a GEOS
; file, fileHeader are FE_STAT's), line1-line5; C set for "..", in an
; empty folder: nothing.
Gather: lda count
        ora count+1
        beq @none
        lda cur
        ldx cur+1
        jsr Fetch
        jsr IsDotDot
        bne :+
@none:  sec
        rts
:       jsr NameLine
        jsr EntryR0             ; (a "/" in the name: #26)
        jsr Stat
        clc
        rts

; NameLine: line1 = entryName in bold (cut to fit). Destroys A, X.
NameLine:
        ldx #0
        lda #BOLDON
        sta line1
@name:  lda entryName,x
        beq @named
        sta line1 + 1,x
        inx
        cpx #NAME_SHOWN
        bcc @name
@named: lda #PLAINTEXT
        sta line1 + 1,x
        lda #0
        sta line1 + 2,x
        rts

; Stat: info, vErr, fileHeader (FE_STAT) and line2-line5 of the path at r0.
Stat:   lda #<info
        sta r1L
        lda #>info
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        sta vErr                ; (Validate's: free here; Full needs 0)
        beq :+
        ldx #INFO_LEN - 1       ; (it failed: what the listing said)
@copy:  lda entryInfo,x
        sta info,x
        dex
        bpl @copy
:       jsr KindLine
        jsr SizeLine
        jsr DateLine
        jmp ClassLine

; Full: a GEOS file's full Info box (#60): the lines above, line6 its
; author (an application's, header $61) or its program (a document's,
; $75), the comment wrapped (Wrap); the box larger than DEF_DB_POS, its
; colour cells as theme.s Dialog sets them for that one.
Full:   jsr ByLine
.if COLS80
        lda #COM_W
        sta comW
        lda #COM_LINES
        sta comN
.endif
        jsr Wrap
        lda #FULL_L / 8
        sta px0
        lda #(FULL_R + 8) / 8
        sta px1
        lda #FULL_T / 8
        sta py0
        lda #(FULL_B + 8) / 8
        sta py1
        jsr MenuCells
        jsr BusyPause
        lda #<fullDlg
        sta r0L
        lda #>fullDlg
        sta r0H
        jsr DoDlgBox
        jsr BusyResume
        lda #FULL_L / 8
        sta px0
        lda #(FULL_R + 8) / 8
        sta px1
        lda #FULL_T / 8
        sta py0
        lda #(FULL_B + 8) / 8
        sta py1
        jmp ShadowCells

; ByLine: line6 = "Author: " and header $61 (an application's author),
; for a document (APPL_DATA) "Program: " and $75 (the program that made
; it); empty when the field is.
ByLine: lda #0
        sta line6
        lda info + FI_GTYPE     ; (a font: its sizes are there)
        cmp #FONT_FILE
        beq FieldEnd
        ldx #HDR_AUTHOR
        ldy #T_INFO_AUTHOR
        lda info + FI_GTYPE
        cmp #APPL_DATA
        bne :+
        ldx #HDR_PARENT
        ldy #T_INFO_PROGRAM
:       lda fileHeader,x        ; (empty: no line)
        cmp #' ' + 1
        bcc FieldEnd
        lda #5
; FieldLine: line A = text Y with the header's field at X as its %3 (at
; most FIELD_LEN characters; a control character or 0 ends it).
FieldLine:
        pha
        tya
        pha
        ldy #0
@ch:    lda fileHeader,x
        cmp #' '
        bcc @zero
        sta field,y
        inx
        iny
        cpy #FIELD_LEN
        bcc @ch
@zero:  lda #0
        sta field,y
        lda #<field
        ldx #>field
        jsr TextAt
        pla
        tay
        pla
        tax
        tya
        jmp ToLine
FieldEnd:
        rts

; DriveInfo (the sidebar's menu; A = the drive's letter): the drive, its
; image's path over up to three lines (PATH_COLS each: FE_MOUNTINFO's 63
; characters fit) and its free space, in Info's dialog.
PATH_COLS       = 28
        .assert 3 * PATH_COLS >= 63, error, "DriveInfo: the path in three lines"
Ov_DriveInfo:
        sta dLetter
        jsr Clear5
        lda dLetter
        jsr LetterAt            ; line 1: "Drive A"
        lda #T_DRV_INFO
        ldx #0
        jsr ToLine
        lda dLetter
        sec
        sbc #'a'
        jsr MountInfo           ; (sets drivePath and r0 = it)
        txa
        bne @end
        ldy #0                  ; the path: lines 2-4
        ldx #1
@line:  lda LineLo,x
        sta r1L
        lda LineHi,x
        sta r1H
        stx vI
        ldx #0
@ch:    lda mountPath,y
        beq @free
        sty dAt
        pha
        txa
        tay
        pla
        sta (r1),y
        iny
        lda #0
        sta (r1),y
        ldy dAt
        iny
        inx
        cpx #PATH_COLS
        bcc @ch
        ldx vI
        inx
        cpx #4
        bcc @line
@free:  lda #<drivePath
        sta r0L
        lda #>drivePath
        sta r0H
        lda #FE_DF              ; r1, r2 = its blocks free, in all
        jsr FileEngine
        txa
        bne @show
        ldx #1
@num:   lda r1L,x
        sta num1,x
        lda r2L,x
        sta num2,x
        dex
        bpl @num
        ldx #2                  ; 256 bytes each: KB = / 4
@kb:    lsr num1+1
        ror num1
        lsr num2+1
        ror num2
        dex
        bne @kb
        lda #T_DRV_FREE
        ldx #4
        jsr ToLine
@show:  jmp Show
@end:   rts

; ToLine: text A (T_*), its numbers and its name filled in (list.s
; Phrase: num1, num2, TextAt), to line X (0-5: line1 to line6), cut at
; the line's length. Destroys A, X, Y, r0, r2L, stBuf.
ToLine: stx vI
        jsr Phrase0
        ldx vI
        lda LineLo,x
        sta r0L
        lda LineHi,x
        sta r0H
        ldy #0
@ch:    lda stBuf,y
        sta (r0),y
        beq @end
        iny
        tya
        cmp LineMax,x
        bcc @ch
        lda #0
        sta (r0),y
@end:   rts

; Plural: C clear when num1 is 1, else set (the text for more is the
; one after the text for one). Destroys A.
Plural: lda num1+1
        bne @more
        lda num1
        cmp #1
        bne @more
        clc
        rts
@more:  sec
        rts

; Wrap: the comment (header $A0-$FF, its last byte made 0) in COM_LINES
; lines of COM_W pixels at most, broken at a space, after a hyphen or, in a
; long word, before the letter that does not fit: the break becomes 0 in
; fileHeader itself (FE_STAT's copy, not written back), in the space's
; place or put in (the rest one on; a comment of 95 letters loses its
; last), each line's start goes into fullDlg. Control characters become
; spaces.
Wrap:   ldx #COM_LINES - 1      ; no lines yet
@none:  stx wl
        lda #<Nothing
        ldy #>Nothing
        jsr Store
        ldx wl
        dex
        bpl @none
        lda #0
        sta fileHeader + $FF
        sta wl
        ldx #O_GHINFO_TXT
@line:  lda fileHeader,x
        beq @end
        stx ls
        lda #0
        sta ww
        lda #$FF                ; (no space yet; $FF holds the end)
        sta sp
@ch:    lda fileHeader,x
        beq @last
        cmp #' '
        bcs :+
        lda #' '
        sta fileHeader,x
:       cmp #' '
        bne :+
        stx sp
:       stx tmpX
        jsr GetCharWidth
        ldx tmpX
        clc
        adc ww
        bcs @break
.if COLS80
        cmp comW
.else
        cmp #COM_W
.endif
        bcs @break
        sta ww
        lda fileHeader,x
        cmp #'-'                ; (it fits: a line may end with it)
        bne :+
        stx sp
:       inx
        bne @ch
@last:  jsr StoreLs
@end:   rts
@break: ldy sp                  ; at the line's last space or hyphen, else here
        iny
        beq @put
        ldx sp
        lda fileHeader,x
        cmp #' '
        beq @cut
        inx                     ; (after the hyphen)
@put:   stx tmpX                ; (below $FF, where the 0 is: @last then)
        ldy #$FF
@move:  lda fileHeader - 1,y
        sta fileHeader,y
        dey
        cpy tmpX
        bne @move
        lda #0
        sta fileHeader + $FF
@cut:   lda #0
        sta fileHeader,x
        jsr StoreLs
        inx
        inc wl
        lda wl
.if COLS80
        cmp comN
.else
        cmp #COM_LINES
.endif
        bcs @end
        jmp @line

; StoreLs: line wl starts at fileHeader + ls. Store: at A/Y. Keeps X.
StoreLs:
.if COLS80
        stx tmpX
        ldx wl
        lda ls
        sta comAt,x             ; (the panel's)
        ldx tmpX
.endif
        lda ls
        ldy #>fileHeader
Store:  stx tmpX                ; (X kept: through tmpX)
        ldx wl
.if COLS80
        cpx #COM_LINES
        bcs @end
.endif
        pha
        lda ComOff,x
        tax
        pla
        sta fullDlg,x
        tya
        sta fullDlg + 1,x
@end:   ldx tmpX
        rts

; InfoArt (fullDlg's DB_USR_ROUT): the file's icon at the box's top left
; (when the header has one: a $BF packet, as iconview.s checks) and the
; comment's frame.
InfoArt:
        lda fileHeader + HDR_ICON
        cmp #$BF
        bne @frame
        lda #<(fileHeader + HDR_ICON)
        sta r0L
        lda #>(fileHeader + HDR_ICON)
        sta r0H
        lda #(FULL_L + 8) / 8
        sta r1L
        lda #FULL_T + 6
        sta r1H
        lda #3
        sta r2L
        lda #21
        sta r2H
        jsr BitmapUp
@frame: lda #FULL_T + COM_TOP
        sta r2L
        lda #FULL_T + COM_TOP + COM_LINES * COM_DY + 4
        sta r2H
        lda #<(FULL_L + 6)
        sta r3L
        lda #>(FULL_L + 6)
        sta r3H
        lda #<(FULL_R - 6)
        sta r4L
        lda #>(FULL_R - 6)
        sta r4H
        lda #$FF
        jmp FrameRectangle

.if COLS80
; Panel (wide.s PanelTick): the information panel right of the list: the
; entry under the cursor: its name, icon, kind, size, date, author or
; program, class and comment, from the same lines as Info's.
PANEL_X         = PANEL_LEFT + 3 ; units: the labels, the texts after them
PANEL_TX        = PANEL_LEFT + 30
PANEL_R         = SCREEN_RIGHT - 1
PANEL_MID       = (PANEL_LEFT + SCREEN_RIGHT + 1) / 2
PANEL_DY        = 10
PANEL_COM_W     = (PANEL_R - PANEL_X) * 2 ; pixels

; On ".." and in an empty folder: the folder shown (the user, 2026-12-27:
; an empty panel looks like a fault).
Ov_Panel:
        jsr DrawPanel
        lda count               ; (entryName, entryInfo: the cursor's again)
        ora count+1
        beq :+
        lda cur
        ldx cur+1
        jmp Fetch
:       rts

; GatherHere (the panel, on ".." or in an empty folder): the same of the
; folder shown: its name in entryName, its kind also in entryInfo (for
; KindIcon), line3 how many entries it has. The caller fetches the entry
; under the cursor again.
GatherHere:
        jsr TitleName           ; r0
        ldy #0
@copy:  lda (r0),y
        sta entryName,y
        beq @named
        iny
        cpy #NAME_LEN
        bcc @copy
        lda #0
        sta entryName,y
@named: jsr EntryBack
        jsr NameLine
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        jsr Stat
        lda info + FI_KIND
        sta entryInfo + FI_KIND
        lda count               ; (".." not counted; list.s Status)
        ldx count+1
        ldy hasUp
        beq :+
        sec
        sbc #1
        bcs :+
        dex
        bpl :+
        lda #0                  ; (empty)
        tax
:       sta num1
        stx num1+1
        ldy #T_STAT_ENTRY
        jsr Plural
        tya
        adc #0
        ldx #2
        jmp ToLine

DrawPanel:
        lda #PANEL_LEFT / 8
        sta px0
        lda #39
        sta px1
        lda topY
        jsr Eighth
        sta py0
        lda bottom
        jsr Eighth
        sta py1
        lda cDesk
        sta pcol
        jsr Paint
        jsr Blank
        lda topY
        sta r3L
        lda bottom
        sta r3H
        lda #PANEL_LEFT
        sta r4L
        lda #0
        sta r4H
        lda #$FF
        jsr VerticalLine
        jsr Gather
        bcc :+
        jsr GatherHere
:       lda #0
        sta line6
        ldx #PANEL_COMS - 1
@none:  sta comAt,x
        dex
        bpl @none
        lda info + FI_KIND
        cmp #K_GEOS
        bne @kind
        lda vErr
        bne @kind
        jsr ByLine
        lda #PANEL_COM_W
        sta comW
        lda #PANEL_COMS
        sta comN
        jsr Wrap
        lda #<(fileHeader + HDR_ICON)
        ldx #>(fileHeader + HDR_ICON)
        ldy fileHeader + HDR_ICON
        cpy #$BF
        beq @icon
@kind:  jsr KindIcon
        lda #<icon
        ldx #>icon
@icon:  sta r0L
        stx r0H
        lda #PANEL_MID / 8 - 1
        sta r1L
        lda topY
        clc
        adc #13
        sta r1H
        adc #21 + 14
        sta pY
        lda #3
        sta r2L
        lda #21
        sta r2H
        jsr BitmapUp
        jsr PanelName
        ldx #0
@line:  stx pI
        ldy PanelLines,x
        jsr PanelLine
        ldx pI
        inx
        cpx #PANEL_N
        bcc @line
        lda comAt               ; the comment under a line
        beq @end
        lda pY
        sec
        sbc #4
        sta r11L
        lda #<PANEL_X
        sta r3L
        lda #>PANEL_X
        sta r3H
        lda #<PANEL_R
        sta r4L
        lda #>PANEL_R
        sta r4H
        lda #$FF
        jsr HorizontalLine
        lda pY
        clc
        adc #7
        sta pY
        ldx #0
@com:   stx pI
        lda comAt,x
        beq @end
        ldy #>fileHeader
        ldx #<PANEL_X
        jsr PanelText
        jsr PanelNext
        ldx pI
        inx
        cpx #PANEL_COMS
        bcc @com
@end:   jmp Frame               ; (list.s: the lines round the areas)

; PanelLine: line Y (LineLo) at pY, what is after its ": " at PANEL_TX, or
; right after a longer label (the German "Programm"); pY a line down.
; Nothing for an empty one.
PanelLine:
        lda LineLo,y
        sta pp
        lda LineHi,y
        sta pp+1
        sta r0H
        lda pp
        sta r0L
        ldy #0
        lda (r0),y
        beq PanelEnd
@find:  lda (r0),y
        beq @whole
        iny
        cmp #':'
        bne @find
        lda (r0),y              ; (its space)
        beq @whole
        lda #0
        sta (r0),y
        iny
        tya
        pha
        jsr @whole
        lda pY                  ; (@whole went on)
        sec
        sbc #PANEL_DY
        sta pY
        pla
        clc
        adc pp
        sta pp
        bcc :+
        inc pp+1
:       ldx #<PANEL_TX          ; (its high byte is 1)
        .assert >PANEL_TX = 1, error, "PanelLine: the label's end"
        lda r11H                ; where the label ended (units)
        beq @text
        lda r11L
        adc #2                  ; (C clear or 1 more: no matter)
        cmp #<PANEL_TX
        bcc @text
        tax
        bne @text               ; (always)
@whole: ldx #<PANEL_X
@text:  lda pp
        ldy pp+1
        jsr PanelText
PanelNext:
        lda pY
        clc
        adc #PANEL_DY
        sta pY
PanelEnd:
        rts

; PanelText: the text at A/Y at x X (+ the panel's page), baseline pY, cut
; at the panel's right.
PanelText:
        sta r0L
        sty r0H
        stx r11L
        lda pY
        sta r1H
PanelPut:
        lda #0
        cpx #PANEL_LEFT         ; (x from 256: a low byte below that)
        bcs :+
        lda #1
:       sta r11H
        lda #<PANEL_R
        sta rightMargin
        lda #>PANEL_R
        sta rightMargin+1
        jmp PutString

; PanelName: the name in bold in the middle of the title row's stripes.
PanelName:
        lda #<PANEL_R
        sta r4L
        lda #>PANEL_R
        sta r4H
        lda #0
        sta r3H
        lda #PANEL_X
        sta r3L
        ldx topY
@row:   stx r11L
        stx tmpX
        lda #$FF
        jsr HorizontalLine
        ldx tmpX
        inx
        inx
        cpx titleEnd
        bcc @row
        lda #<line1
        sta r0L
        lda #>line1
        sta r0H
        lda #1
        sta boldOn
        jsr TextWidth
        lda #0
        sta boldOn
        lda r2L                 ; (at most the panel's)
        cmp #PANEL_R - PANEL_X
        bcc :+
        lda #PANEL_R - PANEL_X
:       lsr a
        sta tmpX                ; half its width
        lda #<PANEL_MID         ; the gap: 3 more on both sides
        sec
        sbc tmpX
        sta pI
        lda #>PANEL_MID
        sbc #0
        sta pp
        lda pI
        sec
        sbc #3
        sta r3L
        lda pp
        sbc #0
        sta r3H
        lda #<(PANEL_MID + 3)
        clc
        adc tmpX
        sta r4L
        lda #>(PANEL_MID + 3)
        adc #0
        sta r4H
        lda topY
        sta r2L
        ldx titleEnd
        dex
        stx r2H
        lda #0
        jsr SetPattern
        jsr Rectangle
        lda #<line1
        sta r0L
        lda #>line1
        sta r0H
        ldx pI
        stx r11L
        lda topY
        clc
        adc #6
        sta r1H
        jmp PanelPut
Eighth: lsr a
        lsr a
        lsr a
        rts

PanelLines:     .byte 1, 2, 3, 5, 4 ; kind, size, date, author or program, class
PANEL_N         = * - PanelLines
PANEL_COMS      = 6             ; lines of the comment, at most

pY:     .res 1                  ; the baseline
pI:     .res 1
pp:     .res 2
comW:   .res 1                  ; Wrap: a line's pixels, the lines
comN:   .res 1
comAt:  .res PANEL_COMS         ; and each line's start in fileHeader (0: none)

.endif

; KindLine: line2 = the entry's kind (GEOS files: by their GEOS type),
; its number after T_KIND_ROOT: the kinds 0-6, the types 1-15.
KindLine:
        lda info + FI_KIND
        cmp #K_GEOS
        bne @kind
        lda info + FI_GTYPE
        beq @geos
        cmp #GTYPES_N
        bcs @geos
        adc #KINDS_N - 1        ; (C clear)
        bne @text
@geos:  lda #K_GEOS
@kind:  cmp #KINDS_N
        bcc @text
        lda #KINDS_N - 1
@text:  clc
        adc #T_KIND_ROOT
        ldx #1
        jmp ToLine

; SizeLine: line3 = the size: blocks on GEOS drives, bytes on the
; Ultimate (KB from 64 KB); empty for folders and drives.
SizeLine:
        lda #0
        sta line3
        lda info + FI_SIZE
        sta num1
        lda info + FI_SIZE + 1
        sta num1+1
        ldy #T_SIZE_BLOCK
        lda info + FI_KIND
        cmp #K_GEOS
        beq @one
        cmp #K_CBM
        beq @one
        cmp #K_UFILE
        bne @end
        ldy #T_SIZE_BYTE
        lda info + FI_SIZE + 2  ; from 64 KB: in KB (bytes / 1024)
        ora info + FI_SIZE + 3
        beq @one
        lda info + FI_SIZE + 1  ; bytes 1-3 >> 2
        sta num1
        lda info + FI_SIZE + 2
        sta num1+1
        lda info + FI_SIZE + 3
        ldx #2
@shift: lsr a
        ror num1+1
        ror num1
        dex
        bne @shift
        lda #T_SIZE_KB
        bne @text
@one:   jsr Plural              ; (more: the next text)
        tya
        adc #0
@text:  ldx #2
        jmp ToLine
@end:   rts

; DateLine: line4 = "Date: 12 Nov 1986  21:42" for GEOS files (as their
; directory entry has it; dates.s: in the format in use), else empty.
DateLine:
        lda #0
        sta line4
        lda info + FI_KIND
        cmp #K_GEOS
        bne @end
        lda info + FI_DATE + 1  ; (a month 1-12, else no date)
        beq @end
        cmp #13
        bcs @end
        sta dMon
        lda info + FI_DATE + 2
        sta dDay
        lda info + FI_DATE
        sta dYear
        ldy #0
        sec                     ; (the year in four digits)
        jsr DateText
        lda #' '
        jsr DateCh
        jsr DateCh
        lda info + FI_DATE + 3
        ldx info + FI_DATE + 4
        jsr TimeText
        jsr DateEnd
        lda #<dateBuf
        ldx #>dateBuf
        jsr TextAt
        lda #T_INFO_DATE
        ldx #3
        jmp ToLine
@end:   rts

; ClassLine: line5 = "Class: " and a GEOS file's permanent name (its
; header's class), else empty.
ClassLine:
        lda #0
        sta line5
        lda info + FI_KIND
        cmp #K_GEOS
        bne @end
        ldx #O_CLASS
        ldy #T_INFO_CLASS
        lda #4
        jmp FieldLine
@end:   rts

; --- Validate disk (issue #11) -------------------------------------------

; Ov_Validate (geos > GeoUltra > validate disk; the context menu): the
; disk of the drive under the cursor (an entry of "/"), else of the
; current folder's drive, checked by FE_VALIDATE (src/kernal/enginevalid.s)
; with the hourglass; the report in Info's dialog: all well, the files
; and blocks and what the BAM written anew freed and took; an error, the
; file, the part, what is wrong with which block and the block before it
; (Super Validate 64/128's reports, by Paul B. Murdaugh, with his
; permission). The list read again after a BAM was written (Refresh,
; resident; the last call, as overlay code may not return into it).
Ov_Validate:
        jsr GotoFirstMenu
        lda diskGiven           ; (side.s: the sidebar's menu names it)
        beq :+
        sta DISK_PATH + 1
        lda #'/'
        sta DISK_PATH
        lda #0
        sta DISK_PATH + 2
        lda #<DISK_PATH
        sta r0L
        lda #>DISK_PATH
        sta r0H
        bne :++                 ; (always)
:       jsr DiskPath
:
        lda #<vRep
        sta r1L
        lda #>vRep
        sta r1H
        jsr Busy
        lda #FE_VALIDATE
        jsr FileEngine
        jsr Idle                ; (keeps X: the error)
        stx vErr
        jsr Clear5
        lda vErr
        bne @fail
        lda vRep + VR_WHAT
        beq @ok
        jmp VBad
@fail:  jsr Title
        ldx #ERRS_N - 1         ; the error's words (the first: any other)
        lda vErr
:       cmp ErrOf,x
        beq :+
        dex
        bne :-
:       txa
        clc
        adc #T_VAL_EDISK
        ldx #1
        jsr ToLine
        jmp Show
@ok:    jsr Title
        ldx #VR_BLOCKS          ; "3 files, 107 blocks in use"
        jsr Num2
        ldy #T_VAL_1F_1B
        lda num2+1
        bne :+
        lda num2
        cmp #1
        beq :++
:       ldy #T_VAL_1F_NB
:       ldx #VR_FILES
        jsr Num1
        jsr Plural
        tya
        adc #0
        ldx #1
        jsr ToLine
        lda #T_VAL_ANEW
        ldx #2
        jsr ToLine
        ldx #VR_ALLOC           ; "1 block freed, 0 taken"
        jsr Num2
        ldx #VR_FREED
        jsr Num1
        jsr Plural
        lda #T_VAL_FREED_1
        adc #0
        ldx #3
        jsr ToLine
        jsr Show
        jmp Refresh

; VBad: an error's report (the disk left as it was).
VBad:   cmp #VE_OPEN
        bne :+
        jsr Title
        lda #T_VAL_OPEN
        ldx #1
        jsr ToLine
        jmp @left
:       jsr Title               ; line 1: the file's name in bold, else the title
        ldy #0
        lda vRep + VR_NAME
        beq @what
@name:  sta line1 + 1,y         ; (after the title's BOLDON)
        iny
        lda vRep + VR_NAME,y    ; (zero-ended, at most 16 characters)
        bne @name
        iny
        jsr PlainEnd
@what:  lda #0                  ; line 2: the part, with its page or record
        sta num1+1
        ldx vRep + VR_WHAT
        lda vRep + VR_PAGE
        cpx #VE_RECORD
        bne :+
        lda vRep + VR_REC
:       sta num1
        txa
        clc
        adc #T_VAL_BORDER - VE_BORDER
        ldx #1
        jsr ToLine
        ldx #VR_T               ; line 3: what is wrong with which block
        jsr BlockNums
        lda vRep + VR_WHY
        clc
        adc #T_VAL_LINK - 1
        ldx #2
        jsr ToLine
        ldx #VR_PT              ; line 4: the block before it
        jsr BlockNums
        lda #T_VAL_BEFORE
        ldx num1
        bne :+
        lda #T_VAL_NONE
:       ldx #3
        jsr ToLine
@left:  lda #T_VAL_LEFT
        ldx #4
        jsr ToLine
        ; fall through
; Show: Info's dialog with the five lines.
Show:   lda #<infoDlg
        sta r0L
        lda #>infoDlg
        sta r0H
        jmp Dialog

; Clear5: the five lines empty. Destroys A.
Clear5: lda #0
        sta line1
        sta line2
        sta line3
        sta line4
        sta line5
        rts

; Title: line 1 = "validate disk" in bold.
Title:  lda #T_VAL_TITLE
        ldx #0
        jsr ToLine
        ; fall through
; PlainEnd: the rest of the box plain: PLAINTEXT and the end put at Y in line1
; (the text's bold would go on into the next lines). Destroys A.
PlainEnd:
        lda #PLAINTEXT
        sta line1,y
        lda #0
        sta line1 + 1,y
        rts

; Num1, Num2: num1 or num2 = the report's word at X. BlockNums: num1 and
; num2 = the report's track and sector at X. Destroy A.
Num1:   lda vRep,x
        sta num1
        lda vRep + 1,x
        sta num1+1
        rts
Num2:   lda vRep,x
        sta num2
        lda vRep + 1,x
        sta num2+1
        rts
BlockNums:
        lda vRep,x
        sta num1
        lda vRep + 1,x
        sta num2
        lda #0
        sta num1+1
        sta num2+1
        rts

LineLo: .byte <line1, <line2, <line3, <line4, <line5, <line6
LineHi: .byte >line1, >line2, >line3, >line4, >line5, >line6
LineMax: .byte NAME_SHOWN + 2, LINE_LEN - 1, LINE_LEN - 1, LINE_LEN - 1, LINE_LEN - 1, LINE_LEN - 1
; FileEngine's errors, in the order of their texts (the first: any other)
ErrOf:  .byte 0, FE_NOT_SUPPORTED, WR_PR_ON, INSUFF_SPACE
ERRS_N = * - ErrOf
        .assert T_VAL_ENOREU = T_VAL_EDISK + ERRS_N - 1, error, "infobox.s: ErrOf and lang/texts.txt"
        .assert T_VAL_NF_1B = T_VAL_1F_1B + 1 && T_VAL_1F_NB = T_VAL_1F_1B + 2 && T_VAL_NF_NB = T_VAL_1F_NB + 1, error, "infobox.s: files and blocks"
        .assert T_VAL_FREED = T_VAL_FREED_1 + 1, error, "infobox.s: blocks freed"
        .assert T_VAL_FOLDER = T_VAL_BORDER + 6 && T_VAL_DEEP = T_VAL_LINK + 3, error, "infobox.s: the parts, what is wrong"
        .assert T_SIZE_BLOCKS = T_SIZE_BLOCK + 1 && T_SIZE_BYTES = T_SIZE_BYTE + 1, error, "infobox.s: the sizes"
        .assert T_VAL_ENOREU < 256, error, "infobox.s: Phrase takes a number below 256"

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

                                ; 4 CBM file, 5 Ultimate file, 6 Ultimate folder
        .assert T_KIND_INPUT128 = T_KIND_ROOT + KINDS_N + GTYPES_N - 2, error, "infobox.s: the kinds in lang/texts.txt"
        .assert T_KIND_GEOS = T_KIND_ROOT + K_GEOS, error, "infobox.s: a GEOS file's kind"

; Info's dialog: the name in bold, then four lines (measured: a line
; holds LINE_LEN characters, the dialog's text 176 pixels).
infoDlg:
        .byte DEF_DB_POS | 1
        .byte DBTXTSTR, TXT_LN_X, 14
        .word line1
        .byte DBTXTSTR, TXT_LN_X, 26
        .word line2
        .byte DBTXTSTR, TXT_LN_X, 38
        .word line3
        .byte DBTXTSTR, TXT_LN_X, 50
        .word line4
        .byte DBTXTSTR, TXT_LN_X, 62
        .word line5
        .byte OK, DBI_X_2, DBI_Y_2
        .byte 0

; The full Info box (#60): FULL_T-FULL_B x FULL_L-FULL_R; the icon at
; the top left, the name and kind beside it, the other lines below, the
; comment in a frame (COM_TOP below the box's top), OK under it.
fullDlg:
        .byte 1                 ; (its shadow's pattern; bit 7 clear: the
        .byte FULL_T, FULL_B    ; box's place follows)
        .word FULL_L + BOX_LEFT, FULL_R + BOX_RIGHT
        .byte DB_USR_ROUT
        .word InfoArt
        .byte DBTXTSTR, 40, 14
        .word line1
        .byte DBTXTSTR, 40, 26
        .word line2
        .byte DBTXTSTR, 8, 46
        .word line3
        .byte DBTXTSTR, 8, 58
        .word line4
        .byte DBTXTSTR, 8, 70
        .word line5
        .byte DBTXTSTR, 8, 82
        .word line6
        .byte DBTXTSTR, 12, COM_TOP + COM_DY - 1
com1:   .word Nothing
        .byte DBTXTSTR, 12, COM_TOP + 2 * COM_DY - 1
com2:   .word Nothing
        .byte DBTXTSTR, 12, COM_TOP + 3 * COM_DY - 1
com3:   .word Nothing
        .byte OK, (FULL_R - FULL_L) / 8 - 7, FULL_B - FULL_T - 22
        .byte 0
ComOff: .byte com1 - fullDlg, com2 - fullDlg, com3 - fullDlg
        .assert * - ComOff = COM_LINES, error, "ctxmenu.s: a place per comment line"
Nothing:        .byte 0

; Scratch (overlay data: fetched anew with the overlay; the dialogs run
; while it is in)
tmpX:   .res 1
field:  .res FIELD_LEN + 1      ; FieldLine: the header's field
vRep:   .res VR_LEN             ; Validate: FE_VALIDATE's report
vErr:   .res 1                  ; Validate: FileEngine's error
dLetter:        .res 1          ; DriveInfo: the drive
dAt:    .res 1                  ; and the place in its path
vI:     .res 1                  ; ToLine: the line
info:   .res INFO_LEN
line6:  .res LINE_LEN

wl:     .res 1                  ; Wrap: the line, its start, its width,
ls:     .res 1                  ; its last space
ww:     .res 1
sp:     .res 1

        .segment "SPARE"        ; ($7F40-$7FFF, desktop.cfg)
infoLine1:      .res NAME_SHOWN + 3
infoLine2:      .res LINE_LEN
infoLine3:      .res LINE_LEN
infoLine4:      .res LINE_LEN
infoLine5:      .res LINE_LEN
        .assert infoLine1 = APP_SPARE && DISK_PATH = APP_SPARE, error, "SPARE: at APP_SPARE"

