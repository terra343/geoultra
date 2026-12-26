; gush: scrolling back (docs/design/GUSH.md, "Scrolling back"; #69). Every line
; that scrolls off the top is kept in the application's REU (BackKeep, from
; console.s), the last BACK_N of them, BACK_LEN characters each in a ring. At
; the prompt the mouse wheel and C= with cursor up and down show them; any other
; key or a click brings the present screen back, which the shadow holds all
; the time. The core keeps the lines and looks at the keys, overlay 5 shows
; them. Own code.

        .include "geos.inc"
        .include "gush.inc"

        .import shadow, ConCursor, ConRedraw, ConMove, ConRow, ConRowOf, ConStatus
        .import Status, TextAt
        .importzp shPtr
        .export BackKeep, BackKey, BackAway, Ov_BackMove, Ov_BackEnd, Ov_BackStat
        .import BackMove, BackEnd, BackStat
        .export backAt, backCount

StashRAM        = $C2C8         ; GEOS jump table
FetchRAM        = $C2CB

BACK_BANK       = 1             ; (edit.s: the history at $0000-$7FFF;
BACK_FROM       = $8900         ; drives.s: folders at $8000-$88FF)
BACK_LEN        = 80            ; (the wider screen's; 40 columns: COLS of them)
BACK_N          = 380
BACK_END        = BACK_FROM + BACK_N * BACK_LEN
        .assert BACK_END <= $10000, error, "the lines kept: past the bank"
WHEEL_STEP      = 1             ; rows a click (as in GeoUltra's lists)
KEY_STEP        = 12            ; rows a key: half a screen
DOWN            = $80           ; (steps: towards the present)

        .segment "CODE"

; BackKeep (console.s Scroll): the first row of the text, about to go, kept.
; Destroys A, X, Y, r0-r2.
BackKeep:
        lda r3L
        pha
        lda #<shadow
        sta r0L
        lda #>shadow
        sta r0H
        lda backNext
        sta r1L
        lda backNext+1
        sta r1H
        jsr BackRam
        jsr StashRAM
        pla
        sta r3L
        lda backNext            ; the next place, round the ring
        clc
        adc #BACK_LEN
        sta backNext
        bcc :+
        inc backNext+1
:       cmp #<BACK_END
        bne @count
        lda backNext+1
        cmp #>BACK_END
        bne @count
        lda #<BACK_FROM
        sta backNext
        lda #>BACK_FROM
        sta backNext+1
@count: lda backCount           ; (BACK_N at most)
        cmp #<BACK_N
        bne @more
        lda backCount+1
        cmp #>BACK_N
        beq @end
@more:  inc backCount
        bne @end
        inc backCount+1
@end:   rts

; BackRam: r2, r3L for a line's transfer. Destroys A.
BackRam:
        lda #BACK_LEN
        sta r2L
        lda #0
        sta r2H
        lda #BACK_BANK
        sta r3L
        rts

; BackKey (edit.s EdKey, first): a key for the lines kept? C set: done. Else
; the present screen is there again when it was not. Destroys A, X, Y, r0-r3.
BackKey:
        lda keyData
        ldx #BackKeys_n - 1
@key:   cmp BackKeys,x
        beq @move
        dex
        bpl @key
        jsr BackAway
        clc
        rts
@move:  lda BackSteps,x
        jsr BackMove
        sec
        rts
BackKeys:
        .byte KEY_WHEEL_UP, KEY_WHEEL_DOWN, KEY_UP | $80, KEY_DOWN | $80   ; ($80: C=)
BackKeys_n = * - BackKeys
BackSteps:
        .byte WHEEL_STEP, WHEEL_STEP | DOWN, KEY_STEP, KEY_STEP | DOWN

; BackAway: scrolled back: the present screen again, C set; else C clear.
; Destroys A, X, Y, r0-r3.
BackAway:
        lda backAt
        ora backAt+1
        clc
        beq :+
        jsr BackEnd
        sec
:       rts

        .segment "DATA"         ; (as at the start: gush comes from its file)

backNext:       .word BACK_FROM ; the ring's place for the next line
backCount:      .word 0         ; lines in it
backAt:         .word 0         ; the rows shown: so many lines back, 0 the present

; --- overlay 5 -----------------------------------------------------------------
        .segment "OV5"

; BackMove: A rows back, or with DOWN on towards the present, as far as there
; are lines. The picture is moved and only its new rows drawn. Destroys A, X, Y,
; r0-r3.
Ov_BackMove:
        tax
        bmi @on
        sta rows
        sec                     ; at most the lines above the ones shown
        lda backCount
        sbc backAt
        tay
        lda backCount+1
        sbc backAt+1
        bne @back               ; (256 or more)
        cpy rows
        bcs @back
        sty rows
@back:  lda rows
        beq Nothing
        lda backAt
        ora backAt+1
        bne :+
        jsr ConCursor           ; (A = 0: the cursor off the present screen)
:       clc
        lda backAt
        adc rows
        sta backAt
        bcc :+
        inc backAt+1
:       lda rows
        sec
        jsr ConMove
        lda #1
        bne Rows
@on:    and #<~DOWN
        sta rows
; Newer: ROWS towards the present, or as far as it is.
Newer:  lda backAt+1
        bne @on
        lda backAt
        cmp rows
        bcs @on
        sta rows
@on:    lda rows
        beq @end
        sec
        lda backAt
        sbc rows
        sta backAt
        bcs :+
        dec backAt+1
:       lda rows
        clc
        jsr ConMove
        clc                     ; the last ones: from ROWS_TEXT + 1 - rows
        Wide lda, ROWS_TEXT - 1, scMore
        adc #2
        sec
        sbc rows
        jmp Rows
@end:
Nothing:
        rts
; Rows: ROWS rows of the screen from row A drawn.
Rows:   sta row
@row:   jsr OneRow
        inc row
        dec rows
        bne @row
; BackShown: the status line, and the cursor when the present is back.
BackShown:
        jsr Status
        lda backAt
        ora backAt+1
        bne :+
        lda #1
        jmp ConCursor
:       rts

; BackEnd: the present screen again: moved when it is near, else all drawn.
Ov_BackEnd:
        lda backAt+1
        bne @all
        lda backAt
        cmp #KEY_STEP + 1
        bcs @all
        sta rows
        jmp Newer
@all:   lda #0
        sta backAt
        sta backAt+1
        jsr ConRedraw
        jmp BackShown

; OneRow: the screen's row ROW drawn: line backAt - ROW + 1 of those kept,
; counted from the newest (1), or the shadow's row ROW - backAt.
OneRow: sec
        lda backAt
        sbc row
        tax
        lda backAt+1
        sbc #0
        bcs @kept
        lda row                 ; (backAt < row)
        sbc backAt              ; (C clear: one less,
        tax
        inx                     ; so one more)
        lda row
        jmp ConRowOf
@kept:  sta r1H                 ; the line * 80 (at most 30,400)
        inx
        stx r1L
        bne :+
        inc r1H
:       lda r1L                 ; * 5
        sta r0L
        lda r1H
        sta r0H
        ldx #2
        jsr @twice
        lda r1L
        clc
        adc r0L
        sta r1L
        lda r1H
        adc r0H
        sta r1H
        ldx #4                  ; * 16
        jsr @twice
        sec                     ; its place before the next one, round the ring
        lda backNext
        sbc r1L
        sta r1L
        lda backNext+1
        sbc r1H
        cmp #>BACK_FROM
        bcs @at
        tax
        lda r1L
        adc #<(BACK_END - BACK_FROM)    ; (C clear)
        sta r1L
        txa
        adc #>(BACK_END - BACK_FROM)
@at:    sta r1H
        .assert <BACK_FROM = 0, error, "OneRow compares pages"
        lda #<line
        sta r0L
        lda #>line
        sta r0H
        jsr BackRam
        jsr FetchRAM
        lda #<line
        sta shPtr
        lda #>line
        sta shPtr+1
        lda row
        jmp ConRow
@twice: asl r1L
        rol r1H
        dex
        bne @twice
        rts

; BackStat (gush.s Status, while scrolled back): the status line says how far.
; Destroys A, X, Y, r0.
Ov_BackStat:
        ldtext T_SH_BACK
        jsr TextAt
        ldy #0
        ldx #0
@ch:    lda (r0),y
        beq @done
        cmp #'%'                ; %1: the number
        beq @num
        sta line,x
        inx
        iny
        bne @ch
@num:   sty numAt
        lda backAt
        sta left
        lda backAt+1
        sta left+1
        ldy #0
        sty shown
@digit: lda #'0'
        sta line,x
@sub:   sec
        lda left
        sbc powLo,y
        pha
        lda left+1
        sbc powHi,y
        bcc @less
        sta left+1
        pla
        sta left
        inc line,x
        bne @sub
@less:  pla
        lda line,x
        cmp #'0'
        bne @keep
        cpy #2                  ; (the last digit always)
        beq @keep
        lda shown
        beq @next
@keep:  inc shown
        inx
@next:  iny
        cpy #3
        bne @digit
        ldy numAt
        iny
        iny
        bne @ch
@done:  sta line,x
        lda #<line
        sta r0L
        lda #>line
        sta r0H
        jmp ConStatus
powLo:  .byte 100, 10, 1
powHi:  .byte 0, 0, 0

rows:           .byte 0         ; rows to move and draw
row:            .byte 0
numAt:          .byte 0
shown:          .byte 0         ; a digit is there
left:           .word 0
line:           .res BACK_LEN   ; a line from the REU; the status line's text
        .assert BACK_LEN >= 64 + 2, error, "BackStat: a text (text.s TX_MAX) and its number"
