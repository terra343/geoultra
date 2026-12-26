; gush, console.s with COLS80: the C128's 80 columns. A cell is 8 x 8 pixels:
; one byte a line in the VDC's memory, which starts with the bitmap (80 bytes
; a line, 640 a row of cells). Scrolling and clearing are the VDC's own copy
; and fill. The VDC has one register pointer, which the kernal's interrupt
; uses too: every piece of work here has the interrupts off and the I/O
; visible (VdcOn, VdcOff; src/inc/vdc.inc, its rule for code outside the
; kernal), a cell or COPY_LEN bytes at a time. Own code; the registers as in
; Mapping the Commodore 128.

        .import DateText, DateCh, TimeText, DateEnd, dDay, dMon, dYear, dateBuf
        .import VarFind, varName, shownMinute, txBuf
        .export TextNo, textBuf := txBuf
.if .not SCREENS
        .export KeysChanged
.endif

TempHideMouse   = $C2D7         ; GEOS 128's jump table: until MainLoop
day             = year + 2       ; (geos.inc has the year)
month           = year + 1
MMU_CONFIG      = $FF00
MMU_NO_IO       = $01
VDC_ADDR        = $D600
VDC_DATA        = $D601
VDCR_ADDR_HI    = 18            ; and 19: the memory address
VDCR_CONTROL    = 24
VDC_COPY        = $80           ; there: the count copies, else it fills
VDCR_COUNT      = 30            ; starts it
VDCR_DATA       = 31
VDCR_FROM_HI    = 32            ; and 33: a copy's source
LINE            = 80
ROW             = 8 * LINE
COPY_LEN        = 160
TIME_END        = COLS - 3      ; the date and time end before this column

; VdcOn: interrupts off, the I/O visible; VdcOff: as they were. Between the
; two nothing is left on the stack. Destroy A, X (VdcOff keeps nothing else).
VdcOn:  php
        pla
        sei
        sta flags
        lda MMU_CONFIG
        sta config
        and #<~MMU_NO_IO
        sta MMU_CONFIG
        rts
VdcOff: lda config
        sta MMU_CONFIG
        lda flags
        pha
        plp
        rts

; VdcPut: A into register X. VdcAt: register X selected and ready. Keep A,
; X, Y.
VdcPut: jsr VdcAt
        sta VDC_DATA
        rts
VdcAt:  stx VDC_ADDR
:       bit VDC_ADDR
        bpl :-
        rts

; VdcSeek: the memory address = cell. Destroys A, X.
VdcSeek:
        ldx #VDCR_ADDR_HI
        lda cell+1
        jsr VdcPut
        inx
        lda cell
        jmp VdcPut

; VdcCell (the end of ConCell): the glyph at (glyph), XORed with conInv, in
; column X, row Y. Destroys A, X, Y.
VdcCell:
        txa
        clc
        adc rowLo,y
        sta cell
        lda rowHi,y
        adc #0
        sta cell+1
        jsr TempHideMouse       ; (the pointer is drawn into the same bitmap)
        jsr VdcOn
        ldy #0
@line:  jsr VdcSeek
        lda (glyph),y
        eor conInv
        ldx #VDCR_DATA
        jsr VdcPut
        lda cell
        clc
        adc #LINE
        sta cell
        bcc :+
        inc cell+1
:       iny
        cpy #8
        bne @line
        jmp VdcOff

; VdcClear: rows 1 to ROWS_LAST cleared. VdcClearRow: row Y. Destroy A, X, Y.
VdcClear:
        ldy #ROWS_LAST
:       jsr VdcClearRow
        dey
        bne :-
        rts
VdcClearRow:
        tya
        pha
        jsr TempHideMouse
        pla
        tay
        lda rowLo,y
        sta cell
        lda rowHi,y
        sta cell+1
        jsr VdcOn
        jsr VdcSeek
        jsr GetControl
        and #<~VDC_COPY
        sta VDC_DATA
        lda #255                ; a byte, and as many more: 256, 256, 128
        jsr @fill
        lda #255
        jsr @fill
        lda #ROW - 512 - 1
        jsr @fill
        jsr PutControl
        jmp VdcOff
@fill:  pha
        lda #0
        ldx #VDCR_DATA
        jsr VdcPut
        pla
        ldx #VDCR_COUNT
        jmp VdcPut

; GetControl: control and A = register 24, selected. PutControl: it back
; (once the VDC is ready: a fill or copy is done). Destroy A, X.
GetControl:
        ldx #VDCR_CONTROL
        jsr VdcAt
        lda VDC_DATA
        sta control
        rts
PutControl:
        ldx #VDCR_CONTROL
        lda control
        jmp VdcPut

; VdcScroll: rows 2 to ROWS_LAST one row up, the last one cleared. Destroys
; A, X, Y.
VdcScroll:
        lda #1
        clc
        jsr VdcMove
        ldy #ROWS_LAST
        jmp VdcClearRow

; VdcMove (ConMove): the text's rows A up, or with C set down: COPY_LEN bytes
; at a time, from the end that is written over last. Destroys A, X, Y.
VdcMove:
        php
        pha
        jsr TempHideMouse
        pla
        tay
        lda rowLo,y             ; (row 0 is at 0: A rows in bytes)
        sta moveBy
        lda rowHi,y
        sta moveBy+1
        sty moveParts
        sec
        lda #ROWS_TEXT
        sbc moveParts
        asl a                   ; (ROW / COPY_LEN parts a row)
        asl a
        sta moveParts
        .assert ROW / COPY_LEN = 4, error, "VdcMove: the parts"
        plp
        bcs @down
        lda #<ROW               ; (cell: the copy's destination)
        sta cell
        lda #>ROW
        sta cell+1
        lda #COPY_LEN
        ldx #0
        beq @go
