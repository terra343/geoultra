; A pointer file's text (#43; docs/design/SETTINGS.md, the Pointer page;
; GEOULTRA/POINTERS/<name>.ini):
;
;   [pointer]
;   format=1
;   hotspot=0,0         the pixel that points (x 0-23, y 0-20)
;   colour=6            (0-15; for Settings, which makes it pointercolour=)
;   ##......            up to 21 rows of up to 24: # a pixel, . none
;
; Other lines are passed over (name=, comments). Read by FE_POINTER with
; r2L = $FE (pointer.s). Overlay module 176. Own code.

        .include "geos.inc"
        .include "engine.inc"

ROWS            = 21
COLS            = 24
RESULT          = 1024          ; after the text's room: 63 bytes of picture,
                                ; the hot spot's x and y, the colour ($FF:
                                ; none)
        .segment "OVL176"
        .scope Mod176

        jmp PtrParse            ; entry 0

; PtrParse: r0 = the text (zero-ended, below 1024 bytes) in a buffer of
; 1024 + 66 bytes; the result at r0 + 1024. X = 0, or FE_BAD_PATH: not a
; pointer file, another format, a hot spot outside the picture, or an
; empty picture. Destroys A, Y, r1-r3.
PtrParse:
        lda r0L
        sta r1L                 ; r1 = the text, read on
        sta r2L                 ; r2 = the result
        lda r0H
        sta r1H
        clc
        adc #>RESULT
        sta r2H
        ldy #64                 ; an empty picture, hot spot 0, 0
        lda #0
        sta row
        sta sect
        sta some
@clr:   sta (r2),y
        dey
        bpl @clr
        ldy #65
        lda #$FF
        sta (r2),y
@line:  ldy #0
        lda (r1),y
        bne :+
        jmp @end
:       cmp #'['
        bne :+
        ldx #KSect - Keys
        jsr Match
        lda #0
        ror a                   ; ($80: another section)
        eor #$80
        sta sect
        jmp @skip
:       bit sect
        bpl @skip
        cmp #'#'
        beq @row
        cmp #'.'
        beq @row
        ldx #KForm - Keys
        jsr Match
        bcs :+
        jsr Number
        cmp #1
        bne @bad
:       ldx #KHot - Keys
        jsr Match
        bcs :+
        jsr Number
        cmp #COLS
        bcs @bad
        ldx #63
        jsr Put
        lda (r1),y
        cmp #','
        bne @bad
        iny
        jsr Number
        cmp #ROWS
        bcs @bad
        ldx #64
        jsr Put
:       ldx #KColour - Keys
        jsr Match
        bcs @skip
        jsr Number
        cmp #16
        bcs @skip
        ldx #65
        jsr Put
        jmp @skip
@row:   jsr Row
@skip:  ldy #0                  ; past the line's LF
@s:     lda (r1),y
        beq @end
        inc r1L
        bne :+
        inc r1H
:       cmp #10
        bne @s
        jmp @line
@end:   lda some
        beq @bad
        ldx #0
        rts
@bad:   ldx #FE_BAD_PATH
        rts

; Row: the line at r1 as the picture's next row (after the last: nothing).
Row:    ldx row
        cpx #ROWS * 3
        bcs @end
        ldy #0
@byte:  lda #1                  ; (its bit out after eight)
        sta bits
@bit:   lda (r1),y
        cmp #'.'
        beq @off
        cmp #'#'
        beq @on                 ; (C set)
        dey                     ; the row's end: blank from here
@off:   clc
@on:    iny
        rol bits
        bcc @bit
        lda bits
        ora some
        sta some
        lda bits
        ldx row
        jsr Put
        inc row
        lda row                 ; (3 bytes a row: a multiple of 3 ends it)
@mod:   sec
        sbc #3
        bcc @byte
        bne @mod
@end:   rts

; Put: A to the result's byte X. Keeps Y.
Put:    sta r3L
        sty r3H
        txa
        tay
        lda r3L
        sta (r2),y
        ldy r3H
        rts

; Number: A = the decimal number at r1 + Y (0-99; none: 255), Y after it.
Number: ldx #$FF
        stx r3L
@d:     lda (r1),y
        sec
        sbc #'0'
        cmp #10
        bcs @end
        ldx r3L                 ; (the first digit, or one more)
        bpl :+
        ldx #0
:       stx r3L
        sta r3H
        txa
        asl a
        asl a
        adc r3L
        asl a
        adc r3H
        and #$7F
        sta r3L
        iny
        bne @d
@end:   lda r3L
        rts

; Match: C clear when the line at r1 starts with Keys + X (any case), Y
; after it.
Match:  ldy #0
@c:     lda Keys,x
        beq @yes
        lda (r1),y
        cmp #'A'
        bcc :+
        cmp #'Z' + 1
        bcs :+
        ora #$20
:       cmp Keys,x
        bne @no
        inx
        iny
        bne @c
@yes:   clc
        rts
@no:    sec
        rts

Keys:
KSect:          .byte "[pointer]", 0
KForm:          .byte "format=", 0
KHot:           .byte "hotspot=", 0
KColour:        .byte "colour=", 0
row:            .byte 0         ; the result's next byte
sect:           .byte 0         ; $80: in [pointer]
some:           .byte 0         ; the picture's bytes, ORed
bits:           .byte 0

        .endscope