@down:  sec                     ; from the last part of the last row
        lda #0
        sbc moveBy
        sta moveBy
        lda #0
        sbc moveBy+1
        sta moveBy+1
        lda #<((ROWS_LAST + 1) * ROW - COPY_LEN)
        sta cell
        lda #>((ROWS_LAST + 1) * ROW - COPY_LEN)
        sta cell+1
        lda #<-COPY_LEN
        ldx #>-COPY_LEN
@go:    sta moveStep
        stx moveStep+1
@part:  jsr VdcOn
        jsr GetControl
        ora #VDC_COPY
        sta VDC_DATA
        jsr VdcSeek
        ldx #VDCR_FROM_HI + 1
        lda cell
        clc
        adc moveBy
        jsr VdcPut              ; (C kept)
        dex
        lda cell+1
        adc moveBy+1
        jsr VdcPut
        ldx #VDCR_COUNT
        lda #COPY_LEN
        jsr VdcPut
        jsr PutControl
        jsr VdcOff
        lda cell
        clc
        adc moveStep
        sta cell
        lda cell+1
        adc moveStep+1
        sta cell+1
        dec moveParts
        bne @part
        rts
moveBy:         .word 0         ; the source, from the destination
moveStep:       .word 0
moveParts:      .byte 0

; DateTime (ConStatus): the date and the time, as the user has them written
; (the desktop's dates.s), up to TIME_END in row 0. Destroys A, X, Y, r0.
DateTime:
        lda r2L                 ; (the text of a month's name)
        pha
        lda day
        sta dDay
        lda month
        sta dMon
        lda year
        sta dYear
        ldy #0
        sec                     ; (the year in four digits)
        jsr DateText
        lda #' '
        jsr DateCh
        jsr DateCh
        lda hour
        ldx minutes
        jsr TimeText
        jsr DateEnd
        pla
        sta r2L
        ldy #$FF                ; its length: where it starts
@len:   iny
        lda dateBuf,y
        bne @len
        sty statusIdx
        lda #TIME_END
        sec
        sbc statusIdx
        tax
        lda #<dateBuf
        ldy #>dateBuf
        sta r0L
        sty r0H
        ldy #0
; RowText: the text at (r0) from column X in row Y, to its end or the last
; column. X the column after it. Destroys A, Y, r0.
RowText:
        sty textRow
@ch:    ldy #0
        lda (r0),y
        beq @end
        cpx #COLS
        bcs @end
        stx statusCol
        ldy textRow
        jsr ConCell
        ldx statusCol
        inx
        inc r0L
        bne @ch
        inc r0H
        bne @ch                 ; (always)
@end:   rts

; TextNo (dates.s DateWord): text A/X (low, high) to textBuf, which is
; text.s's txBuf here. Destroys A, X, Y, r0, r2L.
TextNo: ldy #<txBuf
        sty r0L
        ldy #>txBuf
        sty r0H
        ldy #32
        sty r2L
        jmp (guText)

; KeyLine (ConStatus, when keysShown is 0): the last row: "F1", its alias's
; text (alias.s FnKey) and so on; while there is none, how to make one.
; conInv is INVERTED. r1 kept. Destroys A, X, Y, r0.
KeyLine:
        lda r1L
        pha
        lda r1H
        pha
        ldx #COLS - 1
@blank: stx statusCol
        lda #' '
        ldy #ROWS_LAST + 1
        jsr ConCell
        ldx statusCol
        dex
        bpl @blank
        inc keysShown
        ldx #1
        stx keyCol
        lda #'1'
        sta keyName + 1
@key:   lda #ALIAS_MARK
        sta varName
        lda #'F'
        sta varName + 1
        lda keyName + 1
        sta varName + 2
        lda #0
        sta varName + 3
        jsr VarFind
        bcs @next
        lda #<keyName
        ldy #>keyName
        jsr @put
        lda r1L
        ldy r1H
        jsr @put
        inc keyCol              ; (two spaces between them)
@next:  inc keyName + 1
        lda keyName + 1
        cmp #'9'
        bne @key
        lda keyCol
        cmp #2
        bcs @end
        lda #<NoKeys
        ldy #>NoKeys
        jsr @put
@end:   pla
        sta r1H
        pla
        sta r1L
        rts
@put:   sta r0L                 ; the text A/Y, and a space
        sty r0H
        ldx keyCol
        ldy #ROWS_LAST + 1
        jsr RowText
        inx
        stx keyCol
        rts

; KeysChanged (alias, unalias): the keys' line drawn anew by the next Tick
; (gush.s). Destroys A.
KeysChanged:
        lda #0
        sta keysShown
        lda #$FF
        sta shownMinute
        rts

NoKeys: .byte "F1-F8: alias F1='ls -l'", 0

rowLo:  .repeat ROWS, r
        .byte <(r * ROW)
        .endrepeat
rowHi:  .repeat ROWS, r
        .byte >(r * ROW)
        .endrepeat

        .segment PART_DATA
keyName:        .byte "F1", 0
keysShown:      .byte 0         ; not 0: the keys' line is on the screen
keyCol:         .byte 0
textRow:        .byte 0
flags:          .byte 0
config:         .byte 0
control:        .byte 0
        .segment PART
